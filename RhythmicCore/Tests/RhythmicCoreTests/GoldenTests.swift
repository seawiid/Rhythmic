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

    // `PlanBlock.nightLightNote` (rules-2026.12.8) is deliberately not described here, so the recorded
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
        // advice stops (it used to carry on to the end of the plan). Any other difference is a regression.
        var diffs: [String] = []
        var settledLight: [String] = []
        for (k, g) in golden.sorted(by: { $0.key < $1.key }) {
            guard let n = now[k], n != g else { continue }
            let removed = g.filter { !n.contains($0) }, added = n.filter { !g.contains($0) }
            let lightKinds = ["prioritizeLight ", "lightHelpful ", "reduceLight "]
            let removedLight = removed.filter { l in lightKinds.contains { l.hasPrefix($0) } }
            let unexpected = (removed.filter { !removedLight.contains($0) } + added.filter { !$0.contains("| Wind down |") })
            if unexpected.isEmpty { settledLight.append("\(k): \(removedLight.count) light block(s) ended once the estimate reached local time") }
            else { diffs.append("\(k): \(unexpected.prefix(3).joined(separator: "\n   "))") }
        }
        if !settledLight.isEmpty { print("Golden: allowed diffs (light windows after settling):\n" + settledLight.joined(separator: "\n")) }
        #expect(diffs.isEmpty, "\(diffs.count) plans changed:\n\(diffs.joined(separator: "\n"))")
    }
}
