# Test trips — real flights

These are the trips behind **You → Testing → Add test trips** (debug builds only).
They're real scheduled flights, checked on Google Flights on 29 Nov 2026, so you can key the same trips into other jet-lag apps and compare the advice.
Times are local at each airport. Home is Singapore. Schedules can change; if another app can't find a flight, enter it by hand with these times.

Code that defines them: `App/Rhythmic/Services/TestTrips.swift`. Keep the two in step.

## Trip A — London (December 2026)

| # | Date | Flight | From | Depart | To | Arrive | What it tests |
|---|---|---|---|---|---|---|---|
| 1 | Sat 5 Dec | **SQ 322** | Singapore (SIN) | 23:25 | London Heathrow (LHR) | 05:55 Sun 6 Dec | Overnight flight west; sleep starting on the plane |

Stays: 3 nights in London.

A2 (BA 283 LHR → LAX, Wed 9 Dec) and A3–4 (SQ 11 LAX → NRT → SIN, Sat 12 Dec) were **removed from the app's test set on 2026-12-09** so they don't collide with trip C. The engine tests still use them (chain A: SIN → LHR → LAX → SIN).

## Trip C — Entebbe and back (December 2026, the user's real booking)

| # | Date | Flight | From | Depart | To | Arrive | What it tests |
|---|---|---|---|---|---|---|---|
| 2 | Thu 10 Dec | **QR 943** | Singapore (SIN) | 10:15 | Doha (DOH) | 13:20 Thu 10 Dec | Connection |
| 3 | Thu 10 Dec | **QR 1391** | Doha (DOH) | 18:30 | Entebbe (EBB) | 23:55 Thu 10 Dec | Back-to-back trips: stop of 2.7 days |
| 4 | Sun 13 Dec | **QR 1384** | Entebbe (EBB) | 17:30 | Doha (DOH) | 22:35 Sun 13 Dec | Return carries on from the first plan |
| 5 | Mon 14 Dec | **QR 948** | Doha (DOH) | 02:20 | Singapore (SIN) | 14:55 Mon 14 Dec | Landing home |

The Trips list hides a trip 24 h after it lands, so C disappears from the app after 15 Dec. After that, check it in the engine tests only.

## Trip D — Africa chain (January 2027, made up)

Plausible times, **not a real booking**, so no flight numbers.

| # | Date | From | Depart | To | Arrive | What it tests |
|---|---|---|---|---|---|---|
| 6–7 | Thu 7 Jan | SIN → ADD → EBB | 00:45 | | 10:35 | First trip (connection in Addis Ababa) |
| 8 | Mon 11 Jan | EBB → ADD | 15:20 | | 17:30 | Estimate has settled in Entebbe; nothing to shift |
| 9 | Thu 14 Jan | ADD → WDH | 09:00 | | 13:10 | 1 h change; no light windows |
| 10–11 | Sun 17 Jan | WDH → ADD → SIN | 14:00 | | 15:30 Mon 18 Jan | Preparation in Windhoek, then home |

## Trip B — Honolulu via Tokyo (February 2027)

| # | Date | Flight | From | Depart | To | Arrive | What it tests |
|---|---|---|---|---|---|---|---|
| 12 | Wed 10 Feb | **JL 712** | Singapore (SIN) | 08:15 | Tokyo Narita (NRT) | 16:00 Wed 10 Feb | Daytime flight east |
| 13 | Wed 10 Feb | **JL 786** | Tokyo Narita (NRT) | 21:20 | Honolulu (HNL) | 09:15 Wed 10 Feb | Crossing the date line east (lands "before" it left); one long Wed 10 |

No return flight is set for Trip B.

## Quick copy list

```
SQ 322  5 Dec 2026  SIN–LHR
QR 943 10 Dec 2026  SIN–DOH
QR 1391 10 Dec 2026 DOH–EBB
QR 1384 13 Dec 2026 EBB–DOH
QR 948 14 Dec 2026  DOH–SIN
JL 712 10 Feb 2027  SIN–NRT
JL 786 10 Feb 2027  NRT–HNL
```

## Comparing apps

Use the same usual sleep times in every app (Rhythmic: You → Sleep). For each trip, note:

- When each app says to sleep on travel day and the first two nights there
- Light: when to seek it, when to avoid it
- Whether it shifts you before you leave, and by how much
- How many days it expects adjustment to take

| Trip | Rhythmic | Other apps | Notes |
|---|---|---|---|
| A1 SIN→LHR | Pre-shift 1 h; Keep light low 05:00–08:00, 05:30–08:30, 06:00–09:00 SGT on prep days; plane sleep 02:00–08:00 SGT, then Keep light low 08:00–09:00, with an optional rest 03:40–05:10 London before landing; bed 21:00 London nights 1–2; ends with ~2.9 h lag | Kept in local notes, not in the repo |  |
| A2 LHR→LAX | Own plan from usual sleep, +1 h pre-shift; bed 21:00–21:30 in LA; ends ~3.3 h lag (rules up to 2026.12.3, planned alone). Removed from the app's test set; engine tests only | Kept in local notes, not in the repo | A1 and A2 overlapped with different advice in Rhythmic before 2026.12.4 |
| A3–4 LAX→SIN | (rules up to 2026.12.3, planned alone; removed from the app's test set, engine tests only) Own plan from usual sleep; sleep 02:30–07:00 on landing; bed 21:00 Mon/Tue; ends ~2.6 h lag | Kept in local notes, not in the repo | Rhythmic gives only optional rests on the flights |
| B SIN→HNL | Pre-shift 1 h earlier; Keep light low 19:30–21:30 and 19:00–21:00 SGT before departure, and 20:00 JST to takeoff on the Tokyo layover, continuing on JL 786; bed 00:00 on arrival night, then 23:30, 22:30; ends ~2.4 h lag | Kept in local notes, not in the repo | Another app adds layover advice; Rhythmic none |

rules-2026.12.1: Keep light low 6 h; rest before landing on A1. Checked in the engine tests and in the iPhone 17 Pro Max simulator (A1 prep days, A1 rest and its "Why?" sheet, B Mon 8 evening, You screen without the flight-sleep toggle).

rules-2026.12.2: westward plane sleep starts 1 h before the estimated low point and ends by 2 h after the estimated body-clock wake, both from the traveller's own usual sleep. A1 plane sleep 02:00–08:00 SGT (was 03:00–10:00), with a wind-down 01:00–02:00 on the flight (L3 now applies before flight sleep too). Checked in the engine tests for six different usual sleep times and in the iPhone 17 Pro Max simulator (A1 Sun 6, the sleep and wind-down sheets).

rules-2026.12.3: touching light blocks of the same kind are joined into one slot (cut points at takeoff, landing, sunrise and sunset no longer show). A2 Thu 10 Dec now has one "Light helpful", one "Prioritize light" and one "Keep light low". Checked in the engine tests (all test trips and four sleep profiles) and in the iPhone 17 Pro Max simulator (A2 Thu 10).

Plan screen polish (v0.3.5, no rule change): one-third-screen tap pop-up with the standard translucent sheet background and bold text (title, what to do, the suggested minutes; no Time or "Why?"), fixed header with the day strip, swipe left or right to change day, NOW card "Free time" lead-in. Checked in the iPhone 17 Pro Max simulator on A2 (Wed 9 and Thu 10) and trip 4 (Wed 10 Feb): the header stays put while the timeline scrolls, a swipe moves a day and returns to the top, the pop-up opens at half height. Not seen on screen: the "Free time" card (needs a gap in the plan at the real time of day) and the debug-only "All rules" list.

## rules-2026.12.4 — back-to-back trips (v0.4.0)

Engine results (chain tests, usual sleep 22:00–05:00, gentle). They are model estimates, not predictions.

| Chain | Result |
|---|---|
| A (A1 + A2 + A3) | One chain. Slices: A1 Thu 3 → Mon 7 00:00 London; A2 → Thu 10 00:00 LA; A3 → Thu 17 00:00 SGT. Estimate 2.2 h ahead of London when leaving LHR, 5.8 h ahead of LA when leaving LAX. A3: later, 13.8 h to go on landing (≥ 10 h warning), ≈ 9.4 h left at the end. Only A2 advises on Mon 7 and Tue 8. Under the model, getting home from a westward lap of the world in 9 days means moving later for over a week; it is an estimate to check against real trips such as C, not a prediction. |
| C (QR, 10–14 Dec) | One chain. P1: 30 min then 1 h later on Tue 8 / Wed 9. Estimate reaches Entebbe time Sun 13 15:55 EAT, so no light windows after that. Hand-off Fri 11 00:00 EAT. Return: earlier, 5 h; 2.6 h left on Thu 17 00:00 SGT. |
| D (Jan 2027) | One chain of four. Entebbe reaches local time Sun 10 Jan 02:35 EAT (4 h at 1.5 h/day after landing, with 1 h of preparation; the design note expected Sat 9, which does not fit the C2 rates). Trips 2 and 3 have nothing to shift. Mid-chain P1 before trip 4 in Windhoek: 30 min, then 1 h earlier (Fri 15 / Sat 16). Home: earlier, 5 h left on landing, 2.6 h left on Thu 21 00:00 SGT. |
| Out and back (SIN → LHR 5 Dec, back 7 Dec) | Planned, not refused. No P1, no circadian light advice. London night 21:00–04:00. "No caffeine" before it. |
| A1 plus C in one itinerary | Not linked (nothing brings the traveller from London to Singapore): C's plan equals its plan on its own. |

Golden check: all single-trip plans for 7 sleep profiles are the same as at rules-2026.12.3, except that light blocks end once the estimate reaches local time (only the SIN → ADD → EBB "west" scenario changes: 1 block in five profiles, 2 in one).

iPhone 17 Pro Max simulator (2026-12-09): added the new test trips. Trips list shows C as "continues into Entebbe → Singapore" and "follows on from Singapore → Entebbe", D's later legs likewise. C's first plan opens on Tue 8–Thu 10 and ends at the Fri 11 hand-off. Not seen on screen: the "Plan complete" card with "Go to next plan" (only shows after a plan ends; C1 ends in the future), D's Windhoek preparation, and the carried-in note in the details sheet. Side effect seen: the user's two real imported bookings on 10 Jan (XSP → SZB and SIN → KUL, a known overlapping pair) are now shown as one chain. Fixed after the PR 16 review: trips that overlap are no longer linked.

## Melatonin (rules-2026.12.6, v0.6.0)

Melatonin is off by default. These are the dose times with **I use melatonin** on (usual sleep 22:00–05:00, gentle pre-shift). They are timing advice from the model, not medical advice and not predictions. All are local times at the stop.

| Trip | Bedtime doses (default) | With "Afternoon dose (test)" on |
|---|---|---|
| A1 SIN → LHR | Sun 6 and Mon 7 Dec 20:30, Tue 8 Dec 21:30 London (30 min before the model's bedtime) | Not used (the trip goes west, so the body clock moves later) |
| C, Singapore → Entebbe → Singapore | Fri 11 Dec 00:55 (landing night, taken in bed), Fri 11 and Sat 12 Dec 21:30 Entebbe, Mon 14 Dec 23:30, Tue 15 Dec 23:15, Wed 16 Dec 22:15 Singapore | Entebbe nights unchanged (west). Singapore nights move to Mon 14 Dec 22:07, Tue 15 Dec 21:07, Wed 16 Dec 20:10 |
| D, Africa chain (Jan 2027) | Trip 1: Thu 7 Jan 21:15, Fri 8 Jan 21:30 Entebbe. Trip 2: Sat 9 Jan 21:30. Trip 3: none (nothing to shift). Trip 4: Mon 18 Jan 23:30, Tue 19 Jan 23:15, Wed 20 Jan 22:15 Singapore | Windhoek preparation before trip 4: Fri 15 Jan 17:00, Sat 16 Jan 16:30. Singapore nights as in C |

Not tested: B (Honolulu, February 2027) has no melatonin result written down; the engine tests cover it only through the golden profiles.

Engine checks (`MelatoninTests.swift`, nine groups, each run across the seven golden sleep profiles): with melatonin off there are no melatonin blocks and the reminders are unchanged; doses sit at the start of a ground night after landing, once a night, only while the clock is moving; doses change no other block; reminders (a dose leads a merged bedtime reminder; the landing-night reminder fires in bed); saved preferences from before 0.6.0 still load; the afternoon dose follows each traveller's own bedtime. The exact lists above are asserted for the 22:00–05:00 profile.

iPhone 17 Pro Max simulator (2026-12-09), trip C: the pill marker sits in the caffeine lane at the dose time (Fri 11 at the bedtime dose, Mon 14 at 23:30). With the afternoon dose on, Tue 15 shows it at about 21:10 and Wed 16 at about 20:10, as in the table. Tapping a pill opens the pop-up with the dose text and a Cautions disclosure. Settings: the "I use melatonin" switch opens the cautions sheet and only "Turn on" sets it; Cancel leaves it off; "Afternoon dose (test)" shows only when melatonin is on. Turned off again, no pill remains on any day. "How this plan works" lists the Melatonin line and legend entry only when it is on. Not seen on screen: notification delivery (the simulator can't show scheduled reminders; the reminder text is checked in the engine tests).

## rules-2026.12.7 — plan length

A plan covers 2 days before its first flight and at most 2 days after its own landing. If a later trip is linked to it but starts days afterwards, the days in between have no plan and the next plan starts at its own preparation days (the carried body-clock estimate still passes on).

Seen before the change: the Windhoek → Addis Ababa → Singapore test trip (D4, lands Mon 18 Jan) showed Fri 15 to Sat 23 Jan, 9 days, because it is linked to a real Singapore → Guangzhou booking on Mon 25 Jan whose preparation starts Sat 23. Now it shows Fri 15 to Wed 20 Jan, 6 days. Checked in the engine (`PlanLengthTests.swift`, four sleep profiles, chains A, C, D and D plus a later trip) and in the iPhone 17 Pro Max simulator. Chains A, C and D without a later trip are unchanged.

## Gap days (rules-2026.12.7)

When a plan ends 2 days after landing and the next plan in the chain starts later, the days between have no plan. Two things cover them:

- **The plan's note** gives the advice for the direction of that stop, as the last plan of a chain does: how far the body clock may still be from local time, then the after-plan advice, then when the next plan starts. After a westward stop (SIN → LHR, 4 Mar 2027, then LHR → SIN on 11 Mar) it says daylight in the late afternoon and evening and dim early mornings; after Windhoek → Singapore it says morning daylight and dim evenings.
- **The Now card** says "Between plans", with the ended plan's after-plan advice and "Your <next> plan starts <day>", and no "Up next". The notice "Your plan has ended, so Rhythmic moved on…" is reworded in the gap to "Your <plan> plan has ended. Your <next> plan starts <day>." because the next plan is not running yet.

Not seen on screen: the simulator uses the real date, and these gaps are in the future. The Now-card choice (`LiveTrip.gapPlan`) is covered by engine tests across four sleep profiles: in the gap it returns the ended plan, and it returns nothing while the first plan runs or once the second has started. The app builds with the card change.

## Real trip C — flown 10–17 Dec 2026 (first field check)

The user flew trip C and kept a sleep diary. This is the first time a Rhythmic plan has been compared with a real trip rather than with another app. One traveller, one trip, no measurement of the body clock: treat it as a field note, not as validation.

Compared against: chain C at rules-2026.12.7, usual sleep 22:00–05:00, gentle pre-shift, melatonin on. The traveller took melatonin on every night of the trip (the diary records only the 14th; he confirmed the rest afterwards).

| Night | Plan | Diary |
|---|---|---|
| Fri 11 Dec, Entebbe | Sleep 00:55–07:00 (Z4, landing 23:55) | In bed 03:00, up 05:00–05:30 |
| Sat 12 Dec, Entebbe | Sleep 22:00–05:00 | Asleep ~21:00–23:00, then ~23:15; woke 02:00, up 03:40. **Lights on at 04:00** |
| Sun 13 Dec, Entebbe | Sleep 22:00–05:00 | Asleep 22:30, woke 03:00, up 04:00 |
| Mon 14 Dec, DOH → SIN | Plane sleep 02:50–07:00 Doha (Z2, Z6) | Slept 02:50–06:00, then to 08:30 Doha; "felt great" |
| Mon 14 Dec, Singapore | Sleep 00:00–07:00 | Dozing 21:00–23:00, in bed 00:30, up 06:00–07:00 |
| Tue 15 Dec, Singapore | Sleep 23:45–06:45 | In bed 00:00, up 07:00 |
| Wed 16 Dec, Singapore | Sleep 22:45–05:45 | In bed ~00:00, up ~07:00, afternoon nap |

What it showed:

1. **The westward adjustment was far slower than the C2 rate.** The model had the estimate reaching Entebbe time on Sun 13 at 15:55 EAT. A clock adjusted to Entebbe wakes at 05:00 EAT; the traveller woke spontaneously at 02:00 on the 12th and 03:00 on the 13th, so roughly 0.5–1 h of delay in two days against the modelled 1.5 h/day. The plan then showed no light windows for the rest of the stop, at the point they were still needed.
2. **The wrong-direction light window was never visible.** On those nights the L1 reduce window was 23:30–05:30 and 01:00–07:00 EAT, almost entirely inside planned sleep, and `sleep > circadian reduce` hides it. The traveller woke inside the window on both nights and put the lights on at 04:00 on the 12th — light after the estimated low point, which advances the clock, the opposite of what a westward stop needs.
3. **The return half matched closely.** Planned bedtimes 00:00 / 23:45 / 22:45 against actual 00:30 / 00:00 / ~00:00, waking 6–7am throughout, which is what the plan expected. The plane sleep placed by Z2 and Z6 matched almost exactly and the traveller reported feeling good after it.
4. **The two errors partly cancelled.** Because little westward shift happened, the return needed little advance, so the end-of-plan residual (2.6 h) was about right by accident. On a one-way trip it would not have been.
5. **Melatonin on the westward nights showed nothing.** A dose every night in Entebbe, and the 02:00–03:00 wakings continued. Consistent with Cochrane's smaller westward benefit; a single traveller, so it settles nothing.
6. **Morning light at home was not followed.** The plan asked for daylight 07:00–11:15 and 06:45–10:30; the traveller was in an office. A 4 h window with no named best slice and no indoor fallback is not actionable on a working day.

Not changed as a result: the 1 h arrival buffer (Z3). The plan had the traveller in bed 00:55 after a 23:55 landing and it was 03:00 in practice, but he put that down to a slow night at that airport rather than a rule that needs widening.

This field check is what Phase 6, Phase 6B and Phase 7 in `docs/NEXT-UPDATE.md` come from.

## rules-2026.12.8 — light you can act on (v0.7.0)

What changed: when a wrong-direction light window (L1) falls inside a planned sleep on the ground, the sleep pop-up and the Now card now name the time. Flying west it reads "If you wake before HH:MM, keep the lights off and stay in bed…"; flying east, "If you're still awake, keep the lights low until HH:MM…". Nothing new is drawn on the timeline, and no block's time, title or text changed.

**Not shipped:** the second Phase 6 item, capping a stop's target at what its hours can deliver. Built as specified, it added a warning and changed no schedule (see `docs/NEXT-UPDATE.md`, Phase 6).

Chain C, Entebbe stop (landing Thu 10 23:55, departure Sun 13 17:30 EAT; 4.1 h of westward movement available at 1.5 h/day):

| Usual sleep | Shift still needed | Cap would apply | Estimate reaches Entebbe time (shipped) | With the cap | Residual, end of plan 1 | Light blocks starting in last 12 h |
|---|---|---|---|---|---|---|
| 22:00–05:00 | 4.0 h | no | Sun 13 15:55 | Sun 13 15:55 | 4.0 h | 0 |
| 00:30–08:00 | 4.0 h | no | Sun 13 15:55 | Sun 13 15:55 | 4.0 h | 0 |
| 21:00–05:30 | 4.0 h | no | Sun 13 15:55 | Sun 13 15:55 | 4.0 h | 0 |
| 23:30–05:30 | 4.0 h | no | Sun 13 15:55 | Sun 13 15:55 | 4.0 h | 0 |
| 21:30–07:30 | 4.0 h | no | Sun 13 15:55 | Sun 13 15:55 | 4.0 h | 0 |
| 22:00–05:00, no pre-shift | 5.0 h | yes | not before the flight (Mon 14 07:55) | at departure, Sun 13 17:30 | 5.0 h | 0 |
| 22:00–05:00, standard pre-shift | 4.0 h | no | Sun 13 15:55 | Sun 13 15:55 | 4.0 h | 0 |

Plan 1 ends at the hand-off (Fri 11 00:00), so its residual is measured before the stop has moved the clock.

The table above is from the Linux test suite, run before the plan length changed below.

Simulator check, iPhone 17 Pro Max, 2026-12-26:

- Westward wording: Entebbe sleep pop-up, Fri 8 Jan 2027 (trip D). Passed.
- Eastward wording: Singapore sleep pop-up, Tue 19 Jan 2027 (trip D). Passed.
- Now card: with a temporary SIN → LHR flight, the card showed the line, but still showed "before 23:45" at 01:25. Fixed: the card drops the line once its time has passed, and the pop-up keeps it. Expired case rechecked on screen; the still-valid case is covered by a test.
- Not checked: trip B's pop-up on screen.

## rules-2026.12.8 — plan length, 3 days after landing

A plan now covers at most 3 days after its own landing (2 before). It still starts 2 days before the first flight. This is a product choice. The extra day adds sleep, light, caffeine and (when on) melatonin advice, and lowers the end-of-plan number: chain A 9.4 h → 7.9 h, chain C 2.6 h → 1.6 h, chain D 2.6 h → 1.6 h (22:00–05:00). A few light blocks on the old last day are trimmed or gone, because the next night's sleep is now in the plan and no light is sought just before it. The golden snapshot was re-recorded after checking those are the only differences in earlier days.

The dates in the rules-2026.12.6 and 12.7 sections above describe the 2-day limit.

## rules-2026.12.9 — the short night the plan already knows about (v0.7.1)

**The tables below were computed with the 2-day limit after landing, so later days are missing from them.

These are Linux engine results. No simulator check was done and the iOS target was not compiled.**

What changed:
- **N1.** A nap window is also offered after a night the plan itself schedules short: shorter than usual sleep by at least 10% of it or 45 min, whichever is larger. This is a product threshold, not a clinical one. The window says "Your last sleep was about X, shorter than your usual Y…".
- **K2** applies to the new windows as to any nap window, so "Caffeine OK" ends 1 h before them.
- **L1.** On the first 2 evenings of a westward stop whose light block falls inside the estimated body night, the block also says that feeling sleepy is normal.

### Nap windows after a short night (trips C and D)

Dates are the day of the window; in brackets, the last sleep against the usual length.

| Usual sleep | Threshold | Chain C | Chain D |
|---|---|---|---|
| 22:00–05:00 (also no / standard pre-shift) | 45 min | Fri 11 (6 h 5 / 7 h), Mon 14 (4 h 10, or 3 h 16 with no pre-shift) | none |
| 00:30–08:00 | 45 min | Mon 14 (6 h 20 / 7 h 30) | none |
| 21:00–05:30 | 51 min | Fri 11 (6 h 35 / 8 h 30) | none |
| 23:30–05:30 | 45 min | Mon 14 (4 h 40 / 6 h) | none |
| 21:30–07:30 | 1 h | Fri 11 (8 h 35 / 10 h) | Thu 7 (6 h / 10 h) |

Days that were already long keep their window and its earlier wording, short night or not: chain C Thu 10 and Sun 13 (every profile); chain D some of Wed 6, Thu 7, Thu 14 and Sun 17 (it varies by profile).

Short nights with **no** window, because it doesn't fit between 6 h after waking and 5 h before the next sleep: chain C Mon 14 for 21:00–05:30 and 21:30–07:30; chain D Mon 18 for 21:00–05:30.

### Evening sleepiness line, Entebbe

| Usual sleep | Chain C | Chain D |
|---|---|---|
| 22:00–05:00 (also no / standard pre-shift) | Fri 11, Sat 12 | Thu 7, Fri 8 |
| 00:30–08:00 | Fri 11, Sat 12 | Thu 7, Fri 8 |
| 23:30–05:30 | Fri 11, Sat 12 | Thu 7, Fri 8 |
| 21:00–05:30 | Fri 11 (the only evening block) | Thu 7 (the only evening block) |
| 21:30–07:30 | no evening block | no evening block |

A qualifying block is a ground light block with a ground sleep starting within 6 h of its end **and** overlapping the estimated body night. The body-night test is what makes the line true: it claims your body clock "still thinks it's the middle of the night", so it is only shown where the estimate says exactly that. Two consequences worth knowing:

- On a large westward shift the block can sit in the local afternoon and the line is still right. Chain A shows this: Singapore 11:15–16:15 on Wed 16, when the estimate is about 9 h behind local time.
- Where an evening light run starts before the body night does, only the later pieces carry it. On trip C's Fri 11 the run starts 18:30 Entebbe but the estimated body night starts about 20:30, so the first (daylight) piece has no line. The pieces are joined into one slot on screen, which carries it once.

### Golden snapshot (not re-recorded)

26 single-trip plans gained a nap window (one each; B · 21:30–07:30 gained two). 22 of them also have "Caffeine OK" ending 1 h before the new window. The test accepts only those two differences. Affected: A3-4, B, `dst`, `fractional` and `afternoonLongHaul`, across various profiles.

### Reminders

Nap windows add no reminders. Because "Caffeine OK" now ends earlier before a new window, the **"Coffee cutoff approaching" reminder moves earlier** on those days, usually by 30 min to 1 h. Where the new window runs up to the caffeine cutoff it moves by more: on trip B at 00:30–08:00 it goes from 14:57 to 10:45. That is correct rather than a side effect — with the window there, 10:15 really is the last caffeine before that night, because the cutoff falls while the window is still running.

### Outstanding simulator checks

1. Trip C, Fri 11 Dec (the day after landing in Entebbe): an "Optional nap" window appears, and its pop-up names the short night.
2. Trip C, the first two Entebbe evenings (Fri 11, Sat 12): the evening light slot's pop-up carries the sleepiness line; no later one does.
3. No reminder fires for a nap window.

## rules-2026.12.10 — light windows that fit a working day (v0.8.0)

**These are Linux engine results. No simulator check was done and the iOS target was not compiled.**

What changed (L2):
- Every **ground** "Get daylight", "Bright light" or "Get light" block of 40 min or more now names the best 30–60 min inside it, in its note: "Best 30–60 min: 08:15–09:15." Advancing, the slice starts 2 h after the estimated low point; delaying, 3 h before it. Where a flight, a sunrise or sleep cuts the window so that less than 30 min of the slice is left, the block's first hour is named instead. A block under 40 min gets no line.
- The note also adds an indoor fallback, stated as weaker than daylight.
- **Blocks on a flight get neither sentence.** The timeline draws a block's times in the zone of the place you last landed, while a block's own `zoneID` switches to the destination at takeoff, so a clock time named in flight would contradict the slot it sits on. The reminders avoid clock times in flight for the same reason. A test (`noNotesInFlight`) now holds this for every extra line added by rules-2026.12.8, .9 and .10.
- Both sentences are in `extraNote`, after the evening-sleepiness line where there is one. `title` and `detail` are unchanged, so the golden snapshot is untouched and was not re-recorded.
- The slice position is a proposed default inside the ranges in `docs/EVIDENCE.md`, not a measured optimum.

### The slice named, trip C home-coming, trip A1 in London and trip B

Times are local to the block. "Fallback" = indoor fallback sentence present.

| Usual sleep | Trip | Day | Block | Window | Slice | Fallback |
|---|---|---|---|---|---|---|
| 22:00-05:00 | C home | Tue 15 Dec | Get daylight | 07:00–11:15 | **08:15–09:15** | yes |
| 22:00-05:00 | C home | Wed 16 Dec | Get daylight | 06:45–10:30 | **07:30–08:30** | yes |
| 22:00-05:00 | A1 London | Sat 5 Dec | Get light | 22:00–01:00 | **00:00–01:00** | yes |
| 22:00-05:00 | A1 London | Sun 6 Dec | Get light | 14:45–19:45 | **16:45–17:45** | yes |
| 22:00-05:00 | A1 London | Mon 7 Dec | Bright light | 16:30–20:00 | **18:30–19:30** | yes |
| 22:00-05:00 | A1 London | Tue 8 Dec | Bright light | 18:00–21:00 | **20:00–21:00** | yes |
| 22:00-05:00 | B | Mon 8 Feb | Bright light | 05:00–07:00 | **05:00–06:00** | yes |
| 22:00-05:00 | B | Tue 9 Feb | Bright light | 04:30–06:30 | **04:30–05:30** | yes |
| 22:00-05:00 | B | Wed 10 Feb | Bright light | 04:00–06:00 | **04:00–05:00** | yes |
| 22:00-05:00 | B | Wed 10 Feb | Get light | 08:30–12:00 | **09:00–10:00** | yes |
| 22:00-05:00 | B | Thu 11 Feb | Get daylight | 07:00–11:15 | **08:15–09:15** | yes |
| 22:00-05:00 | B | Fri 12 Feb | Get light | 06:30–10:15 | **07:15–08:15** | yes |
| 00:30-08:00 | C home | Tue 15 Dec | Get daylight | 10:00–14:15 | **11:15–12:15** | yes |
| 00:30-08:00 | C home | Wed 16 Dec | Get daylight | 09:30–13:15 | **10:15–11:15** | yes |
| 00:30-08:00 | A1 London | Sun 6 Dec | Seek light (in flight) | 01:00–04:00 | — | no |
| 00:30-08:00 | A1 London | Sun 6 Dec | Bright light | 18:00–21:30 | **20:00–21:00** | yes |
| 00:30-08:00 | A1 London | Mon 7 Dec | Bright light | 19:45–22:15 | **21:45–22:15** | yes |
| 00:30-08:00 | A1 London | Tue 8 Dec | Bright light | 21:15–23:30 | **21:15–22:15** | yes |
| 00:30-08:00 | B | Mon 8 Feb | Get daylight | 08:00–10:00 | **08:00–09:00** | yes |
| 00:30-08:00 | B | Tue 9 Feb | Get daylight | 07:30–09:30 | **07:30–08:30** | yes |
| 00:30-08:00 | B | Wed 10 Feb | Get light | 05:15–09:00 | **06:00–07:00** | yes |
| 00:30-08:00 | B | Wed 10 Feb | Get daylight | 10:00–15:00 | **12:00–13:00** | yes |
| 00:30-08:00 | B | Thu 11 Feb | Get daylight | 10:00–14:00 | **11:00–12:00** | yes |
| 00:30-08:00 | B | Fri 12 Feb | Get daylight | 09:15–13:00 | **10:00–11:00** | yes |
| 21:00-05:30 | C home | Tue 15 Dec | Get daylight | 07:30–11:45 | **08:45–09:45** | yes |
| 21:00-05:30 | C home | Wed 16 Dec | Get daylight | 07:15–11:00 | **08:00–09:00** | yes |
| 21:00-05:30 | A1 London | Sat 5 Dec | Get light | 22:30–01:30 | **00:30–01:30** | yes |
| 21:00-05:30 | A1 London | Sun 6 Dec | Get light | 15:30–20:00 | **17:30–18:30** | yes |
| 21:00-05:30 | A1 London | Mon 7 Dec | Bright light | 17:00–20:00 | **19:00–20:00** | yes |
| 21:00-05:30 | A1 London | Tue 8 Dec | Bright light | 18:30–20:00 | **18:30–19:30** | yes |
| 21:00-05:30 | B | Mon 8 Feb | Bright light | 05:30–07:30 | **05:30–06:30** | yes |
| 21:00-05:30 | B | Tue 9 Feb | Bright light | 05:30–07:00 | **05:30–06:30** | yes |
| 21:00-05:30 | B | Wed 10 Feb | Bright light | 05:15–06:30 | **05:15–06:15** | yes |
| 21:00-05:30 | B | Wed 10 Feb | Get light | 08:30–12:30 | **09:30–10:30** | yes |
| 21:00-05:30 | B | Thu 11 Feb | Get daylight | 07:30–11:30 | **08:30–09:30** | yes |
| 21:00-05:30 | B | Fri 12 Feb | Get daylight | 07:00–10:45 | **07:45–08:45** | yes |
| 23:30-05:30 | C home | Tue 15 Dec | Get daylight | 07:30–11:45 | **08:45–09:45** | yes |
| 23:30-05:30 | C home | Wed 16 Dec | Get daylight | 07:15–11:00 | **08:00–09:00** | yes |
| 23:30-05:30 | A1 London | Sat 5 Dec | Get light | 22:30–01:30 | **00:30–01:30** | yes |
| 23:30-05:30 | A1 London | Sun 6 Dec | Get light | 15:30–20:30 | **17:30–18:30** | yes |
| 23:30-05:30 | A1 London | Mon 7 Dec | Bright light | 17:00–21:00 | **19:00–20:00** | yes |
| 23:30-05:30 | A1 London | Tue 8 Dec | Bright light | 18:30–22:30 | **20:30–21:30** | yes |
| 23:30-05:30 | B | Mon 8 Feb | Bright light | 05:30–07:30 | **05:30–06:30** | yes |
| 23:30-05:30 | B | Tue 9 Feb | Bright light | 05:00–07:00 | **05:00–06:00** | yes |
| 23:30-05:30 | B | Wed 10 Feb | Bright light | 04:30–06:30 | **04:30–05:30** | yes |
| 23:30-05:30 | B | Wed 10 Feb | Get light | 08:30–12:30 | **09:30–10:30** | yes |
| 23:30-05:30 | B | Thu 11 Feb | Get daylight | 07:30–11:30 | **08:30–09:30** | yes |
| 23:30-05:30 | B | Fri 12 Feb | Get daylight | 07:00–10:45 | **07:45–08:45** | yes |
| 21:30-07:30 | C home | Tue 15 Dec | Get daylight | 09:30–13:45 | **10:45–11:45** | yes |
| 21:30-07:30 | C home | Wed 16 Dec | Get daylight | 09:15–12:45 | **09:45–10:45** | yes |
| 21:30-07:30 | A1 London | Sun 6 Dec | Seek light (in flight) | 00:30–03:30 | — | no |
| 21:30-07:30 | A1 London | Sun 6 Dec | Bright light | 17:30–20:00 | **19:30–20:00** | yes |
| 21:30-07:30 | A1 London | Mon 7 Dec | Bright light | 19:15–20:00 | **19:15–20:00** | yes |
| 21:30-07:30 | B | Mon 8 Feb | Get daylight | 07:30–09:30 | **07:30–08:30** | yes |
| 21:30-07:30 | B | Tue 9 Feb | Get light | 07:00–09:00 | **07:00–08:00** | yes |
| 21:30-07:30 | B | Wed 10 Feb | Get light | 05:15–08:30 | **05:30–06:30** | yes |
| 21:30-07:30 | B | Wed 10 Feb | Get daylight | 09:30–14:30 | **11:30–12:30** | yes |
| 21:30-07:30 | B | Thu 11 Feb | Get daylight | 09:30–13:30 | **10:30–11:30** | yes |
| 21:30-07:30 | B | Fri 12 Feb | Get daylight | 09:00–12:30 | **09:30–10:30** | yes |
| 22:00-05:00 off | C home | Tue 15 Dec | Get daylight | 06:45–10:30 | **07:30–08:30** | yes |
| 22:00-05:00 off | C home | Wed 16 Dec | Get light | 05:45–09:30 | **06:30–07:30** | yes |
| 22:00-05:00 off | A1 London | Sat 5 Dec | Get light | 21:00–00:00 | **23:00–00:00** | yes |
| 22:00-05:00 off | A1 London | Sun 6 Dec | Get light | 13:45–18:45 | **15:45–16:45** | yes |
| 22:00-05:00 off | A1 London | Mon 7 Dec | Get light | 15:30–20:00 | **17:30–18:30** | yes |
| 22:00-05:00 off | A1 London | Tue 8 Dec | Bright light | 17:00–20:00 | **19:00–20:00** | yes |
| 22:00-05:00 off | B | Mon 8 Feb | Bright light | 05:00–07:00 | **05:00–06:00** | yes |
| 22:00-05:00 off | B | Tue 9 Feb | Bright light | 05:00–07:00 | **05:00–06:00** | yes |
| 22:00-05:00 off | B | Wed 10 Feb | Bright light | 05:00–07:00 | **05:00–06:00** | yes |
| 22:00-05:00 off | B | Wed 10 Feb | Get light | 08:30–13:00 | **10:00–11:00** | yes |
| 22:00-05:00 off | B | Thu 11 Feb | Get daylight | 07:00–12:00 | **09:00–10:00** | yes |
| 22:00-05:00 off | B | Fri 12 Feb | Get daylight | 07:00–11:15 | **08:15–09:15** | yes |
| 22:00-05:00 standard | C home | Tue 15 Dec | Get daylight | 07:00–11:15 | **08:15–09:15** | yes |
| 22:00-05:00 standard | C home | Wed 16 Dec | Get daylight | 06:45–10:30 | **07:30–08:30** | yes |
| 22:00-05:00 standard | A1 London | Sat 5 Dec | Get light | 22:00–01:00 | **00:00–01:00** | yes |
| 22:00-05:00 standard | A1 London | Sun 6 Dec | Get light | 14:45–19:45 | **16:45–17:45** | yes |
| 22:00-05:00 standard | A1 London | Mon 7 Dec | Bright light | 16:30–20:00 | **18:30–19:30** | yes |
| 22:00-05:00 standard | A1 London | Tue 8 Dec | Bright light | 18:00–21:00 | **20:00–21:00** | yes |
| 22:00-05:00 standard | B | Mon 8 Feb | Bright light | 05:00–07:00 | **05:00–06:00** | yes |
| 22:00-05:00 standard | B | Tue 9 Feb | Bright light | 04:00–06:00 | **04:00–05:00** | yes |
| 22:00-05:00 standard | B | Wed 10 Feb | Bright light | 04:00–06:00 | **04:00–05:00** | yes |
| 22:00-05:00 standard | B | Wed 10 Feb | Get light | 08:30–12:00 | **09:00–10:00** | yes |
| 22:00-05:00 standard | B | Thu 11 Feb | Get daylight | 07:00–11:15 | **08:15–09:15** | yes |
| 22:00-05:00 standard | B | Fri 12 Feb | Get light | 06:30–10:15 | **07:15–08:15** | yes |

### Golden snapshot (not re-recorded)

No change. The golden test compares `title` and `detail`, and neither changed.

### Outstanding simulator checks (none done)

1. Trip C after landing home, or trip A1 in London: tap a "Get daylight" slot — the pop-up names a best 30–60 min and the indoor fallback.
2. The Now card during a light block shows the same line.
3. An in-flight "Seek light" slot shows neither a slice nor an indoor fallback.
4. Trip B, Wed 10 Feb (the joined slot): one slice line, not several.

## rules-2026.12.12 — wording after dark

The indoor advice under a best time now reads "If there's no daylight then, turn on every light you can and sit close to the brightest…", because many best times fall after dark. The pop-up of a block that names a best time says "The rest of the window still helps" in place of "any time within it". No times or blocks change.

## rules-2026.12.11 — naps your body clock asks for (v0.8.1)

**These are Linux engine results. No simulator check was done and the iOS target was not compiled.**

What changed:
- **N1 short night.** The fraction went from 10% to 30% of usual sleep (the 45 min floor stays, and now never binds). At 30% the trigger fires almost only on cut-short flight sleep.
- **N1 body clock.** A third trigger: the day after a night whose sleep the plan starts later than halfway through the estimated body night, or schedules not at all. The window says "The plan kept you up past the middle of your body clock's night…".
- One window carries one explanation, in a fixed order: long day, then short night, then body clock.

### What the 30% raise costs, measured before choosing it

Short-night days on trip C. The Entebbe arrival night is 6 h 05 against a usual 7 h — a **13%** deficit — so it drops at 20%, not only at 30%.

| Usual sleep | at 10% (was) | at 20% | at 30% (now) |
|---|---|---|---|
| 22:00–05:00 (also no / standard pre-shift) | Fri 11, Mon 14 | Mon 14 | Mon 14 |
| 00:30–08:00 | Mon 14 | none | none |
| 21:00–05:30 | Fri 11 | Fri 11 | none |
| 23:30–05:30 | Mon 14 | Mon 14 | none |
| 21:30–07:30 | Fri 11 | none | none |

### Days the body-clock trigger fires

Days carrying the body-clock wording. A day already read as a long day or a short night keeps that wording and is not listed here.

| Usual sleep | Chain C | Chain D |
|---|---|---|
| 22:00–05:00 (also no / standard pre-shift) | Fri 11, Wed 16 | Wed 20 |
| 00:30–08:00 | Fri 11, Wed 16 | Sun 17, Mon 18, Tue 19, Wed 20 |
| 21:00–05:30 | Fri 11, Wed 16 | Wed 20 |
| 23:30–05:30 | Fri 11, Mon 14, Wed 16 | Fri 8, Sun 17, Wed 20 |
| 21:30–07:30 | Fri 11, Wed 16 | Wed 20 |

**Fri 11 Dec fires for all seven profiles**, and at 30% nothing else covers it. That is the case the field check raised: the night is near-normal in length but ends at 00:55 Entebbe, when the body clock reads about 05:55. Wed 16 is two nights after landing home, still going to bed past the body-night midpoint.

### How often a window appears at all

Counting every N1 window, from any of the three triggers, across the seven profiles:

| Chain | Length | Days with a window |
|---|---|---|
| C (SIN ⇄ EBB) | ~10 days | 4–5 |
| D (Africa chain) | ~15 days | 3–7 |
| A (SIN → LHR → LAX → SIN) | ~13 days | 9–11 |

Chain A is worth a look in the simulator. Three long-haul legs in 13 days leave the traveller misaligned nearly throughout, and the body-clock trigger alone accounts for 5–7 of those days, so a window appears on most days of the chain. That density is inherent to the chain rather than to the threshold: moving the trigger point later than the midpoint (0.6 or 0.7 of usual sleep into the body night) only takes chain A to 8–10 days, while costing trip C one of its two days. If it reads as noise on screen, it is a one-parameter change.

### Golden snapshot (not re-recorded)

72 single-trip plans gained a nap window against the recorded rules-2026.12.3 output, 69 of them with a "Caffeine OK" block shortened or split around it. The test accepts only those differences; a nap splitting a "Caffeine OK" block in two (caffeine resumes when the window ends, K2) is newly allowed, and that allowance is itself tested.

Against rules-2026.12.10 rather than the golden baseline: 115 nap windows added, 13 removed (the 10% → 30% raise), across 72 of the single-trip plans. No plan gained more than 3.

### Reminders

Unchanged in kind: nap windows still add no reminders. More windows means the "Coffee cutoff approaching" reminder moves earlier on more days, as in rules-2026.12.9.

### Outstanding simulator checks

1. Trip C, Fri 11 Dec: the "Optional nap" window's pop-up now names the body clock, not a short night.
2. Trip C, Mon 14 Dec: for 22:00–05:00 the pop-up still names the short flight sleep (4 h 10 of 7 h).
3. Chain A: whether a window on 9–11 of 13 days reads as useful or as noise.
4. No reminder fires for a nap window.
