import Foundation
import Testing
@testable import RhythmicCore

/// rules-2026.12.3: touching light slots of the same kind are one slot.
@Suite("Joined light slots")
struct JoinLightTests {
    static let a2 = Trip(id: "lhr-lax", segments: [seg("BA283", "LHR", "LAX", dep: .init(2026, 12, 9, 10, 5), arr: .init(2026, 12, 9, 13, 25))])
    static let a34 = Trip(id: "lax-sin", segments: [
        seg("SQ11a", "LAX", "NRT", dep: .init(2026, 12, 12, 12, 45), arr: .init(2026, 12, 13, 17, 40)),
        seg("SQ11b", "NRT", "SIN", dep: .init(2026, 12, 13, 18, 50), arr: .init(2026, 12, 14, 1, 20))])
    static let b = Trip(id: "sin-hnl", segments: [
        seg("JL712", "SIN", "NRT", dep: .init(2027, 2, 10, 8, 15), arr: .init(2027, 2, 10, 16, 0)),
        seg("JL786", "NRT", "HNL", dep: .init(2027, 2, 10, 21, 20), arr: .init(2027, 2, 10, 9, 15))])

    static let profiles: [Preferences] = [
        .demo,
        Preferences(bedtime: ClockTime(23), wakeTime: ClockTime(7)),
        Preferences(bedtime: ClockTime(1), wakeTime: ClockTime(9), preTravelShift: .standard),
        Preferences(bedtime: ClockTime(21), wakeTime: ClockTime(5), caffeine: .none, preTravelShift: .off),
    ]

    static var trips: [Trip] { [a2, a34, b, RulesTuneUpTests.a1] + Scenarios.all.map(\.1) }

    @Test("No two touching light blocks share a kind, across trips and sleep profiles")
    func noTouchingSameKind() {
        let light: Set<BlockKind> = [.prioritizeLight, .lightHelpful, .reduceLight]
        for trip in Self.trips {
            for prefs in Self.profiles {
                let p = plan(trip, prefs)
                for k in light {
                    let bs = p.blocks.filter { $0.kind == k }.sorted { $0.start < $1.start }
                    for (x, y) in zip(bs, bs.dropFirst()) {
                        #expect(abs(x.end.timeIntervalSince(y.start)) >= 1, "\(trip.id) \(k): \(x.title) and \(y.title) touch at \(x.end)")
                    }
                }
            }
        }
    }

    @Test("Light blocks of one kind never overlap after joining")
    func coverageUnchanged() {
        let sample = Self.a2
        let p = plan(sample, .demo)
        for k: BlockKind in [.prioritizeLight, .lightHelpful, .reduceLight] {
            let bs = p.blocks.filter { $0.kind == k }
            for (i, x) in bs.enumerated() { for y in bs[(i + 1)...] { #expect(x.span.intersection(y.span) == nil) } }
        }
    }

    @Test("A2 night after landing (London → LA): daylight and bright light are one \"Get light\" slot")
    func a2Joined() {
        let p = plan(Self.a2, Preferences(bedtime: ClockTime(23), wakeTime: ClockTime(7)))
        guard let first = p.blocks.first(where: { $0.kind == .prioritizeLight }) else { Issue.record("no light block"); return }
        #expect(first.title == "Get light")
        #expect(local(first.start, "Europe/London") == "2026-12-10 00:30" && local(first.end, "Europe/London") == "2026-12-10 04:00")
        #expect(first.detail.contains("phone screen isn't enough"))
    }

    @Test("Different kinds stay separate; the joined block unions rule ids")
    func kindsStaySeparate() {
        let a = PlanBlock(id: "a", kind: .lightHelpful, start: Date(timeIntervalSince1970: 0), end: Date(timeIntervalSince1970: 3600), title: "Light helpful", detail: "x", recommendedMinutes: nil, isOptional: true, ruleIDs: ["L1"], zoneID: "UTC")
        var b = a; b.id = "b"; b.kind = .prioritizeLight; b.start = a.end; b.end = a.end.addingTimeInterval(3600)
        var c = a; c.id = "c"; c.start = b.end; c.end = b.end.addingTimeInterval(3600); c.ruleIDs = ["L2"]
        var d = a; d.id = "d"; d.start = a.end.addingTimeInterval(7200 * 10); d.end = d.start.addingTimeInterval(60)
        let out = Builder.joinTouchingLight([a, b, c, d])
        #expect(out.count == 4)
        let e = Builder.joinTouchingLight([a, { var x = a; x.id = "z"; x.start = a.end; x.end = a.end.addingTimeInterval(1800); x.ruleIDs = ["L2"]; x.detail = "y"; return x }()])
        #expect(e.count == 1 && e[0].ruleIDs == ["L1", "L2"] && e[0].end == a.end.addingTimeInterval(1800))
    }
}
