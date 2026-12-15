import Foundation

public protocol GameClock: Sendable {
    func now() -> Date
}

public struct SystemGameClock: GameClock, Sendable {
    public init() {}

    public func now() -> Date {
        Date()
    }
}

public final class MutableTestClock: GameClock, @unchecked Sendable {
    private let lock = NSLock()
    private var currentDate: Date

    public init(initialDate: Date = Date(timeIntervalSince1970: 1_760_000_000)) {
        self.currentDate = initialDate
    }

    public func now() -> Date {
        lock.lock()
        defer { lock.unlock() }
        return currentDate
    }

    public func set(_ date: Date) {
        lock.lock()
        defer { lock.unlock() }
        currentDate = date
    }

    public func advance(by seconds: TimeInterval) {
        lock.lock()
        defer { lock.unlock() }
        currentDate = currentDate.addingTimeInterval(seconds)
    }
}

public enum DayKeyFormatter {
    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 2026
        let month = components.month ?? 1
        let day = components.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    public static func previousDayKey(before date: Date, calendar: Calendar = .current) -> String {
        let yesterday = calendar.date(byAdding: .day, value: -1, to: date) ?? date.addingTimeInterval(-86_400)
        return dayKey(for: yesterday, calendar: calendar)
    }
}
