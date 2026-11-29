import Foundation

// Presentation logic for the vertical timeline, kept here (pure Foundation) so it can be tested.
// Geometry is continuous in elapsed time: a time-zone change relabels the clock, it never moves
// or resizes a block.

extension Trip {
    /// The zone of the most recently reached place: the origin until the first landing, then each
    /// arrival airport from the exact landing instant until the next landing (through transit and the
    /// following flight). Differs from `zoneID(at:)`, which switches to the destination at takeoff.
    public func clockZoneID(at date: Date) -> String {
        var zone = first.originZoneID
        for s in segments where s.arrival <= date { zone = s.destinationZoneID }
        return zone
    }

    /// Airport code of the most recently reached place (see `clockZoneID(at:)`).
    public func clockAirport(at date: Date) -> String {
        var code = first.origin
        for s in segments where s.arrival <= date { code = s.destination }
        return code
    }

    /// City name for the clock label: the airport's city, or the zone's city if the airport is unknown.
    public func clockCity(at date: Date) -> String {
        Airports.lookup(clockAirport(at: date))?.city ?? TimelineLayout.cityName(clockZoneID(at: date))
    }
}

public enum FlightEventKind: String, Sendable, Hashable { case takeoff, landing }

public struct FlightEvent: Sendable, Hashable, Identifiable {
    public var kind: FlightEventKind
    public var date: Date
    public var segment: FlightSegment
    /// Airport where the event happens and the zone its local time is shown in.
    public var airport: String
    public var zoneID: String
    public var id: String { "\(kind.rawValue)-\(segment.id)" }
}

public struct TimelineDay: Sendable, Hashable, Identifiable {
    /// Position in the plan; unique even if a date repeats (westward across the date line).
    public var index: Int
    public var span: TimeSpan
    /// Local date of the clock zone at the start of this day.
    public var year: Int, month: Int, day: Int
    public var zoneIDAtStart: String
    /// Last local date lived on the ground in this day (at the end, or at the takeoff if the day ends
    /// in the air or at a landing). Differs from the start date only on a travel day that keeps an
    /// eastward date-line jump inside it (see `days(for:)`).
    public var endYear: Int, endMonth: Int, endDay: Int
    public var zoneIDAtEnd: String
    /// The same local date as an earlier day (flying west across the date line).
    public var repeatsDate: Bool
    public var id: Int { index }

    /// True when the day starts on one local date and ends on a later or earlier one.
    public var spansDates: Bool { (year, month, day) != (endYear, endMonth, endDay) }
    /// An instant on the day's last local date (in `zoneIDAtEnd`), for formatting it.
    public var lastInstant: Date
}

/// The night's sleep when it starts after the midnight that ends a day, shown on that midnight line.
public struct SleepAfterMidnight: Sendable, Hashable {
    public var start: Date
    /// Zone the start time is shown in (the clock zone when the sleep starts).
    public var zoneID: String
    /// The flight the sleep is on, if any.
    public var segment: FlightSegment?
}

public struct TimelineLabel: Sendable, Hashable {
    public enum Kind: Sendable, Hashable { case dayStart, hour, event(FlightEventKind) }
    public var kind: Kind
    public var date: Date
    /// Zone used to format the time.
    public var zoneID: String
    /// Location name to show under the time (day start and time-zone changes only).
    public var city: String?
    /// Vertical centre of the time text, in points from the day's top.
    public var y: CGFloat
    /// The local date changes here inside the day (a date-line landing, or midnight in the air on a
    /// merged travel day); the new date is shown under the time.
    public var newDate: Bool = false
    /// Top and bottom of the whole label (time + optional city + optional date).
    public var top: CGFloat
    public var bottom: CGFloat
}

public struct LaneItem: Sendable, Hashable, Identifiable {
    public var block: PlanBlock
    /// The part of the block drawn in this day (clipped, and trimmed by higher-priority blocks).
    public var span: TimeSpan
    public var id: String { "\(block.id)@\(Int(span.start.timeIntervalSince1970))" }
}

public struct LabelMetrics: Sendable {
    public var timeHeight: CGFloat
    /// Height of the location name under a time; may depend on the name (one or two lines).
    public var cityHeight: @Sendable (String) -> CGFloat
    public var gap: CGFloat
    public init(timeHeight: CGFloat, cityHeight: CGFloat, gap: CGFloat = 2) {
        self.timeHeight = timeHeight; self.cityHeight = { _ in cityHeight }; self.gap = gap
    }
    public init(timeHeight: CGFloat, gap: CGFloat = 2, cityHeight: @escaping @Sendable (String) -> CGFloat) {
        self.timeHeight = timeHeight; self.cityHeight = cityHeight; self.gap = gap
    }
}

public enum TimelineLayout {
    // MARK: Days

    /// A landing or an in-flight midnight only starts a new day if it leaves at least this much of it.
    static let minTravelPiece: TimeInterval = 12 * 3600

    /// Splits the plan horizon at each local midnight of the clock zone. Days are contiguous,
    /// half-open and cover the horizon exactly; a zone change shortens or lengthens a day.
    ///
    /// A landing on a new local date normally starts a new day. Two exceptions keep the date line
    /// inside the travel day rather than leaving a short scrap of a day:
    /// - A: landing with less than 12 h of the new local day left → the rest joins the travel day
    ///   (east across the date line: one day "Wed 10 – Thu 11").
    /// - B: midnight passing in the air less than 12 h before a landing that starts a new day anyway
    ///   → no day boundary at that midnight (west across the date line: no in-flight "12 Jun" scrap).
    public static func days(for plan: Plan) -> [TimelineDay] {
        let trip = plan.trip
        var boundaries = Set<Date>([plan.horizon.start, plan.horizon.end])
        var midnights = Set<Date>()
        // Clock-zone intervals: [start, firstLanding), [landing_i, landing_i+1), ...
        var cuts = [plan.horizon.start] + trip.segments.map(\.arrival).filter { plan.horizon.contains($0) } + [plan.horizon.end]
        cuts = Array(Set(cuts)).sorted()
        for (a, b) in zip(cuts, cuts.dropFirst()) {
            let zone = trip.clockZoneID(at: a)
            var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: zone)!
            var t = a
            while let next = cal.nextDate(after: t, matching: DateComponents(hour: 0, minute: 0, second: 0), matchingPolicy: .nextTime), next < b {
                boundaries.insert(next); midnights.insert(next); t = next
            }
            // A landing that changes the local date starts a new day.
            if a != plan.horizon.start {
                let before = trip.clockZoneID(at: a.addingTimeInterval(-1))
                if localDate(a.addingTimeInterval(-1), before) != localDate(a, zone) { boundaries.insert(a) }
            }
        }
        // Rule A: a short landing day joins the travel day.
        for s in trip.segments where boundaries.contains(s.arrival) && !midnights.contains(s.arrival) && s.arrival != plan.horizon.start {
            if let next = boundaries.filter({ $0 > s.arrival }).min(), next.timeIntervalSince(s.arrival) < minTravelPiece {
                boundaries.remove(s.arrival)
            }
        }
        // Rule B: a short in-flight scrap before a date-changing landing joins the day before.
        for m in midnights {
            if let s = trip.segments.first(where: { $0.departure < m && m < $0.arrival }),
               boundaries.contains(s.arrival), !midnights.contains(s.arrival),
               s.arrival.timeIntervalSince(m) < minTravelPiece {
                boundaries.remove(m)
            }
        }
        let sorted = boundaries.sorted()
        var seen = Set<[Int]>()
        return zip(sorted, sorted.dropFirst()).enumerated().map { i, pair in
            let zone = trip.clockZoneID(at: pair.0)
            // The day's last date is the one on the ground: a day that ends in the air or at a landing
            // takes it from the takeoff, so a date that only passes in flight isn't named.
            var last = pair.1.addingTimeInterval(-1)
            if let s = trip.segments.first(where: { $0.departure >= pair.0 && $0.departure < pair.1 && $0.arrival >= pair.1 }) { last = s.departure }
            let endZone = trip.clockZoneID(at: last)
            let d = localDate(pair.0, zone), e = localDate(last, endZone)
            let repeats = seen.contains([d.0, d.1, d.2])
            seen.insert([d.0, d.1, d.2]); seen.insert([e.0, e.1, e.2])
            return TimelineDay(index: i, span: TimeSpan(pair.0, pair.1), year: d.0, month: d.1, day: d.2, zoneIDAtStart: zone,
                               endYear: e.0, endMonth: e.1, endDay: e.2, zoneIDAtEnd: endZone, repeatsDate: repeats, lastInstant: last)
        }
    }

    /// When a day ends at local midnight and that night's main sleep (on the ground or on a flight)
    /// starts after it, the sleep to show on the midnight line. Nil when sleep is already running
    /// across midnight, the day ends at a landing or the end of the plan, or no sleep starts
    /// within 12 h. Naps never count.
    public static func sleepAfterMidnight(_ plan: Plan, day: TimelineDay) -> SleepAfterMidnight? {
        let end = day.span.end, trip = plan.trip
        guard end < plan.horizon.end else { return nil }
        let zone = trip.clockZoneID(at: end)
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: zone)!
        let c = cal.dateComponents([.hour, .minute, .second], from: end)
        guard c.hour == 0, c.minute == 0, c.second == 0 else { return nil }
        let sleeps = plan.blocks.filter { $0.kind == .sleep }
        guard !sleeps.contains(where: { $0.start < end && $0.end > end }) else { return nil }
        guard let next = sleeps.filter({ $0.start >= end }).min(by: { $0.start < $1.start }),
              next.start.timeIntervalSince(end) < 12 * 3600 else { return nil }
        return SleepAfterMidnight(start: next.start, zoneID: trip.clockZoneID(at: next.start),
                                  segment: next.segmentID.flatMap { id in trip.segments.first { $0.id == id } })
    }

    static func localDate(_ d: Date, _ zone: String) -> (Int, Int, Int) {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: zone)!
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return (c.year!, c.month!, c.day!)
    }

    /// The day containing `date`, if any.
    public static func dayIndex(containing date: Date, in days: [TimelineDay]) -> Int? {
        days.first { $0.span.contains(date) }?.index
    }

    // MARK: Flight events

    /// Every takeoff and landing within the half-open span, so an event exactly at midnight
    /// belongs to the following day only.
    public static func flightEvents(_ trip: Trip, in span: TimeSpan) -> [FlightEvent] {
        trip.segments.flatMap { s in
            [FlightEvent(kind: .takeoff, date: s.departure, segment: s, airport: s.origin, zoneID: s.originZoneID),
             FlightEvent(kind: .landing, date: s.arrival, segment: s, airport: s.destination, zoneID: s.destinationZoneID)]
        }
        .filter { span.contains($0.date) }
        .sorted { $0.date < $1.date }
    }

    // MARK: Lanes

    /// Display priority in the main lane (first wins where blocks overlap).
    static let mainPriority: [BlockKind] = [.sleep, .nap, .prioritizeLight, .reduceLight, .lightHelpful]

    /// Main recommendation lane: sleep, naps and light, clipped to the day and made non-overlapping
    /// by priority, so the column is one continuous sequence of blocks.
    public static func mainLane(_ plan: Plan, in span: TimeSpan) -> [LaneItem] {
        var taken: [TimeSpan] = []
        var out: [LaneItem] = []
        for kind in mainPriority {
            for b in plan.blocks where b.kind == kind {
                guard let clipped = b.span.intersection(span) else { continue }
                for piece in clipped.subtracting(taken) where piece.duration >= 60 {
                    out.append(LaneItem(block: b, span: piece))
                }
                taken.append(clipped)
            }
        }
        return out.sorted { $0.span.start < $1.span.start }
    }

    public static func caffeineLane(_ plan: Plan, in span: TimeSpan) -> [LaneItem] {
        plan.blocks.filter { $0.kind.lane == .caffeine }
            .compactMap { b in b.span.intersection(span).map { LaneItem(block: b, span: $0) } }
            .filter { $0.span.duration >= 60 }
            .sorted { $0.span.start < $1.span.start }
    }

    // MARK: Labels

    /// Time-column labels for a day. Fixed labels (day start, takeoffs, landings) are placed at their
    /// exact instant (pushed down only if two would touch); ordinary hour labels are dropped where they
    /// would crowd them. The city is shown at the day start and wherever the clock zone changes.
    public static func labels(_ plan: Plan, day: TimelineDay, pointsPerHour: CGFloat, metrics m: LabelMetrics) -> [TimelineLabel] {
        let trip = plan.trip
        func y(_ d: Date) -> CGFloat { CGFloat(d.timeIntervalSince(day.span.start) / 3600) * pointsPerHour }
        func make(_ kind: TimelineLabel.Kind, _ d: Date, zone: String, city: String?, newDate: Bool = false) -> TimelineLabel {
            let c = y(d)
            return TimelineLabel(kind: kind, date: d, zoneID: zone, city: city, y: c, newDate: newDate,
                                 top: c - m.timeHeight / 2,
                                 bottom: c + m.timeHeight / 2 + (city.map(m.cityHeight) ?? 0) + (newDate ? m.cityHeight("") : 0))
        }
        /// The local date changes at `d` (strictly inside the day).
        func changesDate(_ d: Date) -> Bool {
            d > day.span.start && localDate(d.addingTimeInterval(-1), trip.clockZoneID(at: d.addingTimeInterval(-1))) != localDate(d, trip.clockZoneID(at: d))
        }

        var fixed = [make(.dayStart, day.span.start, zone: day.zoneIDAtStart, city: trip.clockCity(at: day.span.start))]
        for e in flightEvents(trip, in: day.span) {
            let changes = e.kind == .landing && trip.clockZoneID(at: e.date.addingTimeInterval(-1)) != e.zoneID
            if e.date == day.span.start {
                // Event exactly at the day start: it replaces the day-start label.
                fixed[0] = make(.event(e.kind), e.date, zone: e.zoneID, city: trip.clockCity(at: e.date))
            } else {
                fixed.append(make(.event(e.kind), e.date, zone: e.zoneID, city: changes ? trip.clockCity(at: e.date) : nil,
                                  newDate: e.kind == .landing && changesDate(e.date)))
            }
        }
        // Midnight inside a merged travel day: keep that hour label and show the new date.
        for t in hourTicks(trip, in: day.span) where changesDate(t) && !fixed.contains(where: { $0.date == t }) {
            fixed.append(make(.hour, t, zone: trip.clockZoneID(at: t), city: nil, newDate: true))
        }
        // The day-start label yields to a flight event that would crowd it; the event takes its city,
        // so the exact event time stays beside its icon and the location is still named.
        if fixed.count > 1, fixed[0].kind == .dayStart {
            let first = fixed.dropFirst().min { $0.date < $1.date }!
            if first.top < fixed[0].bottom + m.gap {
                let i = fixed.firstIndex(of: first)!
                let city = first.city ?? fixed[0].city
                fixed[i] = make(first.kind, first.date, zone: first.zoneID, city: city, newDate: first.newDate)
                fixed.removeFirst()
            }
        }
        // Push fixed labels apart if they would touch (close connections at narrow spacing).
        var placed: [TimelineLabel] = []
        for var l in fixed.sorted(by: { $0.date < $1.date }) {
            if let prev = placed.last, l.top < prev.bottom + m.gap {
                let shift = prev.bottom + m.gap - l.top
                l.top += shift; l.bottom += shift; l.y += shift
            }
            placed.append(l)
        }

        // Hour labels where they fit.
        let dayHeight = y(day.span.end)
        for t in hourTicks(trip, in: day.span) where t > day.span.start && !placed.contains(where: { $0.date == t }) {
            let l = make(.hour, t, zone: trip.clockZoneID(at: t), city: nil)
            guard l.bottom <= dayHeight + m.timeHeight / 2 else { continue }
            if placed.contains(where: { l.top < $0.bottom + m.gap && $0.top < l.bottom + m.gap }) { continue }
            placed.append(l)
        }
        return placed.sorted { $0.y < $1.y }
    }

    /// Instants within the span where the clock-zone time is on the hour (handles DST and
    /// fractional offsets, since it looks for local :00 rather than adding 3600 s).
    public static func hourTicks(_ trip: Trip, in span: TimeSpan) -> [Date] {
        var cuts = [span.start] + trip.segments.map(\.arrival).filter { span.contains($0) } + [span.end]
        cuts = Array(Set(cuts)).sorted()
        var out: [Date] = []
        for (a, b) in zip(cuts, cuts.dropFirst()) {
            var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: trip.clockZoneID(at: a))!
            if cal.component(.minute, from: a) == 0 && cal.component(.second, from: a) == 0 { out.append(a) }
            var t = a
            while let next = cal.nextDate(after: t, matching: DateComponents(minute: 0, second: 0), matchingPolicy: .nextTime), next < b {
                out.append(next); t = next
            }
        }
        return out
    }

    public static func cityName(_ zoneID: String) -> String {
        zoneID.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? zoneID
    }
}
