import Foundation
import Testing
@testable import RhythmicCore

/// A plan covers 2 days before its first flight and 3 days after its own last arrival (4 day boundaries
/// counting the landing day), even when a later trip is linked and starts days afterwards.
@Suite("Plan length")
struct PlanLengthTests {
    /// The test trip D, then a short return trip a week later. SIN ⇄ CAN is the same time zone, so it needs no shift itself.
    static let later: [Trip] = [
        Trip(id: "e1", segments: [TestTripsData.leg("e1", "SIN", "CAN", (2027, 1, 25, 20, 0), (2027, 1, 25, 23, 30))]),
        Trip(id: "e2", segments: [TestTripsData.leg("e2", "CAN", "SIN", (2027, 1, 26, 10, 0), (2027, 1, 26, 13, 30))]),
    ]

    static let profiles: [(ClockTime, ClockTime)] = [
        (ClockTime(22, 0), ClockTime(5, 0)), (ClockTime(23, 0), ClockTime(7, 0)), (ClockTime(0, 0), ClockTime(8, 0)), (ClockTime(21, 0), ClockTime(4, 30)),
    ]

    @Test("Windhoek → Singapore, linked to a trip days later, ends 3 days after landing; the next plan starts at its own preparation", arguments: profiles.indices)
    func windhoek(_ i: Int) {
        var p = Preferences.demo
        p.bedtime = Self.profiles[i].0; p.wakeTime = Self.profiles[i].1
        let chain = TestTripsData.chainD + Self.later
        #expect(Planner.chains(chain, preferences: p).contains { $0.contains("d4") && $0.contains("e1") })
        let ps = plans(chain, p)
        let d4 = ps[3], e1 = ps[4]
        #expect(local(d4.horizon.start, "Africa/Windhoek").hasPrefix("2027-01-15"), "starts with the preparation days: \(local(d4.horizon.start, "Africa/Windhoek"))")
        // Landed Mon 18 Jan: the plan stops at the start of Fri 22 Jan, seven days in all.
        #expect(local(d4.horizon.end, "Asia/Singapore") == "2027-01-22 00:00")
        #expect(d4.horizon.end < e1.horizon.start, "the days between have no plan")
        #expect(local(e1.horizon.start, "Asia/Singapore").hasPrefix("2027-01-23"), "starts on its first preparation day: \(local(e1.horizon.start, "Asia/Singapore"))")
        #expect(d4.warnings.contains { $0.message.contains("covers 3 days after arrival") && $0.message.contains("plan starts") })
    }

    @Test("Every plan in every chain ends within 4 day boundaries of its own landing, and plans never overlap", arguments: profiles.indices)
    func everyPlan(_ i: Int) {
        var p = Preferences.demo
        p.bedtime = Self.profiles[i].0; p.wakeTime = Self.profiles[i].1
        for chain in [TestTripsData.chainA, TestTripsData.chainC, TestTripsData.chainD, TestTripsData.chainD + Self.later] {
            let ps = plans(chain, p)
            for (k, plan) in ps.enumerated() {
                let t = chain[k]
                let limit = Zone.startOfLocalDay(t.arrival, t.destinationZoneID, addingDays: 4)
                #expect(plan.horizon.end <= limit, "plan \(t.id)")
                if k > 0 { #expect(ps[k - 1].horizon.end <= plan.horizon.start, "plans \(chain[k - 1].id) and \(t.id) overlap") }
            }
        }
    }

    /// Westward out and back a week later: the first plan ends 3 days after landing with the clock still behind.
    static let westOutAndBack: [Trip] = [
        Trip(id: "w1", segments: [TestTripsData.leg("w1", "SIN", "GRU", (2027, 3, 4, 23, 0), (2027, 3, 5, 13, 0))]),
        Trip(id: "w2", segments: [TestTripsData.leg("w2", "GRU", "SIN", (2027, 3, 12, 1, 0), (2027, 3, 13, 9, 0))]),
    ]

    @Test("The gap warning gives the advice for the direction of the stop: delay after a westward stop, advance after an eastward one", arguments: profiles.indices)
    func gapAdvice(_ i: Int) {
        var p = Preferences.demo
        p.bedtime = Self.profiles[i].0; p.wakeTime = Self.profiles[i].1
        // West: the clock is delayed, so afternoon and evening light, not morning light.
        let westPlans = plans(Self.westOutAndBack, p)
        let west = westPlans[0]
        #expect(west.horizon.end < westPlans[1].horizon.start, "there is a gap")
        #expect(west.strategy.direction == .delay)
        let westText = west.warnings.map(\.message).first { $0.contains("covers 3 days after arrival") } ?? ""
        #expect(westText.contains("late afternoon and evening"), "\(westText)")
        #expect(!westText.contains("daylight in the morning"), "\(westText)")
        #expect(westText.contains("your body clock may still be about"), "\(westText)")
        #expect(westText.contains("plan starts") && westText.hasSuffix("carries on from there."), "\(westText)")
        // East (Windhoek → Singapore): morning light.
        let d4 = plans(TestTripsData.chainD + Self.later, p)[3]
        #expect(d4.strategy.direction == .advance)
        let eastText = d4.warnings.map(\.message).first { $0.contains("covers 3 days after arrival") } ?? ""
        #expect(eastText.contains("daylight in the morning"), "\(eastText)")
        #expect(!eastText.contains("late afternoon"), "\(eastText)")
    }

    @Test("Now falls in the gap between two plans: the ended plan is returned, and nothing otherwise", arguments: profiles.indices)
    func gapPlanLookup(_ i: Int) {
        var p = Preferences.demo
        p.bedtime = Self.profiles[i].0; p.wakeTime = Self.profiles[i].1
        let ps = plans(Self.westOutAndBack, p)
        let trips = Self.westOutAndBack
        let inGap = ps[0].horizon.end.addingTimeInterval(3600)
        let live = LiveTrip.choose(trips: trips, preferences: p, now: inGap)
        #expect(live?.tripID == "w2")
        let gap = live.flatMap { LiveTrip.gapPlan(before: $0, trips: trips, preferences: p, now: inGap) }
        #expect(gap?.tripID == "w1")
        #expect(gap?.strategy.afterPlanAdvice.contains("late afternoon and evening") == true)
        // While the first plan is still running, and once the second has started, there is no gap.
        let during = ps[0].horizon.end.addingTimeInterval(-3600)
        #expect(LiveTrip.choose(trips: trips, preferences: p, now: during).flatMap { LiveTrip.gapPlan(before: $0, trips: trips, preferences: p, now: during) } == nil)
        let after = ps[1].horizon.start.addingTimeInterval(3600)
        #expect(LiveTrip.choose(trips: trips, preferences: p, now: after).flatMap { LiveTrip.gapPlan(before: $0, trips: trips, preferences: p, now: after) } == nil)
    }
}
