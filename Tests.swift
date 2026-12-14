import Foundation

@main
struct Tests {
    static func main() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = Date(timeIntervalSince1970: 86400)
        let a = Space(id: "A", name: "Desktop 1")
        let b = Space(id: "B", name: "Desktop 2")
        var tracker = Tracker(calendar: calendar)
        func sample(_ offset: Double, _ space: Space?, _ idle: Double = 0) {
            tracker.sample(at: midnight.addingTimeInterval(offset), space: space, idle: idle)
        }
        sample(-1, a)
        sample(1, b, 59.5)
        sample(2, b, 60.5)
        sample(3, b, 61.5)
        sample(4, b, 0.25)
        sample(5, nil)
        sample(6, nil)
        sample(7, a)
        sample(3600, a)
        assert(tracker.days["1970-01-01"]?["A"]?.seconds == 1)
        assert(tracker.days["1970-01-02"]?["A"]?.seconds == 1)
        assert(tracker.days["1970-01-02"]?["B"]?.seconds == 1.75)
        tracker.reset(a, at: midnight)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try tracker.save(to: url)
        let restored = try JSONDecoder().decode([String: Day].self, from: Data(contentsOf: url))
        assert(restored["1970-01-01"]?["A"]?.seconds == 1)
        assert(restored["1970-01-02"]?["A"] == nil)
        assert(restored["1970-01-02"]?["B"]?.seconds == 1.75)
        assert(duration(5039) == "1h 23m")
        print("Tracking, midnight, reset and storage checks passed")
        if let spaces = Spaces(), let current = spaces.current {
            print("Detected \(spaces.all.count) Spaces; current: \(current.name); unlocked: \(unlocked()); input age: \(inputAge())")
        } else {
            print("No active Space detected in this session")
        }
    }
}
