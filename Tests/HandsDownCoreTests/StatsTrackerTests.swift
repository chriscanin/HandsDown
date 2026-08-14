import Foundation
import HandsDownCore
import Testing

private let noon = Date(timeIntervalSince1970: 1_755_172_800) // 2025-08-14 12:00 UTC

@Suite("Stats")
struct StatsTrackerTests {
    @Test("A touch lands on today's count and the all-time total")
    func recordsTouches() {
        var stats = StatsTracker()
        stats.startWatching(at: noon)
        stats.recordTouch(at: noon.addingTimeInterval(30))
        stats.recordTouch(at: noon.addingTimeInterval(60))

        #expect(stats.totalTouches == 2)
        #expect(stats.count(on: DayKey(noon)) == 2)
    }

    @Test("The clean run counts from the last touch")
    func cleanRunResetsOnTouch() {
        var stats = StatsTracker()
        stats.startWatching(at: noon)
        #expect(stats.cleanRun(asOf: noon.addingTimeInterval(120)) == 120)

        stats.recordTouch(at: noon.addingTimeInterval(120))
        #expect(stats.cleanRun(asOf: noon.addingTimeInterval(150)) == 30)
    }

    @Test("A paused app is not earning a streak")
    func pausedRunsAreZero() {
        var stats = StatsTracker()
        #expect(stats.cleanRun(asOf: noon) == 0)

        stats.startWatching(at: noon)
        stats.stopWatching(at: noon.addingTimeInterval(300))
        // An hour of the app being closed does not extend the run.
        #expect(stats.cleanRun(asOf: noon.addingTimeInterval(3600)) == 0)
        #expect(stats.longestCleanRun == 300)
    }

    @Test("Restarting does not credit time the app was not watching")
    func restartDoesNotBackdateTheRun() {
        var stats = StatsTracker()
        stats.startWatching(at: noon)
        stats.recordTouch(at: noon.addingTimeInterval(10))
        stats.stopWatching(at: noon.addingTimeInterval(20))

        let muchLater = noon.addingTimeInterval(10_000)
        stats.startWatching(at: muchLater)
        #expect(stats.cleanRun(asOf: muchLater.addingTimeInterval(5)) == 5)
    }

    @Test("The record includes a run still in progress")
    func bestIncludesTheCurrentRun() {
        var stats = StatsTracker()
        stats.startWatching(at: noon)
        stats.recordTouch(at: noon.addingTimeInterval(100))
        stats.recordTouch(at: noon.addingTimeInterval(150))
        #expect(stats.longestCleanRun == 100)
        #expect(stats.bestCleanRun(asOf: noon.addingTimeInterval(500)) == 350)
    }

    @Test("The chart is zero-filled and ends on the requested day")
    func recentDaysAreZeroFilled() {
        var stats = StatsTracker()
        stats.startWatching(at: noon)
        stats.recordTouch(at: noon)

        let today = DayKey(noon)
        let week = stats.recentDays(7, endingOn: today)
        #expect(week.count == 7)
        #expect(week.last?.day == today)
        #expect(week.last?.count == 1)
        #expect(week.dropLast().allSatisfy { $0.count == 0 })
        #expect(week.map(\.day) == week.map(\.day).sorted())
    }

    @Test("Saved stats survive a relaunch, but a stale streak does not")
    func codableRoundTrip() throws {
        var stats = StatsTracker()
        stats.startWatching(at: noon)
        stats.recordTouch(at: noon.addingTimeInterval(60))

        let data = try JSONEncoder().encode(stats)
        let restored = try JSONDecoder().decode(StatsTracker.self, from: data)

        #expect(restored.totalTouches == 1)
        #expect(restored.count(on: DayKey(noon)) == 1)
        #expect(restored.longestCleanRun == 60)
        // Watching has to be started again explicitly on the next launch.
        #expect(!restored.isWatching)
        #expect(restored.cleanRun(asOf: noon.addingTimeInterval(99_999)) == 0)
    }
}

@Suite("Day keys and clocks")
struct DayKeyTests {
    @Test("Days step backwards across a month boundary")
    func dayArithmetic() {
        let first = DayKey(year: 2026, month: 3, day: 1)
        #expect(first.adding(days: -1).description == "2026-02-28")
        #expect(first.adding(days: 1).description == "2026-03-02")
    }

    @Test("Keys sort chronologically")
    func ordering() {
        #expect(DayKey(year: 2025, month: 12, day: 31) < DayKey(year: 2026, month: 1, day: 1))
        #expect(DayKey(year: 2026, month: 1, day: 2) > DayKey(year: 2026, month: 1, day: 1))
    }

    @Test("Clock strings drop the hour until there is one")
    func clockFormatting() {
        #expect(TimeInterval(0).clockString == "0:00")
        #expect(TimeInterval(65).clockString == "1:05")
        #expect(TimeInterval(3661).clockString == "1:01:01")
        #expect(TimeInterval(-5).clockString == "0:00")
    }
}
