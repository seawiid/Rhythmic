import Foundation
import Testing
@testable import RhythmicCore

/// Golden regression: every single-trip plan must stay block-for-block the same across the
/// back-to-back refactor (rules-2026.12.3 → 12.4). Ignores plan/block ids and the rule version.
/// Record with `GOLDEN_RECORD=1 swift test --filter Golden`.
@Suite("Golden single-trip plans")
struct GoldenTests {
    static let profiles: [(String, Preferences)] = {
        func p(_ b: ClockTime, _ w: ClockTime, _ s: PreTravelShift = .gentle) -> Preferences {
            Preferences(bedtime: b, wakeTime: w, preTravelShift: s)
        }
        return [
            ("22:00-05:00", p(ClockTime(22), ClockTime(5))),
            ("00:30-08:00", p(ClockTime(0, 30), ClockTime(8))),
            ("21:00-05:30", p(ClockTime(21), ClockTime(5, 30))),
            ("23:30-05:30", p(ClockTime(23, 30), ClockTime(5, 30))),
            ("21:30-07:30", p(ClockTime(21, 30), ClockTime(7, 30))),
            ("22:00-05:00 off", p(ClockTime(22), ClockTime(5), .off)),
            ("22:00-05:00 standard", p(ClockTime(22), ClockTime(5), .standard)),
        ]
    }()

    static var trips: [(String, Trip, Preferences?)] {
        var out: [(String, Trip, Preferences?)] = []
        var seen = Set<String>()
        for (name, t, p) in Scenarios.all {
            out.append((name, t, p))
            if seen.insert(t.id).inserted { out.append((name + "/profiles", t, nil)) }
        }
        out.append(("A1", TestTripsData.a1, nil))
        out.append(("A2", TestTripsData.a2, nil))
        out.append(("A3-4", TestTripsData.a3, nil))
        out.append(("B", TestTripsData.b, nil))
        return out
    }

    static func iso(_ d: Date) -> String { ISO8601DateFormatter().string(from: d) }

    // `PlanBlock.extraNote` (rules-2026.12.8 and later) is deliberately not described here, so the recorded
    // blocks stay comparable. It is covered by ReachableTargetsTests.
    static func describe(_ p: Plan) -> [String] {
        var lines = ["horizon \(iso(p.horizon.start)) \(iso(p.horizon.end))",
                     "strategy \(p.strategy.zoneDifferenceHours) \(p.strategy.direction.rawValue) \(p.strategy.shiftHours) \(p.strategy.estimatedResidualAtEndHours)"]
        lines += p.warnings.map { "warn \($0.severity.rawValue) \($0.message)" }
        lines += p.blocks.map {
            "\($0.kind.rawValue) \(iso($0.start)) \(iso($0.end)) | \($0.title) | \($0.detail) | opt=\($0.isOptional) | \($0.ruleIDs.joined(separator: ",")) | \($0.zoneID) | \($0.segmentID ?? "-") | \($0.recommendedMinutes.map { "\($0.lowerBound)-\($0.upperBound)" } ?? "-")"
        }
        return lines
    }

    static func snapshot() -> [String: [String]] {
        var out: [String: [String]] = [:]
        for (name, trip, own) in trips {
            let runs: [(String, Preferences)] = own.map { [("own", $0)] } ?? profiles
            for (pn, prefs) in runs {
                out["\(name) · \(pn)"] = describe(plan(trip, prefs))
            }
        }
        return out
    }

    static let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Golden/single-trip-plans.json")

    /// "Caffeine OK" lines that differ only by ending exactly 1 h before one of the added nap windows (K2).
    static func cutForNaps(removed: [String], added: [String], naps: [String]) -> (removed: Set<String>, added: Set<String>) {
        let f = ISO8601DateFormatter()
        let ends = Set(naps.compactMap { f.date(from: $0.components(separatedBy: " ")[1]) }.map { iso($0.addingTimeInterval(-3600)) })
        var out: (removed: Set<String>, added: Set<String>) = ([], [])
        for new in added where new.hasPrefix("caffeineOK ") {
            var parts = new.components(separatedBy: " ")   // kind, start, end, rest of the line
            guard ends.contains(parts[2]) else { continue }
            let newEnd = parts[2]
            for old in removed where old.hasPrefix("caffeineOK ") && !out.removed.contains(old) {
                let was = old.components(separatedBy: " ")
                parts[2] = was[2]
                // Same start and text, and it used to end later.
                if parts.joined(separator: " ") == old && was[2] > newEnd {
                    out.removed.insert(old); out.added.insert(new)
                    break
                }
            }
        }
        // A nap can also split a Caffeine OK block in two: caffeine is fine again once the window ends (K2).
        // The same removed block explains both halves, so this pass doesn't skip one already matched above.
        let napEnds = Set(naps.compactMap { f.date(from: $0.components(separatedBy: " ")[2]) }.map { iso($0) })
        for new in added where new.hasPrefix("caffeineOK ") && !out.added.contains(new) {
            var parts = new.components(separatedBy: " ")
            guard napEnds.contains(parts[1]) else { continue }
            let newStart = parts[1]
            for old in removed where old.hasPrefix("caffeineOK ") {
                let was = old.components(separatedBy: " ")
                parts[1] = was[1]
                // Same end and text, and it used to start earlier.
                if parts.joined(separator: " ") == old && was[1] < newStart {
                    out.removed.insert(old); out.added.insert(new)
                    break
                }
            }
        }
        return out
    }

    @Test("A shortened Caffeine OK is only allowed when a new nap window explains it")
    func caffeineAllowanceIsTight() {
        let nap = "nap 2026-12-14T10:00:00Z 2026-12-14T11:00:00Z | Optional nap"
        func ok(_ end: String, start: String = "2026-12-14T01:00:00Z") -> String { "caffeineOK \(start) \(end) | Caffeine OK" }
        let was = ok("2026-12-14T10:00:00Z")
        func accepted(_ new: String, naps: [String]) -> Bool { !Self.cutForNaps(removed: [was], added: [new], naps: naps).added.isEmpty }
        #expect(accepted(ok("2026-12-14T09:00:00Z"), naps: [nap]))
        #expect(!accepted(ok("2026-12-14T09:00:00Z"), naps: []))
        #expect(!accepted(ok("2026-12-14T08:45:00Z"), naps: [nap]))
        #expect(!accepted(ok("2026-12-14T09:00:00Z", start: "2026-12-14T02:00:00Z"), naps: [nap]))
        // The second half: caffeine resumes at the nap's end, keeping the end and text of the block it
        // came from. Here the nap falls inside a Caffeine OK block that used to run 01:00–13:00.
        let split = ok("2026-12-14T13:00:00Z")
        func acceptedSplit(_ new: String, naps: [String]) -> Bool {
            !Self.cutForNaps(removed: [split], added: [new], naps: naps).added.isEmpty
        }
        #expect(acceptedSplit(ok("2026-12-14T13:00:00Z", start: "2026-12-14T11:00:00Z"), naps: [nap]))
        #expect(!acceptedSplit(ok("2026-12-14T13:00:00Z", start: "2026-12-14T11:00:00Z"), naps: []))
        #expect(!acceptedSplit(ok("2026-12-14T13:00:00Z", start: "2026-12-14T11:30:00Z"), naps: [nap]))
        #expect(!acceptedSplit(ok("2026-12-14T14:00:00Z", start: "2026-12-14T11:00:00Z"), naps: [nap]))
    }

    @Test("Single-trip plans match the recorded rules-2026.12.3 output")
    func matchesGolden() throws {
        let now = Self.snapshot()
        if ProcessInfo.processInfo.environment["GOLDEN_RECORD"] != nil {
            try FileManager.default.createDirectory(at: Self.file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let enc = JSONEncoder(); enc.outputFormatting = [.sortedKeys, .prettyPrinted]
            try enc.encode(now).write(to: Self.file)
            return
        }
        let golden = try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: Self.file))
        #expect(Set(golden.keys) == Set(now.keys))
        // The one allowed change in rules-2026.12.4: once the estimated body clock reaches local time, light
        // advice stops (it used to carry on to the end of the plan).
        // The one allowed change in rules-2026.12.9: an added nap window (rule N1) after a night the plan
        // schedules short, and with it (rule K2) a "Caffeine OK" block that now ends 1 h before that new
        // window starts. Any other difference is a regression.
        var diffs: [String] = []
        var settledLight: [String] = []
        var shortNightNaps: [String] = []
        var napCutCaffeine: [String] = []
        for (k, g) in golden.sorted(by: { $0.key < $1.key }) {
            guard let n = now[k], n != g else { continue }
            let removed = g.filter { !n.contains($0) }, added = n.filter { !g.contains($0) }
            let lightKinds = ["prioritizeLight ", "lightHelpful ", "reduceLight "]
            let removedLight = removed.filter { l in lightKinds.contains { l.hasPrefix($0) } }
            let addedNaps = added.filter { $0.hasPrefix("nap ") && $0.components(separatedBy: " | ").dropFirst(4).first == "N1" }
            let cut = Self.cutForNaps(removed: removed, added: added, naps: addedNaps)
            let unexpected = (removed.filter { !removedLight.contains($0) && !cut.removed.contains($0) }
                + added.filter { !$0.contains("| Wind down |") && !addedNaps.contains($0) && !cut.added.contains($0) })
            if unexpected.isEmpty {
                if !removedLight.isEmpty { settledLight.append("\(k): \(removedLight.count) light block(s) ended once the estimate reached local time") }
                if !addedNaps.isEmpty { shortNightNaps.append("\(k): \(addedNaps.count) nap window(s) added after a short night") }
                if !cut.added.isEmpty { napCutCaffeine.append("\(k): \(cut.added.count) Caffeine OK block(s) end 1 h before a new nap window") }
            }
            else { diffs.append("\(k): \(unexpected.prefix(3).joined(separator: "\n   "))") }
        }
        if !settledLight.isEmpty { print("Golden: allowed diffs (light windows after settling):\n" + settledLight.joined(separator: "\n")) }
        if !shortNightNaps.isEmpty { print("Golden: allowed diffs (nap windows after a short night):\n" + shortNightNaps.joined(separator: "\n")) }
        if !napCutCaffeine.isEmpty { print("Golden: allowed diffs (caffeine before a new nap window, K2):\n" + napCutCaffeine.joined(separator: "\n")) }
        print("Golden counts: \(shortNightNaps.count) plans gained a nap window, \(napCutCaffeine.count) of them with a shortened Caffeine OK")
        #expect(diffs.isEmpty, "\(diffs.count) plans changed:\n\(diffs.joined(separator: "\n"))")
    }
}
