import Foundation
import Testing
@testable import RhythmicCore

/// Phase 5 (rules-2026.12.6): optional melatonin. Engineering checks of the timing rules M1 and M3,
/// not clinical validation.
@Suite("Melatonin")
struct MelatoninTests {
    // MARK: Helpers

    static let outAndBack = ChainTests.outAndBack
    /// Every trip shape the melatonin rules are checked on.
    static let chains: [(String, [Trip])] = [
        ("A", TestTripsData.chainA), ("B", [TestTripsData.b]), ("C", TestTripsData.chainC), ("D", TestTripsData.chainD),
        ("out-and-back", outAndBack), ("WDH-SIN", [Fixtures.namibiaSingapore]), ("SIN-EBB", [Fixtures.singaporeUganda]),
    ]
    static let cases: [String] = chains.flatMap { c in GoldenTests.profiles.map { "\(c.0) · \($0.0)" } }

    /// One linked group of trips planned three ways: melatonin off, bedtime doses (M1), and with the afternoon test (M3).
    struct Run {
        var name: String
        var trips: [Trip]
        var track: Track
        var off: [Plan], on: [Plan], afternoon: [Plan]
        var onBlocks: [PlanBlock] { on.flatMap(\.blocks) }
        var doses: [PlanBlock] { onBlocks.filter { $0.kind == .melatonin } }
        var afternoonDoses: [PlanBlock] { afternoon.flatMap(\.blocks).filter { $0.kind == .melatonin } }
        var nights: [PlanBlock] { onBlocks.filter { $0.kind == .sleep && $0.segmentID == nil }.sorted { $0.start < $1.start } }
    }

    static func with(_ p: Preferences, melatonin: Bool = true, afternoon: Bool = false) -> Preferences {
        var q = p; q.usesMelatonin = melatonin; q.melatoninAfternoonDose = afternoon; return q
    }

    static func runs(_ name: String) -> [Run] {
        let parts = name.components(separatedBy: " · ")
        let chain = chains.first { $0.0 == parts[0] }!.1
        let base = GoldenTests.profiles.first { $0.0 == parts[1] }!.1
        return runs(chain, base, name: name)
    }

    static func runs(_ chain: [Trip], _ base: Preferences, name: String = "") -> [Run] {
        let sorted = chain.sorted { ($0.departure, $0.id) < ($1.departure, $1.id) }
        return Planner.chains(sorted, preferences: base).map { ids in
            let group = ids.map { id in sorted.first { $0.id == id }! }
            return Run(name: name, trips: group, track: Track(trips: group, prefs: base, params: .current),
                       off: plans(group, with(base, melatonin: false)), on: plans(group, with(base)),
                       afternoon: plans(group, with(base, afternoon: true)))
        }
    }

    /// The ground night a dose belongs to: the first ground sleep that hasn't ended when the dose starts.
    static func night(of dose: PlanBlock, in nights: [PlanBlock]) -> PlanBlock? { nights.first { $0.end > dose.start } }

    /// Noon of the local evening a night belongs to (the earliest an afternoon dose may fall, M3).
    static func noon(before night: PlanBlock, zone: String) -> Date {
        let evening = Zone.startOfLocalDay(night.start.addingTimeInterval(-12 * 3600), zone)
        return Zone.instant(year: Zone.localDay(evening, zone).year, month: Zone.localDay(evening, zone).month, day: Zone.localDay(evening, zone).day, minutesSinceMidnight: 12 * 60, zoneID: zone)
    }

    static func localMinutes(_ d: Date, _ zone: String) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: zone)!
        let c = cal.dateComponents([.hour, .minute], from: d)
        return c.hour! * 60 + c.minute!
    }

    let planner = NotificationPlanner()

    // MARK: 5. Decoding

    @Test("Saved preferences without the melatonin keys decode as off")
    func oldPreferencesDecodeOff() throws {
        let json = """
        {"bedtime":{"hour":23,"minute":30},"wakeTime":{"hour":6,"minute":0},
         "caffeine":"none","caffeineSensitive":true,"preTravelShift":"standard"}
        """
        let p = try JSONDecoder().decode(Preferences.self, from: Data(json.utf8))
        #expect(p.usesMelatonin == false && p.melatoninAfternoonDose == false)
        #expect(p.bedtime == ClockTime(23, 30) && p.wakeTime == ClockTime(6, 0))
        #expect(p.caffeine == .none && p.caffeineSensitive && p.preTravelShift == .standard)
    }

    @Test("Preferences that still hold the removed keys decode, and the melatonin keys round-trip")
    func removedKeysAndRoundTrip() throws {
        let old = """
        {"homeZoneID":"Asia/Singapore","bedtime":{"hour":22,"minute":0},"wakeTime":{"hour":5,"minute":0},
         "rarelySleepsOnDaytimeFlights":false,"caffeine":"regular","caffeineSensitive":false,
         "preTravelShift":"gentle","showHomeTime":true}
        """
        let p = try JSONDecoder().decode(Preferences.self, from: Data(old.utf8))
        #expect(p.usesMelatonin == false)

        var on = Preferences.demo
        on.usesMelatonin = true; on.melatoninAfternoonDose = true
        let back = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(on))
        #expect(back == on)
        #expect(back.usesMelatonin && back.melatoninAfternoonDose)
    }

    @Test("Saved preferences with only usesMelatonin set keep the afternoon test off")
    func partialKeys() throws {
        let json = """
        {"bedtime":{"hour":22,"minute":0},"wakeTime":{"hour":5,"minute":0},"caffeine":"regular",
         "caffeineSensitive":false,"preTravelShift":"gentle","usesMelatonin":true}
        """
        let p = try JSONDecoder().decode(Preferences.self, from: Data(json.utf8))
        #expect(p.usesMelatonin && !p.melatoninAfternoonDose)
    }

    // MARK: 7. Plan id

    @Test("The plan id changes when either melatonin setting changes")
    func planID() {
        let trip = TestTripsData.a1
        let off = plan(trip, Self.with(.demo, melatonin: false))
        let on = plan(trip, Self.with(.demo))
        let aft = plan(trip, Self.with(.demo, afternoon: true))
        #expect(Set([off.id, on.id, aft.id]).count == 3)
        #expect(off.ruleVersion == RuleBook.version)
    }

    // MARK: 6. Reminders

    static let bedtimeBody = "Take your melatonin now, then dim the lights and start winding down."

    @Test("A melatonin reminder at each dose; it leads a merged bedtime reminder without repeating itself", arguments: cases)
    func reminders(_ name: String) {
        for run in Self.runs(name) {
            for p in run.on {
                let ts = planner.transitions(for: p)
                for dose in p.blocks where dose.kind == .melatonin {
                    let night = Self.night(of: dose, in: run.nights)
                    let inBed = night.map { abs($0.start.timeIntervalSince(dose.start)) < 60 } ?? false
                    let t = ts.first { abs($0.date.timeIntervalSince(dose.start)) <= 15 * 60 && $0.title == "Melatonin" }
                    #expect(t != nil, "no melatonin reminder for the dose at \(dose.start)")
                    guard let t else { continue }
                    if inBed {
                        // Z4: fires at sleep start, which the during-sleep filter would have dropped.
                        #expect(t.body.hasPrefix("Take your melatonin once you're in bed."))
                    } else if night == nil || !p.blocks.contains(where: { $0.id == night!.id }) {
                        // The night's sleep starts at or after the plan's end (a dose just before midnight on the last
                        // day): there's no bedtime reminder in this plan to merge with.
                        #expect(t.body == "Take your melatonin now. Bed in 30 minutes.")
                        #expect(dose.end >= p.horizon.end.addingTimeInterval(-1800))
                    } else {
                        let lastNight = night!.end >= p.horizon.end ? " This is the last night of your plan." : ""
                        #expect(t.body == Self.bedtimeBody + lastNight, "bedtime reminder not merged into: \(t.body)")
                    }
                }
            }
        }
    }

    @Test("Trip C: the Z4 night's reminder fires in bed, and isn't dropped by the during-sleep filter")
    func z4Reminder() {
        let p = plans(TestTripsData.chainC, Self.with(.demo))[1]
        let z4 = p.blocks.first { $0.kind == .sleep && $0.ruleIDs.contains("Z4") }!
        let t = planner.transitions(for: p).first { $0.title == "Melatonin" && $0.date == z4.start }
        #expect(t?.body == "Take your melatonin once you're in bed.")
    }

    @Test("With the setting off the reminders are the same as before: no melatonin anywhere", arguments: cases)
    func remindersOff(_ name: String) {
        for run in Self.runs(name) {
            for (off, on) in zip(run.off, run.on) {
                let ts = planner.transitions(for: off)
                #expect(!ts.contains { $0.title.localizedCaseInsensitiveContains("melatonin") || $0.body.localizedCaseInsensitiveContains("melatonin") })
                // The on-plan without its doses gives the same reminders (apart from ids, which follow the plan id).
                var stripped = on
                stripped.blocks.removeAll { $0.kind == .melatonin }
                let a = planner.transitions(for: stripped).map { [String($0.date.timeIntervalSince1970), $0.title, $0.body] }
                let b = ts.map { [String($0.date.timeIntervalSince1970), $0.title, $0.body] }
                #expect(a == b)
            }
        }
    }

    // MARK: 9. Afternoon reminder

    @Test("The afternoon dose has its own reminder, not folded into a bedtime reminder", arguments: cases)
    func afternoonReminders(_ name: String) {
        for run in Self.runs(name) {
            for p in run.afternoon {
                let ts = planner.transitions(for: p)
                for dose in p.blocks where dose.kind == .melatonin && dose.ruleIDs.contains("M3") {
                    let t = ts.first { abs($0.date.timeIntervalSince(dose.start)) <= 15 * 60 && $0.title == "Melatonin" }
                    #expect(t != nil, "no reminder for the afternoon dose at \(dose.start)")
                    #expect(t?.body.hasPrefix("Take 0.5 mg melatonin now to help move your body clock earlier. Don't drive for 4–5 hours.") == true)
                    #expect(t?.body.contains("Bedtime in 30 minutes") == false)
                }
            }
        }
    }

    // MARK: 1. Off changes nothing

    @Test("With the setting off there are no melatonin blocks, and the afternoon setting alone does nothing", arguments: cases)
    func offChangesNothing(_ name: String) {
        for run in Self.runs(name) {
            #expect(!run.off.flatMap(\.blocks).contains { $0.kind == .melatonin })
            // Afternoon test on while "I use melatonin" is off: the same plan, apart from its id.
            let base = GoldenTests.profiles.first { $0.0 == name.components(separatedBy: " · ")[1] }!.1
            var lone = base; lone.melatoninAfternoonDose = true
            let ps = plans(run.trips, lone)
            for (a, b) in zip(ps, run.off) {
                #expect(a.blocks == b.blocks && a.warnings == b.warnings && a.strategy == b.strategy && a.horizon == b.horizon)
            }
        }
    }

    // MARK: 2. Bedtime doses (M1)

    @Test("Doses sit at the start of a ground night after landing, once a night, at stops of 2+ days, while the clock is moving", arguments: cases)
    func bedtimeInvariants(_ name: String) {
        for run in Self.runs(name) {
            let nights = run.nights
            var perNight: [Date: Int] = [:]
            for (dose, p) in run.on.flatMap({ p in p.blocks.filter { $0.kind == .melatonin }.map { ($0, p) } }) {
                // Which night: it ends at the start of a Z1 night, or (Z4, landing at night) starts at one.
                guard let night = Self.night(of: dose, in: nights) else {
                    // The only dose without a night in its plan: just before the plan's end, its sleep starting at the end.
                    #expect(dose.end >= p.horizon.end && dose.start < p.horizon.end, "\(name): dose at \(dose.start) has no night")
                    continue
                }
                perNight[night.start, default: 0] += 1
                #expect(night.ruleIDs.contains("Z1"), "\(name): dose before a night without Z1")
                if night.ruleIDs.contains("Z4") { #expect(dose.start == night.start) } else { #expect(dose.end == night.start) }
                #expect(dose.ruleIDs == ["M1", "M2"] && !dose.isOptional && dose.segmentID == nil)
                // Only after landing, at the stop it belongs to.
                guard let k = run.trips.lastIndex(where: { $0.arrival <= dose.start }) else { Issue.record("\(name): dose before the first arrival"); continue }
                let stop = run.track.stops[k]
                #expect(!stop.isShort, "\(name): dose at a stop under 2 days")
                if let next = stop.nextDeparture { #expect(night.end <= next, "\(name): dose for a night after the next departure") }
                // Not inside a flight.
                for t in run.trips { for sg in t.segments { #expect(!sg.span.contains(dose.start) && !sg.span.contains(dose.end.addingTimeInterval(-1))) } }
                // Never once the estimate has reached local time.
                if let settle = stop.settleAt { #expect(dose.start < settle, "\(name): dose after the estimate reached local time") }
                else { Issue.record("\(name): dose at a stop with nothing to shift") }
                #expect(run.track.lightState(at: night.start).sign != 0 && !run.track.lightState(at: night.start).gentle)
            }
            #expect(perNight.values.allSatisfy { $0 == 1 }, "\(name): more than one dose in a night")
        }
    }

    @Test("Doses change no other block", arguments: cases)
    func nothingElseChanges(_ name: String) {
        for run in Self.runs(name) {
            for (off, on) in zip(run.off, run.on) {
                #expect(on.blocks.filter { $0.kind != .melatonin } == off.blocks)
                #expect(on.warnings == off.warnings && on.strategy == off.strategy && on.horizon == off.horizon)
                #expect(on.ruleVersion == off.ruleVersion)
            }
        }
    }

    @Test("A dose that falls on a hand-off sits whole in one plan", arguments: cases)
    func doseNotSplit(_ name: String) {
        for run in Self.runs(name) {
            let doses = run.on.flatMap { p in p.blocks.filter { $0.kind == .melatonin } }
            #expect(Set(doses.map(\.id)).count == doses.count)
            for d in doses { #expect(d.end.timeIntervalSince(d.start) == 15 * 60 || d.end.timeIntervalSince(d.start) == 30 * 60) }
        }
    }

    // MARK: 3. Trip C

    @Test("Trip C, demo profile: the doses and the nights without one")
    func tripC() {
        let ps = plans(TestTripsData.chainC, Self.with(.demo))
        func doses(_ p: Plan) -> [String] { p.blocks.filter { $0.kind == .melatonin }.map { local($0.start, $0.zoneID) } }
        #expect(doses(ps[0]).isEmpty, "no doses on the preparation nights or the flights out")
        #expect(doses(ps[1]) == [
            "2026-12-11 00:55",   // landed Thu 10 Dec 23:55: once in bed (Z4)
            "2026-12-11 21:30", "2026-12-12 21:30",   // Fri, Sat nights in Entebbe: 30 min before 22:00
            // none on Sun 13: the estimate reaches EAT about Sun 16:00 and the traveller is flying
            "2026-12-14 23:30", "2026-12-15 23:15", "2026-12-16 22:15", "2026-12-17 21:30",   // Singapore, nights after landing
        ])
        let ebb = ps[1].blocks.filter { $0.kind == .melatonin }
        #expect(ebb[0].end.timeIntervalSince(ebb[0].start) == 15 * 60 && ebb[0].detail.hasPrefix("Take it once you're in bed"))
        #expect(ebb[1].end.timeIntervalSince(ebb[1].start) == 30 * 60 && ebb[1].detail.hasPrefix("Take it now, 30 min before bed"))
        // The preparation nights Tue 8 and Wed 9 Dec carry no dose.
        #expect(!ps[0].blocks.contains { $0.kind == .melatonin })
    }

    @Test("Trip A1 (west): doses on the London nights, none on the preparation or travel nights")
    func tripA1() {
        let p = plan(TestTripsData.a1, Self.with(.demo))
        #expect(p.blocks.filter { $0.kind == .melatonin }.map { local($0.start, $0.zoneID) } == ["2026-12-06 20:30", "2026-12-07 20:30", "2026-12-08 21:30", "2026-12-09 21:30"])
    }

    @Test("Trip D, demo profile: Entebbe until the estimate reaches local time, then none until Singapore")
    func tripD() {
        let ps = plans(TestTripsData.chainD, Self.with(.demo))
        func doses(_ p: Plan) -> [String] { p.blocks.filter { $0.kind == .melatonin }.map { local($0.start, $0.zoneID) } }
        #expect(doses(ps[0]) == ["2027-01-07 21:15", "2027-01-08 21:30"])
        // The estimate reaches Entebbe time Sun 10 Jan 02:35, so the Sat 9 Jan night is the last with a dose.
        #expect(doses(ps[1]) == ["2027-01-09 21:30"])
        #expect(doses(ps[2]).isEmpty, "none in Addis or Windhoek (0 h and −1 h)")
        #expect(doses(ps[3]) == ["2027-01-18 23:30", "2027-01-19 23:15", "2027-01-20 22:15", "2027-01-21 21:30"])
    }

    @Test("Out-and-back: no dose in London, a stop under 2 days")
    func outAndBackShort() {
        for p in plans(Self.outAndBack, Self.with(.demo)) { #expect(!p.blocks.contains { $0.kind == .melatonin }) }
    }

    // MARK: 4. Large eastward jump (planned later, S1)

    @Test("A jump of 10 h or more east is planned later: doses still appear, only while the clock is moving", arguments: GoldenTests.profiles.map(\.0))
    func largeEastward(_ profile: String) {
        let base = GoldenTests.profiles.first { $0.0 == profile }!.1
        let (trip, _) = Scenarios.large
        let run = Self.runs([trip], base)[0]
        #expect(run.on[0].strategy.direction == .delay)
        #expect(run.doses.count >= 1)
        for dose in run.doses {
            let night = Self.night(of: dose, in: run.nights)!
            #expect(run.track.lightState(at: night.start).sign != 0)
        }
        // No dose on a night where the estimate has settled.
        for night in run.nights where run.track.lightState(at: night.start).sign == 0 {
            #expect(!run.doses.contains { Self.night(of: $0, in: run.nights)?.start == night.start })
        }
    }

    // MARK: 8. Afternoon dose (M3)

    @Test("Afternoon dose: one a night, on days the clock moves earlier, from noon, 60+ min before sleep, never in a flight or sleep", arguments: cases)
    func afternoonInvariants(_ name: String) {
        for run in Self.runs(name) {
            let nights = run.afternoon.flatMap(\.blocks).filter { $0.kind == .sleep && $0.segmentID == nil }.sorted { $0.start < $1.start }
            let allSleeps = run.afternoon.flatMap(\.blocks).filter { $0.kind == .sleep }
            var perNight: [Date: Int] = [:]
            for (dose, p) in run.afternoon.flatMap({ p in p.blocks.filter { $0.kind == .melatonin }.map { ($0, p) } }) {
                guard let night = Self.night(of: dose, in: nights) else {
                    // Its night starts after the plan's end, so it isn't in the plan.
                    #expect(dose.start >= p.horizon.end.addingTimeInterval(-8 * 3600), "\(name): dose without a night")
                    continue
                }
                perNight[night.start, default: 0] += 1
                guard dose.ruleIDs.contains("M3") else { continue }
                #expect(dose.ruleIDs == ["M3", "M2"])
                #expect(run.track.lightState(at: night.start).sign > 0, "\(name): afternoon dose on a night moving the clock later")
                #expect(dose.start >= Self.noon(before: night, zone: dose.zoneID), "\(name): afternoon dose before noon")
                #expect(night.start.timeIntervalSince(dose.start) >= 3600, "\(name): afternoon dose less than 60 min before sleep")
                #expect(dose.end.timeIntervalSince(dose.start) == 15 * 60)
                for t in run.trips { for sg in t.segments { #expect(!sg.span.overlaps(dose.span), "\(name): dose in a flight") } }
                #expect(!allSleeps.contains { $0.span.overlaps(dose.span) }, "\(name): dose during sleep")
                // After the previous ground sleep, and (on a stop night) after landing.
                if let prev = nights.last(where: { $0.end <= night.start }) { #expect(dose.start > prev.end) }
                if night.ruleIDs.contains("Z1") { #expect(run.trips.contains { $0.arrival < dose.start }, "\(name): dose before landing") }
            }
            #expect(perNight.values.allSatisfy { $0 == 1 }, "\(name): more than one dose in a night")
            // Not more than the bedtime design: stop nights at most one each, and the bedtime doses it keeps are M1.
            for dose in run.afternoonDoses where dose.ruleIDs.contains("M1") {
                guard let night = Self.night(of: dose, in: nights) else { continue }
                #expect(dose.end == night.start || dose.start == night.start)
            }
        }
    }

    @Test("Afternoon dose: nights that move the clock later keep the bedtime design; nothing else changes", arguments: cases)
    func afternoonWestwardUnchanged(_ name: String) {
        for run in Self.runs(name) {
            for (on, aft) in zip(run.on, run.afternoon) {
                #expect(aft.blocks.filter { $0.kind != .melatonin } == on.blocks.filter { $0.kind != .melatonin })
            }
            let nights = run.nights
            let bedtime = run.doses
            let afternoon = run.afternoonDoses
            for night in nights {
                let sign = run.track.lightState(at: night.start).sign
                let mine: (PlanBlock) -> Bool = { Self.night(of: $0, in: nights)?.start == night.start }
                if sign <= 0 {
                    #expect(afternoon.filter(mine) == bedtime.filter(mine), "\(name): a night with sign \(sign) changed")
                } else {
                    #expect(afternoon.filter(mine).count == bedtime.filter(mine).count || afternoon.filter(mine).count == 1 || bedtime.filter(mine).isEmpty)
                }
            }
        }
    }

    @Test("Afternoon dose: with preparation off, no preparation-day dose; a preparation dose only before an earlier shift", arguments: cases)
    func afternoonPreparation(_ name: String) {
        for run in Self.runs(name) {
            let isOff = name.hasSuffix(" off")
            for dose in run.afternoonDoses {
                let blocks = run.afternoon.flatMap(\.blocks)
                guard let night = blocks.filter({ $0.kind == .sleep && $0.segmentID == nil }).sorted(by: { $0.start < $1.start }).first(where: { $0.end > dose.start }) else { continue }
                if !night.ruleIDs.contains("Z1") {
                    #expect(dose.ruleIDs.contains("M3") && night.ruleIDs.contains("P1"), "\(name): a dose before a night that isn't Z1 or moved")
                    #expect(!isOff, "\(name): preparation-day dose with the pre-trip shift off")
                }
            }
        }
    }

    @Test("Afternoon dose follows each traveller's own bedtime: a later sleeper's dose is later", arguments: ["gentle", "standard"])
    func afternoonFollowsBedtime(_ shift: String) {
        let s: PreTravelShift = shift == "gentle" ? .gentle : .standard
        func first(_ bed: ClockTime, _ wake: ClockTime) -> (minutes: Int, count: Int) {
            let p = Self.with(Preferences(bedtime: bed, wakeTime: wake, preTravelShift: s), afternoon: true)
            let doses = plan(Fixtures.namibiaSingapore, p).blocks.filter { $0.kind == .melatonin && $0.ruleIDs.contains("M3") }
            return doses.first.map { (Self.localMinutes($0.start, $0.zoneID), doses.count) } ?? (-1, 0)
        }
        let early = first(ClockTime(22), ClockTime(5)), late = first(ClockTime(1), ClockTime(8))
        #expect(early.count >= 1 && late.count >= 1, "\(early) \(late)")
        // A 01:00 sleeper's body-clock bedtime is 3 h later, so is the dose (the preparation moves both the same way).
        #expect(late.minutes > early.minutes + 90, "early \(early.minutes), late \(late.minutes)")
    }

    @Test("Afternoon dose: trip C's return moves about an hour earlier each day", arguments: [0])
    func afternoonTripC(_ n: Int) {
        let p = plans(TestTripsData.chainC, Self.with(.demo, afternoon: true))
        let doses = p[1].blocks.filter { $0.kind == .melatonin }
        #expect(doses.map { local($0.start, $0.zoneID) } == [
            "2026-12-11 00:55", "2026-12-11 21:30", "2026-12-12 21:30",   // west and the landing night: bedtime doses, as before
            "2026-12-14 22:07", "2026-12-15 21:07", "2026-12-16 20:10", "2026-12-17 19:12",   // east: afternoon or early evening, an hour earlier a day
        ])
        #expect(doses[3...].allSatisfy { $0.ruleIDs == ["M3", "M2"] })
        #expect(doses[..<3].allSatisfy { $0.ruleIDs == ["M1", "M2"] })
    }

    @Test("Afternoon dose: trip D's Windhoek preparation days get a dose around 17:00 local")
    func afternoonTripD() {
        let ps = plans(TestTripsData.chainD, Self.with(.demo, afternoon: true))
        let wdh = ps[3].blocks.filter { $0.kind == .melatonin && $0.zoneID == "Africa/Windhoek" }
        #expect(wdh.map { local($0.start, $0.zoneID) } == ["2027-01-15 17:00", "2027-01-16 16:30"])
        #expect(ps[2].blocks.filter { $0.kind == .melatonin }.isEmpty)
    }

    @Test("Afternoon dose: no preparation dose when the trip moves the clock later")
    func afternoonWestNoPrep() {
        for t in [TestTripsData.a1, Fixtures.singaporeUganda] {
            let p = plan(t, Self.with(.demo, afternoon: true))
            #expect(p.blocks.filter { $0.kind == .melatonin && $0.ruleIDs.contains("M3") }.isEmpty)
        }
    }

    @Test("Afternoon dose: the out-and-back has no doses at all")
    func afternoonShortStay() {
        for p in plans(Self.outAndBack, Self.with(.demo, afternoon: true)) { #expect(!p.blocks.contains { $0.kind == .melatonin }) }
    }

    // MARK: Not vacuous

    @Test("The checks above have doses to check: every profile gets bedtime doses on trips A and C, afternoon doses on C and WDH-SIN", arguments: GoldenTests.profiles.map(\.0))
    func dosesExist(_ profile: String) {
        for trip in ["A", "C"] {
            #expect(Self.runs("\(trip) · \(profile)").flatMap(\.doses).count >= 3, "\(trip) · \(profile)")
        }
        for trip in ["C", "WDH-SIN"] {
            #expect(Self.runs("\(trip) · \(profile)").flatMap(\.afternoonDoses).contains { $0.ruleIDs.contains("M3") }, "\(trip) · \(profile)")
        }
    }
}
