import Foundation
import Testing
@testable import RhythmicCore

/// Choosing the live trip (Phase 4): the plan covering now, else the next one that needs a shift.
@Suite("Live trip")
struct LiveTripTests {
    static func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ zone: String) -> Date {
        Zone.instant(year: y, month: m, day: d, minutesSinceMidnight: Double(h * 60), zoneID: zone)
    }
    static func live(_ trips: [Trip], _ now: Date, _ prefs: Preferences = .demo) -> String? {
        LiveTrip.choose(trips: trips, preferences: prefs, now: now)?.tripID
    }

    @Test("Before everything: the first trip that needs a shift")
    func upcoming() {
        #expect(Self.live(TestTripsData.chainA, Self.at(2026, 11, 1, 12, "Asia/Singapore")) == "a1")
    }

    @Test("During a plan: the plan covering now, and it hands off along the chain")
    func covering() {
        let chain = TestTripsData.chainA
        let ps = plans(chain)
        #expect(Self.live(chain, ps[0].horizon.start.addingTimeInterval(3600)) == "a1")
        #expect(Self.live(chain, ps[0].horizon.end.addingTimeInterval(-60)) == "a1")
        #expect(Self.live(chain, ps[0].horizon.end) == "a2")   // hand-off: the next plan is live at once
        #expect(Self.live(chain, ps[1].horizon.end.addingTimeInterval(3600)) == "a3")
    }

    @Test("After the last plan: nothing is live")
    func finished() {
        let chain = TestTripsData.chainA
        let end = plans(chain)[2].horizon.end
        #expect(Self.live(chain, end) == nil)
        #expect(Self.live(chain, end.addingTimeInterval(30 * 86400)) == nil)
    }

    @Test("A trip that needs no shift is never live on its own")
    func quietTrip() {
        let kul = Trip(id: "kul", segments: [TestTripsData.leg("kul", "SIN", "KUL", (2026, 12, 20, 9, 0), (2026, 12, 20, 10, 0))])
        #expect(!kul.needsShift)
        #expect(Self.live([kul], Self.at(2026, 12, 19, 12, "Asia/Singapore")) == nil)
        // …but it is live when the user's plan comes after it: the next trip that needs a shift wins.
        let far = TestTripsData.b
        #expect(Self.live([kul, far], Self.at(2026, 12, 19, 12, "Asia/Singapore")) == "b")
    }

    @Test("A cancelled trip is skipped, not fatal")
    func cancelled() {
        var broken = TestTripsData.a1
        broken.segments[0].status = .cancelled
        let live = Self.live([broken, TestTripsData.b], Self.at(2026, 11, 1, 12, "Asia/Singapore"))
        #expect(live == "b")
    }

    @Test("Several sleep profiles: always one live trip per moment, never two, never a gap inside the chain")
    func profiles() {
        let chain = TestTripsData.chainD
        for (bed, wake) in [(ClockTime(22, 0), ClockTime(6, 0)), (ClockTime(0, 0), ClockTime(8, 0)), (ClockTime(21, 0), ClockTime(4, 30))] {
            var p = Preferences.demo
            p.bedtime = bed; p.wakeTime = wake
            let ps = plans(chain, p)
            var t = ps[0].horizon.start
            while t < ps.last!.horizon.end {
                let id = LiveTrip.choose(trips: chain, preferences: p, now: t)?.tripID
                let expected = ps.first { $0.horizon.start <= t && t < $0.horizon.end }?.tripID
                #expect(id == expected, "bed \(bed) wake \(wake) at \(t)")
                t = t.addingTimeInterval(12 * 3600)
            }
        }
    }

    @Test("Reminders follow the live trip and carry on past the hand-off, and no further back")
    func reminders() throws {
        let chain = TestTripsData.chainA
        let ps = plans(chain)
        let now = ps[0].horizon.start.addingTimeInterval(3600)
        let live = try #require(LiveTrip.choose(trips: chain, preferences: .demo, now: now))
        let following = LiveTrip.following(live, trips: chain, preferences: .demo)
        #expect(following.map(\.tripID) == ["a1", "a2", "a3"])
        let pending = NotificationPlanner().pending(for: following, now: now, enabled: true)
        #expect(!pending.isEmpty)
        #expect(pending.allSatisfy { $0.date > now })
        #expect(NotificationPlanner().pending(for: following, now: now, enabled: false).isEmpty)

        // After the first hand-off the live plan is A2: A1's reminders are gone, A2 and A3 keep coming.
        let later = ps[1].horizon.start.addingTimeInterval(3600)
        let live2 = try #require(LiveTrip.choose(trips: chain, preferences: .demo, now: later))
        #expect(live2.tripID == "a2")
        let following2 = LiveTrip.following(live2, trips: chain, preferences: .demo)
        #expect(following2.map(\.tripID) == ["a2", "a3"])
        let pending2 = NotificationPlanner().pending(for: following2, now: later, enabled: true)
        #expect(pending2.allSatisfy { $0.date >= ps[1].horizon.start })
        #expect(pending2.contains { $0.date > ps[2].horizon.start })
    }
}
