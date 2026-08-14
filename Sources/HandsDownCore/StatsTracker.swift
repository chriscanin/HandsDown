import Foundation

/// A calendar day, as a value you can use as a dictionary key and sort.
public struct DayKey: Hashable, Sendable, Codable, Comparable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(_ date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        year = parts.year ?? 0
        month = parts.month ?? 0
        day = parts.day ?? 0
    }

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public func date(in calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? Date(timeIntervalSince1970: 0)
    }

    public func adding(days: Int, calendar: Calendar = .current) -> DayKey {
        let shifted = calendar.date(byAdding: .day, value: days, to: date(in: calendar)) ?? date(in: calendar)
        return DayKey(shifted, calendar: calendar)
    }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

/// One bar in the history chart.
public struct DayCount: Identifiable, Sendable, Equatable {
    public let day: DayKey
    public let count: Int
    public var id: DayKey { day }

    public init(day: DayKey, count: Int) {
        self.day = day
        self.count = count
    }
}

/// Counters for the session and the running history.
///
/// No frames, no images, nothing about what you were doing -- just how many times
/// the alert fired and when. Persisted as a small JSON blob in `UserDefaults`.
public struct StatsTracker: Sendable, Codable, Equatable {
    /// Touches per day, keyed by `DayKey.description` so the JSON stays readable.
    public private(set) var dailyCounts: [String: Int] = [:]
    public private(set) var totalTouches: Int = 0

    /// Longest stretch without a touch, across every session.
    public private(set) var longestCleanRun: TimeInterval = 0

    public private(set) var lastTouchAt: Date?
    public private(set) var watchingSince: Date?

    public init() {}

    public var isWatching: Bool { watchingSince != nil }

    public mutating func startWatching(at now: Date) {
        watchingSince = now
    }

    public mutating func stopWatching(at now: Date) {
        longestCleanRun = max(longestCleanRun, cleanRun(asOf: now))
        watchingSince = nil
    }

    public mutating func recordTouch(at now: Date, calendar: Calendar = .current) {
        longestCleanRun = max(longestCleanRun, cleanRun(asOf: now))
        totalTouches += 1
        dailyCounts[DayKey(now, calendar: calendar).description, default: 0] += 1
        lastTouchAt = now
    }

    /// Seconds since the last touch, or since watching started if there has not
    /// been one yet. `0` while paused -- a streak you are not being watched for
    /// is not a streak.
    public func cleanRun(asOf now: Date) -> TimeInterval {
        guard let watchingSince else { return 0 }
        let start = max(lastTouchAt ?? watchingSince, watchingSince)
        return max(0, now.timeIntervalSince(start))
    }

    /// The clean run to display as your record: the stored best, or the current
    /// run if it has already beaten it.
    public func bestCleanRun(asOf now: Date) -> TimeInterval {
        max(longestCleanRun, cleanRun(asOf: now))
    }

    public func count(on day: DayKey) -> Int {
        dailyCounts[day.description] ?? 0
    }

    /// The last `count` days ending on `day`, oldest first, zero-filled. Feeds the
    /// small bar chart, which needs the empty days to keep its spacing honest.
    public func recentDays(_ count: Int, endingOn day: DayKey, calendar: Calendar = .current) -> [DayCount] {
        guard count > 0 else { return [] }
        return (0 ..< count).reversed().map { offset in
            let key = day.adding(days: -offset, calendar: calendar)
            return DayCount(day: key, count: self.count(on: key))
        }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        dailyCounts = try c.decodeIfPresent([String: Int].self, forKey: .dailyCounts) ?? [:]
        totalTouches = try c.decodeIfPresent(Int.self, forKey: .totalTouches) ?? 0
        longestCleanRun = try c.decodeIfPresent(TimeInterval.self, forKey: .longestCleanRun) ?? 0
        lastTouchAt = try c.decodeIfPresent(Date.self, forKey: .lastTouchAt)
        // Never restored: a stored `watchingSince` from a previous launch would
        // hand you a streak you did not earn.
        watchingSince = nil
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(dailyCounts, forKey: .dailyCounts)
        try c.encode(totalTouches, forKey: .totalTouches)
        try c.encode(longestCleanRun, forKey: .longestCleanRun)
        try c.encodeIfPresent(lastTouchAt, forKey: .lastTouchAt)
    }

    private enum CodingKeys: String, CodingKey {
        case dailyCounts, totalTouches, longestCleanRun, lastTouchAt
    }
}

public extension TimeInterval {
    /// `4:07` or `1:12:40`, for a monospaced-digit label.
    var clockString: String {
        let total = Int(max(0, self).rounded())
        let seconds = total % 60
        let minutes = (total / 60) % 60
        let hours = total / 3600
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%d:%02d", minutes, seconds)
    }
}
