# Phase 6B — The short night the plan already knows about

Spec written 2026-12-25 (Opus). Build from this spec, not from the summary in `docs/NEXT-UPDATE.md`.

Branch `feature/short-night`, cut from `feature/reachable-targets` (Phase 6). Version **v0.7.1**,
rules version **rules-2026.12.9**. Small, and it follows Phase 6.

Both items come from the trip C field check: the traveller got no nap window on the two days after
his shortest nights, and dozed off at about 21:00 on three separate evenings with nothing in the plan
warning him that would happen.

## Decisions taken (do not re-open)

1. **Nothing about habitual evening dozing as a sleep pattern.** The user decided on 2026-12-17 to
   leave that out. No preference, no toggle.
2. **The nap window stays optional and unnotified**, exactly as N1 is today. Naps are already excluded
   from `NotificationPlanner`; keep it that way.
3. **A short night is one the plan itself scheduled short**, not one the traveller reports. It is
   knowable before departure, which is the whole point of the item.

---

## 0. Housekeeping: one note field, not two

Phase 6 added `PlanBlock.nightLightNote`. This phase adds a second kind of extra line, and Phase 7
adds a third, so rename the field once, here:

```swift
/// An extra line under the block's main instruction: what to do if you're awake inside a
/// wrong-direction light window (L1), why an evening light block is there (L1/Z1), or which part of a
/// light window to aim for (L2). Optional, so plans saved by older versions still decode. More than
/// one may apply; they are joined with a blank line.
public var extraNote: String?
```

Rename every use in `RhythmicCore` and in `App/Rhythmic/Views/PlanView.swift`. A saved plan from
v0.7.0 decodes with `extraNote == nil`, and a rules-version bump regenerates plans anyway, so there
is nothing to migrate. Add a tiny helper in `Builder` so later phases can append rather than
overwrite:

```swift
static func appending(_ note: String?, _ more: String) -> String {
    note.map { $0 + "\n\n" + more } ?? more
}
```

---

## 1. Offer a nap window after a night the plan scheduled short

### Today

`Builder.napWindows` only considers an awake span when

```swift
let threshold = max(params.napAwakeThresholdHours, 24 - L + params.napExtraAwakeHours)
guard awake.duration >= threshold * 3600 else { continue }
```

so a normal-length day that follows a short night gets nothing. On trip C the arrival night (Z4,
00:55–07:00, about 6 h against a usual 7 h) and the clipped night before the flight home both led to
ordinary-length days, and no window was offered on either.

### The change

New parameter in `RuleParameters`, under a `// rules-2026.12.9` comment:

```swift
/// A night the plan schedules at least this much shorter than the traveller's usual sleep makes the
/// next day eligible for an optional nap window, even if the day isn't a long one (rule N1).
public var shortNightDeficitHours = 1.0
```

`napWindows` takes the sleep spans already; change the guard to

```swift
let shortNight = a.duration <= (L - params.shortNightDeficitHours) * 3600
guard awake.duration >= threshold * 3600 || shortNight else { continue }
```

Everything after the guard is unchanged: the window still starts no earlier than 6 h after waking,
ends at least `napMinGapBeforeSleepHours` before the next sleep, avoids flight logistics, prioritise-
light windows and rests, is at most `napWindowMaxHours` long, needs at least 30 min, and is placed at
the latest part of the allowed range.

Give a window that exists only because of a short night its own text, so it says why it is there:

> "You slept about 5 h 45 min last night, less than your usual 7 h. A short nap of 20–30 min any time
> in this window is fine if you need it. The window isn't a sleep length."

Build the two durations with the existing `NotificationPlanner.duration`-style rounding — use
`Builder.minutes(_:)`, which is already there. When the day also meets the long-day threshold, keep
today's wording; the short-night wording only replaces it when `shortNight && awake.duration <
threshold * 3600`. `napWindows` currently returns `[TimeSpan]`; change it to return
`[(TimeSpan, String)]` (span and detail) and use that in `makeBlocks`, where naps are turned into
blocks. The caffeine rule K2 uses the nap spans — keep passing it `naps.map(\.0)` so its behaviour is
unchanged.

### Golden snapshot

This adds nap blocks to some single-trip plans, so `GoldenTests` will report differences. Do **not**
re-record the snapshot. Extend the allowed-diff logic the same way the rules-2026.12.4 light change
was handled: an added line is allowed when it starts with `nap ` and its rule list is exactly `N1`.
Collect those in a second list, print it like `settledLight`, and update the comment above the test so
both allowed diffs are explained. Anything else is still a regression. Report the per-plan counts in
`docs/TEST-TRIPS.md`.

---

## 2. Say why the evening light block is there

### The change

On the first evenings of a stop whose direction is **delay** (westward), the prioritise-light block
that sits before a ground night gets an extra line:

> "Feeling sleepy around now is normal: your body clock still thinks it's the middle of the night.
> Staying up in bright light is what moves it later, so try not to doze off before your planned
> bedtime."

New parameter:

```swift
/// How many evenings after landing explain why the evening light block is there (rules-2026.12.9).
public var eveningLightExplainNights = 2
```

Apply it in `Builder.makeBlocks`, after the prioritise blocks are built, to a block that meets all of:

- `kind == .prioritizeLight` and `segmentID == nil` (on the ground);
- `track.lightState(at: block.start).sign < 0` and not `gentle`;
- there is a ground sleep starting after the block and within 6 h of its end (it is an evening block,
  not an afternoon one);
- the block starts before local midnight of (landing day + `eveningLightExplainNights`) at the stop's
  zone, using the stop whose `arrival` most recently precedes the block.

Set the note with the `appending` helper, so a block that already carries a Phase 6 note keeps it.
Run this before `joinTouchingLight`, and make `merge` keep `extraNote` from whichever of the two
blocks has one (prefer `a`, fall back to `b`).

---

## Rules and docs

- `RuleBook.version` → `"rules-2026.12.9"`, `reviewed` → `"2026-12-25"`.
- **N1 plain explanation**, append: "A window is also offered on the day after a night the plan
  itself schedules short."
- **N1 assumptions**, append: "A night at least 1 h shorter than the traveller's usual sleep makes the
  next day eligible even when it isn't a long day (rules-2026.12.9). 1 h is a proposed default."
- **L1 assumptions**, append: "On the first 2 evenings of a westward stop the evening light block also
  says why it is there, because sleepiness around the body clock's night is expected and the block is
  what holds it off (rules-2026.12.9)."
- `docs/EVIDENCE.md` kept in step. **No new sources and no new claims**: the sleepiness sentence
  follows from C1 and the existing L1 entry, and the nap change is a scheduling threshold, not a
  clinical claim. Mark the 1 h deficit a proposed default.

## Tests

Add to `RhythmicCore/Tests/RhythmicCoreTests/`, new file `ShortNightTests.swift`, suite
`"Short nights and evening light"`. Every group runs across all seven `GoldenTests.profiles`.

1. Chain C: the day after the Z4 arrival night has a nap window, and its detail names both the short
   night's length and the traveller's usual length. Before the change there was none.
2. A plan whose every night is full length and whose days are ordinary gets no extra nap window
   (nothing is offered just because a night is 1 minute short — check the boundary at exactly
   `L - shortNightDeficitHours`).
3. Nap windows are still never notified: `NotificationPlanner.transitions(for:)` contains no
   reminder starting inside any nap block, for chain C and for `Scenarios.all`.
4. Chain C Entebbe: the evening prioritise-light block on each of the first two evenings carries the
   sleepiness line; the third evening does not; an eastward trip never does.
5. A block that carries both a Phase 6 note and this one keeps both, separated by a blank line (build
   the case if a natural one exists; otherwise unit-test `Builder.appending` directly).
6. Renaming is complete: nothing references `nightLightNote` (grep, and the build enforces it).

All existing tests must still pass, with the one new documented golden allowance.

## Simulator check for the user (do not record results that weren't obtained)

Written and tested on Linux; the iOS target was not compiled.

1. Trip C, the day after landing in Entebbe: an "Optional nap" window appears; its pop-up names the
   short night.
2. Trip C, the first two Entebbe evenings: the evening light slot's pop-up carries the sleepiness line;
   the third evening's does not.
3. No reminder fires for a nap window.
