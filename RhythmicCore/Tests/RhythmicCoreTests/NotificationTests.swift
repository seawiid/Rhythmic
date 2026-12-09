import Foundation
import Testing
@testable import RhythmicCore

@Suite("Notifications")
struct NotificationTests {
    let planner = NotificationPlanner()

    @Test("Nothing fires during planned main sleep", arguments: Scenarios.all.map(\.0))
    func quietDuringSleep(_ name: String) {
        let s = Scenarios.all.first { $0.0 == name }!
        let pl = plan(s.1, s.2)
        let sleeps = pl.blocks.filter { $0.kind == .sleep }
        for n in planner.transitions(for: pl) {
            #expect(!sleeps.contains { $0.span.contains(n.date) }, "\(n.title) at \(n.date) during sleep")
        }
    }

    @Test("Reminders are combined: none within 15 minutes of each other", arguments: Scenarios.all.map(\.0))
    func combined(_ name: String) {
        let s = Scenarios.all.first { $0.0 == name }!
        let ts = planner.transitions(for: plan(s.1, s.2))
        for (a, b) in zip(ts, ts.dropFirst()) {
            #expect(b.date > a.date)
            #expect(b.date.timeIntervalSince(a.date) > 15 * 60)
        }
        #expect(Set(ts.map(\.id)).count == ts.count)
    }

    @Test("Optional nudges (naps, light helpful, caffeine OK) never notify")
    func noOptionalNudges() {
        let ts = planner.transitions(for: plan(Fixtures.namibiaSingapore))
        #expect(!ts.contains { $0.title.localizedCaseInsensitiveContains("nap") || $0.title.contains("helpful") })
    }

    @Test("No lights-out or wake reminders; every main sleep gets one heads-up 30 min ahead, on flights too", arguments: Scenarios.all.map(\.0))
    func sleepHeadsUp(_ name: String) {
        let s = Scenarios.all.first { $0.0 == name }!
        let pl = plan(s.1, s.2)
        let ts = planner.transitions(for: pl)
        #expect(!ts.contains { $0.title == "Time to sleep" || $0.title == "Time to start your day" })
        for sl in pl.blocks where sl.kind == .sleep && pl.horizon.contains(sl.start.addingTimeInterval(-1800)) {
            let lead = sl.start.addingTimeInterval(-1800)
            let hit = ts.contains { abs($0.date.timeIntervalSince(lead)) <= 15 * 60 && ($0.title == (sl.segmentID == nil ? "Bedtime in 30 minutes" : "Time to wind down") || $0.body.contains(sl.segmentID == nil ? "Bedtime in 30 minutes" : "Time to wind down")) }
            let inOtherSleep = pl.blocks.contains { $0.kind == .sleep && $0.id != sl.id && $0.span.contains(lead) }
            #expect(hit || inOtherSleep, "no heads-up for sleep at \(sl.start)")
        }
    }

    @Test("A flight sleep gets a wind-down heads-up with a duration, not a clock time")
    func flightHeadsUp() {
        let p = plan(RulesTuneUpTests.a1, Fixtures.singaporeHomePrefs)
        let t = planner.transitions(for: p).first { $0.title == "Time to wind down" || $0.body.contains("Time to wind down") }
        #expect(t != nil)
        #expect(t?.body.contains("30 minutes") == true && t?.body.contains("about") == true)
    }

    @Test("A reminder whose wording changes gets a new id, so old text is not left pending")
    func idFollowsWording() {
        #expect(NotificationPlanner.textHash("Time for lightAim for 30–60 min") != NotificationPlanner.textHash("Time for lightWindow open until 23:00"))
        let pl = plan(Fixtures.namibiaSingapore)
        #expect(planner.transitions(for: pl) == planner.transitions(for: pl), "ids stay stable for the same plan")
    }

    @Test("Light reminders say when to do it, not \"window open\"")
    func lightWording() {
        for s in Scenarios.all {
            for t in planner.transitions(for: plan(s.1, s.2)) { #expect(!t.body.contains("Window open")) }
        }
    }

    @Test("Non-caffeine users get no caffeine reminders")
    func noCaffeineReminders() {
        let ts = planner.transitions(for: plan(Scenarios.noCaffeine.0, Scenarios.noCaffeine.1))
        #expect(!ts.contains { $0.title.contains("Coffee") })
        let users = planner.transitions(for: plan(Fixtures.namibiaSingapore))
        #expect(users.contains { $0.title == "Coffee cutoff approaching" })
    }

    @Test("Expected transition reminders appear for the demo")
    func expectedKinds() {
        let titles = Set(planner.transitions(for: plan(Fixtures.namibiaSingapore)).map(\.title))
        for t in ["Bedtime in 30 minutes", "Keep lights low now", "Coffee cutoff approaching"] {
            #expect(titles.contains(t), "missing \(t)")
        }
    }

    @Test("Only future reminders are scheduled; none after the plan ends or when disabled")
    func pending() {
        let pl = plan(Fixtures.namibiaSingapore)
        let mid = pl.trip.arrival
        let now = planner.pending(for: pl, now: mid, enabled: true)
        #expect(now.allSatisfy { $0.date > mid })
        #expect(now.count <= NotificationPlanner.iosPendingLimit)
        #expect(planner.pending(for: pl, now: pl.horizon.end.addingTimeInterval(1), enabled: true).isEmpty)
        #expect(planner.pending(for: pl, now: pl.horizon.start, enabled: false).isEmpty)
    }

    @Test("Replacing a plan leaves no stale reminders")
    func noStaleAfterReplace() {
        var t = Fixtures.namibiaSingapore
        let old = plan(t)
        let oldPending = planner.pending(for: old, now: old.horizon.start, enabled: true)
        t.segments[1].arrival = t.segments[1].arrival.addingTimeInterval(2 * 3600)  // itinerary change
        let new = plan(t)
        let desired = planner.pending(for: new, now: new.horizon.start, enabled: true)

        let foreign = "someone-elses-notification"
        let diff = NotificationSync.diff(pendingIDs: oldPending.map(\.id) + [foreign], desired: desired)
        let after = Set(oldPending.map(\.id) + [foreign]).subtracting(diff.remove).union(diff.add.map(\.id))
        #expect(after.subtracting([foreign]) == Set(desired.map(\.id)))
        #expect(after.contains(foreign), "never touch notifications we don't own")
        #expect(oldPending.allSatisfy { !after.contains($0.id) })
    }

    @Test("Disabling removes all of our pending reminders")
    func disableClears() {
        let pl = plan(Fixtures.namibiaSingapore)
        let ids = planner.pending(for: pl, now: pl.horizon.start, enabled: true).map(\.id)
        let diff = NotificationSync.diff(pendingIDs: ids, desired: planner.pending(for: pl, now: pl.horizon.start, enabled: false))
        #expect(Set(diff.remove) == Set(ids))
        #expect(diff.add.isEmpty)
    }
}
