import Foundation
import Testing
@testable import RhythmicCore

/// Regression tests for the PR 16 review: hand-off timing, night landings before a mid-chain preparation,
/// overlapping trips, reminders past the hand-off, and keeping past Google segments.
@Suite("Back-to-back trips: review fixes")
struct ChainReviewFixTests {
    /// Same time zone, landing late on Monday night, leaving Thursday morning (a full stop of ~2.35 days),
    /// so the next trip's preparation is handed over before the traveller has landed.
    static let nightLanding: [Trip] = [
        Trip(id: "n1", segments: [TestTripsData.leg("n1", "SIN", "PER", (2026, 12, 7, 18, 25), (2026, 12, 7, 23, 40))]),
        Trip(id: "n2", segments: [TestTripsData.leg("n2", "PER", "LHR", (2026, 12, 10, 8, 0), (2026, 12, 10, 15, 0))]),
    ]

    @Test("No ground sleep starts before the traveller has landed, in any chain", arguments: ["night landing", "A", "C", "D"])
    func noSleepBeforeLanding(_ name: String) {
        let trips: [Trip] = switch name {
        case "night landing": Self.nightLanding
        case "A": TestTripsData.chainA
        case "C": TestTripsData.chainC
        default: TestTripsData.chainD
        }
        let buffer = RuleParameters.current.arrivalBufferHours * 3600
        let segs = trips.flatMap(\.segments)
        for p in plans(trips) {
            for s in p.blocks where s.kind == .sleep && s.segmentID == nil {
                for g in segs {
                    #expect(!s.span.overlaps(TimeSpan(g.departure, g.arrival)), "\(name): ground sleep at \(s.start) during \(g.id)")
                    if g.arrival <= s.end { #expect(s.start >= g.arrival.addingTimeInterval(buffer), "\(name): sleep at \(s.start) before landing from \(g.id)") }
                }
            }
        }
    }

    @Test("A night landing before a mid-chain preparation keeps its arrival sleep")
    func nightLandingKeepsArrivalSleep() {
        let trips = Self.nightLanding
        #expect(Planner.chains(trips, preferences: .demo) == [["n1", "n2"]])
        let track = Track(trips: trips, prefs: .demo, params: .current)
        #expect(track.p1[1] != nil, "the case needs a mid-chain preparation")
        let ground = plans(trips).flatMap(\.blocks).filter { $0.kind == .sleep && $0.segmentID == nil && $0.start > trips[0].arrival }
        let first = try! #require(ground.min { $0.start < $1.start })
        #expect(first.ruleIDs.contains("Z4"))
    }

    @Test("A hand-off never cuts a night's sleep in two", arguments: ChainTests.cases)
    func handOffAfterSleep(_ name: String) {
        let (_, _, ps) = ChainTests.run(name)
        for (a, b) in zip(ps, ps.dropFirst()) {
            let cutBefore = a.blocks.contains { $0.kind == .sleep && $0.segmentID == nil && $0.end == a.horizon.end }
            let cutAfter = b.blocks.contains { $0.kind == .sleep && $0.segmentID == nil && $0.start == b.horizon.start }
            #expect(!(cutBefore && cutAfter), "\(name): sleep split at \(a.horizon.end)")
        }
    }

    @Test("Overlapping trips are planned apart, not refused")
    func overlapping() {
        // A rebooking whose old booking is still listed. Bangkok is 1 h from Singapore, so without the overlap
        // check the second trip would link to the first (it "leaves from where the last one landed").
        let old = Trip(id: "o-old", segments: [TestTripsData.leg("o-old", "SIN", "BKK", (2026, 12, 6, 10, 0), (2026, 12, 6, 11, 30))])
        let new = Trip(id: "o-new", segments: [TestTripsData.leg("o-new", "SIN", "BKK", (2026, 12, 6, 11, 0), (2026, 12, 6, 12, 30))])
        #expect(Planner.chains([old, new], preferences: .demo) == [["o-old"], ["o-new"]])
        for id in ["o-old", "o-new"] {
            guard case .plan = Planner().makePlan(trips: [old, new], tripID: id, preferences: .demo) else {
                Issue.record("\(id) was refused"); continue
            }
        }
    }

    @Test("Reminders carry on past the hand-off into the next plan")
    func remindersPastHandOff() {
        let ps = plans(TestTripsData.chainC)
        let now = ps[0].horizon.start
        let planner = NotificationPlanner()
        let both = planner.pending(for: ps, now: now, enabled: true)
        #expect(both.contains { $0.date >= ps[0].horizon.end }, "reminders from the next plan")
        #expect(both == both.sorted { ($0.date, $0.id) < ($1.date, $1.id) })
        #expect(both.count <= NotificationPlanner.iosPendingLimit)
        #expect(Set(both.map(\.id)).count == both.count)
    }

    @Test("A Google refresh keeps recent past segments it can no longer see")
    func keepsRecentPast() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func s(_ id: String, endingDaysAgo d: Double) -> ImportedSegment {
            let end = now.addingTimeInterval(-d * 86400)
            return ImportedSegment(source: SourceRef(kind: .googleCalendar, externalID: id, updatedAt: now),
                                   origin: "SIN", destination: "EBB", departure: .instant(end.addingTimeInterval(-10 * 3600)), arrival: .instant(end))
        }
        let old = [s("past", endingDaysAgo: 5), s("ancient", endingDaysAgo: 120), s("recent", endingDaysAgo: 1)]
        let fetched = [s("recent", endingDaysAgo: 1), s("future", endingDaysAgo: -10)]
        let out = ImportedSegment.refreshed(old, with: fetched, fetchedFrom: now.addingTimeInterval(-2 * 86400), now: now)
        #expect(out.map(\.source.externalID).sorted() == ["future", "past", "recent"])
    }
}
