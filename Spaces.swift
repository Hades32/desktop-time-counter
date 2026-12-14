import Cocoa

// Resolve private symbols at runtime so an OS change disables tracking safely.
final class Spaces {
    private typealias Connection = @convention(c) () -> Int32
    private typealias Active = @convention(c) (Int32) -> UInt64
    private typealias Displays = @convention(c) (Int32) -> Unmanaged<CFArray>?
    private let connection: Int32
    private let active: Active
    private let displays: Displays
    private var lookup: [UInt64: Space] = [:]
    private(set) var all: [Space] = []

    init?() {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
              let main = dlsym(handle, "CGSMainConnectionID"),
              let current = dlsym(handle, "CGSGetActiveSpace"),
              let list = dlsym(handle, "CGSCopyManagedDisplaySpaces") else { return nil }
        connection = unsafeBitCast(main, to: Connection.self)()
        active = unsafeBitCast(current, to: Active.self)
        displays = unsafeBitCast(list, to: Displays.self)
        refresh()
    }

    func refresh() {
        typealias Record = [String: Any]
        guard let list = displays(connection)?.takeRetainedValue() as? [Record] else { return }
        lookup.removeAll()
        all.removeAll()
        var desktops = 0, fullScreen = 0
        for display in list {
            for item in display["Spaces"] as? [Record] ?? [] {
                guard let number = item["ManagedSpaceID"] as? UInt64, lookup[number] == nil else { continue }
                let uuid = item["uuid"] as? String ?? ""
                let id = uuid.isEmpty ? "space-\(number)" : uuid
                let name: String
                if item["type"] as? Int == 4 {
                    fullScreen += 1
                    name = "Full Screen \(fullScreen)"
                } else {
                    desktops += 1
                    name = "Desktop \(desktops)"
                }
                let space = Space(id: id, name: name)
                lookup[number] = space
                all.append(space)
            }
        }
    }

    var current: Space? {
        let number = active(connection)
        if lookup[number] == nil { refresh() }
        return lookup[number]
    }
}

func unlocked() -> Bool {
    guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
    return session["kCGSSessionOnConsoleKey"] as? Bool == true &&
        session["CGSSessionScreenIsLocked"] as? Bool != true
}

func inputAge() -> Double {
    let events: [CGEventType] = [.keyDown, .keyUp, .flagsChanged, .mouseMoved, .scrollWheel,
        .leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp,
        .rightMouseDragged, .otherMouseDown, .otherMouseUp, .otherMouseDragged]
    return events.map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }.min() ?? 60
}
