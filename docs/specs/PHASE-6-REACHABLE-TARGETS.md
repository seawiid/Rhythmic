# Phase 6 — Light you can act on, and targets you can reach

Spec written 2026-12-25 (Opus). Decisions below were made with the user before any code was written.
Build from this spec, not from the summary in `docs/NEXT-UPDATE.md`.

**Build note (2026-12-25): only 6.1 was shipped.** 6.2 as written below changes no schedule (the cap only
applies when the old ramp already ran past the departure), and on trip C with 22:00–05:00 it doesn't apply
at all. Expected consequences, tests 1 and 3, and simulator check 2 don't hold. See `docs/NEXT-UPDATE.md`.
**Decided 2026-12-26: 6.2 is dropped.**

Branch `feature/reachable-targets`. Version **v0.7.0**, rules version **rules-2026.12.8**.

Both items come from the first field check of a Rhythmic plan against a real flown trip. Read
"Real trip C — flown 10–17 Dec 2026" in `docs/TEST-TRIPS.md` first. One traveller, one trip: these
are judgement calls on a single diary, not findings.

---

## Decisions taken (do not re-open)

1. **6.1 is a line on the sleep block and on the Now card.** Not a visible light block drawn under
   the sleep block. The user chose less clutter over more blocks in Phase 2B and confirmed that here.
2. **6.2 measures a stop's capacity as elapsed time**: `C2 rate × (next departure − arrival)`, not
   whole nights in a bed. It matches the model, which already ramps continuously in time, and it
   degrades smoothly for a stop that isn't a whole number of nights (trip C's stop is 2.7 days).
3. **This is not partial hold-back.** The target is still "as adjusted as possible". The change is
   that the plan stops *claiming* it got there when the hours at the stop don't allow it.
4. **The last stop of a chain is never capped.** There is no next departure, the traveller stays, and
   the plan's own 2-day horizon is not a reason to lower the aim.
5. **No new evidence.** `EVIDENCE.md` already carries Khalsa 2003 and Revell & Eastman 2005 for light
   after the low point advancing the clock. Do not add claims beyond those.

---

## 6.2 — Cap a stop's target at what the stop can deliver

### The bug

`Track.init` gives every full stop `target = phiRef + sign × shift`, where `shift` is the whole
distance to local time. The ramp then runs at the C2 rate until it reaches that target, and
`light.append(LightPiece(from: settle, sign: 0, …, isSettle: true))` switches light advice off at
that moment. On trip C the estimate reached Entebbe time on Sun 13 at 15:55 EAT, 1 h 35 min before
the flight home, so the last stretch of the stop had no light windows at all — at the point they
were still needed. The diary suggests roughly 0.5–1 h of real delay in two days against the modelled
1.5 h/day.

### The change

In `RhythmicCore/Sources/RhythmicCore/Planning/Chain.swift`:

1. Add two fields to `Track.Stop`:

   ```swift
   /// Body-clock phase at which this stop's local time is reached, ignoring how long the stop is.
   /// Rule Z1 and the end-of-plan number measure against this, so they stay honest about local time
   /// even when `target` has been capped.
   var fullTarget = 0.0
   /// True when the stop is too short to reach local time at the C2 rate (rules-2026.12.8).
   var cappedByStopLength = false
   ```

2. In the full-stop branch (`!st.isShort`), keep `st.shift = dec.shift` exactly as today — it is the
   size of the time change, and it drives the ≥ 10 h warning and `PlanStrategy.shiftHours`. Then:

   ```swift
   st.fullTarget = phiRef + dec.sign * dec.shift
   st.target = st.fullTarget
   let rate = dec.sign > 0 ? params.advanceRatePerDay : params.delayRatePerDay
   // rules-2026.12.8: a stop can only deliver what its hours allow at the C2 rate. Aim for that
   // instead of local time, so the estimate arrives as the traveller leaves and the light windows
   // run for the whole stop. The last stop of a chain has no departure and is never capped.
   if let nd = st.nextDeparture {
       let capacity = rate * nd.timeIntervalSince(arr) / 86400
       if abs(st.fullTarget - phiDep) > capacity {
           st.target = phiDep + dec.sign * capacity
           st.cappedByStopLength = true
       }
   }
   ```

   The ramp and `settleAt` keep using `st.target`, so a capped stop settles exactly at its next
   departure and `isSettle` no longer fires early.

   In the `dec.sign == 0` branch set `st.fullTarget = st.target`. In the short-stay branch set
   `st.fullTarget = st.target` too.

3. Point `residual` at the uncapped target:

   ```swift
   /// How far the body clock still is from this stop's local time. Measured against `fullTarget`, so
   /// capping the aim (rules-2026.12.8) never makes the plan report an adjustment it didn't make.
   func residual(_ stop: Stop, at t: Date) -> Double { abs(stop.fullTarget - phi(at: t)) }
   ```

   This is the whole of "the residual carried into the next trip gets larger and more honest": rule
   Z1 (`Builder.stopNight`) and `PlanStrategy.estimatedResidualAtEndHours` both read `residual`, and
   both now measure from local time rather than from a lowered aim. **Nothing else changes in
   `Planner.swift` for 6.2.** Because `fullTarget == target` whenever a stop isn't capped, and a
   single trip's only stop is never capped, every single-trip plan is bit-for-bit unchanged.

4. One new warning, in `Builder.warnings`, inside the existing `else` branch for full stops, after
   the large-shift warning:

   ```swift
   if stop.cappedByStopLength {
       let city = Airports.lookup(trips[k].last.destination)?.city ?? trips[k].last.destination
       w.append(.init(severity: .info, message: "Your time in \(city) is shorter than a full adjustment needs, so the plan aims for about \(Self.fmtH((abs(stop.target - track.phi(at: trips[k].arrival)) * 10).rounded() / 10)) h of the \(Self.fmtH(stop.shift)) h change rather than local time. The light windows run until you leave."))
   }
   ```

### Expected consequences, which are correct and should be recorded, not fixed

- **Light windows run to the departure** at every capped stop. That is the point of the change.
- **More melatonin doses on a capped stop** (M1 is gated on `lightState(…).sign != 0`, which now
  stays non-zero to the end of the stop). Consistent: the clock is still moving.
- **More trips link into a chain** (`ChainLinker.link` tests `misalignment ≥ settledThresholdHours`
  at the next trip's preparation, and the estimate is now further from local time). Also correct.
- **Larger end-of-plan residual numbers on chained plans.** That is the honesty the phase is for.

---

## 6.1 — The wrong-direction light window you can act on at 03:00

### The bug

L1's reduce window is resolved with `sleep > circadian reduce`
(`reduceSpans = … subtracting(sleepSpans)` in `Builder.makeBlocks`), so a window that falls inside
planned sleep is never shown. On a westward stop that window is almost entirely inside the night —
exactly when a westward traveller is awake. On trip C it was 23:30–05:30 and 01:00–07:00 EAT; the
traveller woke inside it on both nights and put the lights on at 04:00, which advances the clock and
works against the stop.

### The change

Keep the overlap resolution exactly as it is: no reduce block is drawn across the sleep lane. Instead
the sleep block carries a line naming the time.

1. `RhythmicCore/Sources/RhythmicCore/Models/Plan.swift`, in `PlanBlock`, after `segmentID`:

   ```swift
   /// On a main sleep that overlaps a wrong-direction light window (L1): what to do if you are awake
   /// inside it. Optional, so plans saved before rules-2026.12.8 still decode.
   public var nightLightNote: String?
   ```

   `PlanBlock` has a memberwise initialiser only; give the new property a default of `nil` so every
   existing call site keeps compiling.

2. `Builder.makeBlocks`, after `circadian` is built and before the sleep blocks are appended, compute
   the raw (unsubtracted) reduce windows and attach a note to each ground sleep that overlaps one:

   ```swift
   let rawReduce = mergeSpans(circadian.filter { $0.kind == .reduceLight }.map(\.span))
   ```

   For each `SleepPiece s` with `s.segmentID == nil`, take the longest overlap between `s.span` and
   `rawReduce`. Skip it when the overlap is shorter than 30 min, when `track.lightState(at:
   overlap.start).sign == 0`, or when `gentle` is true (a stop under 2 days gets optional light only).
   Otherwise:

   - **Moving later (sign < 0, westward)** — the window runs from the low point, so the risk is
     waking inside it:
     `"If you wake before HH:MM, keep the lights off and stay in bed. Light before then pulls your body clock the wrong way."`
   - **Moving earlier (sign > 0, eastward)** — the window ends at the low point, so the risk is
     staying up inside it:
     `"If you're still awake, keep the lights low until HH:MM. Light before then pulls your body clock the wrong way."`

   `HH:MM` is the end of the overlap, formatted in the block's own zone (`trip.zoneID(at:)`), 24-hour,
   `en_GB`. Add a small `static func hhmm(_ d: Date, _ zoneID: String) -> String` to `Builder` beside
   `dayLabel`.

   Flight sleep is excluded on purpose: "stay in bed" is wrong on a plane, and Z6 already governs
   light on a westward overnight flight. Note that in the rule assumptions.

3. **Do not change the sleep block's `ruleIDs`, `title` or `detail`.** The note is a separate field so
   the golden snapshot (which compares those fields) stays clean and the one allowed historical diff
   keeps its meaning. Add a comment to that effect in `GoldenTests.swift` pointing at the new tests.

4. App, `App/Rhythmic/Views/PlanView.swift`:
   - `BlockDetail`: under `Text(block.detail)`, add
     `if let n = block.nightLightNote { Text(n).font(.callout).foregroundStyle(Palette.secondary) }`.
   - `CurrentActionCard`: add `var note: String?` to its private `Content`, set it from
     `current.block.nightLightNote` in the branch that builds the current block's content, and render
     it after the subtitle as `Text(note).font(.caption).foregroundStyle(Palette.secondary)`. The card
     is what a traveller awake at 03:00 actually looks at, which is the point of the item.

---

## Rules and docs

- `RuleBook.version` → `"rules-2026.12.8"`, `reviewed` → `"2026-12-25"`.
- **L1 assumptions**, append: "When the reduce window falls inside planned sleep it is not drawn in
  the light lane; the sleep block and the Now card name the time instead (rules-2026.12.8). Sleep on a
  flight is excluded: rule Z6 governs light there."
- **L1 plain explanation**, append one sentence: "If that window falls while you're asleep, the sleep
  block tells you what to do if you're awake inside it."
- **S3 plain explanation**: replace "At every stop of 2 days or more it aims for local time" with
  "At every stop of 2 days or more it aims as close to local time as the time there allows".
- **S3 assumptions**, append: "A stop's target is capped at what its hours can deliver at the C2
  rates (elapsed time from landing to the next departure), so the plan doesn't claim an adjustment the
  stop isn't long enough for, and the light windows run until the traveller leaves. The last stop of a
  chain is not capped. Whatever is left is carried on, measured from local time."
- **C2 assumptions**, append: "At a stop with a next departure, the estimate can only move as far as
  the hours there allow (rules-2026.12.8)."
- **Z1 assumptions**: no value change; append "The gap is measured from the stop's local time, not
  from a target lowered by rule S3."
- `docs/EVIDENCE.md`: keep in step with the above. No new sources, no new claims.

## Tests

New file `RhythmicCore/Tests/RhythmicCoreTests/ReachableTargetsTests.swift`, suite
`"Reachable targets"`. Run every group across `GoldenTests.profiles` (all seven), not only
22:00–05:00 — a fix that only suits one sleep pattern is not a fix.

1. **Capped stop settles at departure.** Chain C: the Entebbe stop is capped; its `settleAt` is within
   a minute of the EBB → DOH departure; and plan 1 has at least one `prioritizeLight` or `reduceLight`
   block starting in the last 12 h before that departure. Before the change there were none.
2. **Uncapped stops are untouched.** For every scenario in `Scenarios.all` planned as a single trip,
   the stop is not capped and `target == fullTarget`.
3. **Honest residual.** Chain C plan 1's `strategy.estimatedResidualAtEndHours` is larger than the
   capped stop's distance to its own target, and plan 2's `startMisalignmentHours` is larger in
   magnitude than it was before the change (assert against the value the test computes from
   `fullTarget`, not a hard-coded number, so the test says what it means).
4. **Night light note, westward.** Chain C: every ground sleep at Entebbe whose span overlaps a reduce
   window by ≥ 30 min has a `nightLightNote` starting "If you wake before" and naming a time that lies
   inside the sleep span.
5. **Night light note, eastward.** A single eastward trip (`Scenarios.demoEast` or `TestTripsData.b`)
   produces notes starting "If you're still awake".
6. **No note where it would be wrong.** No sleep block with a `segmentID` has a note; a trip with no
   shift (`Fixtures` out-and-back, or any plan whose `strategy.direction == .none`) has none; a stop
   under 2 days has none.
7. **Old saved plans decode.** A `Plan` JSON produced without `nightLightNote` decodes, as
   `MelatoninTests` already does for its own keys.

All 150 existing tests must still pass unchanged, the golden snapshot included.

## Simulator check for the user (do not record results that weren't obtained)

This phase is written and tested on Linux; the iOS target was not compiled. In the simulator, on the
four test trips:

1. Trip C, the Entebbe nights: tap a Sleep slot — the pop-up shows the extra line naming a time.
2. Trip C, Sun 13: light windows now run up to the flight home, where they previously stopped at 15:55.
3. The Now card during a sleep block shows the same line (set the day with `-RhythmicDay`).
4. Trip A1 (westward) and trip B (eastward) show the two different wordings.
5. Nothing new appears on the timeline itself — no block drawn across the sleep lane.
