# Test trips — real flights

These are the trips behind **You → Testing → Add test trips** (debug builds only).
They're real scheduled flights, checked on Google Flights on 29 Nov 2026, so you can key the same trips into other jet-lag apps and compare the advice.
Times are local at each airport. Home is Singapore. Schedules can change; if another app can't find a flight, enter it by hand with these times.

Code that defines them: `App/Rhythmic/Services/TestTrips.swift`. Keep the two in step.

## Trip A — London, Los Angeles, home (December 2026)

| # | Date | Flight | From | Depart | To | Arrive | What it tests |
|---|---|---|---|---|---|---|---|
| 1 | Sat 5 Dec | **SQ 322** | Singapore (SIN) | 23:25 | London Heathrow (LHR) | 05:55 Sun 6 Dec | Overnight flight west; sleep starting on the plane |
| 2 | Wed 9 Dec | **BA 283** | London Heathrow (LHR) | 10:05 | Los Angeles (LAX) | 13:25 Wed 9 Dec | Back-to-back trip, more westward shift |
| 3 | Sat 12 Dec | **SQ 11** | Los Angeles (LAX) | 12:45 | Tokyo Narita (NRT) | 17:40 Sun 13 Dec | Crossing the date line west (date jumps forward) |
| 4 | Sun 13 Dec | **SQ 11** | Tokyo Narita (NRT) | 18:50 | Singapore (SIN) | 01:20 Mon 14 Dec | Same flight number, second leg; landing home after midnight |

Stays: 3 nights in London, 3 nights in Los Angeles.

## Trip B — Honolulu via Tokyo (February 2027)

| # | Date | Flight | From | Depart | To | Arrive | What it tests |
|---|---|---|---|---|---|---|---|
| 5 | Wed 10 Feb | **JL 712** | Singapore (SIN) | 08:15 | Tokyo Narita (NRT) | 16:00 Wed 10 Feb | Daytime flight east |
| 6 | Wed 10 Feb | **JL 786** | Tokyo Narita (NRT) | 21:20 | Honolulu (HNL) | 09:15 Wed 10 Feb | Crossing the date line east (lands "before" it left); one long Wed 10 |

No return flight is set for Trip B.

## Quick copy list

```
SQ 322  5 Dec 2026  SIN–LHR
BA 283  9 Dec 2026  LHR–LAX
SQ 11  12 Dec 2026  LAX–NRT–SIN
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
| A2 LHR→LAX | Own plan from usual sleep, +1 h pre-shift; bed 21:00–21:30 in LA; ends ~3.3 h lag | Kept in local notes, not in the repo | A1 and A2 overlap with different advice in Rhythmic |
| A3–4 LAX→SIN | Own plan from usual sleep; sleep 02:30–07:00 on landing; bed 21:00 Mon/Tue; ends ~2.6 h lag | Kept in local notes, not in the repo | Rhythmic gives only optional rests on the flights |
| B SIN→HNL | Pre-shift 1 h earlier; Keep light low 19:30–21:30 and 19:00–21:00 SGT before departure, and 20:00 JST to takeoff on the Tokyo layover, continuing on JL 786; bed 00:00 on arrival night, then 23:30, 22:30; ends ~2.4 h lag | Kept in local notes, not in the repo | Another app adds layover advice; Rhythmic none |

rules-2026.12.1: Keep light low 6 h; rest before landing on A1. Checked in the engine tests and in the iPhone 17 Pro Max simulator (A1 prep days, A1 rest and its "Why?" sheet, B Mon 8 evening, You screen without the flight-sleep toggle).

rules-2026.12.2: westward plane sleep starts 1 h before the estimated low point and ends by 2 h after the estimated body-clock wake, both from the traveller's own usual sleep. A1 plane sleep 02:00–08:00 SGT (was 03:00–10:00), with a wind-down 01:00–02:00 on the flight (L3 now applies before flight sleep too). Checked in the engine tests for six different usual sleep times and in the iPhone 17 Pro Max simulator (A1 Sun 6, the sleep and wind-down sheets).

rules-2026.12.3: touching light blocks of the same kind are joined into one slot (cut points at takeoff, landing, sunrise and sunset no longer show). A2 Thu 10 Dec now has one "Light helpful", one "Prioritize light" and one "Keep light low". Checked in the engine tests (all test trips and four sleep profiles) and in the iPhone 17 Pro Max simulator (A2 Thu 10).

Plan screen polish (v0.3.5, no rule change): one-third-screen tap pop-up with the standard translucent sheet background and bold text (title, what to do, the suggested minutes; no Time or "Why?"), fixed header with the day strip, swipe left or right to change day, NOW card "Free time" lead-in. Checked in the iPhone 17 Pro Max simulator on A2 (Wed 9 and Thu 10) and trip 4 (Wed 10 Feb): the header stays put while the timeline scrolls, a swipe moves a day and returns to the top, the pop-up opens at half height. Not seen on screen: the "Free time" card (needs a gap in the plan at the real time of day) and the debug-only "All rules" list.
