import Foundation
import Testing
@testable import RhythmicCore

/// Phase 6B (rules-2026.12.9): a nap window after a night the plan schedules short (N1), and why the
/// first evening light blocks of a westward stop are there (L1). Engineering checks, not clinical validation.
@Suite("Short nights and evening light")
struct ShortNightTests {
    static let shortText = "Your last sleep was about "
    static let sleepyText = "Feeling sleepy around now is normal"
    static let bodyText = "The plan kept you up past the middle of your body clock's night"
    static let chains = [TestTripsData.chainA, TestTripsData.chainC, TestTripsData.chainD]
    static let params = RuleParameters.current

    static func deficit(_ L: Double) -> Double { max(L * params.shortNightDeficitFraction, params.shortNightMinDeficitHours) }
    static func builder(_ trips: [Trip], _ prefs: Preferences, _ params: RuleParameters = .current) -> Builder {
        Builder(trips: trips, prefs: prefs, params: params)
    }
    static func isShort(_ night: TimeSpan, _ L: Double) -> Bool { night.duration <= (L - deficit(L)) * 3600 + 1 }
    static func naps(_ blocks: [PlanBlock]) -> [PlanBlock] { blocks.filter { $0.kind == .nap && $0.ruleIDs == ["N1"] } }
    static func hasLine(_ b: PlanBlock) -> Bool { b.extraNote?.contains(sleepyText) == true }

    // MARK: Nap windows

    @Test("A short night that isn't followed by a long day gets a nap window wherever one fits", arguments: GoldenTests.profiles.indices)
    func shortNightGetsWindow(_ i: Int) {
        let prefs = GoldenTests.profiles[i].1, L = prefs.sleepHours, p = Self.params
        for chain in Self.chains {
            let b = Self.builder(chain, prefs)
            let blocks = b.makeBlocks()
            let sleeps = blocks.filter { $0.kind == .sleep }.map(\.span).sorted { $0.start < $1.start }
            // What a window must stay clear of: flight logistics, prioritise light, and rests ± 2 h.
            var blocked = blocks.filter { $0.kind == .prioritizeLight }.map(\.span)
            blocked += blocks.filter { $0.kind == .nap && $0.ruleIDs != ["N1"] }.map { TimeSpan($0.start.adding(hours: -2), $0.end.adding(hours: 2)) }
            for s in b.trip.segments {
                blocked.append(TimeSpan(s.departure.adding(hours: -p.airportBufferHours), s.departure.adding(minutes: p.flightSettleMinutes)))
                blocked.append(TimeSpan(s.arrival.adding(minutes: -p.flightDescentMinutes), s.arrival.adding(hours: p.arrivalBufferHours)))
            }
            for (a, next) in zip(sleeps, sleeps.dropFirst()) {
                let longDay = next.start.timeIntervalSince(a.end) >= max(p.napAwakeThresholdHours, 24 - L + p.napExtraAwakeHours) * 3600
                guard Self.isShort(a, L), !longDay else { continue }
                let allowed = TimeSpan(a.end.adding(hours: 6), next.start.adding(hours: -p.napMinGapBeforeSleepHours))
                let fits = !allowed.isEmpty && allowed.subtracting(blocked).contains { $0.duration >= 30 * 60 }
                let window = Self.naps(blocks).first { $0.start >= a.end && $0.end <= next.start }
                #expect((window != nil) == fits, "\(chain[0].id): short night ending \(a.end)")
                if let window { #expect(window.detail.hasPrefix(Self.shortText)) }
            }
        }
    }

    /// Trip C lands in Entebbe at 23:55, so the arrival night is cut at its start. At the rules-2026.12.11
    /// threshold of 30% no profile loses enough sleep for the short-night trigger, and the day after is
    /// covered by the body-clock trigger instead: bed that night is well past the middle of the body night,
    /// because the body clock is still on Singapore time. This is the case the first field check raised.
    @Test("Trip C: every profile gets a window the day after the arrival night, from the body clock",
          arguments: GoldenTests.profiles.indices)
    func arrivalNight(_ i: Int) throws {
        let prefs = GoldenTests.profiles[i].1
        let chain = TestTripsData.chainC
        let night = try #require(Self.builder(chain, prefs).makeBlocks().first { $0.kind == .sleep && $0.ruleIDs.contains("Z4") })
        #expect(!Self.isShort(night.span, prefs.sleepHours), "no profile is 30% short on the arrival night")
        let window = try #require(Self.naps(plans(chain, prefs).flatMap(\.blocks))
            .first { local($0.start, $0.zoneID).hasPrefix("2026-12-11") })
        #expect(window.zoneID == "Africa/Kampala")
        #expect(window.detail.hasPrefix(Self.bodyText))
        #expect(window.isOptional)
    }

    @Test("The threshold: exactly short enough gets a window, one minute less doesn't", arguments: GoldenTests.profiles.indices)
    func boundary(_ i: Int) {
        let prefs = GoldenTests.profiles[i].1, L = prefs.sleepHours
        let b = Self.builder(TestTripsData.chainC, prefs)
        // Synthetic nights well away from any flight, each followed by an ordinary 24 − L waking day.
        func windows(night hours: Double) -> Int {
            let start = Date(timeIntervalSince1970: 1_900_000_000)
            let first = TimeSpan(start, start.adding(hours: hours))
            let next = first.end.adding(hours: 24 - L)
            return b.napWindows(sleeps: [first, TimeSpan(next, next.adding(hours: L))], avoid: []).count
        }
        #expect(windows(night: L) == 0)
        #expect(windows(night: L - Self.deficit(L)) == 1)
        #expect(windows(night: L - Self.deficit(L) + 1.0 / 60) == 0)
    }

    @Test("Nap windows add no reminders", arguments: GoldenTests.profiles.indices)
    func neverNotified(_ i: Int) {
        let prefs = GoldenTests.profiles[i].1
        var all = Scenarios.all.map { plan($0.1, prefs) }
        for chain in Self.chains { all += plans(chain, prefs) }
        for p in all {
            var without = p
            without.blocks.removeAll { $0.kind == .nap && $0.ruleIDs == ["N1"] }
            #expect(NotificationPlanner().transitions(for: p) == NotificationPlanner().transitions(for: without))
        }
    }

    // MARK: Evening light

    /// The evening light blocks of each stop, grouped by the bedtime they lead up to.
    static func evenings(_ b: Builder, _ blocks: [PlanBlock]) -> [Int: [(bed: Date, blocks: [PlanBlock])]] {
        let beds = blocks.filter { $0.kind == .sleep && $0.segmentID == nil }.map(\.start).sorted()
        var out: [Int: [(bed: Date, blocks: [PlanBlock])]] = [:]
        for x in blocks.filter({ $0.kind == .prioritizeLight && $0.segmentID == nil }).sorted(by: { $0.start < $1.start }) {
            guard let stop = b.track.stops.last(where: { $0.arrival <= x.start }),
                  let bed = beds.first(where: { $0 > x.start }), bed.timeIntervalSince(x.end) <= 6 * 3600 else { continue }
            if out[stop.tripIndex]?.last?.bed == bed { out[stop.tripIndex]![out[stop.tripIndex]!.count - 1].blocks.append(x) }
            else { out[stop.tripIndex, default: []].append((bed, [x])) }
        }
        return out
    }

    /// A westward out-and-back with under 2 days at the destination.
    static let shortStay = [
        Trip(id: "out", segments: [seg("out", "SIN", "LHR", dep: .init(2026, 12, 1, 23, 25), arr: .init(2026, 12, 2, 5, 55))]),
        Trip(id: "back", segments: [seg("back", "LHR", "SIN", dep: .init(2026, 12, 3, 11, 0), arr: .init(2026, 12, 4, 7, 55))]),
    ]

    @Test("At most 2 evenings a stop carry the line, only on westward stops of 2 days or more", arguments: GoldenTests.profiles.indices)
    func lineLimits(_ i: Int) {
        let prefs = GoldenTests.profiles[i].1
        for chain in Self.chains + [Self.shortStay] + Scenarios.all.map({ [$0.1] }) {
            let b = Self.builder(chain, prefs)
            let blocks = b.makeBlocks()
            let byStop = Self.evenings(b, blocks)
            for (k, evenings) in byStop {
                let stop = b.track.stops[k]
                let lined = evenings.filter { $0.blocks.contains(where: Self.hasLine) }
                #expect(lined.count <= Self.params.bodyNightLightExplainBlocks)
                if !lined.isEmpty { #expect(stop.sign < 0 && !stop.isShort) }
            }
            // Nothing but those evening blocks carries it.
            let inEvenings = byStop.values.flatMap { $0 }.flatMap(\.blocks).filter(Self.hasLine).count
            #expect(blocks.filter(Self.hasLine).count == inEvenings)
        }
    }

    @Test("Trip C Entebbe: the first evening light block carries the line, where there is one", arguments: GoldenTests.profiles.indices)
    func firstEvening(_ i: Int) throws {
        let prefs = GoldenTests.profiles[i].1
        let chain = TestTripsData.chainC
        let b = Self.builder(chain, prefs)
        guard let first = Self.evenings(b, b.makeBlocks())[0]?.first else { return }   // 21:30–07:30 has none
        // Only the pieces inside the estimated body night carry it: an evening run can start before the
        // body night does (a daylight sliver before sunset), where "your body clock still thinks it's the
        // middle of the night" would not yet be true. The pieces are joined into one slot below.
        #expect(first.blocks.contains(where: Self.hasLine))
        // It survives the joining of light pieces and the cut into one plan per trip.
        #expect(plans(chain, prefs).flatMap(\.blocks).contains { $0.span.overlaps(first.blocks[0].span) && Self.hasLine($0) })
    }

    @Test("Extra lines are joined with a blank line, never overwritten")
    func appending() {
        #expect(Builder.appending(nil, "b") == "b")
        #expect(Builder.appending("a", "b") == "a\n\nb")
    }
}
