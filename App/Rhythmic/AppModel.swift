import Foundation
import Observation
import UserNotifications
import RhythmicCore

@MainActor
@Observable
final class AppModel {
    private(set) var state: AppState
    /// Shown once after an automatic regeneration or when a plan can't be made.
    var notice: String?
    /// The You screen's edits while they differ from the saved preferences; nil when there is nothing to save.
    /// Lets the tab bar ask before the traveller leaves with unsaved changes.
    var unsavedPreferences: Preferences?
    var pendingReminderCount = 0
    /// Real iOS permission, refreshed whenever reminders sync (app launch and each return to foreground).
    var notificationAuthorization: UNAuthorizationStatus = .notDetermined
    var isBusy = false
    /// The live trip's plan (rule: the plan covering now, else the next trip that needs a shift). The Now card
    /// and the reminders follow it, whichever trip the user is looking at. Not saved: rebuilt on launch.
    private(set) var livePlan: Plan?
    /// Set while now falls between two plans of a chain: the plan that has ended. The Now card shows its
    /// after-plan advice until the live (next) plan starts.
    private(set) var gapPlan: Plan?
    /// When the live choice must be made again: the end of the live plan, or the start of the next one.
    @ObservationIgnored private var liveValidUntil: Date?
    var importError: String?
    let google = GoogleCalendarClient()

    init() {
        state = Store.load()
        reconcilePlan(announce: true)
        // Save a plan regenerated at launch (e.g. new rule version), or the notice repeats every launch.
        persist()
    }

    // MARK: Derived

    var preferences: Preferences? { state.preferences }
    var plan: Plan? { state.plan }

    var allImported: [ImportedSegment] {
        state.manualSegments + state.feedSegments + state.googleSegments
    }

    /// Upcoming trips only: feeds such as TripIt also contain past trips, which are hidden here.
    var itinerary: NormalizationResult {
        let raw = allImported
        return ItineraryNormalizer.normalize(raw).upcoming(from: raw, now: Date(), keepTripID: state.selectedTripID)
    }

    var upcomingTrips: [Trip] {
        itinerary.trips
    }

    /// Every trip in the itinerary, past ones included. Plans are cut from this list, so a trip passing out of
    /// "upcoming" doesn't change the plan for a trip that follows it.
    private var allTrips: [Trip] { ItineraryNormalizer.normalize(allImported).trips }

    /// Trips planned together because they follow each other (rule S3), by trip id.
    var tripChains: [[String]] {
        guard let prefs = state.preferences else { return [] }
        return Planner.chains(allTrips, preferences: prefs)
    }

    /// The trip before and after `trip` in its chain, if it is in a chain of more than one.
    func chainNeighbours(of trip: Trip) -> (previous: Trip?, next: Trip?) {
        guard let chain = tripChains.first(where: { $0.contains(trip.id) }), chain.count > 1, let i = chain.firstIndex(of: trip.id) else { return (nil, nil) }
        let all = allTrips
        func find(_ id: String) -> Trip? { all.first { $0.id == id } }
        return (i > 0 ? find(chain[i - 1]) : nil, i + 1 < chain.count ? find(chain[i + 1]) : nil)
    }

    func select(tripID: String) {
        guard let trip = allTrips.first(where: { $0.id == tripID }) else { return }
        select(trip: trip)
    }

    var feedURLConfigured: Bool { Keychain.get("feed.url") != nil }

    // MARK: Onboarding & preferences

    func acceptNotice() { state.acceptedNotice = true; persist() }

    func save(preferences p: Preferences) {
        state.preferences = p
        reconcilePlan(announce: state.plan != nil)
        persist()
    }

    // MARK: Sources

    func addManual(_ seg: ImportedSegment) {
        state.manualSegments.append(seg)
        reconcilePlan(announce: true); persist()
    }

    /// Deletes the manually added flights in a trip (imported flights would return on the next refresh).
    func removeManualFlights(in trip: Trip) {
        let ids = Set(trip.segments.flatMap(\.sources).filter { $0.kind == .manual }.map(\.externalID))
        state.manualSegments.removeAll { ids.contains($0.source.externalID) }
        reconcilePlan(announce: true); persist()
    }

    func removeManual(externalID: String) {
        state.manualSegments.removeAll { $0.source.externalID == externalID }
        reconcilePlan(announce: true); persist()
    }

    func setFeedURL(_ string: String?) {
        Keychain.set(string?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty, for: "feed.url")
        if string == nil { state.feedSegments = []; state.feedLastFetched = nil; reconcilePlan(announce: true); persist() }
    }

    func refreshFeed() async {
        guard let s = Keychain.get("feed.url"), case .success(let url) = FeedLink.normalize(s) else { return }
        isBusy = true; defer { isBusy = false }
        do {
            state.feedSegments = try await ICSFeedImporter(url: url).fetch()
            state.feedLastFetched = Date()
            importError = nil
            reconcilePlan(announce: true); persist()
        } catch {
            importError = "Couldn't read the calendar feed. Check the link and your connection. (\(error.localizedDescription))"
        }
    }

    func connectGoogle() async {
        do { try await google.signIn(); importError = nil } catch { importError = "Google sign-in didn't complete. (\(error.localizedDescription))" }
    }

    func setGoogleCalendars(_ ids: [String]) { state.googleCalendarIDs = ids; persist() }

    func refreshGoogle() async {
        guard google.isSignedIn, !state.googleCalendarIDs.isEmpty else { return }
        isBusy = true; defer { isBusy = false }
        do {
            let fetched = try await google.upcomingSegments(calendarIDs: state.googleCalendarIDs)
            state.googleSegments = ImportedSegment.refreshed(state.googleSegments, with: fetched, fetchedFrom: Date().addingTimeInterval(-2 * 86400), now: Date())
            state.googleLastFetched = Date()
            importError = nil
            reconcilePlan(announce: true); persist()
        } catch {
            importError = "Couldn't read Google Calendar. (\(error.localizedDescription))"
        }
    }

    func disconnectGoogle() {
        google.signOut(); state.googleSegments = []; state.googleCalendarIDs = []
        reconcilePlan(announce: true); persist()
    }

    // MARK: Plan

    func select(trip: Trip) {
        state.selectedTripID = trip.id
        state.plan = nil
        reconcilePlan(announce: false)
        persist()
    }

    /// Chooses the live trip again if time has moved past the end of the live plan (or onto the start of the
    /// next one). Cheap to call often. When the live trip changes, the plan on screen follows it.
    func refreshLiveIfNeeded(now: Date = Date()) {
        guard let until = liveValidUntil, now >= until else { return }
        reconcilePlan(announce: false)
        persist()
    }

    /// Picks the live trip. If it is a different trip from last time, the plan on screen moves to it (the user
    /// can still open any other trip from Trips until the live trip changes again).
    private func updateLive(_ prefs: Preferences, now: Date = Date()) {
        let live = LiveTrip.choose(trips: allTrips, preferences: prefs, now: now)
        livePlan = live
        gapPlan = live.flatMap { LiveTrip.gapPlan(before: $0, trips: allTrips, preferences: prefs, now: now) }
        liveValidUntil = live.map { $0.horizon.start > now ? $0.horizon.start : $0.horizon.end }
        guard live?.tripID != state.liveTripID else { return }
        state.liveTripID = live?.tripID
        if let id = live?.tripID, state.selectedTripID != id {
            state.selectedTripID = id
            state.plan = nil
        }
    }

    /// Regenerate when the itinerary, preferences or rule version changed. Missed-sleep
    /// adjustment is intentionally NOT implemented in v1.
    private func reconcilePlan(announce: Bool) {
        guard let prefs = state.preferences else { return }
        updateLive(prefs)
        guard let tripID = state.selectedTripID else {
            Task { await syncReminders() }   // no plan on screen, but the live trip may still need reminders
            return
        }
        guard itinerary.trips.contains(where: { $0.id == tripID }) else {
            if state.plan != nil {
                state.plan = nil
                notice = "The selected trip is no longer in your itinerary (cancelled or removed). Its plan and reminders were cleared."
            }
            Task { await syncReminders() }
            return
        }
        let hadPlan = state.plan != nil
        switch Planner().makePlan(trips: allTrips, tripID: tripID, preferences: prefs) {
        case .plan(let p):
            // A plan that has handed over to the next trip's (rule S3): move on to that one, so the
            // Today view and reminders follow the chain without the user having to switch.
            if Date() >= p.horizon.end, let nextID = p.nextTripID, itinerary.trips.contains(where: { $0.id == nextID }) {
                state.selectedTripID = nextID
                state.plan = nil
                if announce, let next = p.nextTripTitle {
                    // In the gap the next plan has not started: don't say Rhythmic has moved on to a plan that isn't running yet.
                    if case .plan(let np) = Planner().makePlan(trips: allTrips, tripID: nextID, preferences: prefs), np.horizon.start > Date() {
                        notice = "Your \(p.trip.title) plan has ended. Your \(next) plan starts \(TimeFmt.day(np.horizon.start, np.trip.clockZoneID(at: np.horizon.start)))."
                    } else {
                        notice = "Your \(p.trip.title) plan has ended, so Rhythmic moved on to your \(next) plan."
                    }
                }
                reconcilePlan(announce: false)
                return
            }
            // The id covers every trip in the chain, the preferences and the rule version.
            if let old = state.plan, old.id == p.id, old.ruleVersion == p.ruleVersion { return }
            state.plan = p
            if hadPlan && announce { notice = "Your itinerary or preferences changed, so the plan was regenerated and reminders were replaced." }
        case .unsupported(let reason):
            state.plan = nil
            notice = reason
        }
        Task { await syncReminders() }
    }

    // MARK: Reminders

    /// iOS has refused notifications for Rhythmic (only the user can change this, in Settings).
    var notificationsDenied: Bool { notificationAuthorization == .denied }

    /// Reminders are wanted and iOS allows them. Drives the bell, the preferences toggle and scheduling.
    var remindersActive: Bool {
        state.remindersEnabled && [.authorized, .provisional, .ephemeral].contains(notificationAuthorization)
    }

    func setReminders(_ on: Bool) async {
        if on {
            let granted = await NotificationScheduler.shared.requestAuthorization()
            state.remindersEnabled = granted
            if !granted { notice = "Notifications are off for Rhythmic. You can turn them on in iOS Settings." }
        } else {
            state.remindersEnabled = false
        }
        persist()
        await syncReminders()
    }

    /// On each return to the foreground: move on if the plan has handed over, then top up reminders.
    func becameActive() async {
        reconcilePlan(announce: true)
        persist()
        await syncReminders()
        await refreshFeedOnOpen()
    }

    /// Fetch the TripIt feed each time the app opens, unless it was fetched in the last few minutes
    /// (switching apps briefly shouldn't refetch). A changed itinerary regenerates the plan as usual.
    static let feedOpenRefreshInterval: TimeInterval = 5 * 60
    @ObservationIgnored private var feedRefreshInFlight = false

    private func refreshFeedOnOpen() async {
        guard feedURLConfigured, !feedRefreshInFlight else { return }
        if let last = state.feedLastFetched, Date().timeIntervalSince(last) < Self.feedOpenRefreshInterval { return }
        feedRefreshInFlight = true; defer { feedRefreshInFlight = false }
        await refreshFeed()
    }

    /// The live plan and the plans that carry on from it, so reminders continue past the hand-off.
    private var reminderPlans: [Plan] {
        guard let live = livePlan, let prefs = state.preferences else { return [] }
        return LiveTrip.following(live, trips: allTrips, preferences: prefs)
    }

    func syncReminders() async {
        notificationAuthorization = await NotificationScheduler.shared.authorizationStatus()
        pendingReminderCount = await NotificationScheduler.shared.sync(plans: reminderPlans, enabled: remindersActive)
    }

    private func persist() { Store.save(state) }
}

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
