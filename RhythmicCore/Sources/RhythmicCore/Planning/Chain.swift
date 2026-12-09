import Foundation

// Back-to-back trips (rules S3, S2, C2, P1). Trips that follow each other are planned from one joint
// estimate of the body clock: each stop of 2 days or more aims for local time, and whatever isn't done
// when the traveller leaves carries into the next trip.

/// Wraps an hour difference into (−12, 12].
func wrap12(_ d: Double) -> Double {
    var x = d
    while x > 12 { x -= 24 }
    while x <= -12 { x += 24 }
    return x
}

/// Shared local-time arithmetic and the ground-sleep guardrails.
struct Sched {
    let prefs: Preferences
    let params: RuleParameters

    var L: Double { prefs.sleepHours }

    func localInstant(_ day: Date, _ zoneID: String, minutes: Double) -> Date {
        let (y, m, d) = Zone.localDay(day, zoneID)
        return Zone.instant(year: y, month: m, day: d, minutesSinceMidnight: minutes, zoneID: zoneID)
    }

    /// Usual bedtime on local evening `day`. Bedtimes after midnight belong to the next calendar day.
    func usualBedtime(on day: Date, zone: String) -> Date {
        localInstant(day, zone, minutes: Double(prefs.bedtime.minutesSinceMidnight)).adding(hours: prefs.bedtime.hour < 12 ? 24 : 0)
    }

    /// Guardrails for ground sleep moved earlier (Z1): not in bed before 21:00 local and not up
    /// before 04:00 local. They only limit a shift; they never move your usual bedtime itself.
    func groundGuard(_ start: Date, evening day: Date, zoneID: String, usual: Date) -> Date {
        let bedLimit = localInstant(day, zoneID, minutes: params.earliestBedtimeMinutes)
        let wakeLimit = localInstant(Zone.startOfLocalDay(day, zoneID, addingDays: 1), zoneID, minutes: params.earliestWakeMinutes).adding(hours: -L)
        return max(start, min(max(bedLimit, wakeLimit), usual))
    }

    /// Bedtime on a preparation night: the usual one moved `hours` toward the next stop (P1).
    func preShiftBedtime(on day: Date, zone: String, sign: Double, hours: Double) -> Date {
        let (y, m, d) = Zone.localDay(day, zone)
        let base = Zone.instant(year: y, month: m, day: d, minutesSinceMidnight: Double(prefs.bedtime.minutesSinceMidnight), zoneID: zone)
        let shifted = base.adding(hours: -sign * hours)
        let next = prefs.bedtime.hour < 12 ? 24.0 : 0
        return groundGuard(shifted.adding(hours: next), evening: day, zoneID: zone, usual: base.adding(hours: next))
    }
}

/// The estimated body clock over a chain of trips (rules C1, C2, P1, S1, S3).
///
/// The body clock is a phase φ in hours relative to the chain's first departure zone: positive means it
/// runs earlier. It moves in small steps on the preparation nights, holds during flights, connections and
/// stops under 2 days, and moves at the average rate (1 h/day earlier, 1.5 h/day later) at a stop of 2 days
/// or more, until it reaches local time or the traveller leaves.
struct Track {
    struct Stop {
        var tripIndex: Int
        var zoneID: String
        var arrival: Date
        var nextDeparture: Date?
        /// Under `shortStayDays`: the body clock holds.
        var isShort: Bool
        /// Direction toward local time chosen by S1: +1 earlier, −1 later, 0 nothing to do.
        var sign = 0.0
        var shift = 0.0
        /// Body-clock phase at which this stop's local time is reached.
        var target = 0.0
        /// Local time minus the estimated body clock at arrival, in (−12, 12].
        var gap = 0.0
        /// When the estimate reaches `target`, if it does (full stops only).
        var settleAt: Date?
    }

    /// Preparation before a trip (rule P1). Only exists when the body clock is settled where the trip starts.
    struct P1 {
        var sign: Double
        var step: Double
        var phi0: Double
        var target: Double
        var cap: Double
        var beds: [Date]
        var values: [Double]
        /// Hours the bedtime has moved after `n` shifted nights.
        func hours(_ n: Int) -> Double { min(Double(n) * step, abs(target - phi0), cap) }
    }

    enum PhiPiece {
        case const(from: Date, value: Double)
        case steps(from: Date, base: Double, sign: Double, beds: [Date], values: [Double])
        case ramp(from: Date, start: Double, ratePerDay: Double, target: Double)

        var from: Date {
            switch self {
            case .const(let f, _), .steps(let f, _, _, _, _), .ramp(let f, _, _, _): f
            }
        }
    }

    struct LightPiece {
        var from: Date
        var sign: Double
        var gentle: Bool
        var isSettle = false
    }

    let trips: [Trip]
    let H: String
    let params: RuleParameters
    private(set) var phiPieces: [PhiPiece]
    private(set) var lightPieces: [LightPiece]
    private(set) var stops: [Stop]
    private(set) var p1: [P1?]
    let prepStarts: [Date]

    init(trips: [Trip], prefs: Preferences, params: RuleParameters) {
        let s = Sched(prefs: prefs, params: params)
        let n = trips.count
        let H = trips[0].originZoneID
        self.trips = trips; self.H = H; self.params = params

        var stops = trips.indices.map { k -> Stop in
            let t = trips[k]
            let next = k + 1 < n ? trips[k + 1].departure : nil
            let short = next.map { $0.timeIntervalSince(t.arrival) < params.shortStayDays * 86400 } ?? false
            return Stop(tripIndex: k, zoneID: t.destinationZoneID, arrival: t.arrival, nextDeparture: next, isShort: short)
        }
        let shortFlags = stops.map(\.isShort)
        func nextFull(from k: Int) -> Int { (k..<n).first { !shortFlags[$0] } ?? n - 1 }

        var phi: [PhiPiece] = [.const(from: .distantPast, value: 0)]
        var light: [LightPiece] = []
        var p1s = [P1?](repeating: nil, count: n)
        var preps: [Date] = []

        for k in 0..<n {
            let trip = trips[k]
            let O = trip.originZoneID
            let prep = Zone.startOfLocalDay(trip.departure, O, addingDays: -params.preparationDays)
            preps.append(prep)
            let phiBefore = Self.evaluate(phi, at: prep)
            let mOrigin = k == 0 ? 0 : wrap12(Zone.offsetHours(O, at: prep) - Zone.offsetHours(H, at: prep) - phiBefore)
            let settledHere = abs(mOrigin) < params.settledThresholdHours && (k == 0 || prep >= stops[k - 1].arrival)
            let f = nextFull(from: k)
            let shortK = shortFlags[k]

            // A ramp's "reached local time" marker only counts if the traveller is still there.
            if settledHere { light.removeAll { $0.isSettle && $0.from > prep } }
            else { light.removeAll { $0.isSettle && $0.from >= trip.departure } }

            var phiRef = 0.0
            if settledHere {
                let phi0 = phiBefore + mOrigin
                let dec = Self.decide(phi: phi0, zone: trips[f].destinationZoneID, at: trips[f].arrival, H: H, params: params)
                let step = dec.sign == 0 ? 0 : prefs.preTravelShift.minutesPerDay / 60
                let target = phi0 + dec.sign * dec.shift
                var p = P1(sign: dec.sign, step: step, phi0: phi0, target: target, cap: params.maxPreTravelShiftHours, beds: [], values: [])
                let depDay = Zone.startOfLocalDay(trip.departure, O)
                for kk in 1...params.preparationDays {
                    let hours = p.hours(kk)
                    p.values.append(hours)
                    let nightDay = Zone.startOfLocalDay(depDay, O, addingDays: -(params.preparationDays - kk + 1))
                    p.beds.append(s.preShiftBedtime(on: nightDay, zone: O, sign: dec.sign, hours: hours))
                }
                p1s[k] = p
                phi.append(.steps(from: prep, base: phi0, sign: dec.sign, beds: step > 0 ? p.beds : [], values: p.values))
                light.append(LightPiece(from: prep, sign: dec.sign, gentle: shortK))
                phiRef = phi0
            }

            let phiDep = Self.evaluate(phi, at: trip.departure)
            phi.append(.const(from: trip.departure, value: phiDep))
            if !settledHere {
                let dec = Self.decide(phi: phiDep, zone: trips[f].destinationZoneID, at: trips[f].arrival, H: H, params: params)
                light.append(LightPiece(from: trip.departure, sign: dec.sign, gentle: shortK))
                phiRef = phiDep
            }

            // The stop after this trip.
            let arr = trip.arrival
            var st = stops[k]
            if !st.isShort {
                let dec = Self.decide(phi: phiRef, zone: st.zoneID, at: arr, H: H, params: params)
                st.sign = dec.sign; st.shift = dec.shift; st.gap = dec.gap
                if dec.sign == 0 {
                    // Close enough to local time: treat the body clock as settled on arrival.
                    st.target = phiDep + dec.gap
                    phi.append(.const(from: arr, value: st.target))
                    light.append(LightPiece(from: arr, sign: 0, gentle: false))
                } else {
                    st.target = phiRef + dec.sign * dec.shift
                    let rate = dec.sign * (dec.sign > 0 ? params.advanceRatePerDay : params.delayRatePerDay)
                    phi.append(.ramp(from: arr, start: phiDep, ratePerDay: rate, target: st.target))
                    let settle = arr.addingTimeInterval(abs(st.target - phiDep) / abs(rate) * 86400)
                    st.settleAt = settle
                    light.append(LightPiece(from: arr, sign: dec.sign, gentle: false))
                    light.append(LightPiece(from: settle, sign: 0, gentle: false, isSettle: true))
                }
            } else {
                // Hold. Z1 still needs to know how far local night is from the body clock.
                let dec = Self.decide(phi: phiDep, zone: st.zoneID, at: arr, H: H, params: params)
                st.sign = dec.sign; st.shift = dec.shift; st.gap = dec.gap
                st.target = phiDep + dec.sign * dec.shift
                let g = Self.decide(phi: phiDep, zone: trips[f].destinationZoneID, at: trips[f].arrival, H: H, params: params)
                light.append(LightPiece(from: arr, sign: g.sign, gentle: true))
            }
            stops[k] = st
        }

        self.phiPieces = phi
        self.lightPieces = light.enumerated().sorted { ($0.element.from, $0.offset) < ($1.element.from, $1.offset) }.map(\.element)
        self.stops = stops
        self.p1 = p1s
        self.prepStarts = preps
    }

    // MARK: Model

    /// Rule S1 from an estimated body clock: which way to move to reach `zone`'s local time at `t`.
    static func decide(phi: Double, zone: String, at t: Date, H: String, params: RuleParameters) -> (gap: Double, sign: Double, shift: Double) {
        let gap = wrap12(Zone.offsetHours(zone, at: t) - Zone.offsetHours(H, at: t) - phi)
        guard abs(gap) >= params.smallChangeThreshold else { return (gap, 0, 0) }
        let east = gap > 0 ? gap : 24 + gap          // hours to move earlier
        let west = gap > 0 ? 24 - gap : -gap         // hours to move later
        if east / params.advanceRatePerDay <= west / params.delayRatePerDay { return (gap, 1, east) }
        return (gap, -1, west)
    }

    static func evaluate(_ pieces: [PhiPiece], at t: Date) -> Double {
        guard let p = pieces.last(where: { $0.from <= t }) else { return 0 }
        switch p {
        case .const(_, let v): return v
        case .steps(_, let base, let sign, let beds, let values):
            var n = 0
            for (i, bed) in beds.enumerated() where t >= bed { n = i + 1 }
            return n == 0 ? base : base + sign * values[n - 1]
        case .ramp(let from, let start, let rate, let target):
            let moved = start + rate * t.timeIntervalSince(from) / 86400
            return rate >= 0 ? min(moved, target) : max(moved, target)
        }
    }

    /// Estimated body-clock phase (hours, positive = running earlier) relative to the first departure zone.
    func phi(at t: Date) -> Double { Self.evaluate(phiPieces, at: t) }

    /// Which way light should push now (+1 earlier, −1 later, 0 none) and whether it's only optional.
    func lightState(at t: Date) -> (sign: Double, gentle: Bool) {
        guard let p = lightPieces.last(where: { $0.from <= t }) else { return (0, false) }
        return (p.sign, p.gentle)
    }

    /// Hours the body clock is still from where this stop's plan wants it.
    func residual(_ stop: Stop, at t: Date) -> Double { abs(stop.target - phi(at: t)) }

    /// Local time minus the estimated body clock, in (−12, 12], at `t` in `zone`.
    func misalignment(zone: String, at t: Date) -> Double {
        wrap12(Zone.offsetHours(zone, at: t) - Zone.offsetHours(H, at: t) - phi(at: t))
    }
}

// MARK: - Chains

enum ChainLinker {
    /// Contiguous groups of trips (indices into `trips`, sorted by departure) planned together.
    static func groups(_ trips: [Trip], prefs: Preferences, params: RuleParameters) -> [Range<Int>] {
        guard !trips.isEmpty else { return [] }
        var out: [Range<Int>] = []
        var start = 0
        for k in 1..<max(1, trips.count) where k < trips.count {
            if !link(Array(trips[start..<k]), next: trips[k], prefs: prefs, params: params) {
                out.append(start..<k)
                start = k
            }
        }
        out.append(start..<trips.count)
        return out
    }

    static func link(_ chain: [Trip], next: Trip, prefs: Preferences, params: RuleParameters) -> Bool {
        let prev = chain[chain.count - 1]
        // Overlapping trips (e.g. a rebooking whose old booking is still listed) can't both be flown:
        // plan them apart rather than refusing the whole chain.
        if next.departure < prev.arrival { return false }
        // Leaving from somewhere the last trip didn't reach: a flight is missing, so the body clock is unknown.
        let apart = wrap12(Zone.offsetHours(next.originZoneID, at: next.departure) - Zone.offsetHours(prev.destinationZoneID, at: next.departure))
        if abs(apart) >= params.smallChangeThreshold { return false }
        let prep = Zone.startOfLocalDay(next.departure, next.originZoneID, addingDays: -params.preparationDays)
        let previousEnd = Zone.startOfLocalDay(prev.arrival, prev.destinationZoneID, addingDays: params.postArrivalDays + 1)
        if prep < previousEnd { return true }
        let track = Track(trips: chain, prefs: prefs, params: params)
        return abs(track.misalignment(zone: next.originZoneID, at: prep)) >= params.settledThresholdHours
    }

    /// Where trip `k`'s plan hands over to trip `k + 1`'s.
    static func boundary(after k: Int, trips: [Trip], params: RuleParameters) -> Date {
        let a = trips[k], b = trips[k + 1]
        let prep = Zone.startOfLocalDay(b.departure, b.originZoneID, addingDays: -params.preparationDays)
        let nextMidnight = Zone.startOfLocalDay(a.arrival, a.destinationZoneID, addingDays: 1)
        return min(max(prep, nextMidnight), b.departure)
    }
}
