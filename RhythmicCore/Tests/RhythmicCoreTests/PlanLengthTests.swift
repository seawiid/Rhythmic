import Foundation
import Testing
@testable import RhythmicCore

/// A plan covers 2 days before its first flight and 2 days after its own last arrival (3 day boundaries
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

    @Test("Windhoek → Singapore, linked to a trip days later, ends 2 days after landing; the next plan starts at its own preparation", arguments: profiles.indices)
    func windhoek(_ i: Int) {
        var p = Preferences.demo
        p.bedtime = Self.profiles[i].0; p.wakeTime = Self.profiles[i].1
        let chain = TestTripsData.chainD + Self.later
        #expect(Planner.chains(chain, preferences: p).contains { $0.contains("d4") && $0.contains("e1") })
        let ps = plans(chain, p)
        let d4 = ps[3], e1 = ps[4]
        #expect(local(d4.horizon.start, "Africa/Windhoek").hasPrefix("2027-01-15"), "starts with the preparation days: \(local(d4.horizon.start, "Africa/Windhoek"))")
        // Landed Mon 18 Jan: the plan stops at the start of Thu 21 Jan, six days in all.
        #expect(local(d4.horizon.end, "Asia/Singapore") == "2027-01-21 00:00")
        #expect(d4.horizon.end < e1.horizon.start, "the days between have no plan")
        #expect(local(e1.horizon.start, "Asia/Singapore").hasPrefix("2027-01-23"), "starts on its first preparation day: \(local(e1.horizon.start, "Asia/Singapore"))")
        #expect(d4.warnings.contains { $0.message.contains("covers 2 days after arrival") && $0.message.contains("plan starts") })
    }

    @Test("Every plan in every chain ends within 3 day boundaries of its own landing, and plans never overlap", arguments: profiles.indices)
    func everyPlan(_ i: Int) {
        var p = Preferences.demo
        p.bedtime = Self.profiles[i].0; p.wakeTime = Self.profiles[i].1
        for chain in [TestTripsData.chainA, TestTripsData.chainC, TestTripsData.chainD, TestTripsData.chainD + Self.later] {
            let ps = plans(chain, p)
            for (k, plan) in ps.enumerated() {
                let t = chain[k]
                let limit = Zone.startOfLocalDay(t.arrival, t.destinationZoneID, addingDays: 3)
                #expect(plan.horizon.end <= limit, "plan \(t.id)")
                if k > 0 { #expect(ps[k - 1].horizon.end <= plan.horizon.start, "plans \(chain[k - 1].id) and \(t.id) overlap") }
            }
        }
    }
}
