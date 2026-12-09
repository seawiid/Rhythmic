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
//    (The LHR → LAX and LAX → NRT → SIN legs of the old trip A were removed from the app's test set on
//    2026-12-09 so they don't link up with trip C. The engine tests still use them.)
// 2. QR trip SIN → DOH → EBB, Thu 10 Dec, and back EBB → DOH → SIN, Sun 13 Dec (the user's real booking):
//    back-to-back trips. A stop of 2.7 days, a hand-off between the two plans on Fri 11 Dec, and a
//    return that carries on from the first plan. Hidden from the Trips list after 15 Dec.
// 3. A made-up chain in Jan 2027, SIN → ADD → EBB → ADD → WDH → ADD → SIN. Plausible times, not a real
//    booking, so no flight numbers. Four trips, one chain, and a preparation in Windhoek before the way home.
// 4. JL 712 SIN → NRT + JL 786 NRT → HNL, Wed 10 Feb 2027: east across the date line (date goes back),
//    one long "Wed 10", and sleep after the morning landing.
enum TestTrips {
    static let idPrefix = "test-trip-"

    static var segments: [ImportedSegment] {
        [
            leg(1, "SQ", "322", "SIN", "LHR", (2026, 12, 5, 23, 25), (2026, 12, 6, 5, 55)),
            leg(2, "QR", "943", "SIN", "DOH", (2026, 12, 10, 10, 15), (2026, 12, 10, 13, 20)),
            leg(3, "QR", "1391", "DOH", "EBB", (2026, 12, 10, 18, 30), (2026, 12, 10, 23, 55)),
            leg(4, "QR", "1384", "EBB", "DOH", (2026, 12, 13, 17, 30), (2026, 12, 13, 22, 35)),
            leg(5, "QR", "948", "DOH", "SIN", (2026, 12, 14, 2, 20), (2026, 12, 14, 14, 55)),
            leg(6, nil, nil, "SIN", "ADD", (2027, 1, 7, 0, 45), (2027, 1, 7, 6, 30)),
            leg(7, nil, nil, "ADD", "EBB", (2027, 1, 7, 8, 30), (2027, 1, 7, 10, 35)),
            leg(8, nil, nil, "EBB", "ADD", (2027, 1, 11, 15, 20), (2027, 1, 11, 17, 30)),
            leg(9, nil, nil, "ADD", "WDH", (2027, 1, 14, 9, 0), (2027, 1, 14, 13, 10)),
            leg(10, nil, nil, "WDH", "ADD", (2027, 1, 17, 14, 0), (2027, 1, 17, 21, 30)),
            leg(11, nil, nil, "ADD", "SIN", (2027, 1, 17, 23, 55), (2027, 1, 18, 15, 30)),
            leg(12, "JL", "712", "SIN", "NRT", (2027, 2, 10, 8, 15), (2027, 2, 10, 16, 0)),
            leg(13, "JL", "786", "NRT", "HNL", (2027, 2, 10, 21, 20), (2027, 2, 10, 9, 15)),
        ]
    }

    static func isTest(_ s: ImportedSegment) -> Bool { s.source.externalID.hasPrefix(idPrefix) }

    private static func leg(_ n: Int, _ carrier: String?, _ number: String?, _ from: String, _ to: String,
                            _ dep: (Int, Int, Int, Int, Int), _ arr: (Int, Int, Int, Int, Int)) -> ImportedSegment {
        let oz = Airports.lookup(from)!.zoneID, dz = Airports.lookup(to)!.zoneID
        return ImportedSegment(
            // The leg number keeps ids unique.
            source: SourceRef(kind: .manual, externalID: "\(idPrefix)\(n)-\(carrier ?? "")\(number ?? "")", updatedAt: Date(timeIntervalSince1970: 0)),
            carrierCode: carrier, flightNumber: number, origin: from, destination: to,
            departure: .local(LocalDateTime(dep.0, dep.1, dep.2, dep.3, dep.4), zoneID: oz),
            arrival: .local(LocalDateTime(arr.0, arr.1, arr.2, arr.3, arr.4), zoneID: dz),
            originZoneID: oz, destinationZoneID: dz,
            rawSummary: "Test trip \([carrier, number].compactMap { $0 }.joined(separator: " ")) \(from)–\(to)".replacingOccurrences(of: "Test trip  ", with: "Test trip "))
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
