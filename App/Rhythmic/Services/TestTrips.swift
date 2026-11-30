#if DEBUG
import Foundation
import RhythmicCore

// TEMPORARY — test trips for checking the timeline on the phone. Debug builds only.
// Remove this file and the "Testing" section in SetupViews.swift when testing is finished.
//
// Real scheduled flights (checked on Google Flights, 29 Nov 2026), so the same trips can be keyed
// into other jet-lag apps and compared. The list to copy from is docs/TEST-TRIPS.md; keep the two
// in step. Times are local at each airport. Home is Singapore. What each trip is for:
// 1. SQ 322 SIN → LHR, Sat 5 Dec (3 nights in London): sleep that starts on the plane near midnight.
// 2. BA 283 LHR → LAX, Wed 9 Dec (3 nights in Los Angeles): back-to-back trip, more westward shift.
// 3. SQ 11 LAX → NRT → SIN, Sat 12 Dec (home): west across the date line (date jumps forward),
//    one travel day "Sat 12 – Sun 13", landing home at 01:20.
// 4. JL 712 SIN → NRT + JL 786 NRT → HNL, Wed 10 Feb 2027: east across the date line (date goes back),
//    one long "Wed 10", and sleep after the morning landing.
enum TestTrips {
    static let idPrefix = "test-trip-"

    static var segments: [ImportedSegment] {
        [
            leg(1, "SQ", "322", "SIN", "LHR", (2026, 12, 5, 23, 25), (2026, 12, 6, 5, 55)),
            leg(2, "BA", "283", "LHR", "LAX", (2026, 12, 9, 10, 5), (2026, 12, 9, 13, 25)),
            leg(3, "SQ", "11", "LAX", "NRT", (2026, 12, 12, 12, 45), (2026, 12, 13, 17, 40)),
            leg(4, "SQ", "11", "NRT", "SIN", (2026, 12, 13, 18, 50), (2026, 12, 14, 1, 20)),
            leg(5, "JL", "712", "SIN", "NRT", (2027, 2, 10, 8, 15), (2027, 2, 10, 16, 0)),
            leg(6, "JL", "786", "NRT", "HNL", (2027, 2, 10, 21, 20), (2027, 2, 10, 9, 15)),
        ]
    }

    static func isTest(_ s: ImportedSegment) -> Bool { s.source.externalID.hasPrefix(idPrefix) }

    private static func leg(_ n: Int, _ carrier: String, _ number: String, _ from: String, _ to: String,
                            _ dep: (Int, Int, Int, Int, Int), _ arr: (Int, Int, Int, Int, Int)) -> ImportedSegment {
        let oz = Airports.lookup(from)!.zoneID, dz = Airports.lookup(to)!.zoneID
        return ImportedSegment(
            // The leg number keeps ids unique: SQ 11 flies two legs under one number.
            source: SourceRef(kind: .manual, externalID: "\(idPrefix)\(n)-\(carrier)\(number)", updatedAt: Date(timeIntervalSince1970: 0)),
            carrierCode: carrier, flightNumber: number, origin: from, destination: to,
            departure: .local(LocalDateTime(dep.0, dep.1, dep.2, dep.3, dep.4), zoneID: oz),
            arrival: .local(LocalDateTime(arr.0, arr.1, arr.2, arr.3, arr.4), zoneID: dz),
            originZoneID: oz, destinationZoneID: dz,
            rawSummary: "Test trip \(carrier) \(number) \(from)–\(to)")
    }
}

extension AppModel {
    var hasTestTrips: Bool { state.manualSegments.contains(where: TestTrips.isTest) }

    func addTestTrips() {
        removeTestTrips()
        for s in TestTrips.segments { addManual(s) }
    }

    func removeTestTrips() {
        for s in state.manualSegments where TestTrips.isTest(s) { removeManual(externalID: s.source.externalID) }
    }
}
#endif
