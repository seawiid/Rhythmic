import Foundation
@testable import RhythmicCore

/// Engineering-validation helpers. These tests check internal consistency and time maths —
/// they are NOT clinical validation, and fixture times are not expected "correct" schedules.

func seg(_ id: String, _ o: String, _ d: String, dep: LocalDateTime, arr: LocalDateTime) -> FlightSegment {
    let oz = Airports.lookup(o)!.zoneID, dz = Airports.lookup(d)!.zoneID
    return FlightSegment(id: id, origin: o, destination: d, originZoneID: oz, destinationZoneID: dz,
                         departure: dep.date(in: oz), arrival: arr.date(in: dz),
                         sources: [SourceRef(kind: .sample, externalID: id)])
}

func plan(_ trip: Trip, _ prefs: Preferences = .demo) -> Plan {
    guard case .plan(let p) = Planner().makePlan(trip: trip, preferences: prefs) else {
        fatalError("expected a plan for \(trip.title)")
    }
    return p
}

func local(_ d: Date, _ zone: String) -> String {
    let f = DateFormatter()
    f.timeZone = TimeZone(identifier: zone); f.locale = Locale(identifier: "en_GB"); f.dateFormat = "yyyy-MM-dd HH:mm"
    return f.string(from: d)
}

/// A spread of scenarios used by the invariant tests.
enum Scenarios {
    static let demoEast = (Fixtures.namibiaSingapore, Preferences.demo)
    static let west = (Fixtures.singaporeUganda, Fixtures.singaporeHomePrefs)

    /// Honolulu → Tokyo crosses the date line westbound (Tokyo is 19 h ahead = 5 h "behind, next day").
    static let dateLine: (Trip, Preferences) = {
        let p = Preferences.demo
        return (Trip(id: "hnl-nrt", segments: [seg("hnl-nrt", "HNL", "NRT", dep: .init(2026, 6, 10, 13, 0), arr: .init(2026, 6, 11, 17, 0))]), p)
    }()

    /// New York → London departing the day after US DST ends (prep nights span 1 Nov 2026 fall-back).
    static let dst: (Trip, Preferences) = {
        var p = Preferences.demo; p.preTravelShift = .standard
        return (Trip(id: "jfk-lhr", segments: [seg("jfk-lhr", "JFK", "LHR", dep: .init(2026, 11, 2, 19, 0), arr: .init(2026, 11, 3, 7, 0))]), p)
    }()

    /// London → Kathmandu (+5:45 fractional offset).
    static let fractional: (Trip, Preferences) = {
        let p = Preferences.demo
        return (Trip(id: "lhr-ktm", segments: [
            seg("lhr-del", "LHR", "DEL", dep: .init(2026, 11, 10, 21, 0), arr: .init(2026, 11, 11, 10, 30)),
            seg("del-ktm", "DEL", "KTM", dep: .init(2026, 11, 11, 13, 0), arr: .init(2026, 11, 11, 14, 45)),
        ]), p)
    }()

    /// Very large eastward change (New York → Singapore, Δ = +13 → treated as 11 h).
    static let large: (Trip, Preferences) = {
        var p = Preferences.demo; p.caffeineSensitive = true
        return (Trip(id: "jfk-sin", segments: [seg("jfk-sin", "JFK", "SIN", dep: .init(2026, 12, 1, 22, 0), arr: .init(2026, 12, 3, 5, 30))]), p)
    }()

    /// Afternoon long-haul whose duration overlaps destination night — the case where a reference
    /// app scheduled most sleep on an afternoon flight.
    static let afternoonLongHaul: (Trip, Preferences) = {
        let p = Preferences.demo
        return (Trip(id: "jnb-sin", segments: [seg("jnb-sin", "JNB", "SIN", dep: .init(2026, 11, 23, 13, 0), arr: .init(2026, 11, 24, 6, 0))]), p)
    }()

    static let noCaffeine: (Trip, Preferences) = {
        var p = Preferences.demo; p.caffeine = .none; return (Fixtures.namibiaSingapore, p)
    }()

    static let all: [(String, Trip, Preferences)] = [
        ("demoEast", demoEast.0, demoEast.1),
        ("west", west.0, west.1),
        ("dateLine", dateLine.0, dateLine.1),
        ("dst", dst.0, dst.1),
        ("fractional", fractional.0, fractional.1),
        ("large", large.0, large.1),
        ("afternoonLongHaul", afternoonLongHaul.0, afternoonLongHaul.1),
        ("noCaffeine", noCaffeine.0, noCaffeine.1),
    ]
}

/// Test trips used by the app (docs/TEST-TRIPS.md) and by the chain tests. Times are local at each airport.
enum TestTripsData {
    static func leg(_ id: String, _ o: String, _ d: String,
                    _ dep: (Int, Int, Int, Int, Int), _ arr: (Int, Int, Int, Int, Int)) -> FlightSegment {
        seg(id, o, d, dep: .init(dep.0, dep.1, dep.2, dep.3, dep.4), arr: .init(arr.0, arr.1, arr.2, arr.3, arr.4))
    }

    // Trip A: SIN → LHR → LAX → SIN (a nobody-flew test trip).
    static let a1 = Trip(id: "a1", segments: [leg("a1", "SIN", "LHR", (2026, 12, 5, 23, 25), (2026, 12, 6, 5, 55))])
    static let a2 = Trip(id: "a2", segments: [leg("a2", "LHR", "LAX", (2026, 12, 9, 10, 5), (2026, 12, 9, 13, 25))])
    static let a3 = Trip(id: "a3", segments: [
        leg("a3-1", "LAX", "NRT", (2026, 12, 12, 12, 45), (2026, 12, 13, 17, 40)),
        leg("a3-2", "NRT", "SIN", (2026, 12, 13, 18, 50), (2026, 12, 14, 1, 20)),
    ])
    // Trip B: east across the date line.
    static let b = Trip(id: "b", segments: [
        leg("b1", "SIN", "NRT", (2027, 2, 10, 8, 15), (2027, 2, 10, 16, 0)),
        leg("b2", "NRT", "HNL", (2027, 2, 10, 21, 20), (2027, 2, 10, 9, 15)),
    ])
}

extension TestTripsData {
    // Trip C: the real SIN ⇄ EBB trip, 10–14 Dec 2026.
    static let c1 = Trip(id: "c1", segments: [
        leg("c1-1", "SIN", "DOH", (2026, 12, 10, 10, 15), (2026, 12, 10, 13, 20)),
        leg("c1-2", "DOH", "EBB", (2026, 12, 10, 18, 30), (2026, 12, 10, 23, 55)),
    ])
    static let c2 = Trip(id: "c2", segments: [
        leg("c2-1", "EBB", "DOH", (2026, 12, 13, 17, 30), (2026, 12, 13, 22, 35)),
        leg("c2-2", "DOH", "SIN", (2026, 12, 14, 2, 20), (2026, 12, 14, 14, 55)),
    ])
    // Trip D: made-up African chain, Jan 2027 (plausible times, not a real booking).
    static let d1 = Trip(id: "d1", segments: [
        leg("d1-1", "SIN", "ADD", (2027, 1, 7, 0, 45), (2027, 1, 7, 6, 30)),
        leg("d1-2", "ADD", "EBB", (2027, 1, 7, 8, 30), (2027, 1, 7, 10, 35)),
    ])
    static let d2 = Trip(id: "d2", segments: [leg("d2", "EBB", "ADD", (2027, 1, 11, 15, 20), (2027, 1, 11, 17, 30))])
    static let d3 = Trip(id: "d3", segments: [leg("d3", "ADD", "WDH", (2027, 1, 14, 9, 0), (2027, 1, 14, 13, 10))])
    static let d4 = Trip(id: "d4", segments: [
        leg("d4-1", "WDH", "ADD", (2027, 1, 17, 14, 0), (2027, 1, 17, 21, 30)),
        leg("d4-2", "ADD", "SIN", (2027, 1, 17, 23, 55), (2027, 1, 18, 15, 30)),
    ])
    static let chainA = [a1, a2, a3]
    static let chainC = [c1, c2]
    static let chainD = [d1, d2, d3, d4]
}

func plans(_ trips: [Trip], _ prefs: Preferences = .demo) -> [Plan] {
    trips.map { t in
        guard case .plan(let p) = Planner().makePlan(trips: trips, tripID: t.id, preferences: prefs) else {
            fatalError("expected a plan for \(t.title)")
        }
        return p
    }
}
