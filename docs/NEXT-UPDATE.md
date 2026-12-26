# Next update — work plan

Updated 2026-11-30 after comparing the four test trips with another jet-lag app. Updated 2026-12-09 after Phase 3 and its follow-up fixes (v0.4.0–v0.4.2). Updated 2026-12-17 after the first real flown trip (Phases 6, 6B and 7).
Work goes in **phases**. Each phase is one pull request and one version. Do them in order. Phase 2B (added 2026-11-30) comes straight after Phase 2.

## Handing a phase to a new session

Start a new chat with: *"Read `docs/NEXT-UPDATE.md` and do Phase N."* The phase brief below should be enough on its own. Every session follows these rules:

- **Branch and tags.**
  - Start a new branch from `main`, named in the brief.
  - Tag the tested branch tip `vX.Y.Z-beta.1`.
  - After the user merges, tag `main` `vX.Y.Z`.
  - Never merge a pull request yourself.
- **Rules version.** Any change to planning rules or `RuleParameters` must bump `RuleBook.version` (in `RuleBook.swift`). Otherwise saved plans don't regenerate. Keep `RuleBook.all` and `docs/EVIDENCE.md` in step.
- **Evidence.** Don't add or change a claim in `EVIDENCE.md` without checking the source itself. The user checks evidence edits.
- **Team ID.** `App/Rhythmic.xcodeproj/project.pbxproj` holds the user's Team ID as an uncommitted local change. Never commit it, and stash it around checkouts.
- **Tests.**
  - Engine: `cd RhythmicCore && swift test`.
  - App: run the four test trips (You → Testing → Add test trips) in the iPhone 17 Pro Max simulator, and compare the result with the brief.
- **Local-only files.** Comparison notes about other apps are kept out of git on purpose (`.git/info/exclude`). Don't commit them, and don't name other apps in tracked files.
- **Git help.** The user isn't fluent with git. Run git commands for them and explain them in plain terms.

**Model.** Briefs marked **Sonnet** are well specified coding and testing. Briefs marked **Opus** need judgement on evidence or design. Do those parts in an Opus session, then hand the coding to Sonnet with a written spec.

---

## Phase 0 — Close out "Rest first" → v0.3.0 · Sonnet · ✅ done 2026-11-30

PR #9 (`feature/rest-first`, tag `v0.3.0-beta.1`) is open. A local-only branch (never push it) holds one more commit on top of it, plus uncommitted doc changes: test-trip results and this plan.

- [x] Commit the doc changes into that local commit, rewording its message so it doesn't name another app. Check that no tracked file names another app, then fast-forward `feature/rest-first` to it and push.
- [x] Ask the user to merge PR #9, using **Squash and merge** so `main` gets one clean commit. Tag `main` `v0.3.0`.

## Phase 1 — Rules tune-up → v0.3.1 · Opus spec, Sonnet code

Branch `feature/rules-tune-up`. A single new rules version (`rules-2026.12.1`) covers all of these items. A follow-up in the same PR, `rules-2026.12.2`, changes westward flight sleep (Z6) after an A1 review: it starts 1 h before the low point and ends by 2 h after the body-clock wake.

**Spec ready (2026-11-30):** `docs/specs/PHASE-1-RULES-TUNE-UP.md`. Opus and the user made every decision, and the evidence is checked. A Sonnet session builds from the spec, not from the items below. Decisions:
- the end-of-plan advice is specific to the direction (morning light east, evening light west);
- "Keep light low" is 6 h (Waterhouse 2007 table; Khalsa 2003 and St Hilaire 2012 show no long dead zone);
- the rest before landing needs a gap of ≥ 3 h, not 2 h, and is its own rule, Z7.

1. [x] **Light wording that's always right.** Titles and details should say "light", not "morning" or "evening"; the timing shows which it is.
   - The end-of-plan warning in `Planner.build()` currently says "get morning daylight". That's wrong after westward trips. Make it direction-free.
   - In `Planner.lightBlocks`, the night-time text "The sun isn't up yet…" also shows in the evening. Change it to something like "It's dark outside, so use bright indoor light; a phone screen isn't enough."
2. [x] **Wider "Keep light low" window (rule L1).** Today it's the 4 h on the wrong side of the body-clock low point, so it nearly always falls inside sleep. In practice users see only about 1 h after waking, or the wind-down hour. The comparison app avoids light for about 4 h after waking before a westward trip, about 2 h before bed before an eastward trip, and in the evening part of a layover.
   - **Opus:** check the human light phase-response research first (e.g. Khalsa et al. 2003; Minors et al. 1991). Decide how wide the wrong-direction zone is, set the width from that, and record the source in `EVIDENCE.md`.
   - **Sonnet:** change the width, update the L1 text, and recheck the test trips. Expect "Keep light low" at about 05:30–08:30 on A1's prep days, about 19:30–21:30 before trip B, and part of the Tokyo layover on trip B.
3. [x] **Optional rest before landing.** When main sleep on a flight ends more than about 2 h before the descent starts (landing − 45 min), add an optional rest (20–90 min) in the last ~1.5 h before the descent. On A1, sleep ends ~02:00 London and the flight lands 05:55, so this should give a rest at about 03:30–05:10 London. It supports rest when the user has slept early on the plane and isn't yet on destination time. Add a rule (or extend Z5), plus tests.
4. [x] **Remove the "I rarely sleep on afternoon or daytime flights" setting.** Sleeping on local night in a bed is how the app works, not a preference.
   - Remove `Preferences.rarelySleepsOnDaytimeFlights` and its toggle in `SetupViews.swift`, and the `!prefs.rarelySleepsOnDaytimeFlights` branch in `travelSleeps()`. Keep the "on" behaviour.
   - Saved preferences that still contain the key must still decode.
   - Rewrite rule Z2's text so it no longer says "because you rarely sleep…".
5. [x] Recheck the four test trips in the simulator (A1 and B checked in the simulator; A2 and A3–4 are unchanged by these rules and covered by the engine tests). Note the changes in `docs/TEST-TRIPS.md`.

## Phase 2 — UI clean-up → v0.3.2 · Sonnet

Branch `feature/ui-cleanup`. No rule changes. This can run alongside Phase 1.

- [x] Onboarding still shows the old plain "Rhythmic" title and moon icon; use `Wordmark` and the R° mark.
- [x] Trip A3 shows "Sleep at 02:20" under both Sat 12 and Sun 13 with no time zone named. Show which clock it means. (Now "Sleep at 02:20 Singapore time".)
- [x] Trip A2 Wed 9: the coffee window ends ~16:30 London and "No caffeine" starts ~19:00 London, with nothing in between. Find out why first. If it's a planner bug, not a display one, report back before changing rules.
  - **Finding (not a bug, no change made):** rule K2 removes "Caffeine OK" from 1 h before an optional nap until the nap ends. The nap (17:40–20:40 London) sits before the 21:00 cutoff, so nothing shows from 16:40 to 21:00. The gap is the hour before the nap plus the nap. Whether to show "No caffeine" there is a rules-output decision for the user.
- [x] **Remove "home time zone".** Planning already follows the departure airport's zone (`Planner` uses `trip.originZoneID`).
  - `SetupViews.swift`: the "Home time zone" picker (`Preferences.homeZoneID`) and the "Show home time in details" toggle (`showHomeTime`).
  - `PlanView.swift`: the "Home" rows in the block and flight detail sheets.
  - `Planner.makePlan`'s short-stay check matches a "return trip" by origin and destination. Keep that working without a home zone.
  - Drop `homeZoneID` from `Preferences`. Saved preferences must still decode.
- [ ] Note any other UI bugs found on the phone here.

## Quieter reminders → v0.3.4 · Sonnet · done 2026-12-09

Branch `feature/quieter-reminders`. No rule changes. After phone testing, reminders were too noisy:
- [x] Removed the "Time to sleep" (lights out) reminder and the wake-up reminder ("Time to start your day").
- [x] Every main sleep gets one heads-up 30 min ahead, on flights too ("Time to wind down", with the sleep length, no clock time).
- [x] Light reminders no longer say "Window open"; they say "Aim for 30–60 min, any time until 23:00".
- [ ] Not changed: whether a bright-light reminder an hour before bed is right on that trip. Check the plan if it recurs.

## Phase 2B — Plan screen polish → v0.3.5 · Sonnet · done 2026-12-09

Branch `feature/plan-polish`. Item 1 shipped separately as v0.3.3 and the reminder clean-up as v0.3.4, so this phase is now v0.3.5. Added 2026-11-30 from the user's phone testing. Do it **after Phase 2**, because both change `PlanView.swift` (Phase 2 removes the "Home" row from the pop-up, and this phase rewrites the pop-up).

**Defaults marked *(default)* weren't confirmed by the user. Ask them before building.**

1. [x] **Merge back-to-back slots of the same kind.** *Done early as its own fix, v0.3.3 (rules-2026.12.3), after phone testing showed it on A2.* Two or three "Light helpful", "Seek light" or "Keep light low" slots in a row should show as one slot. Example: test trip 4, SIN → NRT → HNL on Wed 10 Feb.
   - Why it happens: `Planner` cuts light spans at every takeoff and landing (`splitAtFlights`), and cuts light spans again at sunrise and sunset (`Solar.splitByDaylight` in `lightBlocks`). "Get daylight" and "Bright light" are both `.prioritizeLight`, so they should join too.
   - Fix it in the engine, not just on screen. Then the timeline, the NOW card and reminders all agree, and you get one reminder, not one per piece. After the blocks are built, join neighbouring blocks of the same `kind` whose times touch.
   - A joined block needs one short note that covers every case. For example: "Get as much light as you can: outside if it's light, bright indoor light if it's dark, the window shade and reading light on a plane. A phone screen isn't enough."
   - Different kinds stay separate (for example "Seek light" next to "Light helpful").
   - This changes the plan output, so bump `RuleBook.version`. Engine tests: no two touching blocks of the same kind, across several sleep profiles.
2. [x] **Short, half-screen pop-up when a slot is tapped** (`BlockDetail` in `PlanView.swift`).
   - Use `.presentationDetents([.medium])`.
   - Show the title and what to do (`block.detail`). *(default)* Keep the "aim for 30–60 min any time in this window" line.
   - Remove the Time section (local time, length, home time) and the whole "Why?" section (basis, evidence, assumptions, sources, reviewed date). The app should just work. Sources are for development only and stay in `RuleBook` and `docs/EVIDENCE.md`.
   - *(default)* The "All rules" list on the "How this plan works" screen (`AboutPlan`) shows only in debug builds (`#if DEBUG`), so the user can still check which rule made a slot. Remove the line "Tap any block for exact times and why" there.
3. [x] **Keep the header fixed while scrolling.** The "Rhythmic" header, the trip title and the date selector stay at the top. The NOW card and the timeline scroll under them. Move those three views out of the `ScrollView` (or use a pinned section header), with a solid background so text doesn't show through. Check that "scroll to now" and the next-day button still land correctly below the fixed header.
4. [x] **Swipe left or right to change days.** A swipe on the timeline area moves to the next or previous day, and the date selector follows. Swiping the date strip itself still scrolls the strip. A swipe must not trigger a tap on a slot, and up-and-down scrolling must still work. Stop at the first and last day.
5. [x] **NOW card wording** (`CurrentActionCard`). It already updates every minute. It shows the current slot ("Get daylight", "Sleep", "Keep light low"…), its end time and "Up next". It also shows "Plan starts…", "In flight", and "Plan complete". It always uses the real current time, not the day being viewed.
   - *(default)* Change the empty state "Nothing scheduled · Follow local time" so it leads with what's next. For example: title "Free time", subtitle "Seek light in 2 h 10 min".
   - Once item 1 is done, "Until 14:30" covers the whole joined slot.
6. [x] Check in the simulator on all four test trips, especially trip 4 (Wed 10 Feb), and note the results in `docs/TEST-TRIPS.md`.

## Phase 3 — Back-to-back trips → v0.4.0 · Opus design, Sonnet build, Opus review · ✅ done 2026-12-09

Branch `feature/back-to-back`. This is the biggest gap the comparison found.

Today, each trip is planned as if the user starts fully adjusted. On trip A, A1 and A2 overlap on Mon 7 and Tue 8 Dec and give different advice for the same nights (bed 21:00 vs 22:30). If the estimate is carried through trip A, the user arrives home about 13 h out of step, not 8.

Goals:
- [x] Carry the estimated body-clock offset from one trip into the next. The next trip starts from where the last one left the body clock, not from usual sleep.
- [x] Choose how far to adjust with the whole chain in view. If the next trip goes back the other way or comes soon, adjust only partly for the current stop, or not at all. CDC: under 2 days, stay on home time. This replaces the "short stay" refusal, which the user hits on many regional trips.
- [x] One plan's advice per day where trips overlap. The earlier plan ends where the next begins, and the next trip's prep days follow on from the earlier plan's nights.
- [x] Keep the plan limits: at most 2 days before the first flight and 2 days after the last arrival.
- [x] Tests built on trip A and a real chain (SIN → ADD → EBB → ADD → WDH → SIN).
- [x] The body-clock model stays as it is: fixed average rates (1 h a day east, 1.5 h a day west), with light windows placed around that estimate. It doesn't predict adjustment from the light the user gets.

**How to run it:** an Opus session plans it in plan mode and writes the design into `docs/` for the user to approve. Sonnet builds it from that design, and Opus reviews the pull request.

**Spec ready (2026-12-09):** `docs/specs/PHASE-3-BACK-TO-BACK.md`. Opus and the user made every decision, and the evidence is checked. A Sonnet session builds from the spec, not from the goals above. Decisions:
- separate plans that hand off: the earlier plan ends where the next begins, and both are cut from one joint calculation;
- stops of 2 days or more adjust all the way to local time, and whatever isn't done carries into the next trip (no partial hold-back);
- stops under 2 days don't try to move the body clock, but stay practical: sleep on local night within the usual limits, caffeine times protect that night, light advice is optional only;
- test trips: the LA legs of trip A (A2, A3–4) leave the app's test set (engine tests keep them); added are the user's real QR trip SIN ⇄ EBB on its real dates (10–14 Dec 2026) and a made-up SIN → ADD → EBB → ADD → WDH → ADD → SIN chain;
- trips aren't linked when the next one leaves from somewhere the last one didn't land (a flight is missing, so the body clock is unknown).

### After Phase 3 · done 2026-12-09

- **v0.4.1 (PR #17, rules-2026.12.5): review fixes and TripIt refresh.** From the Opus review of PR #16:
  - [x] A hand-off that falls during a ground sleep moves to the end of that sleep, so a night is never cut in two.
  - [x] A night landing just before the next trip's preparation keeps its arrival sleep; no ground sleep starts before landing.
  - [x] Trips that overlap (e.g. a rebooking whose old booking is still listed) aren't linked, so each is planned on its own instead of the whole chain being refused.
  - [x] Reminders cover the selected plan and the plans that carry on from it. On return to the foreground after a hand-off, the app moves on to the next plan by itself.
  - [x] Google Calendar refresh keeps past flights it can no longer see (90 days), so a chain's earlier trips don't drop out.
  - [x] The TripIt feed refreshes on launch and each return to the foreground, at most once every 5 minutes.
  - [ ] Not done (small, from the same review): the Trips list recalculates chains for every row; the "carries on from" line shows twice in the plan details; a chained plan with nothing left to shift says "The time difference is small" even when it isn't.
- **v0.4.2 (PR #18): Plan pop-ups.**
  - [x] A sideways swipe across a slot only changes the day; it no longer opens the slot's pop-up.
  - [x] A tap while a pop-up is still closing waits until it has closed, so the next pop-up no longer shows full screen.
  - [ ] **User:** confirm both on the iPhone (the full-screen case couldn't be reproduced in the simulator).

## Phase 4 — Live trip + reminders → v0.5.0 · Sonnet · built 2026-12-09 (awaiting phone test)

Branch `feature/live-trip`. No rule changes (`RuleBook.version` unchanged). This comes after Phase 3, because "which trip is live" depends on how chained trips are planned.

- [x] Choose the **live** trip automatically (`LiveTrip.choose` in `RhythmicCore`): the plan whose horizon covers now (if two do, the trip that departs first), otherwise the next upcoming plan. Only trips that need a shift count, plus trips inside a chain. Cancelled or unplannable trips are skipped.
- [x] The plan on screen follows the live trip whenever it changes (including at a hand-off). The user can still open another trip from Trips; it stays open until the live trip changes. "Stop plan" is gone, because the live trip comes back on its own; the bell turns reminders off.
- [x] The NOW card follows the live trip, not the trip the user last tapped. When another trip is open below it, the card says "NOW · <route>" and has an "Open this plan" button. Trips marks the live trip "Live · plan active".
- [x] Reminders are queued for the live trip and the plans that carry on from it (`LiveTrip.following`), and queued again whenever the live trip or the plan changes, on launch and on each return to the foreground. While the app is open, the live trip is re-chosen as soon as the live plan ends or the next one starts.
- [x] After a Phase 3 hand-off, reminders and the NOW card move on to the next trip's plan by themselves.
- [x] Tests for choosing the live trip and for which reminders get scheduled, in `RhythmicCore` (`LiveTripTests`), because the app target has no test target. They include three sleep profiles. The iOS scheduling itself (`NotificationScheduler`) is still untested.
- [ ] **User:** test notifications on the iPhone (permission flow, delivery while locked, rescheduling after the plan regenerates, the live trip moving on at a hand-off).

## Phase 5 — Optional melatonin → v0.6.0 · Opus evidence + spec, Sonnet build

Branch `feature/melatonin`. This comes after Phase 3, because melatonin timing has to follow chained trips.

It's opt-in and off by default: "I use melatonin". It adds timing advice only. The body-clock model keeps its fixed rates, because the app can't know whether a dose was taken.

**Opus**, from the sources themselves, before any spec (done 2026-12-09):
- [x] Phase-shifting use: the low dose (0.5 mg) and its timing, from the melatonin response curves (Burgess 2008, 2010; Revell 2006; Revell & Eastman 2005; Eastman & Burgess 2009; Lewy 1998 abstract only). Corrections to this plan:
  - the 50 min/day is Revell 2006 Table 1 and Revell & Eastman 2005 **Fig. 3**, not Fig. 1;
  - with light alone it's 34 min/day (placebo) or about 30 (no pill);
  - Burgess 2010 is PMC2928909, not PMC2928905.
- [x] Delays: the researchers leave melatonin out of westward plans (no evidence it adds to evening light; higher doses sedate). **User's choice:** a bedtime dose on westward nights too, as a sleep aid. By the curves it never pushes the clock the wrong way.
- [x] Sleep-promoting use at local bedtime:
  - Cochrane (0.5–5 mg near destination bedtime; less benefit westward);
  - CDC 2026 (0.5–1 mg often enough, not above 5 mg);
  - AASM 2007 (Standard);
  - Chan 2021 meta-analysis (benefit both ways, high risk of bias).
- [x] Safety: NCCIH, NHS, MedlinePlus (no driving for 4–5 h), Erland 2017 and Cohen 2023 (labels often wrong).
- [x] Legal status: left out of the app (the user's decision). The cautions are general.
- [x] `EVIDENCE.md`'s "Explicitly deferred" section and the source-check section: applied in the build.

**Spec ready (2026-12-09):** `docs/specs/PHASE-5-MELATONIN.md`. Opus and the user made every decision, and the evidence is checked. A Sonnet session builds from the spec. Decisions:
- one dose 30 min before bed (at sleep start on a night landing) on the nights in a bed after you land, while the body clock is still adjusting, **in both directions**;
- no doses before the trip (except the afternoon test dose below), on flights, at stops under 2 days, or once the estimate reaches local time;
- wording "a low dose: 0.5–1 mg is usually enough; don't take more than 5 mg";
- cautions shown when the setting is turned on;
- an **"Afternoon dose (test)"** setting (rule M3, the user wants to try it): on days the clock is moving earlier (after flying east, and eastward preparation days), one 0.5 mg dose about 4.5 h before the body clock's bedtime instead of the bedtime dose; never before midday; the user decides after testing whether to keep it;
- nothing in the app about where melatonin is sold or prescription rules.

**Sonnet** (from the spec):
- [x] the preference (decodes old saved data);
- [x] a `.melatonin` block kind, shown as a pill marker in the side lane;
- [x] reminders (pairs with Phase 4);
- [x] the afternoon test dose (M3);
- [x] tests;
- [x] rules version `rules-2026.12.6`.

**Done (2026-12-09): v0.6.0, PR #21, rules-2026.12.7.** Also in that PR, after review:
- the You screen warns about unsaved changes;
- a plan ends 2 days after its own landing, even when a later trip is linked; the days in between have no plan (rule S3, rules-2026.12.7);
- in those days, the ended plan's note gives advice for its own direction, and the Now card says "Between plans" with that advice and when the next plan starts. Not yet seen on screen (the test gaps are in 2027).

---

## Phase 6 — Light you can act on, and targets you can reach → v0.7.0 · Opus spec, Sonnet build

Branch `feature/reachable-targets`. One rules version, `rules-2026.12.8`, covers both items. They come from the first field check of a Rhythmic plan against a real flown trip: **read "Real trip C — flown 10–17 Dec 2026" in `docs/TEST-TRIPS.md` before starting.** One traveller, one trip, so these are judgement calls on a single diary, not findings.

**Status (2026-12-25): 6.1 built in v0.7.0-beta.1 (rules-2026.12.8), not yet checked in the simulator. 6.2 is open: the phase isn't done.** 6.2 as specified (cap = C2 rate × elapsed time at the stop) was built and compared on chains A, C and D across the seven sleep profiles: it added a warning and changed no block, dose or residual, so it was not shipped. The cap only applies when the old ramp already ran past the departure, so the light windows already ran to the end. On trip C with 22:00–05:00 it doesn't apply at all (4.0 h needed, 4.1 h available). It needs a new decision.

### 6.1 — Light advice for the hours you're awake when you shouldn't be

The reduce-light window (L1) is resolved with `sleep > circadian reduce`, so a window that falls inside planned sleep is never shown. On a westward stop that window is almost entirely inside the night, which is exactly when a westward traveller is awake. On trip C it was 23:30–05:30 and 01:00–07:00 EAT; the traveller woke inside it on both nights and put the lights on at 04:00, which advances the clock and works against the stop.

- [x] Keep the overlap resolution as it is for the timeline — don't start drawing reduce blocks across the sleep lane — but make the window reachable. Recommended: a line on the sleep block's own detail naming the time ("If you wake before 05:30, keep the lights off and stay in bed; light before then pulls your body clock the wrong way"). **Open choice for the Opus session:** that, or a visible light-lane block under the sleep block. The user has previously chosen less clutter over more blocks (Phase 2B), so the sleep-block line is the safer default.
- [x] The same line belongs on the Now card while that sleep block is current, since that is what a traveller awake at 03:00 actually looks at.
- [x] Say it in both directions. Eastward the mirrored window sits in the late evening, where it matters for anyone who stays up.
- [x] No new evidence needed: `EVIDENCE.md` already carries Khalsa 2003 and Revell & Eastman 2005 for light after the low point advancing the clock. Don't add claims beyond those.

### 6.2 — Don't claim an adjustment the stop isn't long enough for

S3 aims every stop of 2 days or more at full local time, and the estimate runs at the C2 rates until it gets there. On trip C that had the traveller fully adjusted to Entebbe by Sun 13 at 15:55, 1 h 35 min before the flight home, and the light windows switched off at that point. The diary says he had moved roughly 0.5–1 h in two days.

- [ ] Cap a stop's target at what the nights at that stop can deliver under the C2 rates, instead of always aiming at full local time. The estimate then arrives at the target as the traveller leaves, so **the light windows run for the whole stop** and the switch-off stops firing early.
- [ ] The residual carried into the next trip gets larger and more honest. Check what that does to the end-of-plan warning wording, which currently reports the residual as a number.
- [ ] **This is not partial hold-back.** The user rejected that on 2026-12-09 and confirmed it again on 2026-12-17: he needs to work at the destination, and staying near home time on a westward stop is what produces the 02:00 starts. The target is still "as adjusted as possible" — the change is that the plan stops claiming it got there when the days don't allow it.
- [ ] Decide what counts as the nights available at a stop (nights in a bed? hours between landing and the next departure?) and write the choice into the rule's assumptions.

#### Why the cap wasn't shipped, and the decision it needs (2026-12-25)

The cap was specified (elapsed time × the C2 rate), built, and measured against chains A, C and D
across the seven sleep profiles with melatonin off and on. **It changed no block, no dose and no
residual** — only a warning line. That isn't an implementation problem; the idea can't work, for a
reason that is checkable in the code:

- The cap only bites when the stop is too short to reach local time. In exactly that case today's
  ramp hasn't reached its target by the departure either, and a ramp clamps at its target, so the
  estimate's value at every instant of the stop is identical with or without the cap.
- The "switch light off" marker is placed at the settle moment, and a marker that falls after the
  next departure is already discarded (`Track.init`'s `removeAll` of `isSettle` pieces). So the light
  windows **already** run to the end of a stop that is too short. The early switch-off the field check
  saw is the opposite case: the stop was *long enough* (4.0 h needed, 4.1 h available at 1.5 h/day),
  so the estimate genuinely arrived, 1 h 35 min early.

So the thing trip C exposed is not an unreachable target. It is that **the C2 delay rate of 1.5 h/day
is faster than what happened** (the diary suggests 0.5–1 h in two days against a modelled 3 h). No cap
expressed in C2 rates can say that; the rate is the thing that is wrong. Three ways forward:

1. **Drop 6.2** and leave the rate alone until there are more flown trips or the specialist review on
   the release list has happened. One traveller, no body-clock measurement, is not enough to move a
   rate taken from CDC population averages. *(Safest, and the plan doc's own standard of evidence.)*
2. **Stop switching light advice off on the strength of the estimate alone.** Keep giving
   correctly-directed light for a margin (say one further day) after the estimate reaches local time,
   capped at the departure. This is not aiming lower — it does not hold the traveller back — it stops
   the plan acting as if an average estimate were a measurement. It would have kept trip C's light
   windows running to the flight home. Costs one parameter, applies in both directions and to every
   sleep profile. *(Delivers what the plan doc actually asked for: "the light windows run for the whole
   stop and the switch-off stops firing early".)*
3. **Slow the delay rate** (e.g. 1.5 → 1.0 h/day westward). Honest about trip C, but it is a change to
   a source-supported clinical number on the strength of one diary, and it would shift every westward
   plan the app has ever produced. *(Needs evidence, not a field note.)*

Option 2 is the recommendation. Option 1 is the fallback. Option 3 shouldn't be done without review.

### Both items

- [x] Bump `RuleBook.version` to `rules-2026.12.8` and keep `RuleBook.all` and `docs/EVIDENCE.md` in step.
- [x] Run the engine across several usual-sleep profiles, not just 22:00–05:00, and show the user a table. A fix that only suits his own sleep pattern is not a fix (see Phase 1 and the golden profiles).
- [x] Golden tests (no re-record needed; no block changed) and results recorded in `docs/TEST-TRIPS.md`.

## Phase 6B — The short night the plan already knows about → v0.7.1 · Sonnet · ✅ done 2026-12-25

Branch `feature/short-night`. Rules version `rules-2026.12.9`. Small, and it follows Phase 6.

**Status:** built in v0.7.1-beta.1, not yet checked in the simulator. Spec: `docs/specs/PHASE-6B-SHORT-NIGHT.md`. Four points in it changed during the build: a night counts as short at 10% of usual sleep or 45 min, whichever is larger (not a flat 1 h); "Caffeine OK" also ends 1 h before the new windows (K2); the sleepiness line goes on the first 2 evenings that have an evening light block (no date cut-off); and the tests check properties across profiles rather than named days. Results are in `docs/TEST-TRIPS.md`.

- [x] N1 only offers a nap window after a long awake span, so trip C got nothing on the two days after its shortest nights. Offer the window on the day after a night the plan itself has scheduled short — an arrival night below the traveller's usual length is knowable before departure. Keep it optional and unnotified, as N1 is now.
- [x] Add a line to the first evenings of a westward stop saying why the evening light block is there: sleepiness around the body clock's night is expected, and the block is what holds it off. The traveller dozed off at about 21:00 on three separate evenings with no warning in the plan.
- [x] Not in scope: anything about habitual evening dozing as a sleep pattern. The user decided on 2026-12-17 to leave that out — don't add a preference or a toggle for it.

## Phase 7 — Light windows that fit a working day → v0.8.0 · Opus spec, Sonnet build · ✅ done 2026-12-25

Branch `feature/working-day-light`. Rules version `rules-2026.12.10`. The traveller couldn't follow "Get daylight 07:00–11:15" because he was in an office, which is the one failure he raised himself.

**Status:** built in v0.8.0-beta.1 on the Linux engine, not yet checked in the simulator. Spec: `docs/specs/PHASE-7-WORKING-DAY-LIGHT.md`. Results are in `docs/TEST-TRIPS.md`. **Correction to this plan:** the guess below ("for an advance that is the start of the window") was checked against the response curves already recorded in `docs/EVIDENCE.md` and is wrong. The advance region peaks about 2 h (Revell & Eastman 2005) to 4 h (Khalsa 2003) after the low point, so the slice starts 2 h after it; delaying, it starts 3 h before it.

- [x] Name the best 30–60 min inside a priority window rather than handing over the whole span. ~~For an advance that is the start of the window; confirm from the response curves before fixing it.~~ Checked: not the start. Advancing, the slice is [Tmin + 2 h, Tmin + 3 h); delaying, [Tmin − 3 h, Tmin − 2 h). It is named in the block's note (`extraNote`), not `detail`, so the golden snapshot is not re-recorded.
- [x] Give an indoor fallback for people who can't get outside in the window at all, and be honest that it is weaker than daylight (L2 already says a screen isn't equivalent). On ground blocks only.
- [x] **Decision:** wording only. No new preference, so `Preferences` is unchanged and nothing new has to decode (the user, 2026-12-25).
- [x] The rules version bumps, because the plan's output text changes.

---

## Phase 8 — Naps your body clock asks for → v0.8.1 · Opus spec and build · ✅ done 2026-12-26

Branch `feature/body-clock-nap`. Rules version `rules-2026.12.11`. Two changes to N1, asked for by the user and measured before either was built. Spec: `docs/specs/PHASE-8-BODY-CLOCK-NAP.md`. Results in `docs/TEST-TRIPS.md`.

**Status:** built on the Linux engine, 176 tests pass, **not yet checked in the simulator**. The golden snapshot was not re-recorded.

- [x] Short-night fraction 10% → 30% of usual sleep. Measured at 10 / 20 / 30% across the seven profiles on trips C and D first. The user's hypothesis was right and then some: the Entebbe arrival night is 6 h 05 of a usual 7 h, a **13%** deficit, so it drops at 20% as well as at 30%.
- [x] A third trigger on the body clock: the day after a night whose sleep the plan starts later than **halfway through the estimated body night**, or schedules not at all. Fires on Fri 11 Dec for all seven profiles, so it covers the arrival night the 30% raise drops — and for a better reason, since that night is near-normal in length but ends when the body clock reads about 05:55.
- [x] **Decisions (the user, 2026-12-26):** 30% together with the new trigger, and the midpoint definition. Two alternatives were measured and rejected: literal body-clock midnight (fires on ordinary nights for a late-bedtime sleeper) and the C1 low point (never fires for the 00:30–08:00 profile).
- [x] Both thresholds are declared in `EVIDENCE.md` as product choices with no source behind them.

**Open question for the simulator, not a defect.** On chain A — three long-hauls in 13 days — a window now appears on 9 to 11 days. That density is inherent to the chain, not to the threshold: moving the trigger later than the midpoint only takes it to 8–10 while costing trip C a day. If it reads as noise, `napBodyMidpointFraction` is a one-parameter change.

---

## Later (after Phase 4, any order) · Sonnet

### Before any public release
- [ ] Remove the test trips (`App/Rhythmic/Services/TestTrips.swift` and the Testing section in `SetupViews.swift`) and `docs/TEST-TRIPS.md`.
- [ ] Check that no tracked file or doc mentions other apps used for comparison.
- [ ] Decide whether to keep the "Afternoon dose (test)" melatonin setting (M3) after testing it; if not, remove the setting and M3.
- [ ] Review the melatonin evidence: the "Evidence checked" section of `docs/specs/PHASE-5-MELATONIN.md` and the "Source check (2026-12-09, melatonin)" section of `docs/EVIDENCE.md`. Confirm the claims are ones you want to stand behind.
  - Add to that review: M1's westward nights. The user took a dose on every night of trip C, including the Entebbe nights, and the 02:00–03:00 wakings continued (see `docs/TEST-TRIPS.md`). One traveller, so it proves nothing, but it fits Cochrane's smaller westward benefit, and the rule's own text ("After flying west it mainly helps you sleep") claims more than Cochrane supports. Decide whether to keep westward doses, soften the wording, or both. Keeping them was the user's choice on 2026-11-30, not a reading of the sources.
- [ ] Specialist review of the "Proposed default" rules (see `EVIDENCE.md`). Include two points from the Phase 1 source check:
  - Khalsa 2003: the melatonin midpoint was about 4 h before waking, and the paper puts the low point (CBTmin) about 2 h after that midpoint, so about 2 h before waking. Eastman & Burgess 2009 give 3 to 4.5 h before waking. Rule C1 uses 3 h, inside the range the sources give.
  - The light switch-over may sit a little after the low point (Eastman & Burgess 2009; St Hilaire 2012; Revell & Eastman 2005 Fig. 1), so eastward "seek light" starting right at it may be slightly early.
  - The sources disagree a little on where the low point sits (about 2 to 4.5 h before waking), and the switch-over may be a little after it. Ask the reviewer whether C1's 3 h and anchoring light at the low point are right.

### Import and parsing
- [ ] **Overlapping bookings**: TR 442 (SIN → KUL) and FY 3129 (XSP → SZB) on 10 Jan 2027 overlap and land in "Needs your review". Likely a changed or duplicate TripIt booking; detect superseded bookings and keep the newer one. (Since v0.4.1 overlapping trips are at least no longer linked into one chain.)
- [ ] **Google Calendar**: end-to-end test. It needs an OAuth client ID and shows "Not set up" today, so real Google import hasn't been tested.
- [ ] Background refresh of TripIt / Google so trips and reminders stay current without opening the app. (Done in part, 2026-12-09: the TripIt feed now refreshes each time the app opens, at most once every 5 minutes. Refreshing in the background, without opening the app, is still to do.)

### Planning
- [ ] **Missed sleep**: the plan doesn't adapt if a sleep block is skipped.
- [ ] Optional setting: how long before a flight you leave for the airport (now fixed at 3 h).
- [ ] Check a real date-line trip on the phone (only covered by tests and the demo trip so far).

### Nice to have
- [ ] Lock-screen widget / Live Activity for the Now · Up next card (pairs with Phase 4).
- [ ] TestFlight (needs the $99 developer account) to end the 7-day reinstall.
- [ ] Git-ignored `Signing.local.xcconfig` for Team ID and bundle ID, so nobody has to edit `project.pbxproj` to build to a phone.

---

## Done

### Every day ends with sleep (v0.2.0)
- [x] Days stay midnight to midnight; a "Sleep at 00:45" line shows when sleep starts after midnight.
- [x] The date line stays inside the travel day, with a dashed crossing marker and no date shown twice.

### Rest first (v0.3.0, rules-2026.11.3)
- [x] Sleep stays on local night, at most 2 h from usual bedtime, inside 21:00 / 04:00 guardrails.
- [x] Night landing → sleep about an hour after landing, with a sleep-in up to 2 h.
- [x] No main sleep on a flight when a night in a bed follows within 8 h; an optional rest instead.
- [x] Pre-trip shift capped at 1 h total.
- [x] Light advice stops in the hour before bed; light blocks split at takeoff and landing.
- [x] Flying west overnight: awake with light until about the body-clock low point, then sleep on the plane.
- [x] Test trips use real flights; results recorded in `docs/TEST-TRIPS.md`.
- [x] Compared the test trips with another jet-lag app (notes kept locally, not in git).
