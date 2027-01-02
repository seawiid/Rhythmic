# Phase 8 — naps your body clock asks for (rules-2026.12.11, v0.8.1)

Branch `feature/body-clock-nap`, cut from `feature/working-day-light` (Phase 7). Version **v0.8.1**, rules version **rules-2026.12.11**.

Two changes to N1, decided together after measuring both across all seven sleep profiles on trips C and D.

## 1. The short-night fraction: 10% → 30%

A night counts as short when the plan schedules it shorter than usual sleep by at least `max(L × 0.30, 45 min)`.

Raising it was asked for because 10% fires on nights that are barely short. The measurement showed what the raise costs:

| Usual sleep | Short-night days on trip C at 10% | at 20% | at 30% |
|---|---|---|---|
| 22:00–05:00 (also no / standard pre-shift) | Fri 11, Mon 14 | Mon 14 | Mon 14 |
| 00:30–08:00 | Mon 14 | none | none |
| 21:00–05:30 | Fri 11 | Fri 11 | none |
| 23:30–05:30 | Mon 14 | Mon 14 | none |
| 21:30–07:30 | Fri 11 | none | none |

The Entebbe arrival night — the case the first field check raised — is 6 h 05 against a usual 7 h, a **13%** deficit. So it goes at 20%, not only at 30%. At 30% the trigger fires on cut-short flight sleep and little else (deficits of 37–53%).

That is the right shape for the trigger, but only because change 2 covers the case it drops.

## 2. A third trigger: kept up past the middle of the body night

**Definition.** For each body night the engine estimates, that night's sleep is the first main sleep starting at or after the night begins, and before the next body night begins. If that sleep starts **later than halfway through the body night** — or the plan schedules no sleep in that night at all — the day after it is eligible for a nap window.

The threshold is `napBodyMidpointFraction = 0.5` of usual sleep into the body night, so it scales with how long the traveller sleeps rather than being a fixed hour.

**Why the midpoint, and not the other two candidates.** Both were measured.

- *Literal body-clock midnight* is unusable. For a 00:30 bedtime, internal midnight falls before the traveller normally goes to bed, so "awake past body midnight" is true on an ordinary night at home: it fired on 12 of 15 days on chain D.
- *The body-clock low point* (C1, about 3 h before body wake) is too late at the other end. The 00:30–08:00 sleeper is asleep by then, so it never fires for that profile and the rule behaves unevenly between travellers.

The midpoint is the only one of the three that means the same thing for every profile.

**One subtlety in the implementation.** The trigger is on *the sleep starting late*, not on *being awake at the midpoint*. The second version also fires when the traveller **wakes early**, which is a different thing and produced windows two days after the event. A body night with no sleep in it must also not reach forward to a sleep days later, so the night's sleep has to start before the next body night does.

**Wording.** One window carries one explanation, in a fixed order: a long day reads as a long day, then a short night, then the body clock. The new line is:

> The plan kept you up past the middle of your body clock's night, so today may feel heavier than its length suggests. A short nap of 20–30 min any time in this window is fine if you need it. The window isn't a sleep length.

## How the two changes meet

On trip C the arrival night fires on the body-clock trigger for **all seven profiles**, and at 30% it is covered by nothing else. The reason is better than the one it replaces: that night isn't really short, it ends at 00:55 Entebbe when the body clock reads about 05:55.

## What is not claimed

Both numbers — 30% and the midpoint — are product choices. No source supports either, and nothing here is clinically validated. They were chosen together because the pair covers the field-check case while keeping each trigger meaning one thing.
