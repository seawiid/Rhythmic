import Foundation
import Testing
@testable import RhythmicCore

/// "Rest first" rules (rules-2026.11.3), checked on the debug test trips that showed the problems.
/// Usual sleep 22:00–05:00, home Singapore, "Shift 1 h/day" (the setting that produced the 03:00 wake).
@Suite("Rest first")
struct RestFirstTests {
    static let prefs: Preferences = {
        var p = Preferences.demo; p.preTravelShift = .standard; return p
    }()
    static let london = Trip(id: "sin-lhr", segments: [seg("101", "SIN", "LHR", dep: .init(2026, 12, 5, 23, 30), arr: .init(2026, 12, 6, 5, 45))])
    static let laHome = Trip(id: "lax-sin", segments: [
        seg("103", "LAX", "NRT", dep: .init(2026, 12, 12, 11, 30), arr: .init(2026, 12, 13, 16, 20)),
        seg("104", "NRT", "SIN", dep: .init(2026, 12, 13, 18, 30), arr: .init(2026, 12, 14, 0, 30)),
    ])
    static let honolulu = Trip(id: "sin-hnl", segments: [
        seg("201", "SIN", "NRT", dep: .init(2027, 2, 10, 8, 0), arr: .init(2027, 2, 10, 16, 0)),
        seg("202", "NRT", "HNL", dep: .init(2027, 2, 10, 21, 0), arr: .init(2027, 2, 10, 9, 0)),
    ])

    func sleeps(_ p: Plan) -> [PlanBlock] { p.blocks.filter { $0.kind == .sleep } }
    func span(_ b: PlanBlock, _ zone: String) -> String { "\(local(b.start, zone)) – \(local(b.end, zone).suffix(5))" }

    @Test("Night landing: bed soon after landing, not a main sleep on the flight before it")
    func nightLanding() {
        let p = plan(Self.laHome, Self.prefs)
        let sin = "Asia/Singapore"
        #expect(sleeps(p).contains { span($0, sin) == "2026-12-14 01:30 – 07:00" && $0.segmentID == nil })
        #expect(!sleeps(p).contains { $0.segmentID == "104" })
        let rest = p.blocks.first { $0.kind == .nap && $0.segmentID == "104" }
        #expect(rest?.ruleIDs == ["Z5"] && rest?.recommendedMinutes == 20...90)
    }

    @Test("Overnight flight that replaces a night keeps its sleep")
    func overnightFlight() {
        #expect(sleeps(plan(Self.london, Self.prefs)).contains { $0.segmentID == "101" && $0.span.duration >= 6 * 3600 })
        #expect(sleeps(plan(Self.honolulu, Self.prefs)).contains { $0.segmentID == "202" })
    }

    @Test("Flying west overnight: awake with light, then sleep from 1 h before the body-clock low point")
    func westwardFlightSleep() {
        let p = plan(Self.london, Self.prefs)
        let lon = "Europe/London"
        let s = sleeps(p).first { $0.segmentID == "101" }!
        #expect(span(s, lon) == "2026-12-05 18:00 – 00:00" && s.ruleIDs.contains("Z6"))
        let flight = Self.london.segments.first { $0.id == "101" }!
        #expect(p.blocks.contains { $0.kind == .prioritizeLight && $0.span.overlaps(TimeSpan(flight.departure, flight.arrival)) && $0.end <= s.start })
    }

    @Test("Flight day: up no more than 1 h before your usual wake")
    func departureWake() {
        let p = plan(Self.honolulu, Self.prefs)
        let last = sleeps(p).last { $0.end <= Self.honolulu.departure }!
        #expect(local(last.end, "Asia/Singapore") == "2027-02-10 04:00")
    }

    @Test("London: nights after landing stay on local night, inside the 21:00 / 04:00 guardrails")
    func londonNights() {
        let p = plan(Self.london, Self.prefs)
        let ground = sleeps(p).filter { $0.segmentID == nil && $0.start > Self.london.arrival && $0.end < p.horizon.end }
        #expect(ground.map { span($0, "Europe/London") } == ["2026-12-06 21:00 – 04:00", "2026-12-07 21:00 – 04:00", "2026-12-08 22:00 – 05:00"])
    }

    @Test("Before London: no light advice in the hour before bed")
    func noLateLightBeforeTrip() {
        let p = plan(Self.london, Self.prefs)
        for s in sleeps(p) where s.segmentID == nil {
            let hour = TimeSpan(s.start.addingTimeInterval(-3600), s.start)
            #expect(!p.blocks.contains { ($0.kind == .prioritizeLight || $0.kind == .lightHelpful) && $0.span.overlaps(hour) },
                    "light before bed at \(local(s.start, p.trip.zoneID(at: s.start)))")
        }
    }

    @Test("Light that runs past landing stays one slot (rules-2026.12.3): no cut at takeoff or landing")
    func lightNotSplitAtLanding() {
        for t in [Self.london, Self.laHome, Self.honolulu] {
            let p = plan(t, Self.prefs)
            for k in [BlockKind.prioritizeLight, .lightHelpful, .reduceLight] {
                let bs = p.blocks.filter { $0.kind == k }
                for s in t.segments {
                    #expect(!bs.contains { $0.end == s.arrival } || !bs.contains { $0.start == s.arrival }, "\(k) is cut at the landing of \(s.id)")
                }
            }
        }
    }

    @Test("Ground nights: within 2 h of usual bedtime, never before 21:00 or up before 04:00", arguments: Scenarios.all.map(\.0))
    func guardrails(_ name: String) {
        let s = Scenarios.all.first { $0.0 == name }!
        let p = plan(s.1, s.2)
        let usualBed = s.2.bedtime.minutesSinceMidnight
        for b in sleeps(p) where b.segmentID == nil && !b.ruleIDs.contains("Z4") && b.start > p.horizon.start && b.end < p.horizon.end {
            let z = p.trip.zoneID(at: b.start)
            var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: z)!
            let c = cal.dateComponents([.hour, .minute], from: b.start), w = cal.dateComponents([.hour, .minute], from: b.end)
            let bed = c.hour! * 60 + c.minute!
            var diff = abs(bed - usualBed); diff = min(diff, 1440 - diff)
            #expect(diff <= 120, "\(name): bed \(local(b.start, z))")
            #expect(bed >= 21 * 60 || bed < 12 * 60, "\(name): bed \(local(b.start, z)) before 21:00")
            #expect(w.hour! >= 4, "\(name): up at \(local(b.end, z))")
        }
    }
}
