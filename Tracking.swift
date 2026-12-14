import Foundation

struct Space: Equatable {
    let id: String
    let name: String
}

struct Entry: Codable {
    var name: String
    var seconds: Double
}

typealias Day = [String: Entry]

func duration(_ seconds: Double) -> String {
    let minutes = Int(seconds / 60)
    return "\(minutes / 60)h \(minutes % 60)m"
}

struct Tracker {
    private var previous: (date: Date, space: Space?, idle: Double)?
    private(set) var days: [String: Day]
    private(set) var dirty = false
    private let calendar: Calendar

    init(days: [String: Day] = [:], calendar: Calendar = .autoupdatingCurrent) {
        self.days = days
        self.calendar = calendar
    }

    func day(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    mutating func sample(at now: Date, space: Space?, idle: Double) {
        defer { previous = (now, space, idle) }
        guard let last = previous, let owner = last.space else { return }
        let elapsed = now.timeIntervalSince(last.date)
        // Never extrapolate through sleep, clock jumps or a stalled event loop.
        guard elapsed > 0, elapsed <= 5 else { return }
        let end = min(elapsed, max(0, 60 - last.idle))
        credit(owner, from: last.date, to: last.date.addingTimeInterval(end))
        // Input after the idle cutoff starts a new interval, not a backfill.
        if space == owner, idle >= 0, idle < elapsed - end {
            credit(owner, from: now.addingTimeInterval(-idle), to: now)
        }
    }

    private mutating func credit(_ space: Space, from start: Date, to end: Date) {
        guard start < end else { return }
        let key = day(start)
        let boundary = calendar.startOfDay(for: end)
        let stop = boundary > start ? boundary : end
        let seconds = days[key]?[space.id]?.seconds ?? 0
        days[key, default: [:]][space.id] = Entry(name: space.name,
            seconds: seconds + stop.timeIntervalSince(start))
        dirty = true
        if stop < end { credit(space, from: stop, to: end) }
    }

    mutating func reset(_ space: Space, at date: Date) {
        days[day(date)]?[space.id] = nil
        dirty = true
    }

    mutating func save(to url: URL) throws {
        guard dirty else { return }
        try JSONEncoder().encode(days).write(to: url, options: .atomic)
        dirty = false
    }
}
