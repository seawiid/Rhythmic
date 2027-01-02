import Foundation
import Testing
@testable import RhythmicCore

/// Phase 6.1 (rules-2026.12.8): the sleep block says what to do if you're awake inside a
/// wrong-direction light window. Engineering checks, not clinical validation.
@Suite("Reachable targets")
struct ReachableTargetsTests {
    static let westward = "If you wake before "
    static let eastward = "If you're still awake, keep the lights low until "

    /// The first HH:MM in `note`, as an instant matching that local clock time inside (or at an end of) `span`.
    static func noteTime(_ note: String, in span: TimeSpan, zone: String) -> Date? {
        guard let r = note.range(of: #"\d{2}:\d{2}"#, options: .regularExpression) else { return nil }
        let wanted = String(note[r])
        return stride(from: span.start.timeIntervalSince1970, through: span.end.timeIntervalSince1970, by: 60)
            .map { Date(timeIntervalSince1970: $0) }
            .first { Builder.hhmm($0, zone) == wanted }
    }

    /// Ground sleeps with a note, over every plan of a chain.
    static func noted(_ plans: [Plan]) -> [PlanBlock] {
        plans.flatMap(\.blocks).filter { $0.kind == .sleep && $0.extraNote != nil }
    }

    @Test("Westward: every Entebbe night that overlaps a reduce window names a time inside it", arguments: GoldenTests.profiles.indices)
    func westwardNote(_ i: Int) throws {
        let prefs = GoldenTests.profiles[i].1
        let chain = TestTripsData.chainC
        let builder = Builder(trips: chain, prefs: prefs, params: .current)
        let reduce = builder.mergeSpans(builder.lightWindows().filter { $0.kind == .reduceLight }.map(\.span))
        let entebbe = builder.makeBlocks().filter {
            $0.kind == .sleep && $0.segmentID == nil && $0.start >= chain[0].arrival && $0.end <= chain[1].departure
        }
        let overlapping = entebbe.filter { s in reduce.contains { ($0.intersection(s.span)?.duration ?? 0) >= 30 * 60 } }
        #expect(!overlapping.isEmpty)
        for s in overlapping {
            let note = try #require(s.extraNote)
            #expect(note.hasPrefix(Self.westward))
            #expect(Self.noteTime(note, in: s.span, zone: s.zoneID) != nil, "\(note) is outside \(s.span)")
        }
        // The note survives the cut into one plan per trip.
        #expect(Self.noted(plans(chain, prefs)).contains { $0.start >= chain[0].arrival && $0.end <= chain[1].departure })
    }

    @Test("Eastward: the note says to keep the lights low", arguments: GoldenTests.profiles.indices)
    func eastwardNote(_ i: Int) {
        // The uncut blocks: a plan's last night is clipped at its horizon, and the time can fall after that.
        let notes = Builder(trips: [TestTripsData.b], prefs: GoldenTests.profiles[i].1, params: .current)
            .makeBlocks().filter { $0.kind == .sleep && $0.extraNote != nil }
        #expect(!notes.isEmpty)
        for s in notes {
            let note = s.extraNote ?? ""
            #expect(note.hasPrefix(Self.eastward))
            #expect(Self.noteTime(note, in: s.span, zone: s.zoneID) != nil, "\(note) is outside \(s.span)")
        }
    }

    @Test("No note on flight sleep, without a shift, or at a stop under 2 days", arguments: GoldenTests.profiles.indices)
    func noNoteWhereWrong(_ i: Int) {
        let prefs = GoldenTests.profiles[i].1
        var all = Scenarios.all.map { plan($0.1, prefs) }
        for chain in [TestTripsData.chainA, TestTripsData.chainC, TestTripsData.chainD] { all += plans(chain, prefs) }
        for b in all.flatMap(\.blocks) where [Self.westward, Self.eastward].contains(where: { b.extraNote?.contains($0) == true }) {
            #expect(b.kind == .sleep && b.segmentID == nil)
        }

        // Out and back with no time change: nothing to protect.
        let still = Trip(id: "sin-hkg", segments: [seg("sin-hkg", "SIN", "HKG", dep: .init(2026, 12, 1, 9, 0), arr: .init(2026, 12, 1, 13, 0))])
        let flat = plan(still, prefs)
        #expect(flat.strategy.direction == .none)
        #expect(Self.noted([flat]).isEmpty)

        // Under 2 days at the destination: light is optional only.
        let out = Trip(id: "out", segments: [seg("out", "SIN", "LHR", dep: .init(2026, 12, 1, 23, 25), arr: .init(2026, 12, 2, 5, 55))])
        let back = Trip(id: "back", segments: [seg("back", "LHR", "SIN", dep: .init(2026, 12, 3, 11, 0), arr: .init(2026, 12, 4, 7, 55))])
        let track = Track(trips: [out, back], prefs: prefs, params: .current)
        #expect(track.stops[0].isShort)
        let stopNights = plans([out, back], prefs).flatMap(\.blocks).filter {
            $0.kind == .sleep && $0.segmentID == nil && $0.start >= out.arrival && $0.end <= back.departure
        }
        #expect(!stopNights.isEmpty)
        #expect(stopNights.allSatisfy { $0.extraNote == nil })
    }

    @Test("The Now card drops the note once its time has passed", arguments: GoldenTests.profiles.indices)
    func noteExpires(_ i: Int) throws {
        let notes = Self.noted(plans(TestTripsData.chainC, GoldenTests.profiles[i].1))
        #expect(!notes.isEmpty)
        for b in notes {
            let until = try #require(b.extraNoteUntil)
            #expect(b.extraNote(at: until.addingTimeInterval(-60)) == b.extraNote)
            #expect(b.extraNote(at: until) == nil)
        }
    }

    @Test("A plan saved without the note still decodes")
    func oldPlansDecode() throws {
        let p = plan(TestTripsData.b)
        #expect(!Self.noted([p]).isEmpty)
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as? [String: Any])
        let blocks = try #require(json["blocks"] as? [[String: Any]])
        json["blocks"] = blocks.map { b in b.filter { !$0.key.hasPrefix("extraNote") } }
        let old = try JSONDecoder().decode(Plan.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.blocks.count == p.blocks.count)
        #expect(old.blocks.allSatisfy { $0.extraNote == nil })
    }
}
