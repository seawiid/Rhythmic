import Foundation
import Testing
@testable import RhythmicCore

/// Phase 5 (rules-2026.12.6): optional melatonin. Engineering checks of the timing rules M1 and M3,
/// not clinical validation.
@Suite("Melatonin")
struct MelatoninTests {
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
}
