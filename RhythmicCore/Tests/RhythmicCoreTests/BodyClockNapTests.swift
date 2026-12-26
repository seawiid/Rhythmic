import Foundation
import Testing
@testable import RhythmicCore

/// Phase 8 (rules-2026.12.11): N1's third trigger. A nap window the day after a night the plan starts
/// past the middle of the body night, and the short-night fraction raised from 10% to 30%.
/// Engineering checks against the engine's own estimate, not clinical validation.
@Suite("Naps from the body clock")
struct BodyClockNapTests {
    static let bodyText = "The plan kept you up past the middle of your body clock's night"
    static let shortText = "Your last sleep was about "
    static let longText = "A short nap of 20–30 min, any time in this window"
    static let chains = [TestTripsData.chainA, TestTripsData.chainC, TestTripsData.chainD]

    static func naps(_ blocks: [PlanBlock]) -> [PlanBlock] { blocks.filter { $0.kind == .nap && $0.ruleIDs == ["N1"] } }
    static func builder(_ trips: [Trip], _ prefs: Preferences) -> Builder {
        Builder(trips: trips, prefs: prefs, params: .current)
    }
    static func sleeps(_ b: Builder) -> [TimeSpan] {
        b.makeBlocks().filter { $0.kind == .sleep }.map(\.span).sorted { $0.start < $1.start }
    }
    /// The sleep a window's day follows: the last one that ends before the window opens.
    static func previousSleep(_ window: PlanBlock, _ sleeps: [TimeSpan]) -> TimeSpan? {
        sleeps.last { $0.end <= window.start }
    }

    /// The trigger, written out again from the rule rather than read off the engine: for each body night,
    /// that night's sleep is the first one starting at or after it and before the next body night; it
    /// counts if it starts later than halfway through the body night.
    @Test("The trigger matches its definition on every chain", arguments: GoldenTests.profiles.indices)
    func definition(_ i: Int) {
        let prefs = GoldenTests.profiles[i].1, L = prefs.sleepHours
        for chain in Self.chains {
            let b = Self.builder(chain, prefs)
            let all = Self.sleeps(b)
            let nights = b.bodyNights(extendedEarly: 0, late: 0)
            var expected: Set<Date> = []
            for (n, night) in nights.enumerated() where b.horizon.contains(night.start) {
                let cap = n + 1 < nights.count ? nights[n + 1].start : night.start.adding(hours: 24)
                guard let s = all.first(where: { $0.start >= night.start }), s.start < cap else { continue }
                if s.start > night.start.adding(hours: L / 2) { expected.insert(s.start) }
            }
            #expect(b.sleepsStartedPastBodyMidnight(all) == expected, "\(chain[0].id)")
        }
    }

    /// A body night the plan schedules no sleep in must not reach forward to a sleep days later.
    @Test("A sleep nowhere near a body night never counts", arguments: GoldenTests.profiles.indices)
    func farSleepNeverCounts(_ i: Int) {
        let prefs = GoldenTests.profiles[i].1
        let b = Self.builder(TestTripsData.chainC, prefs)
        let far = Date(timeIntervalSince1970: 1_900_000_000)   // 2030, long past the chain
        #expect(b.sleepsStartedPastBodyMidnight([TimeSpan(far, far.adding(hours: prefs.sleepHours))]).isEmpty)
        // And a sleep that starts exactly when its body night does is never late.
        let nights = b.bodyNights(extendedEarly: 0, late: 0).filter { b.horizon.contains($0.start) }
        let onTime = nights.map { TimeSpan($0.start, $0.start.adding(hours: prefs.sleepHours)) }
        #expect(b.sleepsStartedPastBodyMidnight(onTime).isEmpty)
    }

    @Test("Every body-clock window follows a night the plan starts late", arguments: GoldenTests.profiles.indices)
    func windowsFollowALateStart(_ i: Int) throws {
        let prefs = GoldenTests.profiles[i].1
        for chain in Self.chains {
            let b = Self.builder(chain, prefs)
            let all = Self.sleeps(b)
            let late = b.sleepsStartedPastBodyMidnight(all)
            for window in Self.naps(plans(chain, prefs).flatMap(\.blocks)) where window.detail.hasPrefix(Self.bodyText) {
                let previous = try #require(Self.previousSleep(window, all), "\(chain[0].id) \(window.start)")
                #expect(late.contains(previous.start), "\(chain[0].id) \(window.start)")
                #expect(window.isOptional)
                #expect(window.span.duration <= RuleParameters.current.napWindowMaxHours * 3600)
            }
        }
    }

    /// One window never carries two explanations, and the order is fixed: a long day reads as a long day,
    /// then a short night, then the body clock.
    @Test("One wording per window, in a fixed order", arguments: GoldenTests.profiles.indices)
    func wording(_ i: Int) throws {
        let prefs = GoldenTests.profiles[i].1, L = prefs.sleepHours, p = RuleParameters.current
        for chain in Self.chains {
            let b = Self.builder(chain, prefs)
            let all = Self.sleeps(b)
            let late = b.sleepsStartedPastBodyMidnight(all)
            for window in Self.naps(plans(chain, prefs).flatMap(\.blocks)) {
                let texts = [Self.longText, Self.shortText, Self.bodyText].filter { window.detail.hasPrefix($0) }
                #expect(texts.count == 1, "\(chain[0].id) \(window.start): \(window.detail)")
                let previous = try #require(Self.previousSleep(window, all))
                let next = try #require(all.first { $0.start >= window.end })
                let longDay = next.start.timeIntervalSince(previous.end)
                    >= max(p.napAwakeThresholdHours, 24 - L + p.napExtraAwakeHours) * 3600
                let deficit = max(L * p.shortNightDeficitFraction, p.shortNightMinDeficitHours)
                let shortNight = previous.duration <= (L - deficit) * 3600 + 1
                if longDay { #expect(window.detail.hasPrefix(Self.longText)) }
                else if shortNight { #expect(window.detail.hasPrefix(Self.shortText)) }
                else { #expect(window.detail.hasPrefix(Self.bodyText)) }
                // Whatever the wording, something has to have triggered it.
                #expect(longDay || shortNight || late.contains(previous.start))
            }
        }
    }

    /// rules-2026.12.11 raised the fraction to 30%: a night only 10% short no longer reads as short.
    @Test("A short-night window needs a night 30% short", arguments: GoldenTests.profiles.indices)
    func thirtyPercent(_ i: Int) throws {
        let prefs = GoldenTests.profiles[i].1, L = prefs.sleepHours
        #expect(RuleParameters.current.shortNightDeficitFraction == 0.30)
        for chain in Self.chains {
            let all = Self.sleeps(Self.builder(chain, prefs))
            for window in Self.naps(plans(chain, prefs).flatMap(\.blocks)) where window.detail.hasPrefix(Self.shortText) {
                let previous = try #require(Self.previousSleep(window, all))
                let lost = L - previous.duration / 3600
                let needed = max(L * RuleParameters.current.shortNightDeficitFraction,
                                 RuleParameters.current.shortNightMinDeficitHours)
                #expect(lost >= needed - 0.001, "\(chain[0].id): lost \(lost) h of \(L) h, needed \(needed)")
            }
        }
    }

    /// The days trip C fires on, recorded. 11 Dec is the Entebbe arrival night the first field check
    /// raised; 16 Dec is two nights after landing home, still going to bed past the body-night midpoint.
    /// 17 Dec joined when plans grew to 3 days after landing.
    @Test("Trip C fires on the arrival night for every profile", arguments: GoldenTests.profiles.indices)
    func tripC(_ i: Int) {
        let (name, prefs) = GoldenTests.profiles[i]
        let days = Self.naps(plans(TestTripsData.chainC, prefs).flatMap(\.blocks))
            .filter { $0.detail.hasPrefix(Self.bodyText) }
            .map { String(local($0.start, $0.zoneID).prefix(10)) }
        // 23:30–05:30 adds 14 Dec, where the other profiles read that day as a long day or a short night.
        let expected = name == "23:30-05:30"
            ? ["2026-12-11", "2026-12-14", "2026-12-16", "2026-12-17"] : ["2026-12-11", "2026-12-16", "2026-12-17"]
        #expect(days == expected, "\(name)")
    }
}
