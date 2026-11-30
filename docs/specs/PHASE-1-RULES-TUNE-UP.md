# Phase 1 spec — Rules tune-up → v0.3.1

Written 2026-11-30 (Opus, with the user). This is the coding spec for Phase 1 in `docs/NEXT-UPDATE.md`. Every decision is made here, so build exactly this. If something doesn't fit the code, stop and report back. Don't redesign it.

- **Branch:** `feature/rules-tune-up`, from `main` (tag `v0.3.0`).
  - Make your first commit this spec and the updated `docs/NEXT-UPDATE.md`. Both are uncommitted in the working tree when you start.
  - Stash the Team ID change in `project.pbxproj` around the checkout.
- **Rules version:** `RuleBook.version = "rules-2026.12.1"`. Set `RuleBook.reviewed` to the date you make the change.
- **Out of scope:** Phase 2 work (home time zone, onboarding, UI bugs).
  - Phase 2 also edits `Preferences.swift` and `SetupViews.swift`, so whichever phase merges second rebases.
- **Usual sleep for the expected results below:** 22:00–05:00 (`Fixtures.singaporeHomePrefs`, gentle pre-shift).

---

## 1. Light wording that's always right

### 1a. End-of-plan advice: specific to the direction
The user chose this over direction-free wording. The app knows the direction, so give the advice that's correct for it.

- Add to `PlanStrategy` (in `RhythmicCore/Models/Plan.swift`) a public computed property, `afterPlanAdvice: String`:
  - `.advance` → `"Keep regular local sleep times, get daylight in the morning, and keep evenings dim."`
  - `.delay` → `"Keep regular local sleep times, get daylight in the late afternoon and evening, and keep early mornings dim."`
  - `.none` → `"Keep regular local sleep times."`
- `Planner.build()`, end-of-plan warning: replace `Keep regular local sleep times and get morning daylight.` with `\(strat.afterPlanAdvice)`.
- `App/Rhythmic/Views/PlanView.swift` (about line 276), "Plan complete" card: replace the fixed subtitle with `plan.strategy.afterPlanAdvice`.

Why it's right: after a westward plan, the body clock still runs early, so its low point falls in the late evening. Light before that low point (the evening) moves the clock later, which is the goal. Light after it (the early morning) moves the clock the wrong way. Eastward is the mirror image. Both follow rule L1, so no new evidence claim is needed.

### 1b. Night-time light text
In `Planner.lightBlocks`, case `(.prioritizeLight, false)`, the detail becomes:
`"It's dark outside, so use bright indoor light; a phone screen isn't enough."`

The title "Bright light" stays.

## 2. Wider "Keep light low" window (rule L1): 4 h → 6 h

### Decision
The wrong-direction zone becomes **6 h** wide, anchored at the estimated low point as it is today:
- Advance: `[Tmin − 6 h, Tmin)`
- Delay: `[Tmin, Tmin + 6 h)`

The prioritise (5 h) and helpful (3 h) windows don't change.

### Evidence (checked from the sources, 2026-11-30)
- **Khalsa et al. 2003.** There's no prolonged dead zone; the human light response doesn't switch off for long. Light moves the clock later before the low point and earlier after it. The largest delay is about 4.6 h before it, and the largest advance about 4 h after it. So 4 h on the wrong side leaves a strong part of the response unguarded.
- **St Hilaire et al. 2012** (1 h pulses). Significant delays span about 8 h of light-onset times. There's no extended dead zone either.
- **Waterhouse et al. 2007** (Lancet). The light seek/avoid table is built from the light response curve, and every window is 6 h wide.
- **Revell & Eastman 2005** (J Biol Rhythms, Fig. 1; the user supplied the figure, and Opus read it on 2026-11-30):
  - Light PRC from 2 h pulses of about 3,500 lux, closer to real-life light than Khalsa's 6.7 h pulses.
  - Delays run from about the melatonin onset (≈ 7 h before the estimated Tmin) up to Tmin, deepest about 1–2 h before Tmin.
  - Advances run from Tmin to about 7 h after, peaking about 2 h after.
  - So each wrong-direction zone is about 6–7 h wide, which matches the 6 h choice.
  - The curve crosses zero slightly after the Tmin marker.
- **Not taken from Waterhouse:** the 1 h gap it leaves either side of the low point. When delaying, avoiding light from the low point onward is the safer side of the switch-over. Eastman & Burgess 2009 put the switch-over "around the time of the Tmin or a little later".

### Code
- `RuleParameters`: add `public var lightReduceHours = 6.0` (comment: `// rules-2026.12.1`).
- `Planner.lightWindows()`: use `params.lightReduceHours` in place of the two literal `4`s for `.reduceLight`.
- Nothing else in the priority order changes. Reduce still beats prioritise, wind-down and helpful, and sleep beats everything.

### RuleBook L1
- Add these constants next to the others:
  - `static let khalsa2003 = "Khalsa et al. 2003, J Physiol 549(3) — https://pmc.ncbi.nlm.nih.gov/articles/PMC2342968/"`
  - `static let stHilaire2012 = "St Hilaire et al. 2012, J Physiol 590(13) — https://pmc.ncbi.nlm.nih.gov/articles/PMC3406389/"`
  - `static let waterhouse2007 = "Waterhouse et al. 2007, Lancet 369:1117–1129 — https://doi.org/10.1016/S0140-6736(07)60529-7"`
  - `static let revell2005 = "Revell & Eastman 2005, J Biol Rhythms 20(4) — https://pubmed.ncbi.nlm.nih.gov/16077154/"`
- `sources: [cdc, khalsa2003, stHilaire2012, revell2005, waterhouse2007, serkh2014, sack2010]`
- `plainExplanation`: `"Light after your body clock's low point moves it earlier; light before it moves it later. So the plan schedules bright light on one side and keeps light low for about 6 hours on the other, depending on which way you need to shift."`
- `evidenceType`: `"Clinical guidance, human light-response studies, review, published model"`
- `assumptions`: `"Reduce window 6 h (the width used in the Waterhouse 2007 light table; human light-response curves show no long insensitive gap). Prioritise 5 h and helpful 3 h are proposed defaults, not validated doses. Windows are anchored at the estimated low point (C1), which is itself an estimate."`

### `docs/EVIDENCE.md`, row L1
Replace the whole row with:

> | L1 | Advance: reduce light [Tmin−6 h, Tmin), prioritise [Tmin, Tmin+5 h), helpful [Tmin+5 h, Tmin+8 h). Delay: mirrored. Overlaps resolve as sleep > circadian reduce > prioritise > wind-down > helpful. | Principle source-supported; reduce width source-informed; other widths proposed | CDC; Khalsa et al. 2003 (6.7 h pulse PRC: delays before CBTmin, advances after, peak delay ≈ 4.6 h before, no prolonged dead zone); St Hilaire et al. 2012 (1 h PRC, no extended dead zone); Revell & Eastman 2005 (2 h ~3,500 lux PRC: delays from about DLMO to Tmin, advances from Tmin to about Tmin+7 h); Waterhouse et al. 2007 (6 h seek/avoid windows built from the PRC); Serkh & Forger 2014 (model; doesn't validate our app); PMC2829880 | CDC phrases this as morning vs evening light, not "before/after Tmin". Waterhouse leaves 1 h either side of Tmin; we anchor at Tmin. Eastman & Burgess 2009 put the crossover at Tmin "or a little later". |

Add this section at the end of `EVIDENCE.md` (Opus checked these against the sources on 2026-11-30; paste it as written):

> ## Source check (2026-11-30, light window width)
> - **Khalsa et al. 2003** (6.7 h, ~10,000 lux pulses):
>   - Delays when the pulse is centred before CBTmin, advances after.
>   - Rapid transition near CBTmin; "no prolonged 'dead zone'".
>   - Peak delay 2.7 h at about 4.6 h before CBTmin; peak advance 2.3 h at about 4 h after.
>   - The melatonin-profile midpoint averaged 4.05 h before habitual wake (range 2.7–5.8 h); CBTmin is about 2 h after that midpoint (corrected 2026-11-30).
> - **St Hilaire et al. 2012** (1 h pulses, timed from DLMO):
>   - Significant delays for light onset from about 2 h before to 6 h after DLMO.
>   - Crossovers about 3 h before and 9 h after DLMO.
>   - "no evidence of an extended 'dead zone'".
> - **Waterhouse et al. 2007:**
>   - Seek/avoid table "based on the phase-response curve to light", assuming Tmin 04:00.
>   - Every window is 6 h. Avoid ≈ Tmin+1 to +7 h when delaying, Tmin−7 to −1 h when advancing.
> - **Revell & Eastman 2005** (figures read 2026-11-30):
>   - Fig. 1 light PRC (2 h, ~3,500 lux pulses; Tmin estimated as DLMO + 7 h):
>     - delays for pulses from about DLMO to Tmin, deepest about 1–2 h before Tmin;
>     - advances from Tmin to about 7 h after, peak about 2 h after;
>     - zero crossing slightly after Tmin;
>     - the midday flat part is drawn dashed (extrapolated, not measured).
>   - Fig. 3, sleep/dark advanced 1 h/day for 3 days (data from Burgess 2003 and Revell 2005):
>     - the clock advanced about 10 min/day in dim light;
>     - about 30–35 min/day with intermittent bright light for 3.5 h after waking;
>     - about 40 min/day with continuous bright light.
> - **Eastman & Burgess 2009 (PMC2829880):**
>   - Crossover "around the time of the Tmin or a little later".
>   - Tmin "about 3 to 4.5 h before wake time".
>   - Westward: avoid bright light after waking; no hour count given in the text.

The user checks evidence edits, so point these out in the PR description.

### Expected (`swift test` scratch print or simulator)
- **A1 prep days ("Keep light low"):**
  - Thu 3 Dec about 05:00–08:00 SGT
  - Fri 4 Dec about 05:30–08:30 SGT
  - Sat 5 Dec about 06:00–09:00 SGT
  - Before this change they ended at 06:00, 06:30 and 07:00.
- **A1 arrival day (London):** "Keep light low" from about 19:45 until bed at 21:00. Unchanged, because sleep covers the rest.
- **Trip B, evenings before departure:**
  - Mon 8 Feb about 19:30–21:30 SGT
  - Tue 9 Feb about 19:00–21:00 SGT
  - Those times are currently "Wind down"; reduce now takes priority.
- **Trip B, Tokyo layover:** "Keep light low" from about 20:00 JST to takeoff at 21:20. It continues on JL 786 until flight sleep starts at about 21:50 JST. Today there's none.
- If any of these is off by more than 30 min, report it. Don't tune parameters to match.

### 2b. P1: say that the pre-trip shift depends on light (text only)
Revell & Eastman 2005 Fig. 3 shows why:
- Moving sleep 1 h/day earlier in dim light moved the clock only about 10 min/day.
- With bright light after waking it moved about 30–35 min/day. That's close to the 30 min/day the plan assumes (gentle setting).

So the model's assumption holds only if the user follows the morning light advice.

No numbers or logic change. Text only:
- RuleBook P1 `sources`: add `revell2005`.
- P1 `assumptions`: replace the last sentence ("The plan assumes the clock follows the sleep shift; that's not guaranteed.") with:
  `"The plan assumes the clock follows the sleep shift. That needs light: moving sleep 1 h/day earlier moved the clock only ~10 min/day in dim light, but ~30–35 min/day with bright light after waking (Revell & Eastman 2005, Fig. 3). Without the light, expect less pre-trip shift than the plan shows."`
- P1 `plainExplanation`: append `" The light windows on these days matter: moving bedtime alone shifts your body clock much less."`
- `EVIDENCE.md` P1 row:
  - add "Revell & Eastman 2005 (Fig. 3)" to the sources column;
  - add the same caveat, briefly, to the assumptions column.

## 3. Optional rest before landing (new rule Z7)

### Decision
When **main** sleep on a flight ends **at least 3 h** before the descent (landing − 45 min), offer an optional rest in the **last 1.5 h before the descent** on that flight.
- The user chose 3 h, not 2 h, so the rest never starts less than 1.5 h after waking from a full sleep.
- Only flights qualify, not layovers. Only when that segment carries a main sleep (not a Z5 rest).

### Code
- `RuleParameters`: add `preLandingRestMinGapHours = 3.0` and `preLandingRestHours = 1.5`.
- `Planner.build()`: after `travelMain` and `rests` are decided, and before `restSpans` is used:
  - For each `t` in `travelMain` with a `segmentID`, find its segment and compute `descent = arrival − flightDescentMinutes`.
  - If `descent − t.span.end ≥ preLandingRestMinGapHours`, the rest span is `[descent − preLandingRestHours, descent)`.
  - Skip it if it overlaps any existing rest or sleep.
  - Otherwise append `SleepPiece(span:, segmentID:, note: "pre-landing", rules: ["Z7"])` to `rests`.
- Rest blocks: today the detail is chosen by `segmentID`. Give Z7 rests their own detail:
  `"Rest or doze before landing if you can, up to about 90 min. It makes the day after you land easier."`
  Same block shape as the other rests: `.nap`, title "Optional rest", `minutes: 20...90`, `optional: true`.
  - Pick the text by `r.rules.contains("Z7")`, or use a non-empty `note`. Don't show the literal `"pre-landing"`.
- The existing rest handling then covers the rest automatically:
  - no light-seeking inside the rest;
  - naps (N1) keep 2 h away from it;
  - no caffeine in the hour before it (K2).

### RuleBook Z7 and `EVIDENCE.md`
```swift
Rule(id: "Z7", title: "Rest before landing",
     plainExplanation: "If you've slept early on a long flight and there are still hours to go, the plan offers an optional rest shortly before landing. It's a chance to rest, not a must, and it can make the day after you land easier.",
     basis: .heuristic, sources: [],
     evidenceType: "Product rule",
     assumptions: "Offered when main sleep on a flight ends at least 3 h before the descent (landing − 45 min). The window is the last 1.5 h before the descent; about 20–90 min suggested. Thresholds are product choices, not evidence-based doses.",
     reviewed: reviewed),
```
Put it after Z6. Add the matching `EVIDENCE.md` row after Z6:

> | Z7 | When main flight sleep ends ≥ 3 h before the descent (landing − 45 min), an optional rest window covers the last 1.5 h before the descent (about 20–90 min suggested). | Heuristic | — (product rule) | Optional; doesn't change the main sleep or the light windows. |

### Tests (new `@Test`s in `RestFirstTests.swift` or a new `RulesTuneUpTests.swift`)
1. **A1** (SQ 322, SIN 23:25 Sat 5 Dec → LHR 05:55 Sun 6 Dec, `singaporeHomePrefs`):
   - exactly one Z7 rest on that segment, about 03:40–05:10 London (within 15 min);
   - it's optional and overlaps no sleep block.
2. **A flight whose main sleep ends < 3 h before the descent** (for example the existing `demoEast` overnight leg, if it fits; otherwise build one): no Z7 rest.
3. **Z7 rest vs light:** no prioritise-light block overlaps a Z7 rest.

## 4. Remove "I rarely sleep on afternoon or daytime flights"

Sleeping on local night in a bed is how the app works, not a preference. Keep today's default ("on") behaviour.

- `Preferences.swift`: remove `rarelySleepsOnDaytimeFlights` from the property, the `init` parameter and `.demo`.
  - **Decoding:** if `Preferences` uses the synthesized `Codable`, unknown keys are ignored, so old saved data still decodes. Check that. If it has a custom `init(from:)`, just don't read the key.
  - Add a test that decodes a JSON blob containing `"rarelySleepsOnDaytimeFlights": false` (plus the other current keys) and succeeds.
- `SetupViews.swift`: remove the toggle (line ~51).
- `Planner.travelSleeps()`: delete the `if !prefs.rarelySleepsOnDaytimeFlights { … }` branch; `allowed = bodyExt`, `rules = ["Z2", "C1"]`.
- `rhythmic-cli/main.swift`: remove the `--flights-ok` flag and update the usage comment.
- Tests:
  - remove `Scenarios.demoEastSleepsOnFlights` and its uses;
  - rewrite `PlannerTests.afternoonPreference` to keep only the "never relies on long afternoon-flight sleep" half, with its new name and title.
- RuleBook Z2:
  - `plainExplanation`: `"The plan doesn't rely on sleeping on a flight during your biological daytime. Main sleep on a flight is only planned during your biological night, and only when the flight takes the place of a night in bed (see Z5)."`
  - `evidenceType`: `"Product rule"`
- `EVIDENCE.md` Z2 row:

> | Z2 | Main sleep on a flight is only planned during the biological night (body-clock sleep window −1 h / +2 h), and only when the flight takes the place of a night in bed (Z5). | Heuristic (product rule) | — | Usable flight time excludes the first 30 min and the last 45 min. |

## 5. Check and record

- `cd RhythmicCore && swift test`: all tests pass.
- Simulator (iPhone 17 Pro Max), using the test trips:
  - check the expected results in section 2 and the A1 rest in section 3;
  - check that the "Optional rest" detail text reads right;
  - check that the You screen no longer shows the flight-sleep toggle.
- `docs/TEST-TRIPS.md`: update the Rhythmic column for A1 and B, and add a line under the table: "rules-2026.12.1: Keep light low 6 h; rest before landing on A1."
- Tick the Phase 1 items in `docs/NEXT-UPDATE.md`.
- Tag the tested tip `v0.3.1-beta.1`, push, and open the PR. The PR description lists the evidence edits (L1, Z2, Z7) for the user to check. It must not name any other app.
