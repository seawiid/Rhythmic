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
        #expect(off.ruleVersion == "rules-2026.12.6")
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
}
