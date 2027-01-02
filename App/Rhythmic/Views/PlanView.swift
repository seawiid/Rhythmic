import SwiftUI
import UIKit
import Combine
import RhythmicCore

/// Plan tab: header with reminders bell, static route, day selector, current action, timeline.
struct PlanTab: View {
    @Environment(AppModel.self) private var model
    var showTrips: () -> Void

    var body: some View {
        if let plan = model.plan {
            PlanView(plan: plan)
        } else {
            VStack(spacing: 0) {
                PlanHeader().padding(.horizontal, 16)
                ContentUnavailableView {
                    Label("No plan yet", systemImage: "airplane.departure")
                } description: {
                    Text("Add or import your flights, then choose a trip in Trips.")
                } actions: {
                    Button("Go to Trips", action: showTrips).buttonStyle(.borderedProminent).tint(Palette.ink)
                }
                .frame(maxHeight: .infinity)
            }
            .background(Palette.background)
        }
    }
}

struct PlanHeader: View {
    var body: some View {
        HStack {
            Wordmark()
                .accessibilityAddTraits(.isHeader)
            Spacer()
            ReminderBell()
        }
        .padding(.top, 6)
    }
}

/// Toggles plan reminders. Reflects the real notification permission.
struct ReminderBell: View {
    @Environment(AppModel.self) private var model
    @State private var showDenied = false

    var body: some View {
        let on = model.remindersActive
        Button {
            if model.notificationsDenied { showDenied = true } else { Task { await model.setReminders(!model.state.remindersEnabled) } }
        } label: {
            Image(systemName: on ? "bell.fill" : "bell.slash")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(on ? Palette.ink : Palette.secondary)
                .frame(width: 38, height: 38)
                .background(Circle().fill(on ? Palette.surface : Color.clear))
                .overlay(Circle().strokeBorder(Palette.line))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Plan reminders")
        .accessibilityValue(model.notificationsDenied ? "Unavailable, notifications are off in Settings" : on ? "On" : "Off")
        .accessibilityHint(model.notificationsDenied ? "Explains how to allow notifications" : on ? "Turns reminders off" : "Turns reminders on")
        .alert("Notifications are off", isPresented: $showDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Rhythmic isn't allowed to send notifications. Turn them on in iOS Settings to get plan reminders.")
        }
    }
}

struct PlanView: View {
    @Environment(AppModel.self) private var model
    let plan: Plan
    @State private var clock = Date()
    @State private var selectedDay = 0
    /// The open pop-up. One sheet for blocks and flight events, so two can't be presented at once.
    @State private var detail: PlanDetail?
    /// True from opening a pop-up until it has fully closed (its dismiss animation included).
    @State private var detailShowing = false
    /// A tap that came while a pop-up was still closing: opened once it has closed. Presenting a sheet
    /// during another's dismiss animation makes iOS drop its height limits and show it full screen.
    @State private var pendingDetail: PlanDetail?
    @State private var didScroll = false
    /// When the finger last moved as part of a swipe. A plain object, so updating it mid-swipe doesn't redraw.
    @State private var swipe = SwipeTracker()
    private let tick = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var days: [TimelineDay] { TimelineLayout.days(for: plan) }

    /// Opens a pop-up on a tap, never at the end of a swipe, and never while another is still closing.
    private func open(_ d: PlanDetail) {
        guard !swipe.justSwiped else { return }
        if detailShowing { pendingDetail = d; return }
        detailShowing = true
        detail = d
    }

    var body: some View {
        let days = days
        let day = days[min(selectedDay, days.count - 1)]
        VStack(spacing: 0) {
            // Fixed header: stays put while the plan scrolls underneath.
            VStack(alignment: .leading, spacing: 0) {
                PlanHeader()
                Text(plan.trip.title)
                    .font(.subheadline.weight(.medium)).foregroundStyle(Palette.secondary)
                    .padding(.top, 2)
                    .accessibilityLabel("Route: " + plan.trip.segments.map(\.origin).joined(separator: ", ") + ", " + plan.trip.last.destination)
                DaySelector(days: days, selected: $selectedDay)
                    .padding(.top, 14)
                    .padding(.bottom, 6)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.background.ignoresSafeArea(edges: .top))

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        CurrentActionCard(plan: model.livePlan ?? plan, now: clock, viewedTripID: plan.tripID, gapAfter: model.gapPlan)
                            .padding(.top, 8)
                            .id("top")
                        // Only critical warnings take space here; the rest are in the plan's details.
                        ForEach(plan.warnings.filter { $0.severity == .critical }, id: \.self) { w in
                            Label(w.message, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(Palette.secondary)
                                .padding(.top, 10)
                        }
                        DayTimeline(plan: plan, day: day, now: clock,
                                    onSelectBlock: { open(.block($0)) },
                                    onSelectEvent: { open(.event($0)) })
                            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                            .padding(.top, 18)
                            .id(day.id)
                        dayFooter(days: days, day: day, proxy: proxy)
                            .padding(.top, 8).padding(.bottom, 24)
                    }
                    .padding(.horizontal, 16)
                }
                // A clearly horizontal swipe changes the day. Simultaneous, so vertical scrolling and taps on slots still work.
                // A swipe that starts on a slot must not also open it: slots ignore taps while a swipe is under way.
                .simultaneousGesture(
                    DragGesture(minimumDistance: 30)
                        .onChanged { _ in swipe.lastMoved = Date() }
                        .onEnded { g in
                            swipe.lastMoved = Date()
                            let dx = g.translation.width, dy = g.translation.height
                            guard abs(dx) > 60, abs(dx) > 2 * abs(dy) else { return }
                            let target = dx < 0 ? day.index + 1 : day.index - 1   // swipe left = next day
                            guard days.indices.contains(target) else { return }
                            go(to: target, proxy: proxy)
                        }
                )
                .background(Palette.background)
                .onAppear {
                    selectedDay = defaultDay(days)
                    scrollToNow(proxy, days: days)
                }
                .onChange(of: plan.id) { selectedDay = defaultDay(days) }
            }
        }
        .background(Palette.background)
        .onReceive(tick) { clock = $0; model.refreshLiveIfNeeded(now: $0) }
        .sheet(item: $detail, onDismiss: {
            detailShowing = false
            if let next = pendingDetail { pendingDetail = nil; Task { @MainActor in open(next) } }
        }) { d in
            switch d {
            case .block(let b):
                BlockDetail(block: b)
                    // About a third of the screen; can be pulled up if the text is long or the type is large.
                    .presentationDetents([.fraction(0.34), .medium])
                    .presentationDragIndicator(.visible)
            case .event(let e):
                FlightEventDetail(event: e, trip: plan.trip, plan: plan).presentationDetents([.medium, .large])
            }
        }
    }

    /// Show another day and start it from its top, not where the previous one ended.
    private func go(to index: Int, proxy: ScrollViewProxy) {
        withAnimation { selectedDay = index }
        DispatchQueue.main.async { withAnimation { proxy.scrollTo("top", anchor: .top) } }
    }

    private func defaultDay(_ days: [TimelineDay]) -> Int {
        #if DEBUG
        // Debug builds only: `-RhythmicDay 2` opens that day page (for screenshots without taps).
        if let i = UserDefaults.standard.object(forKey: "RhythmicDay") as? Int ?? Int(UserDefaults.standard.string(forKey: "RhythmicDay") ?? ""), days.indices.contains(i) { return i }
        #endif
        return TimelineLayout.dayIndex(containing: Date(), in: days) ?? (Date() < plan.horizon.start ? 0 : days.count - 1)
    }

    private func scrollToNow(_ proxy: ScrollViewProxy, days: [TimelineDay]) {
        #if DEBUG
        // Debug builds only: `-RhythmicScrollHour 12` scrolls to that hour tick (screenshots without gestures).
        if let h = UserDefaults.standard.string(forKey: "RhythmicScrollHour") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { proxy.scrollTo("hour-\(h)", anchor: .top) }
            return
        }
        #endif
        guard !didScroll, TimelineLayout.dayIndex(containing: clock, in: days) != nil else { return }
        didScroll = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation { proxy.scrollTo("now", anchor: UnitPoint(x: 0.5, y: 0.35)) }
        }
    }

    @ViewBuilder
    private func dayFooter(days: [TimelineDay], day: TimelineDay, proxy: ScrollViewProxy) -> some View {
        if day.index + 1 < days.count {
            let next = days[day.index + 1]
            HStack {
                Spacer()
                Button { go(to: next.index, proxy: proxy) } label: {
                    Label(TimeFmt.dayLabel(next), systemImage: "chevron.right")
                        .labelStyle(TrailingIconLabel())
                        .font(.footnote).foregroundStyle(Palette.secondary)
                }
                .accessibilityLabel("Next day, \(TimeFmt.dayLabel(next))")
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("End of plan").font(.footnote.weight(.medium)).foregroundStyle(Palette.ink)
                ForEach(plan.warnings.filter { $0.severity == .info }, id: \.self) { w in
                    Text(w.message).font(.caption).foregroundStyle(Palette.secondary)
                }
            }
        }
    }
}

private struct TrailingIconLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) { configuration.title; configuration.icon.imageScale(.small) }
    }
}

struct DaySelector: View {
    let days: [TimelineDay]
    @Binding var selected: Int

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(days) { d in
                        let on = d.index == selected
                        Button { selected = d.index } label: {
                            VStack(spacing: 1) {
                                Text(TimeFmt.weekday(d.span.start, d.zoneIDAtStart).uppercased())
                                    .font(.system(size: 10, weight: .medium)).kerning(0.4)
                                Text(TimeFmt.dayNumber(d)).font(.body.weight(.medium).monospacedDigit())
                            }
                            .foregroundStyle(on ? Palette.background : Palette.secondary)
                            .frame(minWidth: 44, minHeight: 48)
                            .padding(.horizontal, 2)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? Palette.ink : Color.clear))
                        }
                        .buttonStyle(.plain)
                        .id(d.index)
                        .accessibilityLabel(TimeFmt.dayLabel(d))
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .frame(minWidth: 0)
            }
            .onChange(of: selected) { _, i in withAnimation { proxy.scrollTo(i, anchor: .center) } }
            .onAppear { proxy.scrollTo(selected, anchor: .center) }
        }
    }
}

/// What the plan says to do right now, and what comes next. Uses the real current time and
/// shows plan times only (never the current clock time or location).
struct CurrentActionCard: View {
    @Environment(AppModel.self) private var model
    /// The live trip's plan, not necessarily the plan open below the card.
    let plan: Plan
    let now: Date
    /// The trip open on screen: when it isn't the live trip, the card says which trip it is about.
    var viewedTripID: String?
    /// The plan that has just ended when now falls in the gap before `plan` starts.
    var gapAfter: Plan?

    struct Step { var title: String; var icon: String; var date: Date }

    var body: some View {
        let content = self.content
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: content.icon)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Palette.cardIcon)
                .frame(width: 26, height: 26)
                .padding(.top, 14)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(viewedTripID != nil && viewedTripID != plan.tripID ? "NOW · \(plan.trip.title)" : "NOW")
                    .font(.system(size: 10, weight: .semibold)).kerning(1).foregroundStyle(Palette.secondary)
                Text(content.title).font(.headline.weight(.medium)).foregroundStyle(Palette.ink)
                if let sub = content.subtitle {
                    Text(sub).font(.caption).foregroundStyle(Palette.secondary)
                }
                if let note = content.note {
                    Text(note).font(.caption).foregroundStyle(Palette.secondary)
                }
                if let viewed = viewedTripID, viewed != plan.tripID {
                    Button("Open this plan") { model.select(tripID: plan.tripID) }
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
                        .padding(.top, 6)
                }
                if now >= plan.horizon.end, let nextID = plan.nextTripID {
                    Button("Go to next plan") { model.select(tripID: nextID) }
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
                        .padding(.top, 6)
                }
                if let next = content.next {
                    Divider().overlay(Palette.line).padding(.vertical, 6)
                    HStack(spacing: 4) {
                        Text("Up next").foregroundStyle(Palette.secondary)
                        Text("\(TimeFmt.clock(next.date, trip: plan.trip, relativeTo: now)) · \(next.title)")
                            .fontWeight(.medium).foregroundStyle(Palette.ink)
                    }
                    .font(.caption)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 17, style: .continuous).fill(Palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(Palette.line))
        .accessibilityElement(children: now >= plan.horizon.end && plan.nextTripID != nil ? .contain : .combine)
    }

    private struct Content { var icon: String; var title: String; var subtitle: String?; var note: String? = nil; var next: Step? }

    private var content: Content {
        let all = TimelineLayout.mainLane(plan, in: plan.horizon)
        if now < plan.horizon.start, let ended = gapAfter, ended.horizon.end <= now {
            let day = TimeFmt.day(plan.horizon.start, plan.trip.clockZoneID(at: plan.horizon.start))
            return Content(icon: "calendar", title: "Between plans",
                           subtitle: "\(ended.strategy.afterPlanAdvice) Your \(plan.trip.title) plan starts \(day).", next: nil)
        }
        if now < plan.horizon.start {
            return Content(icon: "calendar", title: "Plan starts \(TimeFmt.day(plan.horizon.start, plan.trip.clockZoneID(at: plan.horizon.start)))",
                           subtitle: nil, next: nextStep(after: plan.horizon.start.addingTimeInterval(-1), current: nil, items: all))
        }
        if now >= plan.horizon.end {
            if let next = plan.nextTripTitle {
                return Content(icon: "checkmark.circle", title: "Plan complete",
                               subtitle: "Your \(next) plan carries on from here.", next: nil)
            }
            return Content(icon: "checkmark.circle", title: "Plan complete",
                           subtitle: plan.strategy.afterPlanAdvice, next: nil)
        }
        let current = all.first { $0.span.contains(now) }
        let flight = plan.trip.segment(airborneAt: now)
        guard let current else {
            if let flight {
                return Content(icon: "airplane", title: "In flight", subtitle: "\(flight.origin) → \(flight.destination)",
                               next: nextStep(after: now, current: nil, items: all))
            }
            // Lead with what's next instead of an empty "nothing scheduled".
            if let next = nextStep(after: now, current: nil, items: all) {
                let wait = TimeFmt.duration(max(60, next.date.timeIntervalSince(now)))
                return Content(icon: "clock", title: "Free time", subtitle: "\(next.title) in \(wait)", next: nil)
            }
            return Content(icon: "clock", title: "Free time", subtitle: "Follow local time", next: nil)
        }
        let end = runEnd(of: current, in: all)
        var sub = "Until \(TimeFmt.clock(end, trip: plan.trip, relativeTo: now))"
        if let s = current.block.displaySubtitle { sub += " · \(s)" }
        return Content(icon: current.block.kind.icon, title: current.block.displayTitle, subtitle: sub,
                       note: current.block.extraNote(at: now),
                       next: nextStep(after: now, current: current, items: all))
    }

    /// End of a run of contiguous blocks with the same title (e.g. light split at sunrise).
    private func runEnd(of item: LaneItem, in items: [LaneItem]) -> Date {
        var end = item.span.end
        while let n = items.first(where: { $0.span.start == end && $0.block.displayTitle == item.block.displayTitle }) { end = n.span.end }
        return end
    }

    private func nextStep(after t: Date, current: LaneItem?, items: [LaneItem]) -> Step? {
        var candidates: [Step] = []
        let currentEnd = current.map { runEnd(of: $0, in: items) }
        if let n = items.first(where: { $0.span.start > t && $0.span.start >= (currentEnd ?? t) }) {
            candidates.append(Step(title: n.block.displayTitle, icon: n.block.kind.icon, date: n.span.start))
        }
        if let cutoff = plan.blocks.first(where: { $0.kind == .caffeineAvoid && $0.start > t }) {
            candidates.append(Step(title: "Coffee cutoff", icon: "cup.and.saucer", date: cutoff.start))
        }
        for s in plan.trip.segments {
            if s.departure > t { candidates.append(Step(title: "Depart \(s.origin)", icon: "airplane.departure", date: s.departure)) }
            if s.arrival > t { candidates.append(Step(title: "Land \(s.destination)", icon: "airplane.arrival", date: s.arrival)) }
        }
        return candidates.filter { $0.date < plan.horizon.end }.min { $0.date < $1.date }
    }
}

// MARK: - Details

/// Half-screen card for a tapped slot: what it is and what to do. Times are on the timeline;
/// the evidence behind each rule is for development (see the debug-only rules list in "How this plan works").
struct BlockDetail: View {
    let block: PlanBlock
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label { Text(block.displayTitle).font(.title2.weight(.bold)) } icon: { KindIcon(kind: block.kind) }
                Spacer()
                Button("Done") { dismiss() }.font(.body.weight(.semibold))
            }
            .foregroundStyle(Palette.ink)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(block.detail)
                        .font(.body.weight(.medium)).foregroundStyle(Palette.ink)
                    if let n = block.extraNote {
                        Text(n).font(.callout).foregroundStyle(Palette.secondary)
                    }
                    if block.kind == .melatonin {
                        DisclosureGroup("Cautions") {
                            Text(MelatoninCaution.text)
                                .font(.callout).foregroundStyle(Palette.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 6)
                        }
                        .font(.callout.weight(.semibold)).foregroundStyle(Palette.ink)
                    }
                    if let r = block.recommendedMinutes {
                        // A block that names its best time doesn't also say "any time".
                        let namesBestTime = block.extraNote?.contains("Best 30–60 min:") == true
                        Text("This is a \(TimeFmt.duration(block.span.duration)) window. Suggested: \(r.lowerBound)–\(r.upperBound) min\(namesBestTime ? ". The rest of the window still helps." : ", any time within it.")")
                            .font(.callout.weight(.medium)).foregroundStyle(Palette.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 22).padding(.top, 40).padding(.bottom, 12)
    }
}

/// Takeoff or landing details from the actual itinerary.
struct FlightEventDetail: View {
    let event: FlightEvent
    let trip: Trip
    let plan: Plan
    @Environment(\.dismiss) private var dismiss

    var s: FlightSegment { event.segment }
    func city(_ code: String) -> String { Airports.lookup(code)?.city ?? code }
    func local(_ d: Date, _ zone: String, _ code: String) -> String {
        "\(TimeFmt.dayTime(d, zone)) \(TimeFmt.zoneAbbrev(zone, at: d)) · \(city(code))"
    }

    var body: some View {
        let i = trip.segments.firstIndex(of: s) ?? 0
        NavigationStack {
            List {
                Section {
                    row("Flight", s.displayFlight)
                    row("Route", "\(city(s.origin)) (\(s.origin)) → \(city(s.destination)) (\(s.destination))")
                    row(event.kind == .takeoff ? "Departs" : "Arrives", local(event.date, event.zoneID, event.airport))
                    if event.kind == .takeoff { row("Arrives", local(s.arrival, s.destinationZoneID, s.destination)) }
                    else { row("Departed", local(s.departure, s.originZoneID, s.origin)) }
                    row("Flight time", TimeFmt.duration(s.span.duration))
                }
                if event.kind == .landing, i + 1 < trip.segments.count {
                    let n = trip.segments[i + 1]
                    Section("Connection") {
                        row("Time on ground", TimeFmt.duration(n.departure.timeIntervalSince(s.arrival)))
                        row("Next flight", "\(n.displayFlight) · \(n.origin) → \(n.destination)")
                        row("Departs", local(n.departure, n.originZoneID, n.origin))
                        if n.origin != s.destination { Text("Different departure airport: allow time for the transfer.").font(.footnote).foregroundStyle(.orange) }
                    }
                } else if event.kind == .takeoff, i > 0 {
                    let p = trip.segments[i - 1]
                    Section("Connection") {
                        row("After", "\(TimeFmt.duration(s.departure.timeIntervalSince(p.arrival))) on the ground in \(city(p.destination))")
                    }
                }
                Section {
                    Text(event.kind == .landing
                         ? "The plan's clock switches to \(city(event.airport)) time when you land."
                         : "Times are scheduled, from your itinerary. Rhythmic doesn't track live delays.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(event.kind == .takeoff ? "Depart \(city(event.airport))" : "Arrive \(city(event.airport))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    func row(_ k: String, _ v: String) -> some View {
        HStack(alignment: .top) {
            Text(k).foregroundStyle(.secondary).frame(width: 96, alignment: .leading)
            Text(v).font(.callout.monospacedDigit())
        }
    }
}

struct AboutPlan: View {
    var plan: Plan?
    private var usesMelatonin: Bool { plan?.preferences.usesMelatonin ?? false }
    private var afternoonDose: Bool { usesMelatonin && (plan?.preferences.melatoninAfternoonDose ?? false) }

    var body: some View {
        List {
            Section {
                Text("Rhythmic estimates your body clock from your usual sleep times. That's a rough starting point, not a measurement. It then times light, darkness, sleep and caffeine to help your clock move toward local time.")
                Text("Three things get mixed up: body-clock timing, how much sleep you've had, and short-term alertness (from caffeine or light). They're related, but feeling alert doesn't mean your clock has adjusted.")
                Text("The plan doesn't change if you miss sleep, and it doesn't know whether you followed it. If you're exhausted, rest. It shows two days after your last arrival, and adjusting fully usually takes longer. When trips follow each other closely, each trip's plan hands over to the next.")
            }
            if let plan {
                Section("Current plan") {
                    Text(summary(plan))
                    if let previous = plan.previousTripTitle {
                        Text("This plan carries on from your \(previous) plan. Your estimated body clock is carried over, not reset.").font(.footnote)
                    }
                    ForEach(plan.warnings, id: \.self) { Text($0.message).font(.footnote) }
                }
            }
            if usesMelatonin {
                Section("Melatonin") {
                    Text("Melatonin: 30 minutes before bed on the nights after you land, while your body clock catches up.").font(.footnote)
                    if afternoonDose {
                        Text("Afternoon dose (test): on days your body clock is moving earlier, one 0.5 mg dose about 4½ hours before your body clock's bedtime instead.").font(.footnote)
                    }
                }
            }
            Section("Reading the timeline") {
                ForEach([BlockKind.prioritizeLight, .lightHelpful, .nap, .reduceLight, .sleep, .caffeineOK, .caffeineAvoid] + (usesMelatonin ? [.melatonin] : []), id: \.self) { k in
                    Label { Text(k.legendLabel).font(.footnote) } icon: { KindIcon(kind: k) }
                }
                Text("Blocks are drawn to scale. A window, such as a 3-hour nap window, means a short nap any time within it, not 3 hours of sleep. Coffee OK means permitted, not a cue to keep drinking.")
                    .font(.footnote).foregroundStyle(.secondary)
                Text("The clock on the left shows the local time where you most recently landed. It switches at each landing, marked with the place name.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            #if DEBUG
            // Development only: lets you check which rule made a slot. Hidden in release builds.
            Section("All rules (\(RuleBook.version))") {
                ForEach(RuleBook.all, id: \.id) { r in
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(r.id) · \(r.title)").font(.subheadline.weight(.semibold))
                        Text(r.plainExplanation).font(.footnote)
                        Text(r.basis.rawValue).font(.caption2).foregroundStyle(r.basis == .sourceSupported ? Color.green : Color.orange)
                    }
                }
            }
            #endif
            Section("Not included in this version") {
                Text("Adjusting after missed sleep, sleep tracking or wearables, and live airline delays.")
                    .font(.footnote)
            }
        }
        .navigationTitle("How this plan works")
        .navigationBarTitleDisplayMode(.inline)
    }

    func summary(_ plan: Plan) -> String {
        let s = plan.strategy
        let h = TimeFmt.duration(abs(s.zoneDifferenceHours) * 3600)
        switch s.direction {
        case .advance: return "Destination is \(h) ahead. The plan moves your sleep and light earlier."
        case .delay: return s.zoneDifferenceHours > 0
            ? "Destination is \(h) ahead. For a change this large, the plan moves your clock later instead."
            : "Destination is \(h) behind. The plan moves your sleep and light later."
        case .none: return "Small time change. The plan follows local time."
        }
    }
}

/// Tells a tap from the end of a swipe. A slot's button fires when the finger lifts, even after a sideways
/// swipe across it, so taps within a moment of swipe movement are ignored. A real tap never moves 30 pt.
final class SwipeTracker {
    var lastMoved: Date = .distantPast
    var justSwiped: Bool { Date().timeIntervalSince(lastMoved) < 0.35 }
}

/// What a pop-up on the Plan screen shows.
enum PlanDetail: Identifiable {
    case block(PlanBlock)
    case event(FlightEvent)
    var id: String {
        switch self {
        case .block(let b): "block-\(b.id)"
        case .event(let e): "event-\(e.id)"
        }
    }
}
