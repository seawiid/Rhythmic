import Foundation
import Testing
@testable import RhythmicCore

/// rules-2026.12.1: wider "Keep light low", rest before landing (Z7), direction-specific end advice.
@Suite("Rules tune-up")
struct RulesTuneUpTests {
    static let a1 = Trip(id: "sin-lhr", segments: [seg("SQ322", "SIN", "LHR", dep: .init(2026, 12, 5, 23, 25), arr: .init(2026, 12, 6, 5, 55))])

    static func scenario(_ name: String) -> (Trip, Preferences) {
        let s = Scenarios.all.first { $0.0 == name }!
        return (s.1, s.2)
    }

    func z7(_ p: Plan) -> [PlanBlock] { p.blocks.filter { $0.ruleIDs.contains("Z7") } }

    @Test("A1: one optional rest about 03:40–05:10 London, away from sleep")
    func a1PreLandingRest() {
        let p = plan(Self.a1, Fixtures.singaporeHomePrefs)
        let rests = z7(p)
        #expect(rests.count == 1)
        guard let r = rests.first else { return }
        #expect(r.isOptional && r.kind == .nap && r.segmentID == "SQ322" && r.recommendedMinutes == 20...90)
        let start = Zone.instant(year: 2026, month: 12, day: 6, minutesSinceMidnight: 3 * 60 + 40, zoneID: "Europe/London")
        let end = Zone.instant(year: 2026, month: 12, day: 6, minutesSinceMidnight: 5 * 60 + 10, zoneID: "Europe/London")
        #expect(abs(r.start.timeIntervalSince(start)) <= 15 * 60, "starts \(local(r.start, "Europe/London"))")
        #expect(abs(r.end.timeIntervalSince(end)) <= 15 * 60, "ends \(local(r.end, "Europe/London"))")
        #expect(!p.blocks.contains { $0.kind == .sleep && $0.span.overlaps(r.span) })
        #expect(r.detail.contains("before landing"))
    }

    @Test("Main flight sleep that ends less than 3 h before the descent: no Z7 rest")
    func noRestWhenSleepRunsLate() {
        // SIN → LHR shortened: sleep runs almost to the descent, so no gap of 3 h.
        let trip = Trip(id: "short", segments: [seg("X1", "SIN", "LHR", dep: .init(2026, 12, 5, 23, 25), arr: .init(2026, 12, 6, 1, 55))])
        #expect(z7(plan(trip, Fixtures.singaporeHomePrefs)).isEmpty)
    }

    @Test("Every scenario: no light-seeking inside a Z7 rest, and Z7 rests never overlap sleep", arguments: Scenarios.all.map(\.0))
    func z7VsLight(_ name: String) {
        let (t, p) = Self.scenario(name)
        let pl = plan(t, p)
        for r in z7(pl) {
            #expect(!pl.blocks.contains { $0.kind == .prioritizeLight && $0.span.overlaps(r.span) })
            #expect(!pl.blocks.contains { $0.kind == .sleep && $0.span.overlaps(r.span) })
        }
    }

    @Test("A1 prep days: Keep light low now runs to 08:00, 08:30 and 09:00 SGT (was 06:00, 06:30, 07:00)")
    func reduceWiderOnPrepDays() {
        let p = plan(Self.a1, Fixtures.singaporeHomePrefs)
        #expect(p.strategy.direction == .delay)
        let sgt = "Asia/Singapore"
        let ends = p.blocks.filter { $0.kind == .reduceLight && $0.title == "Keep light low" && $0.start < Self.a1.departure }.map { local($0.end, sgt).suffix(11) }
        #expect(ends == ["12-03 08:00", "12-04 08:30", "12-05 09:00"], "\(ends)")
    }

    @Test("End-of-plan advice follows the direction")
    func afterPlanAdvice() {
        let delay = plan(Self.a1, Fixtures.singaporeHomePrefs)
        #expect(delay.strategy.direction == .delay)
        #expect(delay.warnings.contains { $0.message.contains("late afternoon and evening") })
        #expect(!delay.warnings.contains { $0.message.contains("get morning daylight") })
        let east = plan(Fixtures.namibiaSingapore, Preferences.demo)
        #expect(east.strategy.direction == .advance)
        #expect(east.strategy.afterPlanAdvice.contains("daylight in the morning"))
        #expect(!east.warnings.contains { $0.message.contains("get morning daylight") })
    }

    @Test("Saved preferences that still contain the removed flight-sleep key still decode")
    func oldPreferencesDecode() throws {
        let json = """
        {"homeZoneID":"Asia/Singapore","bedtime":{"hour":22,"minute":0},"wakeTime":{"hour":5,"minute":0},
         "rarelySleepsOnDaytimeFlights":false,"caffeine":"regular","caffeineSensitive":false,
         "preTravelShift":"gentle","showHomeTime":true}
        """
        let p = try JSONDecoder().decode(Preferences.self, from: Data(json.utf8))
        #expect(p.homeZoneID == "Asia/Singapore")
    }

    @Test("Night-time light text no longer claims the sun isn't up")
    func nightLightText() {
        for s in Scenarios.all {
            for b in plan(s.1, s.2).blocks where b.kind == .prioritizeLight { #expect(!b.detail.contains("sun isn't up")) }
        }
    }
}
