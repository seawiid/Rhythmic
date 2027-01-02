# Phase 7 — Light windows that fit a working day

Spec written 2026-12-25 (Opus). Build from this spec, not from the summary in `docs/NEXT-UPDATE.md`.

Branch `feature/working-day-light`, cut from `feature/short-night` (Phase 6B). Version **v0.8.0**,
rules version **rules-2026.12.10**.

This is the one failure the traveller raised himself: trip C's plan asked for daylight 07:00–11:15
and 06:45–10:30 after he got home, and he was in an office. A 4 h window with no named best slice and
no indoor fallback is not actionable on a working day.

## Decisions taken (do not re-open)

1. **Wording only. No new preference.** The user chose this on 2026-12-25 over a working-hours
   setting and over a simple "I'm usually indoors on weekdays" toggle. `Preferences` does not change,
   so there is nothing new to decode. The rules version still bumps, because the plan's output text
   changes.
2. **The named slice is not the start of the window.** `docs/NEXT-UPDATE.md` guessed "for an advance
   that is the start of the window; confirm from the response curves before fixing it." The curves
   already checked and recorded in `docs/EVIDENCE.md` say otherwise, and this spec follows them. See
   below. Flag this to the user in the pull request: it is a correction to the plan doc, not a
   deviation from it.
3. **The indoor fallback must be honest about being weaker.** L2 already refuses to present a screen
   as equivalent to daylight; the fallback keeps that tone.

---

## Where the best slice sits (from evidence already in the repo)

`docs/EVIDENCE.md`, "Source check (2026-11-30, light window width)", records these, read from the
papers at the time:

- **Khalsa et al. 2003** (6.7 h, ~10,000 lux pulses): peak advance 2.3 h for a pulse centred about
  **4 h after** CBTmin; peak delay 2.7 h about **4.6 h before** CBTmin.
- **Revell & Eastman 2005** Fig. 1 (2 h, ~3,500 lux pulses): advances from Tmin to about 7 h after,
  **peak about 2 h after** Tmin; delays from about DLMO to Tmin, **deepest about 1–2 h before** Tmin.

So for an advance, the strongest part of the prioritise window `[Tmin, Tmin+5 h)` is around
Tmin+2 h to Tmin+4 h, not its start. The two sources disagree on the delay side (1–2 h vs 4.6 h
before Tmin), so take a value between them that is also the more usable one — earlier in the evening.

New parameters, under a `// rules-2026.12.10` comment:

```swift
/// Where inside a prioritise-light window to name the best 30–60 min (rule L2). Advancing, the
/// response curves peak about 2 h (Revell & Eastman 2005) to 4 h (Khalsa 2003) after the estimated
/// low point; delaying, they are deepest 1–2 h (Revell & Eastman) to 4.6 h (Khalsa) before it.
/// These are proposed defaults inside those ranges, not a measured optimum.
public var bestLightAfterTminHours = 2.0    // advancing: slice starts Tmin + 2 h
public var bestLightBeforeTminHours = 3.0   // delaying: slice starts Tmin − 3 h
public var bestLightSliceHours = 1.0
```

Advancing, the slice is `[Tmin + 2 h, Tmin + 3 h)`. Delaying, `[Tmin − 3 h, Tmin − 2 h)`. Both lie
inside the 5 h prioritise window in every direction, by construction.

---

## The change

In `Builder`, compute the slice per low point alongside `lightWindows()` — the same
`bodyClockLowPoints()` list and the same `track.lightState(at:)` sign already drive the windows, so
no new state is needed. Then, for every emitted block with `kind == .prioritizeLight`:

1. Intersect the slice with the block. If the overlap is at least 30 min, name it:

   > "Best 30–60 min: 07:40–08:40."

   If the slice does not overlap this block at all (the window was cut by a flight, a sunrise or
   sleep), name the first hour of the block instead, with the same wording. A block shorter than
   40 min gets no slice line: it is already a named 30-ish minute window.

2. Add the indoor fallback, once, to the same note:

   > "If there's no daylight then, turn on every light you can and sit close to the brightest:
   > weaker than daylight, but much better than nothing."

   (Reworded in rules-2026.12.12: the first wording sent people to a window, and many best times
   fall after dark. A block that names a best time also says "The rest of the window still helps."
   in place of "any time within it".)

   Only on ground blocks (`segmentID == nil`). In-flight light blocks already say to open the shade
   and use the reading light, and there is no indoor alternative at 38,000 ft.

Both sentences go in `extraNote` (added in Phase 6, renamed in Phase 6B), joined with
`Builder.appending`, **not** in `detail`. That keeps `GoldenTests` meaningful: the snapshot compares
`title` and `detail`, so a wording-only phase that rewrote `detail` would force a re-record and throw
away the rules-2026.12.3 baseline. Times are formatted with the `hhmm` helper from Phase 6, in the
block's own zone.

`joinTouchingLight` already merges touching light blocks; the merged block must end up with exactly
one slice line, so compute `extraNote` **after** the join, in `buildPlans`, not before it. (Phase 6B's
evening-sleepiness note is computed before the join and carried through the merge; this one is
computed after. Keep that order and say so in a comment, otherwise a joined block can carry two
different "Best 30–60 min" lines.)

## App

`App/Rhythmic/Views/PlanView.swift` already renders `extraNote` under the detail in `BlockDetail` and
on the Now card (Phase 6). Nothing more is needed. Confirm by reading those two views; do not add a
second render site.

## Rules and docs

- `RuleBook.version` → `"rules-2026.12.10"`, `reviewed` → `"2026-12-25"`.
- **L2 plain explanation**, append: "Because a whole window is hard to use on a working day, the plan
  also names the best 30–60 min inside it, and what to do if you can't get outside then."
- **L2 assumptions**, append: "The named slice is a proposed default inside the ranges the response
  curves give: advancing, Khalsa 2003 peaks about 4 h after the low point and Revell & Eastman 2005
  about 2 h after, so the slice starts 2 h after it; delaying, the two put the deepest effect 4.6 h
  and 1–2 h before, so the slice starts 3 h before it. Naming a slice is a usability choice, not a
  measured optimum, and the rest of the window still helps. The indoor fallback is explicitly weaker
  than daylight (L2 already refuses to present a screen as equivalent)."
- `docs/EVIDENCE.md`: add the slice to the L1/L2 rows and a short "Source check (2026-12-25, best
  light slice)" section that **cites only the figures already recorded in this file** on 2026-11-30.
  Do not add a source, and do not restate a number that isn't already there. If you believe a number
  in `EVIDENCE.md` is wrong, stop and report it rather than correcting it from memory: the user checks
  evidence edits against the papers.

## Tests

New file `RhythmicCore/Tests/RhythmicCoreTests/WorkingDayLightTests.swift`, suite
`"Light that fits a working day"`. All groups across all seven `GoldenTests.profiles`.

1. Every ground `prioritizeLight` block of 40 min or more carries exactly one "Best 30–60 min:" line,
   across `Scenarios.all` and chains A, C and D.
2. The named slice always lies inside the block it is named on, and is 30–60 min long.
3. Advancing, the slice starts about 2 h after the estimated low point; delaying, about 3 h before —
   checked against `Builder.bodyClockLowPoints()` rather than hard-coded times, with a tolerance that
   allows for clipping at a sunrise, a flight or a sleep boundary.
4. Blocks on a flight get no indoor fallback; ground blocks do.
5. A joined light block (trip B, Wed 10 Feb, which `JoinLightTests` already covers) carries exactly
   one slice line.
6. Trip C's home-coming daylight windows (the ones the traveller couldn't use) now name a slice:
   assert the line exists on those blocks and that the slice is under an hour.

Existing tests all pass, with the two documented golden allowances from Phases 6 and 6B and no
re-record.

## Simulator check for the user (do not record results that weren't obtained)

Written and tested on Linux; the iOS target was not compiled.

1. Trip C after landing home, or trip A1 in London: tap a "Get daylight" slot — the pop-up names a
   best 30–60 min and the indoor fallback.
2. The Now card during a light block shows the same line.
3. An in-flight "Seek light" slot shows no indoor fallback.
4. Trip B, Wed 10 Feb (the joined slot): one slice line, not several.
