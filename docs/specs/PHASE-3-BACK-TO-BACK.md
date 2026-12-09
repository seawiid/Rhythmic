# Phase 3 — Back-to-back trips → v0.4.0 (design + build plan)

Written 2026-12-09 (Opus, with the user). This is the coding spec for Phase 3 in `docs/NEXT-UPDATE.md`. Every decision is made here, so build exactly this. If something doesn't fit the code, stop and report back. Don't redesign it. Never name other jet-lag apps in tracked files, commits or the PR.

This spec and the updated `docs/NEXT-UPDATE.md` are uncommitted in the working tree when you start. Carry them onto the new branch and make them your first commit.

## Context

Today every trip is planned alone, as if the traveller starts fully adjusted to where it departs. On test trip A (SIN → LHR → LAX → SIN), A1 and A2 overlap on Mon 7 and Tue 8 Dec and give different advice for the same nights (bed 21:00 vs 22:30), and A3 assumes the body is on LA time when it's still ~6 h off. Trips under 2 days are refused outright. Phase 3 carries the estimated body clock from one trip into the next, gives one answer per day, and replaces the short-stay refusal with a practical plan.

## Decisions (made with the user, 2026-12-09)

1. **Separate plans that hand off.** Each trip keeps its own plan. Where trips run together, the earlier plan ends where the next begins, and the next starts from where the earlier one left the body clock. Both are cut from **one joint calculation**, so they always agree at the join.
2. **Stops of 2 days or more: adjust all the way to local time.** The user wants to be as adjusted to where they are as possible. If the stop is too short to finish, the estimate carries what's left into the next trip, and the next stop's direction (rule S1) is chosen from that carried estimate. No partial "hold back" for stops of 2+ days.
3. **Stops under 2 days: practical, not aggressive.** Don't try to move the body clock to local time (CDC). But don't keep home hours either: sleep stays on local night within the usual limits (Z1: at most 2 h toward the body clock, 21:00 / 04:00 guardrails), caffeine times protect that night, and light advice is optional only ("Light helpful"), aimed at the next stop of 2+ days. The estimate holds during a short stop (conservative).
4. **Body-clock model unchanged:** fixed rates (1 h/day earlier, 1.5 h/day later), held during flights and connections, light windows placed around the estimate. Plan limits unchanged: 2 days before the first flight, 2 days after the last arrival.

## Evidence checked (2026-12-09) — for the user to review

- **CDC Yellow Book 2026, Jet Lag Disorder** (read in full):
  - Figure 7.4.1 (jet lag tips, from a WRAIR one-pager): "For short trips (e.g. less than 2 days), avoid adapting to the new time zone." The "e.g." makes 2 days an example, not a set threshold.
  - Introduction, in the AASM list: "Maintaining home-base (local) sleep hours during short-trips where adaptation would be limited." No number given.
  - Nothing on multi-stop or back-to-back trips. Rates 1.5 h/day west, 1 h/day east (unchanged).
- **Lowden & Åkerstedt 1998**, Chronobiol Int 15(4):365–376, doi 10.3109/07420529808998696 (abstract via Europe PMC; full text not read): 19 flight attendants, Copenhagen → Los Angeles (−9 h), 50 h layover, flown twice: local sleep times vs home-base sleep hours. Jet lag and sleepiness were much lower during the layover with home-base hours, but not after getting home. Authors: retaining home-base sleep "may reduce jet lag during layover". Supports not adapting on a ~2-day stop; Rhythmic still sleeps on local night for practicality (user's choice), so this is cited for "don't shift", not for the sleep times.
- **Eastman & Burgess 2009** (PMC2829880, already cited): no guidance on short or back-to-back trips. One worked example (9-day trip) keeps a slightly earlier schedule while away to make the return easier. Noted, **not adopted**: the user chose full adjustment for stops of 2+ days.
- **No source** gives a rule for 2–4 day stops or chained trips. Carrying the estimate between trips (S3) is a heuristic that follows from C2.

## Rules (rules version `rules-2026.12.4`)

Set `RuleBook.version = "rules-2026.12.4"` and `RuleBook.reviewed` to the build date. Keep `RuleBook.all` and `docs/EVIDENCE.md` in step.

- **S2 — Short stays (rewrite).** Explanation: "If you're somewhere for under 2 days, the plan doesn't try to move your body clock to local time. You still sleep on local night, within the usual limits, and the caffeine times protect that sleep. Any light advice is optional and points toward your next longer stop." Basis: source-supported for "don't adapt under ~2 days" (CDC; Lowden & Åkerstedt 1998); sleeping on local night and the optional light are product choices. Add `static let lowden1998 = "Lowden & Åkerstedt 1998, Chronobiol Int 15(4):365–376 — https://doi.org/10.3109/07420529808998696"`. Keep "changes under 2 h follow local time".
- **S3 — Trips in a row (new).** Explanation: "When trips follow each other, the plan carries your estimated body clock from one trip to the next. At every stop of 2 days or more it aims for local time; whatever isn't done by the time you leave carries into the next trip. Each trip has its own plan, and one hands over to the next, so every day has one answer." Basis: heuristic. Assumptions: uses C2 rates at each stop and holds during flights, connections and short stays; direction at each stop by S1 from the carried estimate; no source covers chained trips.
- **C2** assumptions: add "Applies at every stop of 2 days or more. Holds during flights, connections and stops under 2 days."
- **P1** assumptions: add "Only when the estimated body clock has settled to local time by the start of the preparation days (always true for the first trip in a row)."
- **L1** assumptions: add "Windows follow the direction the estimate is moving now, and stop once it reaches local time. At stops under 2 days only optional light is shown."
- **Z1** assumptions: add "'Toward the body clock' uses the estimate carried from earlier trips."
- `EVIDENCE.md`: update the S2/C2/P1/L1/Z1 rows, add S3, remove "Short-stay … plans" from "Explicitly deferred", add a "Source check (2026-12-09, back-to-back trips)" section with the bullets under "Evidence checked" above, and bump the header to `rules-2026.12.4`.
- Add `public var settledThresholdHours = 0.5` to `RuleParameters` (comment `// rules-2026.12.4`). `shortStayDays = 2.0` already exists; reuse it.

## Engine design (`RhythmicCore`)

### 1. Chains — new `Planning/Chain.swift`
- **Inputs:** all normalized trips (sorted by departure), preferences, params.
- **Body clock as an absolute UTC offset** `B(t)` in hours (unwrapped), not relative to one zone. Misalignment to a zone = `wrap(offset(zone, t) − B)` into (−12, 12]. Existing `phase(at:)` becomes `B(t) − Zone.offsetHours(H, at: t)` with `H` = chain origin zone, so `homeBedtime`, `bodyNights` and `bodyClockLowPoints` keep working (and handle DST correctly).
- **Stop** = ground time after trip k: zone `trip.destinationZoneID`, from `trip.arrival` to the next trip's departure (open-ended after the last trip). Kind: `.short` if not last and shorter than `shortStayDays`, else `.full`.
- **Track, trip by trip:**
  - Chain start: `B = offset(origin)` (settled).
  - **P1** before trip k if, at the start of trip k's preparation window (local midnight, departure day − 2), `|misalignment to trip k's origin| < settledThresholdHours`. Direction = S1 toward the next `.full` stop's local offset (skip short stops); none if that gap is < `smallChangeThreshold`. Same nightly steps and 1 h cap as today, but bedtime computed in the zone where those nights are spent.
  - Flights and connections inside a trip: hold.
  - `.full` stop: at arrival compute `gap = wrap(local − B)`. If `|gap| < smallChangeThreshold`, set `B = local` at arrival (settled; no light windows), which matches today's single-trip output. Otherwise choose direction by S1 (`advance` if `east/1.0 <= west/1.5`), move at 1 or 1.5 h/day, clamp at local, then hold.
  - `.short` stop: hold. Light direction = S1 from `B` toward the next `.full` stop's local offset.
- **Linking (which trips form one chain):** trip k+1 joins trip k's chain if either (a) single-trip horizons would overlap: `startOfDay(dep(k+1), origin, −prepDays) < startOfDay(arr(k), dest, postArrivalDays + 1)`, or (b) at that preparation start the track (stop k treated as `.full`) still has `|misalignment| ≥ settledThresholdHours`. Otherwise start a new chain, settled at its origin. **Never link** when trip k+1 leaves from somewhere trip k didn't bring you: `|wrap(offset(origin(k+1)) − offset(dest(k)))| ≥ smallChangeThreshold` at trip k+1's departure. A flight is missing from the itinerary there, so the body clock can't be known; start settled, as today. Always compute from the **unfiltered** trip list, so trips passing out of "upcoming" don't change a plan mid-trip.
- **Hand-off boundary** between trips k and k+1: `max(startOfDay(dep(k+1), origin(k+1), −prepDays), startOfDay(arr(k), dest(k), +1))`. The Normalizer keeps gaps between trips > 24 h, so this always falls after arrival k and before departure k+1. If that instant falls inside a ground sleep, the boundary moves to the end of that sleep (no later than dep(k+1)), so a night is never cut in two (review fix, 2026-12-09). Slice k = [previous boundary or chain start, this boundary or chain end). Chain horizon = [startOfDay(first dep, −2), startOfDay(last arr, +3)).
- Expose `public func lightDirection(at:) -> Double` (+1 / −1 / 0) and a "gentle" flag (true inside `.short` stops and in travel leading to one).

### 2. Builder — generalise `Planner.swift` over a chain
Build one combined `Trip(id: chainID, segments: all chain segments)` for the joint calculation (`Trip.zoneID(at:)` already returns the last destination between segments). Then:
- `phase(at:)` comes from the track (above). Delete the internal pre-shift/rate code paths and move them into the track. Keep `preShiftHours(nights:)`-style P1 notes ("Bedtime moved 30 min later…").
- **Ground nights:** keep `preTravelSleeps()` for the chain's first origin, and generalise `destinationSleeps()` into `stopSleeps(stop)` for every stop: Z4 night-landing sleep after each arrival; Z1 nights; and for a non-final stop the Z3 cut before the next departure (end ≥ `airportBufferHours` before it, "Shortened so you can get to the airport.", drop if < 2 h). Use P1 bedtimes instead on the nights where P1 applies mid-chain. Keep today's note texts ("Your usual sleep." before the first trip, "Your usual sleep, on local time." / "Bedtime moves toward local time step by step." at stops).
- **Z1 relative to the estimate:** `destinationNight` uses the misalignment to the stop's local time. Direction = S1 on that gap; magnitude = remaining hours in that direction; allowance by direction (2 h advance / 3 h delay); cap 2 h; 15-min steps; guardrails unchanged. For single trips this equals today's `residual`.
- `feasibleTravelZones()`: layovers only between segments of the **same** trip, never across a stop.
- `bodyNights` and `bodyClockLowPoints`: cover every day of the chain horizon (not −2…+3 around one departure).
- `lightWindows()`: per low point, `sign = track.lightDirection(at: tmin)`; skip when 0. When gentle: emit only `.lightHelpful` over the prioritise span (`[Tmin, Tmin+5 h)` advance / `[Tmin−5 h, Tmin)` delay), no reduce and no extra helpful window.
- Z6 (`sign < 0` in `travelSleeps`): use the light direction at the zone start.
- Z5, Z7, N1, K1–K3, wind-down, joining, solar split: unchanged, run over the combined trip.
- **Slicing:** clip blocks to each slice (same clip as the horizon clip today), keep only that trip's flight blocks, run `joinTouchingLight` per slice. Each slice becomes a `Plan` whose `trip` is the original trip (so the timeline, clock zones and flights work unchanged).

### 3. Plan model — `Models/Plan.swift` (all new fields optional: saved state must still decode)
`Store.load` falls back to an empty `AppState` if decoding fails, which would wipe the user's settings. So every new field is an `Optional` with no custom init needs:
- `previousTripID: String?`, `previousTripTitle: String?`, `nextTripID: String?`, `nextTripTitle: String?`
- `startMisalignmentHours: Double?`: estimated body clock vs local at the slice start, when carried from an earlier trip (signed, + = local ahead).
- `PlanStrategy` per slice: `zoneDifferenceHours = trip.zoneChangeHours`; `direction` / `shiftHours` = this trip's stop as planned from the carried estimate (none for a short stop); `estimatedResidualAtEndHours` = misalignment at slice end.
- `planID` hashes all chain trips, the slice's trip id, prefs and rule version.

### 4. Planner API
- New: `makePlan(trips: [Trip], tripID: String, preferences:) -> PlanResult`. Validates every trip in the chain (cancelled, arrival before departure, legs overlapping), builds the chain, returns the slice for `tripID`.
- Keep `makePlan(trip:preferences:)` as a one-trip convenience (tests, CLI). Remove `returnDeparture` and the short-stay refusal.
- New: `public static func chains(_ trips: [Trip], preferences:) -> [[String]]` (trip ids per chain), for the Trips list.

### 5. Warnings (per slice)
- Large shift (≥ 10 h) and small change: per slice, from its own stop.
- Short stop: info "You're in <city> for under 2 days, so the plan doesn't try to move your body clock to local time. Sleep on local night and use the caffeine times to protect it."
- Hands over to a next trip: replace the end-of-plan residual warning with info "Your <next title> plan starts <day> and carries on from here." Last slice keeps today's residual warning and `afterPlanAdvice`.
- Carried in: info "This plan carries on from <previous title>. At the start your body clock is estimated to be about N h from local time."

## App changes (`App/Rhythmic`)
- `AppModel.reconcilePlan`: use `ItineraryNormalizer.normalize(allImported).trips` (unfiltered) for planning; call `makePlan(trips:tripID:preferences:)`; regenerate when the new plan's `id` differs from the stored one (replaces the fingerprint check). Delete the `returnTrip` lookup.
- Trips list (`SetupViews.swift`): a trip in a multi-trip chain is never dimmed as "no shift needed"; an unselected chained trip's status reads "View plan · follows on from <previous title>" (first trip: "View plan · continues into <next title>").
- `PlanView`: NOW card "Plan complete" with `nextTripID` set shows subtitle "Your <next> plan carries on from here." and a "Go to next plan" button (`model.select(trip:)`). `AboutPlan`: add the carried sentence when `previousTripID != nil`; change "It shows two days after arrival" to "It shows two days after your last arrival; when trips follow each other closely, each trip's plan hands over to the next."; remove "and short trips where staying on home time is better" from "Not included".
- Reminders cover the selected plan and the plans that carry on from it, so they continue past the hand-off without the app being opened. When the app comes to the foreground after the hand-off, it moves on to the next plan by itself (review fix, 2026-12-09; was planned for Phase 4).
- Linking: a trip that departs before the previous one lands is never linked (e.g. a rebooking whose old booking is still listed); each is planned on its own.
- Google Calendar is only fetched from 2 days back, so on refresh the app keeps past Google segments it can no longer see for 90 days; otherwise the earlier trips of a chain would drop out and change the later plan.
- `TestTrips.swift` + `docs/TEST-TRIPS.md` (keep in step): **remove A2 (BA 283 LHR → LAX) and A3–4 (SQ 11 LAX → NRT → SIN)** from the app's test set (user's decision, 2026-12-09), so they don't collide with trip C. Keep A1 and B. In `TEST-TRIPS.md`, mark A2 and A3–4 "removed from the app's test set; still used in the engine tests". Add **Trip C**, the user's real QR trip, **on its real dates, 10–14 Dec 2026**. Note: the app hides trips that landed more than 24 h ago, so after 15 Dec C no longer shows in the Trips list. Then check it in the engine tests only. Add **Trip D**, the made-up African chain below (Jan 2027, labelled "plausible times, not a real booking", no flight numbers).

## Test trips and expected results (demo sleep 22:00–05:00, gentle)

Numbers are model estimates. Record the actual values; if one differs by more than 0.5 h, stop and report.

- **A (A1 + A2 + A3, one chain; engine tests only).** Slices: A1 Thu 3 → Mon 7 00:00 London; A2 Mon 7 → Thu 10 00:00 LA; A3 Thu 10 → Thu 17 00:00 SGT. Estimate at LHR departure ≈ 2.2 h ahead of London; at LAX departure ≈ 5.8 h ahead of LA. A3: direction **later**, ≈ 13.8 h to go on landing (≥ 10 h warning shows), ≈ 9.4 h left at plan end. Only A2 gives advice for Mon 7 and Tue 8. **Flag to the user in the PR:** under the model, coming home from trip A means moving later for over a week. That's the model's result for a westward lap of the world in 9 days (24 h of shifting), not a bug. Trip A is a test trip nobody flew. The user felt fine after a real trip planned with Rhythmic, so treat the figure as an estimate to check against real trips (see trip C), not a prediction.
- **C (real, engine test uses 10–14 Dec 2026):** QR 943 SIN 10:15 → DOH 13:20; QR 1391 DOH 18:30 → EBB 23:55 (Thu 10 Dec); QR 1384 EBB 17:30 → DOH 22:35 (Sun 13 Dec); QR 948 DOH 02:20 → SIN 14:55 (Mon 14 Dec). Stop 2.7 days ≥ 2, so adjust fully. P1 1 h later on Tue 8 / Wed 9. Estimate reaches EBB time ≈ Sun 13 ~16:00 EAT; after that no light windows in Entebbe. Hand-off Fri 11 00:00 EAT. Return: earlier, ≈ 5 h; ≈ 2.6 h left on Thu 17 00:00 SGT.
- **D (made up; SIN → ADD → EBB → ADD → WDH → ADD → SIN, Jan 2027):**
  1. SIN 00:45 Thu 7 Jan → ADD 06:30; ADD 08:30 → EBB 10:35 (one trip)
  2. EBB 15:20 Mon 11 Jan → ADD 17:30
  3. ADD 09:00 Thu 14 Jan → WDH 13:10
  4. WDH 14:00 Sun 17 Jan → ADD 21:30; ADD 23:55 → SIN 15:30 Mon 18 Jan (one trip)

  Expect: all four trips in one chain. Entebbe reaches local ≈ Sat 9 early morning. Trip 2 (0 h) and trip 3 (−1 h): no light windows. **Mid-chain P1** before trip 4 in Windhoek: bedtime 30 min, then 1 h earlier on Fri 15 / Sat 16. Final: earlier, ≈ 5 h on landing, ≈ 2.6 h left on Thu 21 00:00 SGT.
- **Out-and-back short (engine only):** SIN 23:25 Sat 5 Dec → LHR 05:55 Sun 6; LHR 20:30 Mon 7 → SIN (any real-length flight). No refusal, no P1, no "Get light"/"Keep light low" in London, London night 21:00–04:00 (guardrail), "No caffeine" before it, nothing to shift at home (no residual warning).
- **B:** unchanged (single trip).

## Engine tests (`RhythmicCore/Tests`)
1. **Golden regression, first.** Before any engine change, record each single-trip plan (all `Scenarios`, test trips A1, A2, A3–4 and B planned alone) for six sleep profiles (22:00–05:00, 00:30–08:00, 21:00–05:30, 23:30–05:30, 21:30–07:30, and 22:00–05:00 with pre-shift off and with standard) as golden JSON in the test target. After the refactor, `makePlan(trip:)` must match block for block (ignore `id` and `ruleVersion`). Expected diffs: none. The only allowed kind is light windows disappearing after the estimate reaches local time; list each in the PR.
2. Chain A, C, D and the out-and-back: the slice boundaries and estimates above. Slices tile the chain horizon with no gap or overlap. A sleep that crosses a boundary ends at the boundary in one slice and starts there in the next.
3. Linking: two trips 3 weeks apart give separate chains, and the second plan equals its single-trip plan. A trip 6 days after a 12 h eastward shift is linked. A1 (lands LHR 6 Dec) and trip C (leaves SIN 10 Dec) in one itinerary are **not** linked (missing flight), and C's plan equals its plan on its own.
4. Invariants across all chains × the six profiles: no overlapping sleep; no ground sleep ending within 3 h of a departure; no light block inside sleep; every block inside its slice; exactly one main sleep per local night at each stop (travel nights excepted).
5. Decoding: a `Plan` JSON with none of the new keys still decodes.

## Build order (Sonnet)
1. Stash the Team ID change in `project.pbxproj`. Branch `feature/back-to-back` from `main` (v0.3.5). First commit: this spec + `docs/NEXT-UPDATE.md` (both already written, uncommitted).
2. Golden regression test at rules-2026.12.3 (commit).
3. `Chain.swift` track + linking + boundaries, with unit tests.
4. Builder generalisation, slicing, Plan fields, Planner API, version bump; golden still passes.
5. RuleBook + `EVIDENCE.md`.
6. Chain tests (A, C, D, out-and-back, linking, invariants, decoding).
7. App changes and test trips C/D; `docs/TEST-TRIPS.md` rows and a rules-2026.12.4 note.

## Verification
- `cd RhythmicCore && swift test`: all green, including the golden tests.
- Simulator (iPhone 17 Pro Max): You → Testing → Add test trips. Check:
  - C's Entebbe days, the hand-off on Fri 11 and the return plan's carried note (only while C still shows, until 15 Dec);
  - D's Windhoek pre-shift;
  - the "Go to next plan" button;
  - Trips list statuses.

  Note results in `docs/TEST-TRIPS.md`.
- Tag the tested tip `v0.4.0-beta.1`, open the PR (no other app names), and hand it to an Opus session for review. Never merge it yourself. After the user merges, tag `main` `v0.4.0`.

## Critical files
- `RhythmicCore/Sources/RhythmicCore/Planning/Planner.swift` (Builder: phase, sleeps, light, Z6, build/slicing)
- `RhythmicCore/Sources/RhythmicCore/Planning/Chain.swift` (new)
- `RhythmicCore/Sources/RhythmicCore/Planning/RuleBook.swift`, `Models/Plan.swift`
- `App/Rhythmic/AppModel.swift`, `Views/SetupViews.swift`, `Views/PlanView.swift`, `Services/TestTrips.swift`
- `docs/EVIDENCE.md`, `docs/TEST-TRIPS.md`, `docs/NEXT-UPDATE.md`
