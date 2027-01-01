import Foundation
import Testing
@testable import RhythmicCore

/// Phase 7 (rules-2026.12.10): a prioritise-light window also names the best 30–60 min inside it, and on
/// the ground what to do if the traveller can't get outside then. Both sit in `extraNote`, so the
/// golden snapshot (title and detail) is untouched. Engineering checks, not clinical validation.
@Suite("Light that fits a working day")
struct WorkingDayLightTests {
    static let marker = "Best 30–60 min:"
    static let fallback = "If you can't get outside then"
    static let params = RuleParameters.current

    /// Every plan the engine makes for these trips under one profile, with the chain's builder.
    static func everything(_ prefs: Preferences) -> [(label: String, builder: Builder, plans: [Plan])] {
        var out: [(String, Builder, [Plan])] = []
        for (name, trip, _) in Scenarios.all {
            out.append((name, Builder(trips: [trip], prefs: prefs, params: params), [plan(trip, prefs)]))
        }
        for chain in [TestTripsData.chainA, TestTripsData.chainC, TestTripsData.chainD] {
            out.append((chain[0].id, Builder(trips: chain, prefs: prefs, params: params), plans(chain, prefs)))
        }
        out.append(("b", Builder(trips: [TestTripsData.b], prefs: prefs, params: params), [plan(TestTripsData.b, prefs)]))
        return out
    }

    static func lightBlocks(_ ps: [Plan]) -> [PlanBlock] { ps.flatMap(\.blocks).filter { $0.kind == .prioritizeLight } }
    static func count(_ b: PlanBlock, _ text: String) -> Int { (b.extraNote ?? "").components(separatedBy: text).count - 1 }

    /// The named slice as minutes after midnight in the block's zone: (start, end).
    static func named(_ b: PlanBlock) -> (Int, Int)? {
        guard let note = b.extraNote, let r = note.range(of: marker + " ") else { return nil }
        let t = note[r.upperBound...].prefix(11)   // "07:40–08:40"
        let parts = t.split(separator: "–").map(String.init)
        guard parts.count == 2 else { return nil }
        func mins(_ s: String) -> Int? {
            let h = s.split(separator: ":").compactMap { Int($0) }
            return h.count == 2 ? h[0] * 60 + h[1] : nil
        }
        guard let a = mins(parts[0]), let z = mins(parts[1]) else { return nil }
        return (a, z)
    }
    static func minutesOfDay(_ d: Date, _ zone: String) -> Int {
        let p = Builder.hhmm(d, zone).split(separator: ":").compactMap { Int($0) }
        return p[0] * 60 + p[1]
    }
    /// Minutes from `from` forward to `to` on a 24 h clock.
    static func forward(_ from: Int, _ to: Int) -> Int { ((to - from) % 1440 + 1440) % 1440 }

    @Test("Every ground prioritise-light block of 40 min or more carries exactly one slice line", arguments: GoldenTests.profiles.indices)
    func oneLine(_ i: Int) {
        var seen = 0
        for (label, _, ps) in Self.everything(GoldenTests.profiles[i].1) {
            for b in Self.lightBlocks(ps) {
                // In flight nothing is named: see `noNotesInFlight`.
                let long = b.span.duration >= 40 * 60 && b.segmentID == nil
                #expect(Self.count(b, Self.marker) == (long ? 1 : 0), "\(label) \(b.title) \(b.start)")
                if long { seen += 1 }
            }
        }
        #expect(seen > 0)
    }

    @Test("The slice lies inside its block and is 30–60 min long", arguments: GoldenTests.profiles.indices)
    func insideBlock(_ i: Int) {
        for (label, _, ps) in Self.everything(GoldenTests.profiles[i].1) {
            for b in Self.lightBlocks(ps) {
                guard let (s, e) = Self.named(b) else { continue }
                let length = Self.forward(s, e)
                #expect(length >= 30 && length <= 60, "\(label) \(b.title): \(length) min")
                // Times are printed to the minute, so allow a minute either way at the block's edges.
                let offset = Self.forward(Self.minutesOfDay(b.start, b.zoneID), s)
                let blockMinutes = Int(b.span.duration / 60)
                #expect(offset <= blockMinutes - 29 && offset + length <= blockMinutes + 1, "\(label) \(b.title) at \(b.start)")
            }
        }
    }

    @Test("Advancing the slice starts 2 h after the low point, delaying 3 h before it (or is clipped to the block)", arguments: GoldenTests.profiles.indices)
    func position(_ i: Int) {
        let p = Self.params
        var atFullPosition = 0, delaying = 0, advancing = 0
        for (label, builder, ps) in Self.everything(GoldenTests.profiles[i].1) {
            // The unclipped slices, computed here from the low points rather than from the planner's own list.
            var slices: [(sign: Double, span: TimeSpan)] = []
            for t in builder.bodyClockLowPoints() {
                let (sign, gentle) = builder.track.lightState(at: t)
                guard sign != 0, !gentle else { continue }
                let start = t.adding(hours: sign > 0 ? p.bestLightAfterTminHours : -p.bestLightBeforeTminHours)
                slices.append((Double(sign), TimeSpan(start, start.adding(hours: p.bestLightSliceHours))))
            }
            #expect(p.bestLightAfterTminHours == 2 && p.bestLightBeforeTminHours == 3 && p.bestLightSliceHours == 1)
            for b in Self.lightBlocks(ps) {
                guard let (s, e) = Self.named(b) else { continue }
                let clipped = slices.compactMap { x in b.span.intersection(x.span).map { (x.sign, $0) } }.filter { $0.1.duration >= 30 * 60 }
                let want: [(Int, Int)]
                if clipped.isEmpty {
                    // No slice reaches this block: its first hour.
                    let end = min(b.end, b.start.adding(hours: p.bestLightSliceHours))
                    want = [(Self.minutesOfDay(b.start, b.zoneID), Self.minutesOfDay(end, b.zoneID))]
                } else {
                    want = clipped.map { (Self.minutesOfDay($0.1.start, b.zoneID), Self.minutesOfDay($0.1.end, b.zoneID)) }
                }
                #expect(want.contains { $0.0 == s && $0.1 == e }, "\(label) \(b.title) \(b.start): named \(s)–\(e), expected \(want)")
                // How often it is exactly a full hour at the full position.
                if let hit = clipped.first(where: { Self.minutesOfDay($0.1.start, b.zoneID) == s && Self.minutesOfDay($0.1.end, b.zoneID) == e }),
                   hit.1.duration == p.bestLightSliceHours * 3600 {
                    atFullPosition += 1
                    if hit.0 > 0 { advancing += 1 } else { delaying += 1 }
                }
            }
        }
        // The position is exercised in both directions, not only clipped.
        #expect(atFullPosition > 0 && advancing > 0 && delaying > 0)
    }

    @Test("In-flight light blocks get no indoor fallback; ground blocks do", arguments: GoldenTests.profiles.indices)
    func fallbackOnGround(_ i: Int) {
        var flights = 0, grounds = 0
        for (label, _, ps) in Self.everything(GoldenTests.profiles[i].1) {
            for b in Self.lightBlocks(ps) {
                if b.segmentID != nil {
                    flights += 1
                    // Nothing at all in flight: the timeline draws a block's times in the zone of the
                    // place last landed, while PlanBlock.zoneID switches to the destination at takeoff,
                    // so a clock time named here would contradict the slot it sits on.
                    #expect(Self.count(b, Self.fallback) == 0, "\(label) \(b.title) \(b.start)")
                    #expect(Self.count(b, Self.marker) == 0, "\(label) \(b.title) \(b.start)")
                    #expect(b.extraNote == nil, "\(label) \(b.title) \(b.start)")
                } else {
                    grounds += 1
                    #expect(Self.count(b, Self.fallback) == 1, "\(label) \(b.title) \(b.start)")
                }
            }
            // Only prioritise-light blocks carry either sentence.
            for b in ps.flatMap(\.blocks) where b.kind != .prioritizeLight {
                #expect(Self.count(b, Self.marker) == 0 && Self.count(b, Self.fallback) == 0)
            }
        }
        #expect(grounds > 0)
        _ = flights
    }

    /// Every extra line names a clock time, and the timeline draws in-flight blocks in a different zone
    /// (`clockZoneID(at:)`) from `PlanBlock.zoneID`. So no block on a flight may carry one, from any of
    /// rules-2026.12.8, .9 or .10. If that ever has to change, the note must be formatted in
    /// `trip.clockZoneID(at:)` or phrased as a duration, as the reminders in flight are.
    @Test("No block on a flight carries an extra line, whichever rule would add it", arguments: GoldenTests.profiles.indices)
    func noNotesInFlight(_ i: Int) {
        for (label, _, ps) in Self.everything(GoldenTests.profiles[i].1) {
            for b in ps.flatMap(\.blocks) where b.segmentID != nil {
                #expect(b.extraNote == nil, "\(label) \(b.kind.rawValue) \(b.title) \(b.start)")
            }
        }
    }

    @Test("A joined light slot (trip B, Wed 10 Feb) carries one slice line", arguments: GoldenTests.profiles.indices)
    func joined(_ i: Int) {
        let prefs = GoldenTests.profiles[i].1
        let p = plan(TestTripsData.b, prefs)
        let day = p.blocks.filter { $0.kind == .prioritizeLight && local($0.start, $0.zoneID).hasPrefix("2027-02-10") }
        for b in day { #expect(Self.count(b, Self.marker) <= 1 && Self.count(b, Self.fallback) <= (b.segmentID == nil ? 1 : 0)) }
        // Whatever a plan joined, no block anywhere carries two.
        for (_, _, ps) in Self.everything(prefs) {
            for b in Self.lightBlocks(ps) where b.title == "Get light" {
                #expect(Self.count(b, Self.marker) <= 1)
            }
        }
        // For the first profile that slot exists and is a joined "Get light" block (the join is what this guards).
        if i == 0 { #expect(day.contains { $0.title == "Get light" && Self.count($0, Self.marker) == 1 }) }
    }

    @Test("Trip C's home-coming daylight windows now name a slice of under an hour", arguments: GoldenTests.profiles.indices)
    func tripCHome(_ i: Int) throws {
        let prefs = GoldenTests.profiles[i].1
        let c2 = try #require(plans(TestTripsData.chainC, prefs).first { $0.tripID == "c2" })
        let home = c2.blocks.filter {
            $0.kind == .prioritizeLight && $0.zoneID == "Asia/Singapore" && $0.segmentID == nil && $0.title == "Get daylight"
        }
        for b in home {
            let (s, e) = try #require(Self.named(b), "\(b.start)")
            #expect(Self.forward(s, e) <= 60 && b.span.duration > 60 * 60)
            #expect(Self.count(b, Self.fallback) == 1)
        }
        // The plan asked for daylight on 15 and 16 Dec; those exist for the profiles that need them.
        if prefs.wakeTime == ClockTime(5), prefs.bedtime == ClockTime(22), prefs.preTravelShift == .gentle {
            #expect(home.count >= 2)
        }
    }

    @Test("The slice line leaves title and detail alone")
    func detailUntouched() {
        for b in Self.lightBlocks([plan(TestTripsData.b, .demo)]) {
            #expect(!b.detail.contains(Self.marker) && !b.detail.contains(Self.fallback))
            #expect(!b.title.contains(Self.marker))
        }
    }
}
