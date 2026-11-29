# Next update — work list

Captured 2026-11-17 after PRs #4–#6 (wordmark/icon, departure-zone planning, no-shift trips, Xcode settings).
Pick items up in any order; the top three are the priority.

## Priority

### 1. Live trip + reminders
- [ ] Decide which trip is **live** automatically (now inside a plan's horizon, else the next upcoming one that needs a shift) instead of relying on the user tapping a trip.
- [ ] Queue local notifications for the live trip; re-queue when the itinerary refreshes or the live trip changes.
- [ ] Test notifications on a real device (permission flow, delivery while locked, reschedule after plan regenerates).
- [ ] App-layer tests for trip selection and reminder scheduling (only `RhythmicCore` has tests today).

### 2. Every day ends with sleep
- [x] Days stay midnight to midnight. When that night's sleep starts after midnight, the midnight line shows "Sleep at 00:45" (and "· on ET 638" when it's on a flight).
- [x] Date line stays inside the travel day. Flying west (Honolulu → Tokyo), a landing with < 12 h of the new date left joins the travel day ("Wed 10 – Thu 11 Jun"). Flying east (Tokyo → Honolulu), the date that repeats stays one long day, so no date shows twice in the picker. A dashed line marks roughly where the flight crosses the date line, and the landing shows the new date under the city.
- [ ] Check a real date-line trip on the phone (only covered by tests and the demo trip so far).

### 2b. Rest first (rules-2026.11.3)
- [x] Sleep stays on local night, at most 2 h from usual bedtime. Not in bed before 21:00, not up before 04:00 (except for an early flight).
- [x] Night landing → sleep about an hour after landing, with a sleep-in up to 2 h.
- [x] No main sleep on a flight when a night in a bed follows within 8 h; an optional rest instead.
- [x] Pre-trip shift capped at 1 h total.
- [x] Light advice stops at the wind-down hour before bed. It can otherwise fall at any hour.
- [x] Light blocks split at takeoff and landing.
- [x] Flying west overnight: awake with light until about the body-clock low point, then sleep on the plane (SIN → LHR: sleep 19:00–02:00 London, land 05:45).
- [ ] Check the test trips on the phone with your real sleep times.
- [ ] Optional setting: how long before a flight you leave for the airport (now fixed at 3 h).
- [ ] Optional: swap the made-up "XX" test flights for real flights on the same routes, to compare advice with other apps.
- [ ] When phone testing is done: remove the test trips (`App/Rhythmic/Services/TestTrips.swift` and the Testing section in `SetupViews.swift`).

### 3. Back-to-back trips
- [ ] Chained trips (e.g. SIN → ADD → EBB → ADD → WDH → SIN) are planned one at a time, each assuming you start fully adjusted. Carry the estimated body-clock offset from one trip into the next.

## Remove "home time zone"
Planning already follows the **departure airport's zone** (`Planner` uses `trip.originZoneID`, rules `2026.11.1`). What's left of "home":
- [ ] `SetupViews.swift` — "Home time zone" picker in preferences (`Preferences.homeZoneID`).
- [ ] `SetupViews.swift` — "Show home time in details" toggle (`showHomeTime`).
- [ ] `PlanView.swift` — "Home" rows in block and flight detail sheets.
- [ ] `Planner.makePlan` short-stay check matches a "return trip" by origin/destination; keep that working without a home zone.
- [ ] Decide: drop `homeZoneID` from `Preferences` entirely (migrate saved state), or keep it hidden for the short-stay rule only.

## Import and parsing
- [ ] **Overlapping bookings**: TR 442 (SIN → KUL) and FY 3129 (XSP → SZB) on 10 Jan 2027 overlap and land in "Needs your review". Likely a changed/duplicate TripIt booking; detect superseded bookings and keep the newer one.
- [ ] **Google Calendar**: end-to-end test (needs an OAuth client ID; currently "Not set up"). Real Google import is unvalidated.
- [ ] Background refresh of TripIt / Google so trips and reminders stay current without opening the app.

## UI clean-up
- [ ] Onboarding still shows the old plain "Rhythmic" title and moon icon; use `Wordmark` and the R° mark.
- [ ] General UI and parsing bugs found while using it on the phone (add specifics here as they come up).

## Planning gaps (known v1 limits)
- [ ] **Short stays** (< ~2 days) return "not supported". Plan a "stay on home time" version instead; the user takes many short regional trips.
- [ ] **Missed sleep**: plan doesn't adapt if a sleep block is skipped.

## Nice to have
- [ ] Lock-screen widget / Live Activity for the Now · Up next card (pairs with the live-trip work).
- [ ] TestFlight (needs the $99 developer account) to end the 7-day reinstall.
- [ ] Git-ignored `Signing.local.xcconfig` for Team ID and bundle ID so nobody edits `project.pbxproj` to build to a phone.
