#if DEBUG
import Foundation
import RhythmicCore

// TEMPORARY — test trips for checking the timeline on the phone. Debug builds only.
// Remove this file and the "Testing" section in SetupViews.swift when testing is finished.
//
// Made-up flights (airline code "XX"), not real bookings. Times are local at each airport.
// Home is Singapore. What each trip is for:
// 1. SIN → LHR, 5 Dec (3 nights in London): sleep that starts on the plane at midnight.
// 2. LHR → LAX, 9 Dec (3 nights in Los Angeles): back-to-back trip, more westward shift.
// 3. LAX → NRT → SIN, 12 Dec (home): west across the date line (date jumps forward),
//    one travel day "Sat 12 – Sun 13".
// 4. SIN → NRT → HNL, 10 Feb 2027: east across the date line (date goes back), one long "Wed 10",
//    and "Sleep at 00:30" after landing.
enum TestTrips {
    static let idPrefix = "test-trip-"

    static var segments: [ImportedSegment] {
        [
            leg("101", "SIN", "LHR", (2026, 12, 5, 23, 30), (2026, 12, 6, 5, 45)),
            leg("102", "LHR", "LAX", (2026, 12, 9, 11, 0), (2026, 12, 9, 14, 10)),
            leg("103", "LAX", "NRT", (2026, 12, 12, 11, 30), (2026, 12, 13, 16, 20)),
            leg("104", "NRT", "SIN", (2026, 12, 13, 18, 30), (2026, 12, 14, 0, 30)),
            leg("201", "SIN", "NRT", (2027, 2, 10, 8, 0), (2027, 2, 10, 16, 0)),
            leg("202", "NRT", "HNL", (2027, 2, 10, 21, 0), (2027, 2, 10, 9, 0)),
        ]
    }

    static func isTest(_ s: ImportedSegment) -> Bool { s.source.externalID.hasPrefix(idPrefix) }

    private static func leg(_ number: String, _ from: String, _ to: String,
                            _ dep: (Int, Int, Int, Int, Int), _ arr: (Int, Int, Int, Int, Int)) -> ImportedSegment {
        let oz = Airports.lookup(from)!.zoneID, dz = Airports.lookup(to)!.zoneID
        return ImportedSegment(
            source: SourceRef(kind: .manual, externalID: idPrefix + number, updatedAt: Date(timeIntervalSince1970: 0)),
            carrierCode: "XX", flightNumber: number, origin: from, destination: to,
            departure: .local(LocalDateTime(dep.0, dep.1, dep.2, dep.3, dep.4), zoneID: oz),
            arrival: .local(LocalDateTime(arr.0, arr.1, arr.2, arr.3, arr.4), zoneID: dz),
            originZoneID: oz, destinationZoneID: dz,
            rawSummary: "Test trip XX \(number) \(from)–\(to) (made up)")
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
