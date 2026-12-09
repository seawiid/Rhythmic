import SwiftUI
import RhythmicCore

@main
struct RhythmicApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    init() { NotificationScheduler.shared.install() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                // On launch and on each return to the foreground: refresh the TripIt feed, move on if the
                // plan has handed over, and top up reminders (iOS caps pending notifications).
                .task { await model.becameActive() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { Task { await model.becameActive() } }
                }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @AppStorage(AppearanceMode.storageKey) private var appearance: AppearanceMode = .system
    @State private var tab: Tab = .initial
    /// The tab the traveller tried to open while the You screen had unsaved changes.
    @State private var tabAfterAsking: Tab?

    enum Tab: String, Hashable {
        case plan, trips, you
        /// Debug builds only: `-RhythmicTab trips` opens a tab directly (for screenshots without taps).
        static var initial: Tab {
            #if DEBUG
            if let s = UserDefaults.standard.string(forKey: "RhythmicTab"), let t = Tab(rawValue: s) { return t }
            #endif
            return .plan
        }
    }

    var body: some View {
        Group {
            if !model.state.acceptedNotice {
                OnboardingView()
            } else if model.preferences == nil {
                NavigationStack { PreferencesView(isOnboarding: true) }
            } else {
                TabView(selection: $tab) {
                    PlanTab(showTrips: { tab = .trips })
                        .tabItem { Label("Plan", systemImage: "clock") }
                        .tag(Tab.plan)
                    NavigationStack { TripsView(openPlan: { tab = .plan }) }
                        .tabItem { Label("Trips", systemImage: "airplane") }
                        .tag(Tab.trips)
                    NavigationStack { PreferencesView() }
                        .tabItem { Label("You", systemImage: "person") }
                        .tag(Tab.you)
                }
                .tint(Palette.ink)
                .onChange(of: tab) { old, new in
                    // Leaving You with edits that aren't saved: stay, and ask.
                    if old == .you, new != .you, model.unsavedPreferences != nil {
                        tabAfterAsking = new
                        tab = .you
                    }
                }
                .confirmationDialog("You have unsaved changes", isPresented: Binding(get: { tabAfterAsking != nil }, set: { if !$0 { tabAfterAsking = nil } }), titleVisibility: .visible) {
                    Button("Save changes") {
                        if let p = model.unsavedPreferences { model.save(preferences: p) }
                        model.unsavedPreferences = nil
                        if let t = tabAfterAsking { tab = t }
                        tabAfterAsking = nil
                    }
                    Button("Discard changes", role: .destructive) {
                        model.unsavedPreferences = nil
                        if let t = tabAfterAsking { tab = t }
                        tabAfterAsking = nil
                    }
                    Button("Keep editing", role: .cancel) { tabAfterAsking = nil }
                } message: {
                    Text("Your settings only change the plan once you save them.")
                }
            }
        }
        .alert("Plan update", isPresented: Binding(get: { model.notice != nil }, set: { if !$0 { model.notice = nil } })) {
            Button("OK") { model.notice = nil }
        } message: { Text(model.notice ?? "") }
        .onAppear { appearance.apply() }
        .onChange(of: appearance) { _, mode in mode.apply() }
    }
}
