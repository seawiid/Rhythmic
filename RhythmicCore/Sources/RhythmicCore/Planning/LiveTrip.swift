import Foundation

/// Chooses which trip is "live": the one the Now card and the reminders follow.
/// Pure and platform-neutral, so the app layer only has to call it.
public enum LiveTrip {
    /// The plan that is live at `now`:
    /// 1. a plan whose horizon covers now (if several do, the trip that departs first, because it is the one
    ///    still under way or just finished);
    /// 2. otherwise the next upcoming plan;
    /// 3. otherwise nil (everything has ended, or nothing needs a shift).
    ///
    /// Only trips that need a shift count, plus trips in a chain (rule S3): a short trip inside a chain still
    /// carries the body clock from one trip to the next. A trip that can't be planned (cancelled, bad times) is skipped.
    public static func choose(trips: [Trip], preferences p: Preferences, now: Date, planner: Planner = Planner()) -> Plan? {
        let usable = trips.filter { !$0.segments.isEmpty }
        let chained = Set(Planner.chains(usable, preferences: p, params: planner.params).filter { $0.count > 1 }.flatMap { $0 })
        let candidates = usable.filter { $0.needsShift || chained.contains($0.id) }
        let plans: [Plan] = candidates.compactMap {
            if case .plan(let plan) = planner.makePlan(trips: usable, tripID: $0.id, preferences: p) { return plan }
            return nil
        }
        let covering = plans.filter { $0.horizon.start <= now && now < $0.horizon.end }
        if let live = covering.min(by: { ($0.trip.departure, $0.tripID) < ($1.trip.departure, $1.tripID) }) { return live }
        return plans.filter { $0.horizon.start > now }.min { ($0.horizon.start, $0.tripID) < ($1.horizon.start, $1.tripID) }
    }

    /// When `live` has not started yet and the plan before it in its chain has already ended, now falls in the
    /// gap between the two (a plan stops 2 days after its own landing, rule S3). Returns that ended plan, whose
    /// after-plan advice is what to follow until `live` starts. Nil when there is no gap.
    public static func gapPlan(before live: Plan, trips: [Trip], preferences p: Preferences, now: Date, planner: Planner = Planner()) -> Plan? {
        guard live.horizon.start > now, let previousID = live.previousTripID,
              case .plan(let previous) = planner.makePlan(trips: trips, tripID: previousID, preferences: p),
              previous.nextTripID == live.tripID, previous.horizon.end <= now else { return nil }
        return previous
    }

    /// `plan` and the plans that carry on from it (rule S3), earliest first. Their horizons don't overlap, so
    /// reminders for all of them keep arriving after a hand-off even if the app isn't opened.
    public static func following(_ plan: Plan, trips: [Trip], preferences p: Preferences, planner: Planner = Planner(), limit: Int = 8) -> [Plan] {
        var out = [plan], current = plan
        while let nextID = current.nextTripID, out.count < limit,
              case .plan(let next) = planner.makePlan(trips: trips, tripID: nextID, preferences: p) {
            out.append(next); current = next
        }
        return out
    }
}
