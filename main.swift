import Cocoa
import ServiceManagement
import SwiftUI

final class HistoryData: ObservableObject {
    @Published var days: [String: Day] = [:]
}

struct History: View {
    @ObservedObject var data: HistoryData
    var days: [String: Day] { data.days }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                if days.isEmpty { Text("No active time recorded yet.").foregroundStyle(.secondary) }
                ForEach(days.keys.sorted(by: >), id: \.self) { date in
                    let entries = days[date] ?? [:]
                    VStack(spacing: 8) {
                        HStack {
                            Text(date)
                            Spacer()
                            Text(duration(entries.values.reduce(0) { $0 + $1.seconds }))
                        }.font(.headline)
                        Divider()
                        ForEach(entries.keys.sorted {
                            entries[$0]!.name.localizedStandardCompare(entries[$1]!.name) == .orderedAscending
                        }, id: \.self) { id in
                            if let entry = entries[id] {
                                HStack {
                                    Text(entry.name)
                                    Spacer()
                                    Text(duration(entry.seconds)).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }.padding().background(.background, in: RoundedRectangle(cornerRadius: 10))
                }
            }.padding().monospacedDigit()
        }.frame(minWidth: 330, minHeight: 260)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let spaces = Spaces()
    private var tracker = Tracker()
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var file: URL?
    private var lastSave = Date.distantPast
    private var saveError: String?
    private var history: NSWindow?
    private let historyData = HistoryData()
    private var locked = false
    private var sleeping = false
    private var inactive = false
    private var loginError: String?

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            let directory = try FileManager.default.url(for: .applicationSupportDirectory,
                in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("Desktop Time")
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent("history.json")
            if FileManager.default.fileExists(atPath: url.path) {
                tracker = Tracker(days: try JSONDecoder().decode([String: Day].self, from: Data(contentsOf: url)))
            }
            file = url
        } catch {
            NSAlert(error: error).runModal()
            NSApp.terminate(nil)
            return
        }
        status.button?.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        let menu = NSMenu()
        menu.delegate = self
        status.menu = menu
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.willSleepNotification,
                     NSWorkspace.didWakeNotification, NSWorkspace.sessionDidResignActiveNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self, selector: #selector(changed), name: name, object: nil)
        }
        for name in ["com.apple.screenIsLocked", "com.apple.screenIsUnlocked"] {
            DistributedNotificationCenter.default().addObserver(self, selector: #selector(changed),
                name: Notification.Name(name), object: nil)
        }
        tick()
        let timer = Timer(timeInterval: 1, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        if !UserDefaults.standard.bool(forKey: "loginConfigured") {
            enableLogin()
        }
    }

    @objc private func changed(_ event: Notification) {
        switch event.name {
        case NSWorkspace.willSleepNotification: sleeping = true
        case NSWorkspace.didWakeNotification: sleeping = false
        case NSWorkspace.sessionDidResignActiveNotification: inactive = true
        case NSWorkspace.sessionDidBecomeActiveNotification: inactive = false
        case Notification.Name("com.apple.screenIsLocked"): locked = true
        case Notification.Name("com.apple.screenIsUnlocked"): locked = false
        default: spaces?.refresh()
        }
        tick()
        save()
    }

    @objc private func tick() {
        let now = Date()
        let current = spaces?.current
        let available = !locked && !sleeping && !inactive && unlocked()
        let idle = available ? inputAge() : 60
        tracker.sample(at: now, space: available ? current : nil, idle: idle)
        if now.timeIntervalSince(lastSave) >= 30 { save() }
        let seconds = current.flatMap { tracker.days[tracker.day(now)]?[$0.id]?.seconds } ?? 0
        let title = current == nil ? "Space ?" : duration(seconds)
        if status.button?.title != title { status.button?.title = title }
        if history?.isVisible == true { updateHistory() }
        status.button?.toolTip = (current?.name ?? "Space unavailable") + (idle >= 60 ? " (paused)" : "")
    }

    private func save() {
        guard let file else { return }
        lastSave = Date()
        do {
            try tracker.save(to: file)
            saveError = nil
        } catch { saveError = error.localizedDescription }
    }

    func applicationWillTerminate(_ notification: Notification) {
        tick()
        save()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func item(_ label: String, _ action: Selector? = nil, key: String = "", checked: Bool = false) {
            let row = menu.addItem(withTitle: label, action: action, keyEquivalent: key)
            row.target = self
            row.state = checked ? .on : .off
        }
        spaces?.refresh()
        tick()
        let current = spaces?.current
        let today = tracker.days[tracker.day(Date())] ?? [:]
        item("Today")
        for space in spaces?.all ?? [] {
            item("\(space.name)     \(duration(today[space.id]?.seconds ?? 0))", checked: space == current)
        }
        if current == nil { item("Cannot identify active Space") }
        if let saveError { item("Could not save: \(saveError)") }
        menu.addItem(.separator())
        item("History...", #selector(showHistory))
        if let current {
            item("Reset \(current.name) Today...", #selector(reset))
            menu.items.last?.representedObject = current
        }
        menu.addItem(.separator())
        let login = SMAppService.mainApp.status
        item(login == .requiresApproval ? "Approve Login in Settings..." : "Launch at Login",
             #selector(toggleLogin), checked: login == .enabled)
        if let loginError { item(loginError) }
        item("Quit Desktop Time", #selector(quit), key: "q")
    }

    @objc private func reset(_ sender: NSMenuItem) {
        guard let space = sender.representedObject as? Space else { return }
        let alert = NSAlert()
        alert.messageText = "Reset today's time for \(space.name)?"
        alert.informativeText = "Other Spaces and previous days will not change."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Reset").hasDestructiveAction = true
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        tick()
        tracker.reset(space, at: Date())
        save()
        tick()
    }

    private func updateHistory() {
        let today = tracker.day(Date())
        historyData.days[today] = tracker.days[today].flatMap { $0.isEmpty ? nil : $0 }
    }

    @objc private func showHistory() {
        let window = history ?? NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 500),
            styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Desktop Time History"
        window.isReleasedWhenClosed = false
        historyData.days = tracker.days.filter { !$0.value.isEmpty }
        if history == nil {
            window.contentView = NSHostingView(rootView: History(data: historyData))
            window.center()
        }
        history = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func enableLogin() {
        do {
            try SMAppService.mainApp.register()
            UserDefaults.standard.set(true, forKey: "loginConfigured")
            loginError = nil
        } catch { loginError = error.localizedDescription }
    }

    @objc private func toggleLogin() {
        switch SMAppService.mainApp.status {
        case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
        case .enabled:
            do {
                try SMAppService.mainApp.unregister()
                loginError = nil
            } catch { loginError = error.localizedDescription }
        default: enableLogin()
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
