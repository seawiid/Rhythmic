import Foundation

/// Deterministic rule-based planner. Same trips + preferences + rule version ⇒ identical plan.
/// No runtime language model is involved in generating schedules.
public struct Planner: Sendable {
    public var params: RuleParameters

    public init(params: RuleParameters = .current) { self.params = params }

    // MARK: - Entry points

    /// Plans one trip on its own, as if the traveller starts fully adjusted to where it departs.
    public func makePlan(trip: Trip, preferences p: Preferences) -> PlanResult {
        makePlan(trips: [trip], tripID: trip.id, preferences: p)
    }

    /// Plans `tripID` as part of the whole itinerary: trips that follow each other share one estimate of
    /// the body clock (rule S3), and the earlier plan hands over to the next where they meet.
    public func makePlan(trips: [Trip], tripID: String, preferences p: Preferences) -> PlanResult {
        let sorted = trips.filter { !$0.segments.isEmpty }.sorted { ($0.departure, $0.id) < ($1.departure, $1.id) }
        guard let index = sorted.firstIndex(where: { $0.id == tripID }) else { return .unsupported(reason: "The trip has no flights.") }
        let group = ChainLinker.groups(sorted, prefs: p, params: params).first { $0.contains(index) }!
        let chain = Array(sorted[group])
        for trip in chain {
            for s in trip.segments {
                if s.status == .cancelled { return .unsupported(reason: "\(s.displayFlight) is cancelled. Review your itinerary.") }
                if s.arrival <= s.departure { return .unsupported(reason: "\(s.displayFlight) arrives before it departs. Check the times and time zones.") }
            }
            for (a, b) in zip(trip.segments, trip.segments.dropFirst()) where b.departure < a.arrival {
                return .unsupported(reason: "\(b.displayFlight) departs before \(a.displayFlight) lands. Check your itinerary.")
            }
        }
        for (a, b) in zip(chain, chain.dropFirst()) where b.departure < a.arrival {
            return .unsupported(reason: "\(b.title) departs before \(a.title) lands. Check your itinerary.")
        }
        if p.sleepHours < 4 || p.sleepHours > 12 {
            return .unsupported(reason: "Your usual sleep schedule is outside what v1 supports (4–12 hours).")
        }
        let plans = Builder(trips: chain, prefs: p, params: params).buildPlans()
        return .plan(plans[index - group.lowerBound])
    }

    /// Which trips are planned together: trip ids per chain, in departure order.
    public static func chains(_ trips: [Trip], preferences p: Preferences, params: RuleParameters = .current) -> [[String]] {
        let sorted = trips.filter { !$0.segments.isEmpty }.sorted { ($0.departure, $0.id) < ($1.departure, $1.id) }
        return ChainLinker.groups(sorted, prefs: p, params: params).map { $0.map { sorted[$0].id } }
    }
}

// MARK: - Builder

/// Builds the plans for one chain of trips (usually a chain of one) from a single joint calculation.
struct Builder {
    let trips: [Trip]
    let trip: Trip         // all the chain's flights as one trip, for the joint calculation
    let prefs: Preferences
    let params: RuleParameters
    let s: Sched
    let track: Track

    let H: String          // the chain's first departure zone: phase is measured against it
    let L: Double          // habitual sleep length, hours
    let horizon: TimeSpan  // whole chain
    /// Segment ids that start a trip after the first: a gap before them is a stop, not a layover.
    let tripStarts: Set<String>

    init(trips: [Trip], prefs: Preferences, params: RuleParameters) {
        self.trips = trips; self.prefs = prefs; self.params = params
        s = Sched(prefs: prefs, params: params)
        track = Track(trips: trips, prefs: prefs, params: params)
        trip = Trip(id: trips[0].id, segments: trips.flatMap(\.segments))
        tripStarts = Set(trips.dropFirst().map { $0.segments[0].id })
        H = trips[0].originZoneID
        L = prefs.sleepHours
        let start = Zone.startOfLocalDay(trips[0].departure, H, addingDays: -params.preparationDays)
        let end = Zone.startOfLocalDay(trips[trips.count - 1].arrival, trips[trips.count - 1].destinationZoneID, addingDays: params.postArrivalDays + 1)
        horizon = TimeSpan(start, end)
    }

    // MARK: Helpers

    func localInstant(_ day: Date, _ zoneID: String, minutes: Double) -> Date { s.localInstant(day, zoneID, minutes: minutes) }

    static func round15(_ d: Date) -> Date { Date(timeIntervalSince1970: (d.timeIntervalSince1970 / 900).rounded() * 900) }

    static func appending(_ note: String?, _ more: String) -> String {
        note.map { $0 + "\n\n" + more } ?? more
    }

    static func fmtH(_ h: Double) -> String { h == h.rounded() ? String(Int(h)) : String(format: "%.1f", h) }

    // MARK: - Sleep (rules P1, Z1, Z2, Z3)

    struct SleepPiece { var span: TimeSpan; var segmentID: String?; var note: String; var rules: [String] }

    /// Preparation nights before trip `k` (rule P1) and the usual nights around them. `usual` is the note
    /// for a night that isn't shifted.
    func preTravelSleeps(trip k: Int, usual: String, notBefore: Date? = nil) -> [SleepPiece] {
        guard let p = track.p1[k] else { return [] }
        let t = trips[k], O = t.originZoneID
        let depDay = Zone.startOfLocalDay(t.departure, O)
        let latestEnd = t.departure.adding(hours: -params.airportBufferHours)
        var out: [SleepPiece] = []
        for back in stride(from: params.preparationDays + 1, through: 0, by: -1) {
            let day = Zone.startOfLocalDay(depDay, O, addingDays: -back)
            let n = max(0, params.preparationDays + 1 - back)
            let start = s.preShiftBedtime(on: day, zone: O, sign: p.sign, hours: p.hours(n))
            let full = TimeSpan(start, start.adding(hours: L))
            // Mid-chain: no night in bed before the traveller has landed (or while the arrival sleep runs).
            if let nb = notBefore, full.start < nb { continue }
            guard full.start < latestEnd else { continue }
            let clipped = TimeSpan(full.start, min(full.end, latestEnd))
            guard clipped.duration >= 2 * 3600 else { continue }
            var note = n > 0 && p.step > 0
                ? (p.sign > 0 ? "Bedtime moved \(Self.minutes(p.hours(n))) earlier, same sleep length." : "Bedtime moved \(Self.minutes(p.hours(n))) later, same sleep length.")
                : usual
            if clipped.end < full.end { note = "Shortened so you can get to the airport." }
            out.append(SleepPiece(span: clipped, segmentID: nil, note: note, rules: n > 0 ? ["P1", "Z3"] : ["Z3"]))
        }
        return out
    }

    /// Night on local evening `day` at a stop (rule Z1). Rest first: it stays on local night, moved at most
    /// 2 h toward the body clock and inside the 21:00 / 04:00 guardrails. Light, not sleep timing, does
    /// the rest of the shifting.
    func stopNight(_ stop: Track.Stop, on day: Date) -> TimeSpan {
        let nominal = s.usualBedtime(on: day, zone: stop.zoneID)
        let allowance = stop.sign > 0 ? params.advanceSleepAllowance : params.delaySleepAllowance
        let wanted = min(params.groundMaxShiftHours, max(0, track.residual(stop, at: nominal) - allowance))
        let offset = (wanted * 4).rounded() / 4   // 15-min steps; avoid false precision
        let start = s.groundGuard(nominal.adding(hours: stop.sign * offset), evening: day, zoneID: stop.zoneID, usual: nominal)   // earlier clock → later bed; later clock → earlier bed
        return TimeSpan(start, start.adding(hours: L))
    }

    /// Ground sleep after trip `j` lands: Z4 on a night landing, Z1 nights, and the cut before the next departure (Z3).
    func stopSleeps(_ j: Int) -> [SleepPiece] {
        let stop = track.stops[j]
        let zone = stop.zoneID
        let earliest = stop.arrival.adding(hours: params.arrivalBufferHours)
        let nextDep = stop.nextDeparture
        let latestEnd = nextDep?.adding(hours: -params.airportBufferHours)
        let nextHasPrep = j + 1 < trips.count && track.p1[j + 1] != nil
        // The next trip's own preparation nights take over from its first one.
        var handOverDay: Date?
        if nextHasPrep, let nd = nextDep {
            handOverDay = Zone.startOfLocalDay(Zone.startOfLocalDay(nd, trips[j + 1].originZoneID), trips[j + 1].originZoneID, addingDays: -(params.preparationDays + 1))
        }
        var out: [SleepPiece] = []
        var day = Zone.startOfLocalDay(stop.arrival, zone, addingDays: -1)
        let lastDay = nextDep.map { Zone.startOfLocalDay($0, zone) } ?? Zone.startOfLocalDay(horizon.end, zone, addingDays: 1)
        while day <= lastDay {
            let night = stopNight(stop, on: day)
            // Hand over only once the traveller is on the ground: an arrival night stays here (Z4).
            if let h = handOverDay, day >= h, night.start >= earliest { break }
            var piece: SleepPiece?
            if night.start < earliest && earliest < night.end {
                // Landed during this night (Z4): go to bed soon after landing; a sleep-in is fine.
                let usualWake = s.usualBedtime(on: day, zone: zone).adding(hours: L)
                let end = min(earliest.adding(hours: L), max(night.end, usualWake).adding(hours: params.arrivalSleepInHours))
                if end.timeIntervalSince(earliest) >= params.arrivalSleepMinHours * 3600 {
                    piece = SleepPiece(span: TimeSpan(earliest, end), segmentID: nil,
                                       note: "Get to bed soon after you land. Sleeping in a little is fine.", rules: ["Z4", "Z1"])
                }
            } else if night.start >= earliest {
                let shifted = abs(night.start.timeIntervalSince(s.usualBedtime(on: day, zone: zone))) > 60
                piece = SleepPiece(span: night, segmentID: nil,
                                   note: shifted ? "Bedtime moves toward local time step by step." : "Your usual sleep, on local time.",
                                   rules: shifted ? ["Z1", "C2"] : ["Z1"])
            }
            if var pc = piece {
                if let le = latestEnd {
                    guard pc.span.start < le else { day = Zone.startOfLocalDay(day, zone, addingDays: 1); continue }
                    if pc.span.end > le {
                        pc.span = TimeSpan(pc.span.start, le)
                        pc.note = "Shortened so you can get to the airport."
                        pc.rules.append("Z3")
                    }
                    if pc.span.duration < 2 * 3600 { day = Zone.startOfLocalDay(day, zone, addingDays: 1); continue }
                }
                out.append(pc)
            }
            day = Zone.startOfLocalDay(day, zone, addingDays: 1)
        }
        if nextHasPrep {
            let notBefore = max(earliest, out.last?.span.end ?? earliest)
            out += preTravelSleeps(trip: j + 1, usual: "Your usual sleep, on local time.", notBefore: notBefore)
        }
        return out
    }

    /// Times inside the travel window where main sleep is physically feasible. A layover only counts
    /// within one trip; the gap between two trips is a stop with its own nights.
    func feasibleTravelZones() -> [(TimeSpan, String?)] {
        var zones: [(TimeSpan, String?)] = []
        for (i, seg) in trip.segments.enumerated() {
            let usable = TimeSpan(seg.departure.adding(minutes: params.flightSettleMinutes), seg.arrival.adding(minutes: -params.flightDescentMinutes))
            if !usable.isEmpty { zones.append((usable, seg.id)) }
            if i + 1 < trip.segments.count, !tripStarts.contains(trip.segments[i + 1].id) {
                let layover = TimeSpan(seg.arrival.adding(hours: params.arrivalBufferHours), trip.segments[i + 1].departure.adding(hours: -params.airportBufferHours))
                if layover.duration >= 4 * 3600 { zones.append((layover, nil)) }  // long layover: hotel/lounge
            }
        }
        return zones
    }

    /// Body-night windows (habitual sleep at the estimated body clock) over the whole chain.
    func bodyNights(extendedEarly early: Double, late: Double) -> [TimeSpan] {
        var out: [TimeSpan] = []
        var day = Zone.startOfLocalDay(horizon.start, H, addingDays: -1)
        while day <= horizon.end {
            let base = s.usualBedtime(on: day, zone: H)
            let start = base.adding(hours: -track.phi(at: base.adding(hours: L / 2)))
            out.append(TimeSpan(start.adding(hours: -early), start.adding(hours: L + late)))
            day = Zone.startOfLocalDay(day, H, addingDays: 1)
        }
        return out
    }

    func travelSleeps() -> [SleepPiece] {
        let zones = feasibleTravelZones()
        let allowed = bodyNights(extendedEarly: 1, late: params.bodyNightLateExtensionHours)
        let rules = ["Z2", "C1"]
        var pieces: [SleepPiece] = []
        let tmins = bodyClockLowPoints()
        for (zone, segID) in zones {
            // Which way the clock is being pushed when this part of the journey starts.
            let sign = track.lightState(at: zone.start).sign
            var candidates: [TimeSpan] = []
            for a in allowed { if let x = zone.intersection(a) { candidates.append(x) } }
            // Merge overlapping candidates within this zone.
            for var c in mergeSpans(candidates) where c.duration >= 45 * 60 {
                // Moving later (westward), Z6: stay awake with light until shortly before the
                // body-clock low point, then sleep. Light before that point moves the clock later; light after
                // it would move it earlier, the wrong way. CDC: time in-flight sleep to the destination time.
                // Everything here comes from the traveller's own habit: the low point from their usual
                // wake (C1), the length from their usual sleep. Sleep starts a little before the low
                // point (people usually fall asleep ~1.3 h before it) and ends no later than a short
                // sleep-in past their body-clock wake, because sleep begun this late in the body night
                // runs short.
                if sign < 0, let t = tmins.first(where: { $0 > c.start && $0 < c.end }) {
                    let start = max(zone.start, t.adding(hours: -params.flightSleepLeadHours))
                    let bodyWake = t.adding(hours: params.tminHoursBeforeWake)
                    c = TimeSpan(start, min(zone.end, start.adding(hours: L), bodyWake.adding(hours: params.flightSleepInHours)))
                    guard c.duration >= 45 * 60 else { continue }
                }
                let capped = TimeSpan(c.start, min(c.end, c.start.adding(hours: L)))
                let note = segID != nil
                    ? (capped.duration < (L - 0.5) * 3600 ? "Sleep on this flight. It's shorter than usual, so rest when you can after you land." : "Sleep on this flight.")
                    : "Sleep during your layover if you can get a bed or quiet space."
                pieces.append(SleepPiece(span: capped, segmentID: segID, note: note, rules: rules + (sign < 0 ? ["Z6", "Z3"] : ["Z3"])))
            }
        }
        return pieces
    }

    func mergeSpans(_ spans: [TimeSpan]) -> [TimeSpan] {
        let sorted = spans.sorted { $0.start < $1.start }
        var out: [TimeSpan] = []
        for s in sorted {
            if let last = out.last, s.start <= last.end { out[out.count - 1] = TimeSpan(last.start, max(last.end, s.end)) }
            else { out.append(s) }
        }
        return out
    }

    // MARK: - Build

    /// Every recommendation over the whole chain, before it is cut into one plan per trip.
    func makeBlocks() -> [PlanBlock] {
        var blocks: [PlanBlock] = []

        // Sleep. Rest first (Z5): flight or layover sleep counts as main sleep only when it's long
        // enough and no ground night follows soon after. Otherwise it becomes an optional rest,
        // so the real night is spent in a bed.
        var ground = preTravelSleeps(trip: 0, usual: "Your usual sleep.")
        for j in trips.indices { ground += stopSleeps(j) }
        var travelMain: [SleepPiece] = []
        var rests: [SleepPiece] = []
        for t in travelSleeps() {
            let nextGround = ground.map(\.span.start).filter { $0 >= t.span.end }.min()
            let nightFollows = nextGround.map { $0.timeIntervalSince(t.span.end) < params.flightSleepMinGapHours * 3600 } ?? false
            if nightFollows || t.span.duration < params.flightMainSleepMinHours * 3600 {
                rests.append(SleepPiece(span: TimeSpan(t.span.start, min(t.span.end, t.span.start.adding(hours: params.restWindowMaxHours))),
                                        segmentID: t.segmentID, note: "", rules: ["Z5"]))
            } else {
                travelMain.append(t)
            }
        }

        // Z7: if main flight sleep ends well before the descent, offer an optional rest just before it.
        let existing = (ground + travelMain + rests).map(\.span)
        for t in travelMain {
            guard let id = t.segmentID, let seg = trip.segments.first(where: { $0.id == id }) else { continue }
            let descent = seg.arrival.adding(minutes: -params.flightDescentMinutes)
            guard descent.timeIntervalSince(t.span.end) >= params.preLandingRestMinGapHours * 3600 else { continue }
            let span = TimeSpan(descent.adding(hours: -params.preLandingRestHours), descent)
            guard !(existing + rests.map(\.span)).contains(where: { $0.overlaps(span) }) else { continue }
            rests.append(SleepPiece(span: span, segmentID: id, note: "pre-landing", rules: ["Z7"]))
        }
        var sleeps = ground + travelMain
        sleeps.sort { $0.span.start < $1.span.start }
        // Defensive: drop any piece overlapping an earlier one (keeps invariants simple).
        var nonOverlapping: [SleepPiece] = []
        for s in sleeps where !(nonOverlapping.last.map { $0.span.overlaps(s.span) } ?? false) { nonOverlapping.append(s) }
        sleeps = nonOverlapping
        let sleepSpans = sleeps.map(\.span)

        // Light windows (rules C1, L1, L2, L3)
        let circadian = lightWindows()
        let restSpans = rests.map(\.span)
        // L3 applies before every main sleep, on the ground or on a flight (rules-2026.12.2; before that,
        // only ground sleep got it, which left an empty hour before flight sleep).
        let windDowns = sleeps.map { TimeSpan($0.span.start.adding(hours: -params.windDownHours), $0.span.start) }
        // Rest first (L4): no light-seeking in the hours just before a planned sleep, so it doesn't
        // make falling asleep harder. Light may otherwise fall at any hour the plan needs.
        let beforeSleep = sleepSpans.map { TimeSpan($0.start.adding(hours: -params.noLightBeforeSleepHours), $0.start) }
        // Priority: sleep > rest > circadian reduce > prioritise > wind-down > helpful.
        let reduceSpans = mergeSpans(circadian.filter { $0.kind == .reduceLight }.flatMap { $0.span.subtracting(sleepSpans) })
        let prioritizeSpans = mergeSpans(circadian.filter { $0.kind == .prioritizeLight }.flatMap { $0.span.subtracting(sleepSpans + restSpans + reduceSpans + beforeSleep) })
        let windDownSpans = mergeSpans(windDowns.flatMap { $0.subtracting(sleepSpans + reduceSpans + prioritizeSpans) })
        let helpfulSpans = mergeSpans(circadian.filter { $0.kind == .lightHelpful }.flatMap { $0.span.subtracting(sleepSpans + restSpans + reduceSpans + prioritizeSpans + windDownSpans + beforeSleep) })

        // Naps (rule N1) — avoid prioritise-light windows, rests and airport logistics.
        let naps = napWindows(sleeps: sleepSpans, avoid: prioritizeSpans + restSpans.map { TimeSpan($0.start.adding(hours: -2), $0.end.adding(hours: 2)) })

        // L1's reduce window is never drawn across the sleep lane (above), but a traveller awake inside it
        // needs to know: the sleep block carries the time instead. Flight sleep is left out: Z6 governs it.
        let rawReduce = mergeSpans(circadian.filter { $0.kind == .reduceLight }.map(\.span))
        for s in sleeps {
            var sleep = block(.sleep, s.span, title: "Sleep", detail: s.note, rules: s.rules, segmentID: s.segmentID)
            if s.segmentID == nil, let night = nightLightNote(for: s.span, reduce: rawReduce, zoneID: sleep.zoneID) {
                (sleep.extraNote, sleep.extraNoteUntil) = (night.note, night.until)
            }
            blocks.append(sleep)
        }
        for r in rests {
            blocks.append(block(.nap, r.span, title: "Optional rest",
                                detail: r.rules.contains("Z7")
                                    ? "Rest or doze before landing if you can, up to about 90 min. It makes the day after you land easier."
                                    : r.segmentID != nil
                                    ? "Rest or doze if you can, up to about 90 min. Your main sleep comes after you land, in a bed."
                                    : "Rest if you can find a quiet space, up to about 90 min. Your main sleep comes later, in a bed.",
                                minutes: 20...90, optional: true, rules: r.rules, segmentID: r.segmentID))
        }
        for (n, detail) in naps {
            blocks.append(block(.nap, n, title: "Optional nap", detail: detail, minutes: 20...30, optional: true, rules: ["N1"], segmentID: trip.segment(airborneAt: n.start)?.id))
        }
        for r in reduceSpans.flatMap(splitAtFlights) {
            let seg = trip.segment(airborneAt: r.start)
            blocks.append(block(.reduceLight, r, title: "Keep light low",
                                detail: seg != nil ? "Window shade down, use an eye mask, keep screens dim." : "Dim the lights. Outdoors, sunglasses help, but not while driving.",
                                rules: ["L1", "C1"], segmentID: seg?.id))
        }
        for w in windDownSpans.flatMap(splitAtFlights) {
            let seg = trip.segment(airborneAt: w.start)
            blocks.append(block(.reduceLight, w, title: "Wind down",
                                detail: seg != nil ? "Screens dim and the reading light off. Get your eye mask and earplugs ready." : "Dim the lights and slow down before bed.",
                                rules: ["L3"], segmentID: seg?.id))
        }
        blocks += explainingEveningLight(prioritizeSpans.flatMap(splitAtFlights).flatMap { lightBlocks(.prioritizeLight, $0) }, sleeps: sleeps)
        for h in helpfulSpans.flatMap(splitAtFlights) { blocks += lightBlocks(.lightHelpful, h) }

        // Caffeine (rules K1, K2, K3)
        if prefs.caffeine != .none { blocks += caffeineBlocks(sleeps: sleepSpans, naps: naps.map(\.0) + restSpans) }

        // Melatonin (rules M1, M3): timing advice, only for a traveller who opted in.
        if prefs.usesMelatonin { blocks += melatoninBlocks(sleeps: sleeps) }

        // Flights (context)
        for s in trip.segments {
            blocks.append(PlanBlock(id: "flight-\(s.id)", kind: .flight, start: s.departure, end: s.arrival,
                                    title: s.flightNumber != nil ? "\(s.displayFlight) · \(s.origin) → \(s.destination)" : "\(s.origin) → \(s.destination)",
                                    detail: "Flight", recommendedMinutes: nil, isOptional: false, ruleIDs: [],
                                    zoneID: s.originZoneID, segmentID: s.id))
        }

        return blocks
    }

    /// What to do if awake inside the longest overlap of this sleep with a wrong-direction light window.
    /// Nil when the overlap is under 30 min, the plan isn't shifting then, or light is only optional.
    func nightLightNote(for sleep: TimeSpan, reduce: [TimeSpan], zoneID: String) -> (note: String, until: Date)? {
        guard let overlap = reduce.compactMap({ sleep.intersection($0) }).max(by: { $0.duration < $1.duration }),
              overlap.duration >= 30 * 60 else { return nil }
        let (sign, gentle) = track.lightState(at: overlap.start)
        guard sign != 0, !gentle else { return nil }
        let until = Self.hhmm(overlap.end, zoneID)
        let note = sign < 0
            ? "If you wake before \(until), keep the lights off and stay in bed. Light before then pulls your body clock the wrong way."
            : "If you're still awake, keep the lights low until \(until). Light before then pulls your body clock the wrong way."
        return (note, overlap.end)
    }

    /// On the first evenings of a westward stop that have a light block inside the traveller's estimated
    /// body night, the block says why it is there. The block must fall in that body night: the line claims
    /// the body clock "still thinks it's the middle of the night", so it is only shown where the estimate
    /// says exactly that. On a large westward shift the block can sit in the local afternoon and the line
    /// is still right; in the local evening after the estimate has caught up it would be wrong, and isn't
    /// shown. A block may still be in pieces here (daylight, then dark), so evenings are counted, not
    /// pieces. `blocks` must be in time order.
    func explainingEveningLight(_ blocks: [PlanBlock], sleeps: [SleepPiece]) -> [PlanBlock] {
        let bodyNight = bodyNights(extendedEarly: 0, late: 0)
        var explained: [Int: Set<Date>] = [:]   // per stop: the bedtimes of the evenings that carry the line
        return blocks.map { block in
            guard block.segmentID == nil else { return block }
            let (sign, gentle) = track.lightState(at: block.start)
            guard sign < 0, !gentle,
                  let stop = track.stops.last(where: { $0.arrival <= block.start }), !stop.isShort, stop.sign < 0,
                  let bed = sleeps.first(where: { $0.segmentID == nil && $0.span.start > block.start })?.span.start,
                  bed.timeIntervalSince(block.end) <= 6 * 3600,
                  bodyNight.contains(where: { block.span.overlaps($0) }) else { return block }
            var evenings = explained[stop.tripIndex] ?? []
            guard evenings.contains(bed) || evenings.count < params.bodyNightLightExplainBlocks else { return block }
            evenings.insert(bed)
            explained[stop.tripIndex] = evenings
            var x = block
            x.extraNote = Self.appending(x.extraNote, "Feeling sleepy around now is normal: your body clock still thinks it's the middle of the night. Staying up in bright light is what moves it later, so try not to doze off before your planned bedtime.")
            return x
        }
    }

    // MARK: - Best light (rule L2)

    /// The hour inside each prioritise-light window where the response curves put the strongest effect,
    /// from the same low points and direction as `lightWindows()`.
    func bestLightSlices() -> [TimeSpan] {
        bodyClockLowPoints().compactMap { t in
            let (sign, gentle) = track.lightState(at: t)
            guard sign != 0, !gentle else { return nil }
            let start = t.adding(hours: sign > 0 ? params.bestLightAfterTminHours : -params.bestLightBeforeTminHours)
            return TimeSpan(start, start.adding(hours: params.bestLightSliceHours))
        }
    }

    /// Names the best 30–60 min on every prioritise-light block on the ground, and says what to do
    /// indoors. A block under 40 min is already that short, so it gets no time named. When less than
    /// 30 min of the slice is left in the block (a flight, sunrise or sleep cut it), the block's first
    /// hour is named instead.
    ///
    /// Blocks on a flight are left alone. The timeline draws a block's times in `clockZoneID(at:)`,
    /// the place last landed, while `PlanBlock.zoneID` is `zoneID(at:)`, which switches to the
    /// destination at takeoff: naming a clock time in flight would contradict the slot it sits on.
    /// The app avoids clock times in flight for the same reason (see `NotificationPlanner`).
    func namingBestLight(_ blocks: [PlanBlock], slices: [TimeSpan]) -> [PlanBlock] {
        blocks.map { block in
            guard block.kind == .prioritizeLight, block.segmentID == nil else { return block }
            var x = block
            if block.span.duration >= 40 * 60 {
                let overlap = slices.compactMap { block.span.intersection($0) }.max { $0.duration < $1.duration }
                let best = overlap.flatMap { $0.duration >= 30 * 60 ? $0 : nil }
                    ?? TimeSpan(block.start, min(block.end, block.start.adding(hours: params.bestLightSliceHours)))
                x.extraNote = Self.appending(x.extraNote, "Best 30–60 min: \(Self.hhmm(best.start, block.zoneID))–\(Self.hhmm(best.end, block.zoneID)).")
            }
            if block.segmentID == nil {
                x.extraNote = Self.appending(x.extraNote, "If you can't get outside then, sit by the brightest window you can or turn every light on for that time: weaker than daylight, but much better than nothing.")
            }
            return x
        }
    }

    // MARK: - Plans

    /// One plan per trip. The earlier plan ends where the next begins; both come from the same calculation.
    func buildPlans() -> [Plan] {
        let all = makeBlocks()
        let n = trips.count
        let slices = bestLightSlices()
        // A hand-off at local midnight would cut that night's sleep in two: move it to when the sleep ends.
        let groundSleeps = all.filter { $0.kind == .sleep && $0.segmentID == nil }
        let boundaries = (0..<max(0, n - 1)).map { k -> Date in
            let b = ChainLinker.boundary(after: k, trips: trips, params: params)
            guard let night = groundSleeps.first(where: { $0.start < b && b < $0.end }) else { return b }
            return min(night.end, trips[k + 1].departure)
        }
        // A plan covers at most `postArrivalDays` full days after its own last arrival. If the next trip's
        // preparation starts later than that, the days in between have no plan; the next plan still starts
        // at its preparation and carries the body-clock estimate on.
        let ends = trips.indices.map { k -> Date in
            guard k < n - 1 else { return horizon.end }
            let cap = Zone.startOfLocalDay(trips[k].arrival, trips[k].destinationZoneID, addingDays: params.postArrivalDays + 1)
            return min(boundaries[k], cap)
        }
        return trips.indices.map { k in
            let span = TimeSpan(k == 0 ? horizon.start : boundaries[k - 1], ends[k])
            let mine = Set(trips[k].segments.map(\.id))
            var blocks = all.compactMap { blk -> PlanBlock? in
                if blk.kind == .flight { return blk.segmentID.map(mine.contains) == true ? blk : nil }
                // A dose is never cut in two: it stays whole in the plan that holds its start.
                if blk.kind == .melatonin { return span.contains(blk.start) ? blk : nil }
                guard let c = blk.span.intersection(span) else { return nil }
                var x = blk; x.start = c.start; x.end = c.end; return x
            }
            blocks.sort { ($0.start, $0.kind.rawValue, $0.end) < ($1.start, $1.kind.rawValue, $1.end) }
            // The best-slice line (L2) is added after the join, so a joined slot carries exactly one. The
            // evening-sleepiness line is added before it and carried through the merge; keep that order.
            blocks = namingBestLight(Self.joinTouchingLight(blocks), slices: slices)

            let stop = track.stops[k]
            let direction: ShiftDirection = stop.isShort ? .none : stop.sign > 0 ? .advance : stop.sign < 0 ? .delay : .none
            let shift = stop.isShort ? 0 : stop.shift
            let residual = (track.residual(stop, at: span.end) * 10).rounded() / 10
            let strat = PlanStrategy(zoneDifferenceHours: trips[k].zoneChangeHours, direction: direction, shiftHours: shift, estimatedResidualAtEndHours: residual)

            var plan = Plan(id: planID(slice: k), ruleVersion: RuleBook.version, tripID: trips[k].id, tripFingerprint: trips[k].fingerprint,
                            preferences: prefs, trip: trips[k], horizon: span, strategy: strat, blocks: blocks,
                            warnings: warnings(slice: k, strategy: strat, boundaries: boundaries, ends: ends))
            if k > 0 {
                plan.previousTripID = trips[k - 1].id; plan.previousTripTitle = trips[k - 1].title
                plan.startMisalignmentHours = (track.misalignment(zone: trips[k].originZoneID, at: span.start) * 10).rounded() / 10
            }
            if k < n - 1 { plan.nextTripID = trips[k + 1].id; plan.nextTripTitle = trips[k + 1].title }
            return plan
        }
    }

    func warnings(slice k: Int, strategy strat: PlanStrategy, boundaries: [Date], ends: [Date]) -> [PlanWarning] {
        let stop = track.stops[k]
        var w: [PlanWarning] = []
        if stop.isShort {
            let city = Airports.lookup(trips[k].last.destination)?.city ?? trips[k].last.destination
            w.append(.init(severity: .info, message: "You're in \(city) for under \(Int(params.shortStayDays)) days, so the plan doesn't try to move your body clock to local time. Sleep on local night and use the caffeine times to protect it."))
        } else {
            if stop.shift >= params.largeShiftWarning {
                w.append(.init(severity: .caution, message: "This is a very large time change (\(Self.fmtH(stop.shift)) h). The plan's direction is chosen by a rule of thumb, so treat it as less certain."))
            }
            if strat.direction == .none {
                w.append(.init(severity: .info, message: "The time difference is small, so the plan simply follows local time."))
            }
        }
        if k > 0 {
            let m = abs(track.misalignment(zone: trips[k].originZoneID, at: boundaries[k - 1]))
            let prev = trips[k - 1].title
            w.append(.init(severity: .info, message: m >= 0.5
                ? "This plan carries on from \(prev). At the start your body clock is estimated to be about \(Self.fmtH((m * 10).rounded() / 10)) h from local time."
                : "This plan carries on from \(prev). At the start your body clock is estimated to be close to local time."))
        }
        if k < trips.count - 1 {
            let next = "Your \(trips[k + 1].title) plan starts \(Self.dayLabel(boundaries[k], trips[k + 1].originZoneID))"
            if ends[k] < boundaries[k] {
                // The plan ends before the next one starts: say how the traveller stands and what to do until then,
                // the same way the last plan of a chain does, so the advice follows the direction of this stop.
                var m = "This plan covers \(params.postArrivalDays) days after arrival."
                if strat.direction != .none && strat.estimatedResidualAtEndHours >= 0.5 {
                    m += " Using population averages, your body clock may still be about \(Self.fmtH(strat.estimatedResidualAtEndHours)) h from local time when it ends. \(strat.afterPlanAdvice)"
                }
                w.append(.init(severity: .info, message: "\(m) \(next) and carries on from there."))
            } else {
                w.append(.init(severity: .info, message: "\(next) and carries on from here."))
            }
        } else if strat.direction != .none && strat.estimatedResidualAtEndHours >= 0.5 {
            w.append(.init(severity: .info, message: "This plan covers \(params.postArrivalDays) days after arrival. Using population averages, your body clock may still be about \(Self.fmtH(strat.estimatedResidualAtEndHours)) h from local time when it ends. \(strat.afterPlanAdvice)"))
        }
        return w
    }

    static func dayLabel(_ d: Date, _ zoneID: String) -> String {
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: zoneID); f.locale = Locale(identifier: "en_GB"); f.dateFormat = "EEE d MMM"
        return f.string(from: d)
    }

    static func hhmm(_ d: Date, _ zoneID: String) -> String {
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: zoneID); f.locale = Locale(identifier: "en_GB"); f.dateFormat = "HH:mm"
        return f.string(from: d)
    }

    // MARK: Joining light slots

    /// Light advice is cut at takeoff, landing, sunrise and sunset so each piece can carry the right
    /// text. To the traveller that is one slot, so neighbouring light blocks of the same kind whose
    /// times touch are joined into one. Different kinds stay apart.
    static func joinTouchingLight(_ sorted: [PlanBlock]) -> [PlanBlock] {
        let joinable: Set<BlockKind> = [.prioritizeLight, .lightHelpful, .reduceLight]
        var out: [PlanBlock] = []
        var runs: [BlockKind: Int] = [:]   // index in `out` of the open run for each kind
        for blk in sorted {
            guard joinable.contains(blk.kind) else { out.append(blk); continue }
            if let i = runs[blk.kind], abs(out[i].end.timeIntervalSince(blk.start)) < 1 {
                out[i] = merge(out[i], blk)
            } else {
                runs[blk.kind] = out.count
                out.append(blk)
            }
        }
        return out
    }

    private static func merge(_ a: PlanBlock, _ b: PlanBlock) -> PlanBlock {
        var m = a
        m.end = max(a.end, b.end)
        m.ruleIDs = a.ruleIDs + b.ruleIDs.filter { !a.ruleIDs.contains($0) }
        m.isOptional = a.isOptional && b.isOptional
        m.extraNote = a.extraNote ?? b.extraNote
        if a.segmentID != b.segmentID { m.segmentID = nil }
        if a.recommendedMinutes != b.recommendedMinutes { m.recommendedMinutes = a.recommendedMinutes ?? b.recommendedMinutes }
        if a.title != b.title || a.detail != b.detail {
            switch a.kind {
            case .prioritizeLight:
                m.title = "Get light"
                m.detail = "Get as much light as you can: outside if it's light, bright indoor light if it's dark, and the window shade and reading light on a plane. A phone screen isn't enough."
            case .lightHelpful:
                m.title = "Light helpful"
                m.detail = "Light helps now, but it's optional: daylight if it's up, ordinary bright indoor light otherwise, and the window shade and reading light on a plane."
            default:
                m.title = "Keep light low"
                m.detail = "Dim the lights and slow down. Outdoors, sunglasses help, but not while driving. On a plane, put the window shade down, use an eye mask and keep screens dim."
            }
        }
        return m
    }

    func block(_ kind: BlockKind, _ span: TimeSpan, title: String, detail: String, minutes: ClosedRange<Int>? = nil,
               optional: Bool = false, rules: [String], segmentID: String? = nil) -> PlanBlock {
        PlanBlock(id: "\(kind.rawValue)-\(Int(span.start.timeIntervalSince1970))", kind: kind, start: span.start, end: span.end,
                  title: title, detail: detail, recommendedMinutes: minutes, isOptional: optional, ruleIDs: rules,
                  zoneID: trip.zoneID(at: span.start), segmentID: segmentID)
    }

    // MARK: Light

    struct RawLight { var kind: BlockKind; var span: TimeSpan }

    /// Estimated body-clock low points (rule C1), one per day, moving with the estimated clock.
    func bodyClockLowPoints() -> [Date] {
        var out: [Date] = []
        var day = Zone.startOfLocalDay(horizon.start, H, addingDays: -1)
        let last = horizon.end.adding(hours: 24)
        while day < last {
            let nominal = localInstant(day, H, minutes: Double(prefs.wakeTime.minutesSinceMidnight) - params.tminHoursBeforeWake * 60)
            var t = nominal
            for _ in 0..<3 { t = nominal.adding(hours: -track.phi(at: t)) }   // fixed-point: Tmin moves with the clock
            out.append(Self.round15(t))
            day = Zone.startOfLocalDay(day, H, addingDays: 1)
        }
        return out
    }

    func lightWindows() -> [RawLight] {
        var out: [RawLight] = []
        for t in bodyClockLowPoints() {
            let (sign, gentle) = track.lightState(at: t)
            if sign == 0 { continue }
            if gentle {
                // A stop under 2 days: light is optional, on the side of the low point that moves the clock toward the next long stop.
                out.append(RawLight(kind: .lightHelpful, span: sign > 0 ? TimeSpan(t, t.adding(hours: 5)) : TimeSpan(t.adding(hours: -5), t)))
            } else if sign > 0 {
                out.append(RawLight(kind: .reduceLight, span: TimeSpan(t.adding(hours: -params.lightReduceHours), t)))
                out.append(RawLight(kind: .prioritizeLight, span: TimeSpan(t, t.adding(hours: 5))))
                out.append(RawLight(kind: .lightHelpful, span: TimeSpan(t.adding(hours: 5), t.adding(hours: 8))))
            } else {
                out.append(RawLight(kind: .lightHelpful, span: TimeSpan(t.adding(hours: -8), t.adding(hours: -5))))
                out.append(RawLight(kind: .prioritizeLight, span: TimeSpan(t.adding(hours: -5), t)))
                out.append(RawLight(kind: .reduceLight, span: TimeSpan(t, t.adding(hours: params.lightReduceHours))))
            }
        }
        return out
    }

    /// Cuts a span at every takeoff and landing, so in-flight and ground advice stay separate blocks.
    func splitAtFlights(_ s: TimeSpan) -> [TimeSpan] {
        let cuts = trip.segments.flatMap { [$0.departure, $0.arrival] }.filter { s.start < $0 && $0 < s.end }.sorted()
        var out: [TimeSpan] = []
        var a = s.start
        for c in cuts { out.append(TimeSpan(a, c)); a = c }
        out.append(TimeSpan(a, s.end))
        return out
    }

    func lightBlocks(_ kind: BlockKind, _ span: TimeSpan) -> [PlanBlock] {
        if let seg = trip.segment(airborneAt: span.start) {
            return [block(kind, span, title: kind == .prioritizeLight ? "Seek light" : "Light helpful",
                          detail: "Open the window shade if it's light outside, and use the reading light.", minutes: kind == .prioritizeLight ? 30...60 : nil,
                          optional: kind == .lightHelpful, rules: ["L1", "L2"], segmentID: seg.id)]
        }
        let zone = trip.zoneID(at: span.start)
        let place = (span.start < trip.departure ? Airports.lookup(trip.first.origin) : nil)
            ?? Airports.lookup(trip.segments.last(where: { $0.arrival <= span.start })?.destination)
            ?? Airports.representative(forZone: zone)
        guard let place else {
            return [block(kind, span, title: kind == .prioritizeLight ? "Bright light" : "Light helpful", detail: "Bright light helps now.", rules: ["L1"])]
        }
        return Solar.splitByDaylight(span, latitude: place.latitude, longitude: place.longitude).map { piece, day in
            switch (kind, day) {
            case (.prioritizeLight, true):
                return block(kind, piece, title: "Get daylight", detail: "Try to spend 30–60 min outside in this window. Don't look directly at the sun.", minutes: 30...60, rules: ["L1", "L2"])
            case (.prioritizeLight, false):
                return block(kind, piece, title: "Bright light", detail: "It's dark outside, so use bright indoor light; a phone screen isn't enough.", minutes: 30...60, rules: ["L1", "L2"])
            case (_, true):
                return block(kind, piece, title: "Light helpful", detail: "Daylight now also helps. Optional.", optional: true, rules: ["L1", "L2"])
            default:
                return block(kind, piece, title: "Light helpful", detail: "Ordinary bright indoor light is fine. Optional.", optional: true, rules: ["L1", "L2"])
            }
        }
    }

    // MARK: Melatonin (rules M1, M3)

    /// Doses for the final ground sleeps. Advice only: the body-clock estimate doesn't change.
    func melatoninBlocks(sleeps: [SleepPiece]) -> [PlanBlock] {
        let afternoon = prefs.melatoninAfternoonDose
        let flights = trip.segments
        var out: [PlanBlock] = []
        for s in sleeps {
            // Only nights in a bed after landing (Z1): not preparation nights, nights at home, or sleep on a flight.
            guard s.segmentID == nil, s.rules.contains("Z1") else { continue }
            // Only while the plan is still moving the body clock, at a stop of 2 days or more.
            let (sign, gentle) = track.lightState(at: s.span.start)
            guard sign != 0, !gentle else { continue }
            let stop = track.stops.last { $0.arrival <= s.span.start }
            if afternoon, sign > 0, let stop,
               let t = afternoonDoseTime(night: s, zone: stop.zoneID, notBefore: stop.arrival, sleeps: sleeps, flights: flights) {
                out.append(afternoonBlock(at: t))
                continue
            }
            if s.rules.contains("Z4") {
                out.append(block(.melatonin, TimeSpan(s.span.start, s.span.start.adding(minutes: 15)), title: "Melatonin",
                                 detail: "Take it once you're in bed: a low dose, 0.5–1 mg is usually enough. Don't drive for 4–5 h after.",
                                 rules: ["M1", "M2"]))
            } else {
                out.append(block(.melatonin, TimeSpan(s.span.start.adding(minutes: -params.melatoninLeadMinutes), s.span.start), title: "Melatonin",
                                 detail: "Take it now, 30 min before bed: a low dose, 0.5–1 mg is usually enough. Don't drive for 4–5 h after.",
                                 rules: ["M1", "M2"]))
            }
        }
        // Eastward preparation nights at home (M3 only): the bedtime has moved earlier.
        if afternoon {
            for s in sleeps where s.segmentID == nil && s.rules.contains("P1") {
                guard let k = trips.indices.first(where: { s.span.start < trips[$0].departure }),
                      let p = track.p1[k], p.sign > 0, p.step > 0,
                      !track.lightState(at: s.span.start).gentle else { continue }
                if let t = afternoonDoseTime(night: s, zone: trips[k].originZoneID, notBefore: nil, sleeps: sleeps, flights: flights) {
                    out.append(afternoonBlock(at: t))
                }
            }
        }
        return out
    }

    /// M3: about 4.5 h before the body clock's bedtime for this night, never before 12:00 local. Nil when it
    /// doesn't fit (then the bedtime dose stays, or on a preparation night there's no dose).
    func afternoonDoseTime(night s: SleepPiece, zone: String, notBefore arrival: Date?, sleeps: [SleepPiece], flights: [FlightSegment]) -> Date? {
        let evening = Zone.startOfLocalDay(s.span.start.adding(hours: -12), zone)
        let m = track.misalignment(zone: zone, at: s.span.start)
        let bodyBed = self.s.usualBedtime(on: evening, zone: zone).adding(hours: m)
        let raw = bodyBed.adding(hours: -params.melatoninAfternoonHoursBeforeBodyBed)
        let t = max(raw, localInstant(evening, zone, minutes: params.melatoninEarliestLocalMinutes))
        guard t <= s.span.start.adding(minutes: -(params.melatoninLeadMinutes + params.melatoninAfternoonMarginMinutes)) else { return nil }
        if let a = arrival, !(a < t) { return nil }
        if flights.contains(where: { $0.span.contains(t) }) { return nil }
        if sleeps.contains(where: { $0.span.contains(t) }) { return nil }
        let previousEnd = sleeps.filter { $0.segmentID == nil && $0.span.end <= s.span.start }.map(\.span.end).max()
        if let e = previousEnd, !(t > e) { return nil }
        return t
    }

    func afternoonBlock(at t: Date) -> PlanBlock {
        block(.melatonin, TimeSpan(t, t.adding(minutes: 15)), title: "Melatonin",
              detail: "Take 0.5 mg now, about 4½ hours before your body clock's bedtime. This low dose helps move your clock earlier. It can make you sleepy: don't drive for 4–5 h after.",
              rules: ["M3", "M2"])
    }

    // MARK: Naps

    /// Sleeps that start later than the midpoint of the body night they belong to: the plan kept the
    /// traveller awake past what their body clock treats as the middle of its night. A body night with no
    /// sleep in it at all counts too, through the first sleep that follows it. N1's third trigger.
    func sleepsStartedPastBodyMidnight(_ sleeps: [TimeSpan]) -> Set<Date> {
        var out: Set<Date> = []
        let nights = bodyNights(extendedEarly: 0, late: 0)
        for (i, night) in nights.enumerated() where horizon.contains(night.start) {
            // Only a sleep that belongs to this body night counts: the next one at the latest, never a
            // sleep days away, which would mean the plan has no night here at all.
            let cap = i + 1 < nights.count ? nights[i + 1].start : night.start.adding(hours: 24)
            guard let s = sleeps.first(where: { $0.start >= night.start }), s.start < cap else { continue }
            if s.start > night.start.adding(hours: L * params.napBodyMidpointFraction) { out.insert(s.start) }
        }
        return out
    }

    func napWindows(sleeps: [TimeSpan], avoid: [TimeSpan]) -> [(TimeSpan, String)] {
        var logistics: [TimeSpan] = []
        for s in trip.segments {
            logistics.append(TimeSpan(s.departure.adding(hours: -params.airportBufferHours), s.departure.adding(minutes: params.flightSettleMinutes)))
            logistics.append(TimeSpan(s.arrival.adding(minutes: -params.flightDescentMinutes), s.arrival.adding(hours: params.arrivalBufferHours)))
        }
        var out: [(TimeSpan, String)] = []
        let pastBodyMidpoint = sleepsStartedPastBodyMidnight(sleeps)
        for (a, b) in zip(sleeps, sleeps.dropFirst()) {
            let awake = TimeSpan(a.end, b.start)
            // Offer naps on days notably longer than usual, after a night the plan schedules short, or after
            // a night the plan starts past the middle of the body night.
            let threshold = max(params.napAwakeThresholdHours, 24 - L + params.napExtraAwakeHours)
            let longDay = awake.duration >= threshold * 3600
            let deficit = max(L * params.shortNightDeficitFraction, params.shortNightMinDeficitHours)
            let shortNight = a.duration <= (L - deficit) * 3600 + 1   // 1 s of slack for rounding in L
            let keptUpLate = pastBodyMidpoint.contains(a.start)
            guard longDay || shortNight || keptUpLate else { continue }
            let allowedSpan = TimeSpan(a.end.adding(hours: 6), b.start.adding(hours: -params.napMinGapBeforeSleepHours))
            guard !allowedSpan.isEmpty else { continue }
            let pieces = allowedSpan.subtracting(logistics + avoid)
            guard let best = pieces.max(by: { $0.duration < $1.duration }), best.duration >= 30 * 60 else { continue }
            // Latest part of the allowed range: most useful on long travel days, still ≥ 5 h before sleep.
            let detail: String
            if shortNight && !longDay {
                detail = "Your last sleep was about \(Self.minutes(a.duration / 3600)), shorter than your usual \(Self.minutes(L)). A short nap of 20–30 min any time in this window is fine if you need it. The window isn't a sleep length."
            } else if keptUpLate && !longDay {
                detail = "The plan kept you up past the middle of your body clock's night, so today may feel heavier than its length suggests. A short nap of 20–30 min any time in this window is fine if you need it. The window isn't a sleep length."
            } else {
                detail = "A short nap of 20–30 min, any time in this window, if you need it. The window isn't a sleep length."
            }
            out.append((TimeSpan(max(best.start, best.end.adding(hours: -params.napWindowMaxHours)), best.end), detail))
        }
        return out
    }

    // MARK: Caffeine

    func caffeineBlocks(sleeps: [TimeSpan], naps: [TimeSpan]) -> [PlanBlock] {
        var out: [PlanBlock] = []
        let cutoffH = prefs.caffeineSensitive ? params.caffeineCutoffSensitiveHours : params.caffeineCutoffHours
        for (a, b) in zip(sleeps, sleeps.dropFirst()) {
            let awake = TimeSpan(a.end, b.start)
            let cutoff = b.start.adding(hours: -cutoffH)
            if cutoff > awake.start {
                let napHoles = naps.map { TimeSpan($0.start.adding(hours: -params.caffeineBeforeNapHours), $0.end) }
                for ok in TimeSpan(awake.start, cutoff).subtracting(napHoles) where ok.duration >= 30 * 60 {
                    out.append(block(.caffeineOK, ok, title: "Caffeine OK",
                                     detail: "If you want it: your usual amount, earlier rather than later. This isn't a cue to keep drinking.",
                                     optional: true, rules: ["K1", "K2"], segmentID: trip.segment(airborneAt: ok.start)?.id))
                }
            }
            let avoid = TimeSpan(max(cutoff, awake.start), awake.end)
            if avoid.duration >= 30 * 60 {
                out.append(block(.caffeineAvoid, avoid, title: "No caffeine",
                                 detail: "Skip coffee, tea, cola and energy drinks to protect your next sleep.",
                                 rules: ["K1", "K3"], segmentID: trip.segment(airborneAt: avoid.start)?.id))
            }
        }
        return out
    }

    static func minutes(_ h: Double) -> String {
        let m = Int((h * 60).rounded())
        return m % 60 == 0 ? "\(m / 60) h" : (m < 60 ? "\(m) min" : "\(m / 60) h \(m % 60) min")
    }

    // MARK: Determinism

    /// Same chain + trip + preferences + rule version ⇒ same id.
    func planID(slice k: Int) -> String {
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        enc.dateEncodingStrategy = .secondsSince1970
        var data = (try? enc.encode(trips)) ?? Data()
        data += Data(trips[k].id.utf8)
        data += (try? enc.encode(prefs)) ?? Data()
        data += Data(RuleBook.version.utf8)
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in data { hash ^= UInt64(byte); hash &*= 0x100000001b3 }
        return String(hash, radix: 16)
    }
}
