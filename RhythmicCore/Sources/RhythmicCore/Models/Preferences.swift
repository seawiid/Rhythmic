import Foundation

public enum CaffeineHabit: String, Codable, Sendable, CaseIterable {
    /// Doesn't use caffeine: the plan never suggests starting.
    case none
    /// Usually has some caffeine.
    case regular
}

public enum PreTravelShift: String, Codable, Sendable, CaseIterable {
    case off
    /// 30 min/day for the preparation days (1 h by the night before the flight).
    case gentle
    /// 60 min/day, but the total is capped at 1 h (rest first, rules-2026.11.3), so both nights move 1 h.
    case standard

    public var minutesPerDay: Double {
        switch self { case .off: 0; case .gentle: 30; case .standard: 60 }
    }
}

/// User inputs that personalise the *initial* plan. No logging, no check-ins.
/// Saved data from older versions may still hold `homeZoneID` / `showHomeTime`; decoding ignores them.
public struct Preferences: Codable, Hashable, Sendable {
    public var bedtime: ClockTime
    public var wakeTime: ClockTime
    public var caffeine: CaffeineHabit
    public var caffeineSensitive: Bool
    public var preTravelShift: PreTravelShift
    /// Opt-in melatonin timing advice (rule M1). Off by default; the plan is then exactly what it was without it.
    public var usesMelatonin: Bool
    /// Test setting (rule M3): an afternoon dose on days the body clock is moving earlier. Only counts while
    /// `usesMelatonin` is on.
    public var melatoninAfternoonDose: Bool

    public init(bedtime: ClockTime, wakeTime: ClockTime,
                caffeine: CaffeineHabit = .regular,
                caffeineSensitive: Bool = false, preTravelShift: PreTravelShift = .gentle,
                usesMelatonin: Bool = false, melatoninAfternoonDose: Bool = false) {
        self.bedtime = bedtime; self.wakeTime = wakeTime
        self.caffeine = caffeine; self.caffeineSensitive = caffeineSensitive
        self.preTravelShift = preTravelShift
        self.usesMelatonin = usesMelatonin; self.melatoninAfternoonDose = melatoninAfternoonDose
    }

    private enum CodingKeys: String, CodingKey {
        case bedtime, wakeTime, caffeine, caffeineSensitive, preTravelShift, usesMelatonin, melatoninAfternoonDose
    }

    /// Saved data from older versions has no melatonin keys: they decode as off. Unknown old keys are ignored.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        bedtime = try c.decode(ClockTime.self, forKey: .bedtime)
        wakeTime = try c.decode(ClockTime.self, forKey: .wakeTime)
        caffeine = try c.decode(CaffeineHabit.self, forKey: .caffeine)
        caffeineSensitive = try c.decode(Bool.self, forKey: .caffeineSensitive)
        preTravelShift = try c.decode(PreTravelShift.self, forKey: .preTravelShift)
        usesMelatonin = try c.decodeIfPresent(Bool.self, forKey: .usesMelatonin) ?? false
        melatoninAfternoonDose = try c.decodeIfPresent(Bool.self, forKey: .melatoninAfternoonDose) ?? false
    }

    /// Habitual sleep opportunity in hours (handles bedtimes after midnight).
    public var sleepHours: Double {
        let m = (wakeTime.minutesSinceMidnight - bedtime.minutesSinceMidnight + 1440) % 1440
        return Double(m == 0 ? 1440 : m) / 60
    }

    /// Demo profile from the product brief — NOT a default for other users.
    public static let demo = Preferences(
        bedtime: ClockTime(22, 0), wakeTime: ClockTime(5, 0),
        caffeine: .regular, caffeineSensitive: false,
        preTravelShift: .gentle)
}
