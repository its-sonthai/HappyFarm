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

/// Time-scale controllable clock used by `#if DEBUG` Tester Mode (`1x`, `2x`, `5x`, `10x`, `50x`, `Pause`).
/// Accumulates virtual offset relative to a base `GameClock` without ever mutating device time.
public final class ControllableGameClock: GameClock, @unchecked Sendable {
    private let lock = NSLock()
    private let baseClock: GameClock
    private var anchorRealDate: Date
    private var anchorVirtualDate: Date
    private var _speedMultiplier: Double = 1.0
    private var _isPaused: Bool = false

    public init(baseClock: GameClock = SystemGameClock()) {
        self.baseClock = baseClock
        let initial = baseClock.now()
        self.anchorRealDate = initial
        self.anchorVirtualDate = initial
    }

    public var speedMultiplier: Double {
        lock.lock()
        defer { lock.unlock() }
        return _speedMultiplier
    }

    public var isPaused: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _isPaused
    }

    public func now() -> Date {
        lock.lock()
        defer { lock.unlock() }
        return computeVirtualNowLocked(realNow: baseClock.now())
    }

    public func setSpeedMultiplier(_ multiplier: Double) {
        lock.lock()
        defer { lock.unlock() }
        let realNow = baseClock.now()
        anchorVirtualDate = computeVirtualNowLocked(realNow: realNow)
        anchorRealDate = realNow
        _speedMultiplier = max(0.0, multiplier)
        _isPaused = false
    }

    public func setPaused(_ paused: Bool) {
        lock.lock()
        defer { lock.unlock() }
        let realNow = baseClock.now()
        anchorVirtualDate = computeVirtualNowLocked(realNow: realNow)
        anchorRealDate = realNow
        _isPaused = paused
    }

    public func resetToRealtime() {
        lock.lock()
        defer { lock.unlock() }
        let realNow = baseClock.now()
        anchorRealDate = realNow
        anchorVirtualDate = realNow
        _speedMultiplier = 1.0
        _isPaused = false
    }

    private func computeVirtualNowLocked(realNow: Date) -> Date {
        guard !_isPaused else { return anchorVirtualDate }
        let realDelta = max(0.0, realNow.timeIntervalSince(anchorRealDate))
        return anchorVirtualDate.addingTimeInterval(realDelta * _speedMultiplier)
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
