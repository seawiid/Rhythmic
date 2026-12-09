import Foundation

/// Converts a plan into a small set of reminders at meaningful transitions.
/// Platform-neutral: the iOS layer only schedules what this returns.
///
/// Rules:
/// - One reminder per transition, never repeated through a window.
/// - Reminders within `mergeWindow` of each other are combined into one.
/// - Optional nudges (naps, "light helpful", caffeine-OK) never notify.
/// - Each main sleep, on the ground or on a flight, gets one heads-up 30 minutes ahead. There is no
///   "lights out" reminder at bedtime and no wake reminder; the app is not an alarm.
/// - Nothing fires during planned main sleep, except a melatonin reminder: it is the traveller's own opt-in,
///   and on a night landing it fires at sleep start, once they're in bed.
public struct NotificationPlanner: Sendable {
    public var mergeWindow: TimeInterval = 15 * 60
    public var bedtimeLead: TimeInterval = 30 * 60
    public var caffeineLead: TimeInterval = 30 * 60
    /// iOS keeps at most 64 pending local notifications per app; we stay below it.
    public static let iosPendingLimit = 60

    public init() {}

    struct Raw {
        var date: Date; var priority: Int; var title: String; var body: String
        /// Melatonin reminders (rule M1 / M3) lead a merge, and aren't dropped during sleep.
        var melatonin = false
        /// The afternoon test dose (rule M3): never folded into a bedtime reminder.
        var afternoon = false
    }

    public func transitions(for plan: Plan) -> [PlanTransition] {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        fmt.locale = Locale(identifier: "en_GB")
        func time(_ d: Date) -> String {
            fmt.timeZone = TimeZone(identifier: plan.trip.zoneID(at: d))
            return fmt.string(from: d)
        }
        // A phone's clock zone is unreliable while airborne, so in-flight texts use durations.
        func until(_ end: Date, from start: Date) -> String {
            if plan.trip.segment(airborneAt: start) != nil || plan.trip.segment(airborneAt: end) != nil {
                return "for about \(Self.duration(end.timeIntervalSince(start)))"
            }
            return "until \(time(end))"
        }

        var raw: [Raw] = []
        let sleeps = plan.blocks.filter { $0.kind == .sleep }
        for s in sleeps {
            let last = s.end >= plan.horizon.end ? " \(Self.lastNightSentence)" : ""
            if s.segmentID == nil {
                raw.append(Raw(date: s.start.addingTimeInterval(-bedtimeLead), priority: 2, title: "Bedtime in 30 minutes",
                               body: "Dim the lights and start winding down.\(last)"))
            } else {
                raw.append(Raw(date: s.start.addingTimeInterval(-bedtimeLead), priority: 2, title: "Time to wind down",
                               body: "Sleep starts in 30 minutes, for about \(Self.duration(s.end.timeIntervalSince(s.start))). Screens dim, eye mask and earplugs ready.\(last)"))
            }
        }

        // Light: notify at the start of each contiguous prioritise / circadian-reduce run.
        let light = plan.blocks.filter { $0.kind == .prioritizeLight || ($0.kind == .reduceLight && $0.ruleIDs.contains("L1")) }
        var previous: PlanBlock?
        for b in light {
            let continues = previous.map { $0.kind == b.kind && abs($0.end.timeIntervalSince(b.start)) < 60 } ?? false
            previous = b
            if continues { continue }
            if b.kind == .prioritizeLight {
                let title = b.title == "Get daylight" ? "Time for daylight" : b.title == "Get light" ? "Time for light" : (b.segmentID != nil ? "Seek light now" : "Time for bright light")
                let inFlight = plan.trip.segment(airborneAt: b.start) != nil || plan.trip.segment(airborneAt: b.end) != nil
                let body = inFlight ? "Aim for 30–60 min over the next \(Self.duration(b.end.timeIntervalSince(b.start)))." : "Aim for 30–60 min, any time until \(time(b.end))."
                raw.append(Raw(date: b.start, priority: 1, title: title, body: body))
            } else {
                raw.append(Raw(date: b.start, priority: 1, title: "Keep lights low now",
                               body: b.segmentID != nil ? "Shade down or eye mask \(until(b.end, from: b.start))." : "Dim light \(until(b.end, from: b.start))."))
            }
        }

        // Melatonin: only present when the traveller opted in. Priority 3, so it leads a merged reminder.
        for m in plan.blocks where m.kind == .melatonin {
            let afternoon = m.ruleIDs.contains("M3")
            let inBed = sleeps.contains { $0.segmentID == nil && abs($0.start.timeIntervalSince(m.start)) < 60 }
            let body = afternoon ? "Take 0.5 mg melatonin now to help move your body clock earlier. Don't drive for 4–5 hours."
                : inBed ? "Take your melatonin once you're in bed."
                : "Take your melatonin now. Bed in 30 minutes."
            raw.append(Raw(date: m.start, priority: 3, title: "Melatonin", body: body, melatonin: true, afternoon: afternoon))
        }

        if plan.preferences.caffeine != .none {
            for c in plan.blocks where c.kind == .caffeineAvoid {
                // Warn before the end of the last permitted window that precedes this cutoff (same waking day).
                guard let lastOK = plan.blocks.last(where: { $0.kind == .caffeineOK && $0.end <= c.start && c.start.timeIntervalSince($0.end) < 6 * 3600 }) else { continue }
                raw.append(Raw(date: lastOK.end.addingTimeInterval(-caffeineLead), priority: 1, title: "Coffee cutoff approaching",
                               body: "Last caffeine in 30 minutes."))
            }
        }

        // Suppress anything during main sleep.
        raw = raw.filter { r in r.melatonin || !sleeps.contains { $0.span.contains(r.date) } }
        raw = raw.filter { plan.horizon.contains($0.date) }
        raw.sort { ($0.date, -$0.priority, $0.title) < ($1.date, -$1.priority, $1.title) }

        // Combine reminders that are close together into one.
        var merged: [Raw] = []
        for r in raw {
            if var last = merged.last, r.date.timeIntervalSince(last.date) <= mergeWindow {
                if last.melatonin, !last.afternoon, r.title == "Bedtime in 30 minutes" {
                    // The melatonin reminder already says bed is 30 minutes away: don't repeat it.
                    let lastNight = r.body.contains(Self.lastNightSentence) ? " " + Self.lastNightSentence : ""
                    last.body = "Take your melatonin now, then dim the lights and start winding down." + lastNight
                } else if r.priority > last.priority {
                    last = Raw(date: last.date, priority: r.priority, title: r.title, body: r.body + " " + last.title + ".",
                               melatonin: r.melatonin, afternoon: r.afternoon)
                } else {
                    last.body += " " + r.title + "."
                }
                merged[merged.count - 1] = last
            } else {
                merged.append(r)
            }
        }

        return merged.map { r in
            PlanTransition(id: "rhythmic.\(plan.id).\(Int(r.date.timeIntervalSince1970)).\(Self.textHash(r.title + r.body))", date: r.date, title: r.title, body: r.body)
        }
    }

    static let lastNightSentence = "This is the last night of your plan."

    /// Part of the reminder id, so a reminder whose wording changed is replaced rather than left
    /// pending with its old text (the sync matches on ids only).
    static func textHash(_ text: String) -> String {
        var h: UInt32 = 2166136261
        for b in text.utf8 { h ^= UInt32(b); h = h &* 16777619 }
        return String(h, radix: 36)
    }

    static func duration(_ t: TimeInterval) -> String {
        let m = Int((t / 60 / 15).rounded()) * 15
        return m < 60 ? "\(m) min" : (m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min")
    }

    /// What to hand to the OS now: future reminders only, earliest first, capped below the iOS limit.
    public func pending(for plan: Plan, now: Date, enabled: Bool) -> [PlanTransition] {
        guard enabled, now < plan.horizon.end else { return [] }
        return Array(transitions(for: plan).filter { $0.date > now }.prefix(Self.iosPendingLimit))
    }

    /// The same for a plan and the plans that carry on from it (rule S3). Their horizons don't overlap,
    /// so reminders keep coming after the hand-off even if the app isn't opened.
    public func pending(for plans: [Plan], now: Date, enabled: Bool) -> [PlanTransition] {
        let all = plans.flatMap { pending(for: $0, now: now, enabled: enabled) }
        return Array(all.sorted { ($0.date, $0.id) < ($1.date, $1.id) }.prefix(Self.iosPendingLimit))
    }
}
