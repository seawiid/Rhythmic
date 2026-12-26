import Foundation
import Testing
@testable import RhythmicCore

/// Back-to-back trips (rules-2026.12.4, S3). Numbers are model estimates, not predictions.
@Suite("Back-to-back trips")
struct ChainTests {
    static let outAndBack: [Trip] = [
        Trip(id: "ob1", segments: [TestTripsData.leg("ob1", "SIN", "LHR", (2026, 12, 5, 23, 25), (2026, 12, 6, 5, 55))]),
        Trip(id: "ob2", segments: [TestTripsData.leg("ob2", "LHR", "SIN", (2026, 12, 7, 20, 30), (2026, 12, 8, 17, 30))]),
    ]

    /// Circadian light advice (not the wind-down hour before bed, which every sleep has).
    static func circadianLight(_ b: PlanBlock) -> Bool {
        b.kind == .prioritizeLight || b.kind == .lightHelpful || (b.kind == .reduceLight && b.ruleIDs.contains("L1"))
    }

    static func hours(_ a: Double, _ b: Double, tol: Double = 0.15) -> Bool { abs(a - b) <= tol }

    // MARK: Slices

    @Test("Chain A: three trips, one chain, slices tile the horizon")
    func chainA() {
        let chain = TestTripsData.chainA
        #expect(Planner.chains(chain, preferences: .demo) == [["a1", "a2", "a3"]])
        let ps = plans(chain)
        #expect(local(ps[0].horizon.start, "Asia/Singapore") == "2026-12-03 00:00")
        // Each hand-off waits for that night's sleep to end (here held to the 04:00 guardrail).
        #expect(local(ps[0].horizon.end, "Europe/London") == "2026-12-07 04:00")
        #expect(local(ps[1].horizon.end, "America/Los_Angeles") == "2026-12-10 04:00")
        #expect(local(ps[2].horizon.end, "Asia/Singapore") == "2026-12-17 00:00")
        #expect(ps[0].horizon.end == ps[1].horizon.start && ps[1].horizon.end == ps[2].horizon.start)
        #expect(ps.map(\.nextTripID) == ["a2", "a3", nil])
        #expect(ps.map(\.previousTripID) == [nil, "a1", "a2"])
        // The estimate at each departure and on landing at home.
        let track = Track(trips: chain, prefs: .demo, params: .current)
        let london = Zone.offsetHours("Europe/London", at: chain[1].departure)
        #expect(Self.hours(8 + track.phi(at: chain[1].departure) - london, 2.2, tol: 0.2), "ahead of London at LHR departure")
        let la = Zone.offsetHours("America/Los_Angeles", at: chain[2].departure)
        #expect(Self.hours(8 + track.phi(at: chain[2].departure) - la, 5.8, tol: 0.2), "ahead of LA at LAX departure")
        #expect(ps[2].strategy.direction == .delay)
        #expect(Self.hours(ps[2].strategy.shiftHours, 13.8))
        #expect(ps[2].warnings.contains { $0.severity == .caution && $0.message.contains("very large") })
        #expect(Self.hours(ps[2].strategy.estimatedResidualAtEndHours, 9.4))
        // Only A2 gives advice for Mon 7 and Tue 8 December. Taken at 10:00 rather than midday: from
        // rules-2026.12.11 those days carry a nap window, and caffeine stops an hour before one (K2).
        for day in [7, 8] {
            let start = Zone.instant(year: 2026, month: 12, day: day, minutesSinceMidnight: 10 * 60, zoneID: "Europe/London")
            #expect(ps[0].blocks(at: start).filter { $0.kind != .flight }.isEmpty)
            #expect(!ps[1].blocks(at: start).isEmpty)
        }
    }

    @Test("Chain C (real SIN ⇄ EBB trip): hand-off, settling in Entebbe, return")
    func chainC() {
        let chain = TestTripsData.chainC
        let ps = plans(chain)
        #expect(Planner.chains(chain, preferences: .demo) == [["c1", "c2"]])
        #expect(local(ps[0].horizon.end, "Africa/Kampala") == "2026-12-11 00:00")
        let track = Track(trips: chain, prefs: .demo, params: .current)
        #expect(track.p1[0]?.values == [0.5, 1.0])
        #expect(track.p1[1] == nil)
        let settle = try! #require(track.stops[0].settleAt)
        #expect(local(settle, "Africa/Kampala") == "2026-12-13 15:55")
        // No light windows in Entebbe once the estimate has reached local time (the return leaves at 17:30).
        #expect(track.lightState(at: settle.addingTimeInterval(3600)).sign == 0)
        #expect(ps[1].strategy.direction == .advance)
        #expect(Self.hours(ps[1].strategy.shiftHours, 5.0))
        #expect(local(ps[1].horizon.end, "Asia/Singapore") == "2026-12-17 00:00")
        #expect(Self.hours(ps[1].strategy.estimatedResidualAtEndHours, 2.6))
        #expect(ps[1].startMisalignmentHours.map { Self.hours(abs($0), 4.0, tol: 0.2) } == true)
        #expect(ps[1].warnings.contains { $0.message.contains("carries on from SIN → DOH → EBB") })
        #expect(ps[0].warnings.contains { $0.message.contains("plan starts Fri 11 Dec") })
        // C1 ends at the hand-off; no light advice there once the clock is settled.
        let lateLight = ps[0].blocks.filter { $0.kind == .prioritizeLight && $0.start > settle }
        #expect(lateLight.isEmpty)
    }

    @Test("Chain D (made-up African chain): one chain, mid-chain preparation, final return")
    func chainD() {
        let chain = TestTripsData.chainD
        #expect(Planner.chains(chain, preferences: .demo) == [["d1", "d2", "d3", "d4"]])
        let ps = plans(chain)
        let track = Track(trips: chain, prefs: .demo, params: .current)
        // Entebbe reaches local time 4 h of delay after landing, at 1.5 h/day (after the 1 h of preparation).
        let settle = try! #require(track.stops[0].settleAt)
        #expect(local(settle, "Africa/Kampala") == "2027-01-10 02:35")
        // Trip 2 (0 h) and trip 3 (−1 h) have nothing to shift. The only light advice in them is the tail of
        // Entebbe's delay (until it settles on Sun 10 Jan) and the start of trip 4's preparation.
        #expect(ps[1].strategy.direction == .none && ps[2].strategy.direction == .none)
        #expect(ps[1].blocks.filter { Self.circadianLight($0) }.allSatisfy { $0.start < settle.addingTimeInterval(6 * 3600) }, "trip 2")
        // Trip 3 ends when Thursday night's sleep does, so trip 4's first reduce window (the evening before) is in it.
        #expect(ps[2].blocks.filter { Self.circadianLight($0) }.allSatisfy { $0.start >= ps[2].horizon.end.addingTimeInterval(-12 * 3600) }, "trip 3")
        // Mid-chain preparation before trip 4, in Windhoek: bedtime 30 min, then 1 h earlier on Fri 15 / Sat 16 Jan.
        let p4 = try! #require(track.p1[3])
        #expect(p4.sign == 1 && p4.values == [0.5, 1.0])
        let fri = ps[3].blocks.first { $0.kind == .sleep && local($0.start, "Africa/Windhoek").hasPrefix("2027-01-15") && $0.detail.contains("Bedtime moved") }
        let sat = ps[3].blocks.first { $0.kind == .sleep && local($0.start, "Africa/Windhoek").hasPrefix("2027-01-16") && $0.detail.contains("Bedtime moved") }
        #expect(fri.map { local($0.start, "Africa/Windhoek") } == "2027-01-15 21:30")
        #expect(sat.map { local($0.start, "Africa/Windhoek") } == "2027-01-16 21:00")
        // Final return: earlier, 5 h left on landing, about 2.6 h left on Thu 21 Jan 00:00 SGT.
        #expect(ps[3].strategy.direction == .advance)
        let onLanding = track.residual(track.stops[3], at: chain[3].arrival)
        #expect(Self.hours(onLanding, 5.0))
        #expect(local(ps[3].horizon.end, "Asia/Singapore") == "2027-01-21 00:00")
        #expect(Self.hours(ps[3].strategy.estimatedResidualAtEndHours, 2.6))
    }

    @Test("Out and back in under 2 days: planned, not refused, and practical")
    func outAndBack() {
        let chain = Self.outAndBack
        #expect(Planner.chains(chain, preferences: .demo) == [["ob1", "ob2"]])
        let ps = plans(chain)
        let track = Track(trips: chain, prefs: .demo, params: .current)
        #expect(track.stops[0].isShort && !track.stops[1].isShort)
        #expect(track.p1.compactMap { $0 }.allSatisfy { $0.sign == 0 }, "nothing to prepare: home is the next long stop")
        for p in ps {
            #expect(!p.blocks.contains { Self.circadianLight($0) }, "no circadian light advice")
        }
        #expect(ps[0].warnings.contains { $0.message.contains("London for under 2 days") })
        // The London night: on local night, held to the 21:00 / 04:00 guardrails.
        // The hand-off waits until it ends, so the night stays whole in the first plan.
        let first = try! #require(ps[0].blocks.first { $0.kind == .sleep && $0.segmentID == nil && $0.start > chain[0].arrival })
        #expect(local(first.start, "Europe/London") == "2026-12-06 21:00")
        #expect(local(first.end, "Europe/London") == "2026-12-07 04:00")
        #expect(ps[0].horizon.end == first.end && ps[1].horizon.start == first.end)
        // Caffeine stops well before it, and nothing needs shifting at home.
        #expect(ps[0].blocks.contains { $0.kind == .caffeineAvoid && $0.end == first.start })
        #expect(ps[1].strategy.direction == .none)
        #expect(!ps[1].warnings.contains { $0.message.contains("may still be about") })
    }

    // MARK: Linking

    @Test("Trips three weeks apart are separate chains, and the second plan equals its single-trip plan")
    func farApart() {
        let out = Trip(id: "x1", segments: [TestTripsData.leg("x1", "SIN", "LHR", (2026, 12, 5, 23, 25), (2026, 12, 6, 5, 55))])
        let back = Trip(id: "x2", segments: [TestTripsData.leg("x2", "LHR", "SIN", (2026, 12, 26, 20, 30), (2026, 12, 27, 17, 30))])
        #expect(Planner.chains([out, back], preferences: .demo) == [["x1"], ["x2"]])
        let together = plans([out, back])[1], alone = plan(back)
        #expect(together.blocks == alone.blocks && together.horizon == alone.horizon && together.strategy == alone.strategy && together.warnings == alone.warnings)
        #expect(together.previousTripID == nil)
    }

    @Test("A trip six days after a 12 h shift is linked")
    func sixDaysAfterBigShift() {
        let out = Trip(id: "y1", segments: [TestTripsData.leg("y1", "DXB", "LAX", (2026, 12, 1, 9, 0), (2026, 12, 1, 14, 0))])
        let back = Trip(id: "y2", segments: [TestTripsData.leg("y2", "LAX", "DXB", (2026, 12, 7, 22, 0), (2026, 12, 8, 21, 0))])
        #expect(Planner.chains([out, back], preferences: .demo) == [["y1", "y2"]])
    }

    @Test("A trip that leaves from somewhere the last one didn't reach isn't linked (a flight is missing)")
    func missingFlight() {
        let a1 = TestTripsData.a1
        #expect(Planner.chains([a1] + TestTripsData.chainC, preferences: .demo) == [["a1"], ["c1", "c2"]])
        let withA = plans([a1] + TestTripsData.chainC)
        let alone = plans(TestTripsData.chainC)
        #expect(withA[1].blocks == alone[0].blocks && withA[1].strategy == alone[0].strategy)
        #expect(withA[2].blocks == alone[1].blocks && withA[2].horizon == alone[1].horizon)
    }

    // MARK: Invariants

    static let chains: [(String, [Trip])] = [
        ("A", TestTripsData.chainA), ("C", TestTripsData.chainC), ("D", TestTripsData.chainD), ("out-and-back", outAndBack),
    ]
    static let cases: [String] = chains.flatMap { c in GoldenTests.profiles.map { "\(c.0) · \($0.0)" } }

    static func run(_ name: String) -> ([Trip], Preferences, [Plan]) {
        let parts = name.components(separatedBy: " · ")
        let trips = chains.first { $0.0 == parts[0] }!.1
        let prefs = GoldenTests.profiles.first { $0.0 == parts[1] }!.1
        return (trips, prefs, plans(trips, prefs))
    }

    @Test("Every block sits inside its own plan, and plans never overlap", arguments: cases)
    func insideSlices(_ name: String) {
        let (_, _, ps) = Self.run(name)
        for p in ps {
            for b in p.blocks where b.kind != .flight { #expect(b.start >= p.horizon.start && b.end <= p.horizon.end, "\(b.title) outside its plan") }
        }
        for (a, b) in zip(ps, ps.dropFirst()) { #expect(a.horizon.end == b.horizon.start) }
    }

    @Test("No overlapping sleep, light or caffeine inside sleep, across the whole chain", arguments: cases)
    func sleepAcrossChain(_ name: String) {
        let (_, _, ps) = Self.run(name)
        let all = ps.flatMap(\.blocks)
        let sleeps = all.filter { $0.kind == .sleep }.sorted { $0.start < $1.start }
        for (a, b) in zip(sleeps, sleeps.dropFirst()) { #expect(a.end <= b.start, "sleeps overlap at \(b.start)") }
        for b in all where b.kind.lane == .light || b.kind.lane == .caffeine || b.kind == .nap {
            for s in sleeps { #expect(!b.span.overlaps(s.span), "\(b.title) overlaps sleep at \(s.start)") }
        }
    }

    @Test("Ground sleep ends at least 3 h before every departure", arguments: cases)
    func airportBuffer(_ name: String) {
        let (trips, _, ps) = Self.run(name)
        for s in ps.flatMap(\.blocks) where s.kind == .sleep && s.segmentID == nil {
            for t in trips where s.end <= t.departure {
                #expect(s.end <= t.departure.addingTimeInterval(-3 * 3600), "sleep ending \(s.end) is too close to a departure")
            }
        }
    }

    @Test("One main sleep on each full local night at a stop", arguments: cases)
    func oneNightOneSleep(_ name: String) {
        let (trips, _, ps) = Self.run(name)
        // Join a sleep that was cut at a hand-off.
        var sleeps: [TimeSpan] = []
        for s in ps.flatMap(\.blocks).filter({ $0.kind == .sleep && $0.segmentID == nil }).sorted(by: { $0.start < $1.start }) {
            if let last = sleeps.last, abs(last.end.timeIntervalSince(s.start)) < 1 { sleeps[sleeps.count - 1] = TimeSpan(last.start, s.end) } else { sleeps.append(s.span) }
        }
        let track = Track(trips: trips, prefs: .demo, params: .current)
        var checked = 0
        defer { #expect(checked >= 3, "only \(checked) nights were checked") }
        for (j, stop) in track.stops.enumerated() {
            let zone = stop.zoneID
            let from = stop.arrival.addingTimeInterval(3600)
            let to = stop.nextDeparture.map { $0.addingTimeInterval(-3 * 3600) } ?? ps.last!.horizon.end
            var day = Zone.startOfLocalDay(stop.arrival, zone)
            while day < to {
                let (y, m, d) = Zone.localDay(day, zone)
                let evening = Zone.instant(year: y, month: m, day: d, minutesSinceMidnight: 20 * 60, zoneID: zone)
                let morning = Zone.instant(year: y, month: m, day: d, minutesSinceMidnight: 30 * 60, zoneID: zone)
                if evening >= from && morning <= to && evening >= ps[0].horizon.start && morning <= ps.last!.horizon.end {
                    let core = TimeSpan(evening.addingTimeInterval(3 * 3600), evening.addingTimeInterval(7 * 3600))
                    let n = sleeps.filter { $0.overlaps(core) }.count
                    checked += 1
                    #expect(n == 1, "stop \(j) (\(zone)): \(n) main sleeps on the night of \(local(evening, zone))")
                }
                day = Zone.startOfLocalDay(day, zone, addingDays: 1)
            }
        }
    }

    // MARK: Saved plans

    @Test("A saved plan without the new keys still decodes")
    func decodesOldPlan() throws {
        let p = plan(Fixtures.namibiaSingapore)
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .secondsSince1970
        var obj = try JSONSerialization.jsonObject(with: enc.encode(p)) as! [String: Any]
        for key in ["previousTripID", "previousTripTitle", "nextTripID", "nextTripTitle", "startMisalignmentHours"] { obj[key] = nil }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .secondsSince1970
        let back = try dec.decode(Plan.self, from: JSONSerialization.data(withJSONObject: obj))
        #expect(back == p)
        #expect(back.previousTripID == nil && back.nextTripID == nil && back.startMisalignmentHours == nil)
    }
}
