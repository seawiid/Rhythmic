# Evidence → rules (rule version `rules-2026.12.11`)

Source of truth in code: `RhythmicCore/Sources/RhythmicCore/Planning/RuleBook.swift` (text + metadata) and `RuleParameters` (numbers). Changing any number requires bumping `RuleBook.version`. Every plan stores the rule version it was generated with.

**Reviewed:** 2026-11-16. The source claims were re-checked against the live pages on that date (summary below).
**Status:** engineering-validated only. **No clinical validation and no specialist review yet.** All rules marked *Proposed default* need review by a sleep or circadian specialist before anyone outside the project relies on them.

## Rest first (rules-2026.11.3, 2026-11-29)
Good sleep comes first. Light timing does most of the body-clock shifting; sleep stays on local night. These are product choices made with the user after testing real-looking trips. They need specialist review like the other proposed defaults.

**What is unchanged from the guidance:**
- direction of shift;
- adjustment rates (CDC);
- light timing around the body-clock low point;
- 20–30 min naps;
- caffeine cutoff.

**Where it is more conservative than CDC:**
- The pre-trip shift is capped at 1 h total. CDC allows 1 h/day for 2–3 days.

**Where it goes further:**
- Sleep stays on local night from the first night, within 2 h of the usual bedtime. CDC: time sleep, meals and light to the destination time zone, and stay awake during the local day (page checked 2026-11-29).

**Trade-off:**
- The clock may adjust a little more slowly in the first days.
- The aim is to avoid short or badly timed sleep. CDC: sleep loss during travel can worsen jet-lag symptoms (page checked 2026-11-29).

## Basis legend
- **Source-supported**: the rule follows directly from cited guidance or research. It's still general guidance, not an individual prediction.
- **Proposed default**: a product choice inside the range the sources discuss. Needs review.
- **Heuristic**: an engineering simplification needed to produce a schedule at all. Not a scientific claim.

## Rules

| ID | Rule (what the engine does) | Basis | Sources / evidence | Key assumptions |
|---|---|---|---|---|
| S1 | Direction: advance east, delay west. For eastward changes, pick the direction with fewer estimated days (advance at 1 h/day vs delay at 1.5 h/day). Crossover ≈ 9.6 h, so ≥ 10 h east → delay. | Proposed default | CDC Yellow Book (rates); circadian travel review (PMC2829880) | Geography alone isn't a validated rule. Shifts ≥ 10 h show an "uncertain" warning. |
| S2 | Stops under 2 days: the plan doesn't try to move the body clock to local time. Sleep stays on local night within the Z1 limits, caffeine times protect it, and light advice is optional only ("Light helpful"), pointing toward the next stop of 2+ days. Changes < 2 h: follow local time, no circadian light windows. | Source-supported for "don't adapt under ~2 days" (CDC; Lowden & Åkerstedt 1998); sleeping on local night and the optional light are product choices; the 2 h threshold is proposed | CDC Yellow Book; Lowden & Åkerstedt 1998 | CDC gives "e.g. less than 2 days", an example rather than a set threshold. Lowden & Åkerstedt (19 flight attendants, 50 h layover): retaining home-base sleep hours "may reduce jet lag during layover"; cited for "don't shift", not for the sleep times. |
| S3 | Trips in a row share one estimate of the body clock. At every stop of 2 days or more it aims for local time; whatever isn't done when the traveller leaves carries into the next trip, and S1 picks the direction at the next stop from that estimate. Each trip keeps its own plan; the earlier plan ends where the next begins. A trip that leaves from somewhere the last one didn't land isn't linked. (rules-2026.12.4) | Heuristic | — (no source covers chained trips; follows from C2) | Uses the C2 rates at each stop. Holds during flights, connections and short stays. Hand-off at the later of the next trip's first preparation day and the day after the last arrival; if that falls during a ground sleep, at the end of that sleep (rules-2026.12.5). Overlapping trips aren't linked (rules-2026.12.5). A plan covers at most 3 days after its own landing (the end of the 4th local day; a product choice, 2 days before rules-2026.12.8); if the next trip's preparation starts later, the days in between have no plan and the next plan starts at its preparation (rules-2026.12.7). |
| C1 | Estimated body-clock minimum (Tmin) = habitual wake − 3 h. | Heuristic | CDC: "approximately 2–4 hours prior to habitual wake time" | Not a measurement. Worse with irregular sleep, recent travel, or alarms. |
| C2 | After arrival at a stop of 2 days or more, the estimated clock moves 1 h/day (advance) or 1.5 h/day (delay) until it reaches local time. No movement is assumed during travel or at stops under 2 days. | Source-supported (population averages) | CDC Yellow Book | Used only to position windows and the end-of-plan residual. Never shown as a prediction. Applies at every stop of 2 days or more. |
| P1 | Preparation days (2): sleep moves 30 min/day (default "gentle") or 60 min/day, same duration, **capped at 1 h total**. Never before 21:00 or up before 04:00. The model assumes the clock follows, which needs light (see right). | Source-supported (CDC 1 h/day for 2–3 days); 30 min default is proposed | CDC; Eastman et al. 2005 (2 h/day ≈ 1 h/day advance [1.8 vs 1.5 h, n.s.], worse sleep-log measures); Revell & Eastman 2005 (Fig. 3) | Moving bedtime ≠ the clock moving equally. Eastman used ~5000 lux intermittent morning light, which our users won't reproduce. Revell & Eastman 2005 Fig. 3: 1 h/day earlier sleep moved the clock only ~10 min/day in dim light, ~30–35 min/day with bright light after waking; without light expect less shift than the plan shows. Only applies when the estimated clock has settled to local time by the start of the preparation days (always true for the first trip in a row). |
| L1 | Advance: reduce light [Tmin−6 h, Tmin), prioritise [Tmin, Tmin+5 h), helpful [Tmin+5 h, Tmin+8 h). Delay: mirrored. Overlaps resolve as sleep > circadian reduce > prioritise > wind-down > helpful. | Principle source-supported; reduce width source-informed; other widths proposed | CDC; Khalsa et al. 2003 (6.7 h pulse PRC: delays before CBTmin, advances after, peak delay ≈ 4.6 h before, no prolonged dead zone); St Hilaire et al. 2012 (1 h PRC, no extended dead zone); Revell & Eastman 2005 (2 h ~3,500 lux PRC: delays from about DLMO to Tmin, advances from Tmin to about Tmin+7 h); Waterhouse et al. 2007 (6 h seek/avoid windows built from the PRC); Serkh & Forger 2014 (model; doesn't validate our app); PMC2829880 | CDC phrases this as morning vs evening light, not "before/after Tmin". Waterhouse leaves 1 h either side of Tmin; we anchor at Tmin. Eastman & Burgess 2009 put the crossover at Tmin "or a little later". Windows follow the direction the estimate is moving now and stop once it reaches local time (rules-2026.12.4); at stops under 2 days only optional light is shown. When the reduce window falls inside planned sleep it is not drawn in the light lane; the sleep block and the Now card name the time instead, and the sleep block says what to do if you're awake inside it (rules-2026.12.8). Sleep on a flight is excluded: Z6 governs light there. On the first 2 evenings of a westward stop whose light block falls inside the traveller's estimated body night, that block also says why it is there, because sleepiness around the body clock's night is expected and the block is what holds it off. The body-night test, not a local-time one, is what makes the claim true: on a large westward shift the block can sit in the local afternoon (rules-2026.12.9). Inside each prioritise window the plan also names a best 30–60 min slice (see L2), so the window is usable on a working day (rules-2026.12.10). |
| L2 | Says "daylight" when the sun is up at the airport location (NOAA approximation), otherwise "bright indoor light". 30–60 min suggested, as a duration inside the window. A screen is never presented as equivalent. Never look at the sun; no sunglasses while driving. | Proposed default | CDC; Eastman 2005 protocol | 30–60 min isn't an established equivalent dose across weather and conditions. Each prioritise-light block of 40 min or more **on the ground** also names a best 30–60 min slice in its note: advancing, 2 h after the estimated low point (Revell & Eastman 2005 peak about 2 h; Khalsa 2003 about 4 h); delaying, 3 h before it (Revell & Eastman deepest about 1–2 h before; Khalsa about 4.6 h before). Where the window is cut by a flight, a sunrise or sleep, the first hour of what is left is named instead. The note also adds an indoor fallback, stated as weaker than daylight. Blocks on a flight get neither sentence: the timeline draws their times in the zone of the place last landed, while the block's own zone switches to the destination at takeoff, so a clock time named there would contradict the slot. The slice is a proposed default inside the ranges the curves give, a usability choice and not a measured optimum (rules-2026.12.10). |
| L3 | Dim light in the hour before main sleep. Since 2026.11.3 it **takes precedence** over light-seeking: light advice stops when the hour before sleep starts. Since 2026.12.2 it also shows before main sleep on a flight (before that, only ground sleep got it, leaving an empty hour). Light windows can otherwise fall at any hour. | Proposed default | General sleep guidance (CDC) | For westward trips this trims the last hour of evening light. 1 h rather than 2 h, to keep most of that light. |
| Z1 | Destination nights keep habitual duration. Bedtime = local habitual bedtime shifted toward the body clock by max(0, residual − 2 h advance / 3 h delay), **capped at 2 h**, in 15 min steps. Guardrails: not before 21:00 local, not up before 04:00 local. They only limit a shift and never move the user's own usual times. | Proposed default | CDC (time sleep to the destination; protect sleep), PMC2829880 | The allowance, cap and guardrail values are product choices. "Toward the body clock" uses the estimate carried from earlier trips. |
| Z2 | Main sleep on a flight is only planned during the biological night (body-clock sleep window −1 h / +2 h), and only when the flight takes the place of a night in bed (Z5). | Heuristic (product rule) | — | Usable flight time excludes the first 30 min and the last 45 min. |
| Z3 | Ground sleep ends ≥ 3 h before departure. The first hour after landing stays free. | Heuristic | — | An early flight can still need an earlier wake than the 1 h limit. |
| Z4 | Landing during the local night: sleep from landing + 1 h until the earlier of (usual or planned wake + 2 h) and (start + usual length). Planned only if ≥ 3 h fits. | Proposed default | CDC (time sleep to the destination) | — |
| Z6 | Moving later (westward), main sleep on a flight starts 1 h before the estimated body-clock low point (C1) rather than at the usual bedtime. Before it, the L1 delay-light window applies. It ends at the earliest of: usual length, 2 h after the estimated body-clock wake (low point + 3 h, same sleep-in as Z4), or 45 min before landing. All times come from the traveller's own usual sleep. (rules-2026.12.2) | Proposed default | CDC (during flight, time sleep and light to the destination); L1 principle; Zulley et al. 1981; Czeisler et al. 1980; Duffy et al. 1999 | The 1 h lead and 2 h sleep-in are product choices; no source gives these exact numbers. Fully on destination night would mean staying awake through the low point, where light pushes the clock the wrong way. |
| Z7 | When main flight sleep ends ≥ 3 h before the descent (landing − 45 min), an optional rest window covers the last 1.5 h before the descent (about 20–90 min suggested). | Heuristic | — (product rule) | Optional; doesn't change the main sleep or the light windows. |
| Z5 | A flight or layover sleep is main sleep only if it's ≥ 3 h and the next ground night starts ≥ 8 h after it. Otherwise it's an optional rest: a window of up to 3 h, about 20–90 min suggested. | Proposed default | — (product rule: sleep in a bed on local night) | Thresholds are product choices. |
| N1 | Optional nap *window* (≤ 3 h, late in the allowed range, ending ≥ 5 h before main sleep) when the awake span ≥ max(16 h, usual waking day + 1.5 h). Suggested 20–30 min. | Source-supported (20–30 min); thresholds proposed | CDC | Optional. Never notified. Two further triggers, both product choices with no source behind the numbers. **Short night** (rules-2026.12.9): the day after a night the plan itself schedules shorter than usual sleep by at least 30% of it or 45 min, whichever is larger — raised from 10% in rules-2026.12.11. **Body clock** (rules-2026.12.11): the day after a night whose sleep the plan starts later than halfway through the estimated body night, or schedules not at all. The two were changed together and measured together: at 30% the short-night trigger fires almost only on cut-short flight sleep, and the body-clock trigger is what covers the trip C arrival night the field check raised — a night that is near-normal in length (6 h 05 of a usual 7 h, a 13% deficit) but ends at 00:55 local when the body clock reads about 05:55. The midpoint was chosen over two alternatives that were also measured: literal body-clock midnight fires on ordinary nights for a late-bedtime sleeper (12 of 15 days on test chain D), and the C1 low point never fires for the 00:30–08:00 profile, who is asleep by then. |
| K1 | Caffeine permitted (users only) until 8 h before main sleep (10 h if sensitive), then "avoid". | Proposed default | CDC (sample schedule: stop 6 h before bed); Gardiner 2025 (n = 23 young men; 400 mg disrupted sleep even at 12 h; 100 mg showed no significant effect at 4 h); FDA (400 mg/day reference, not a target) | 8 h is more conservative than CDC's example and isn't a universal threshold. Dose matters but isn't tracked. Non-users are never told to start. |
| K2 | No caffeine in the hour before an optional nap window. | Proposed default | — | — |
| K3 | Context: evening caffeine delayed circadian timing in a small study, so there's no evening caffeine. No "minutes shifted per cup" is modelled. | Source-supported | Burke 2015 (n = 5; ~200 mg 3 h before bed → ~40 min delay) | — |
| M1 | Melatonin at bedtime, only if the traveller opted in: one dose 30 min before sleep (at sleep start on a night landing) on the nights in a bed after landing at a stop of 2+ days, while the plan is still moving the body clock, in both directions. No doses before the trip, on flights or layovers, at stops under 2 days, or once the estimate reaches local time. Advice only: the C2 rates are unchanged. (rules-2026.12.6) | Source-supported for a dose near bedtime at the destination; proposed default for the 30 min lead, the nights chosen and including westward nights | Cochrane (Herxheimer & Petrie 2002); AASM 2007 (Standard); CDC 2026; Burgess 2008, 2010; Revell & Eastman 2005; PMC2829880; Chan 2021 | Eastward bedtime falls on the advance part of the curve when the body clock is about 3–9 h behind (our reading, not stated by the authors); people vary (DLMO-to-bedtime −0.3 to 5.8 h). Westward benefit is smaller, and the researchers who built the curves leave melatonin out of westward plans. Not medical advice. |
| M2 | The melatonin cautions: shown when the setting is turned on and in each dose's details. Pregnancy and breastfeeding, epilepsy, blood thinners and other medicines, children; sleepiness (no driving or machinery for 4–5 h); alcohol; supplement content can differ from the label. | Source-supported | NCCIH 2024; NHS (reviewed 2026-11-06); MedlinePlus (reviewed 2026-12-03); Erland & Saxena 2017; Cohen 2023; CDC | The 4–5 h figure is from MedlinePlus; NHS gives no number. |
| M3 | **Test setting.** Afternoon dose: on days the plan is moving the body clock earlier (stop nights after flying east, and eastward preparation days) one 0.5 mg dose about 4.5 h before the body clock's bedtime, instead of the bedtime dose. Never before 12:00 local, never in a flight or sleep, one dose a day. If it isn't at least 30 min before the bedtime dose would be, the bedtime dose stays (stop nights) or there is no dose (preparation days). (rules-2026.12.6) | Source-supported for the dose and timing when advancing; proposed default for using it after landing and before the trip, the 12:00 floor, the 30 min margin and one dose a day | Eastman & Burgess 2009 (PMC2829880); Revell 2006; Burgess 2010; Cochrane | The lab studies paired the dose with bright morning light and a 1 h/day earlier sleep schedule; the plan's preparation moves bedtime by at most 1 h, so the extra shift will be smaller. The body clock's bedtime is an estimate. The estimate still uses the C2 rates. May change or be removed. |

## Explicitly deferred
- **Melatonin on flights**: not in v0.6.0.
- **Missed-sleep adaptation, sleep logging, wearables.**

## Source check (2026-11-16)
- **CDC Yellow Book, jet lag:**
  - Nadir "approximately 2–4 hours prior to habitual wake time".
  - Adaptation 1.5 h/day west, 1 h/day east.
  - Shift sleep 1 h/day for 2–3 days before travel.
  - Trips < 2 days: avoid adapting.
  - Naps 20–30 min.
  - Caffeine: example cutoff 6 h before bed.
- **Eastman 2005:** 2 h/day vs 1 h/day gave 1.8 vs 1.5 h phase advance (not significant). Sleep-log measures were worse at 2 h/day; actigraphy showed no difference.
- **Gardiner 2025:** n = 23 healthy young men. 400 mg at 12 h: sleep onset +15 min, deep sleep −21 min. 100 mg showed no significant effect at any timing.
- **Burke 2015:** n = 5. About a double espresso 3 h before bed delayed melatonin onset by ~40 min.
- **FDA:** 400 mg/day "not generally associated with negative effects" for most healthy adults. Sensitivity varies.

## Source check (2026-11-30, light window width)
- **Khalsa et al. 2003** (6.7 h, ~10,000 lux pulses):
  - Delays when the pulse is centred before CBTmin, advances after.
  - Rapid transition near CBTmin; "no prolonged 'dead zone'".
  - Peak delay 2.7 h at about 4.6 h before CBTmin; peak advance 2.3 h at about 4 h after.
  - The melatonin-profile midpoint averaged 4.05 h before habitual wake (range 2.7–5.8 h). The paper puts that midpoint about 2 h before CBTmin, so CBTmin itself is roughly 2 h before wake in this sample. (Corrected 2026-11-30: an earlier draft labelled the 4.05 h as CBTmin.)
- **St Hilaire et al. 2012** (1 h pulses, timed from DLMO):
  - Significant delays for light onset from about 2 h before to 6 h after DLMO.
  - Crossovers about 3 h before and 9 h after DLMO.
  - "no evidence of an extended 'dead zone'".
- **Waterhouse et al. 2007:**
  - Seek/avoid table "based on the phase-response curve to light", assuming Tmin 04:00.
  - Every window is 6 h. Avoid ≈ Tmin+1 to +7 h when delaying, Tmin−7 to −1 h when advancing.
- **Revell & Eastman 2005** (figures read 2026-11-30):
  - Fig. 1 light PRC (2 h, ~3,500 lux pulses; Tmin estimated as DLMO + 7 h):
    - delays for pulses from about DLMO to Tmin, deepest about 1–2 h before Tmin;
    - advances from Tmin to about 7 h after, peak about 2 h after;
    - zero crossing slightly after Tmin;
    - the midday flat part is drawn dashed (extrapolated, not measured).
  - Fig. 3, sleep/dark advanced 1 h/day for 3 days (data from Burgess 2003 and Revell 2005):
    - the clock advanced about 10 min/day in dim light;
    - about 30–35 min/day with intermittent bright light for 3.5 h after waking;
    - about 40 min/day with continuous bright light.
- **Eastman & Burgess 2009 (PMC2829880):**
  - Crossover "around the time of the Tmin or a little later".
  - Tmin "about 3 to 4.5 h before wake time".
  - Westward: avoid bright light after waking; no hour count given in the text.

## Source check (2026-12-25, best light slice, rules-2026.12.10)
No new source was read and no new figure is used: this uses only the 2026-11-30 light-window-width check above.
- **Advancing:** Revell & Eastman 2005 put the peak about 2 h after Tmin, and Khalsa 2003 put the peak advance about 4 h after CBTmin. The slice starts 2 h after the estimated low point, at the earlier end, which is also the more usable one.
- **Delaying:** Revell & Eastman 2005 put the deepest delay about 1–2 h before Tmin, and Khalsa 2003 about 4.6 h before CBTmin. The slice starts 3 h before the estimated low point, between the two and earlier in the evening.
- The pulses differ (2 h at ~3,500 lux against 6.7 h at ~10,000 lux), so the slice position is a proposed default inside the ranges, not a measured optimum.
- The plan doc's earlier guess, that for an advance the slice is the start of the window, is not supported by these curves: the advance region peaks after the low point, not at it.

## Source check (2026-11-30, westward flight sleep, rules-2026.12.2)
Prompted by A1: the plan had an early riser (usual 22:00–05:00) sleep 03:00–10:00 SGT on the plane, with a blank hour before it.
- **Zulley, Wever & Aschoff 1981** (Pflügers Arch 391:314–318; isolation, n = 20; full text read):
  - Synchronized subjects fell asleep on average 1.34 h (± 1.97 h) *before* the rectal temperature minimum and woke about 6.94 h after it.
  - Desynchronized subjects: sleep that began about 10 h before the minimum lasted > 15 h; sleep that began several hours after it lasted < 4 h.
  - Used for: starting flight sleep 1 h before the estimated low point, and expecting sleep that starts this late to run short.
- **Czeisler et al. 1980** (Science 210:1264–1267; abstract only): sleep length correlated with the temperature-rhythm phase at bedtime, not with prior time awake.
- **Åkerstedt & Gillberg 1981** (abstracts only): sleep after morning bedtimes was about half as long as after evening bedtimes. Supporting only; not cited in the app.
- **Duffy, Dijk, Hall & Czeisler 1999** (J Investig Med 47(3); text read, young men, n = 10 morning vs 13 evening types):
  - CBTmin to habitual wake: 3.3 ± 1.06 h in morning types vs 2.26 ± 0.97 h in evening types (p < 0.03). Morning types "woke at a later circadian phase".
  - Older morning types: 1.53 ± 1.89 h, closer to young evening types.
  - Used for: early risers have less room to sleep in past their body-clock wake. C1's 3 h stays (inside CDC's 2–4 h); no chronotype or age input is added, since usual wake time already carries most of the difference. Note the study's morning types woke about 07:50, later than some users.
- **Baehr, Revelle & Eastman 2000** (J Sleep Res 9:117–127; summary only, full text not read): Tmin near mid-sleep on average, moving toward wake in more evening-type people. Agrees with Duffy on direction; not cited in the app.
- **Light in the hour before the low point:** Revell & Eastman 2005 put the deepest delay about 1–2 h before Tmin; Khalsa 2003 put it about 4.6 h before (longer pulses). L4 already kept that hour free of light advice before sleep, so starting sleep 1 h earlier gives up little.

## Source check (2026-12-09, back-to-back trips, rules-2026.12.4)
- **CDC Yellow Book 2026, Jet Lag Disorder** (read in full):
  - Figure 7.4.1 (jet lag tips, from a WRAIR one-pager): "For short trips (e.g. less than 2 days), avoid adapting to the new time zone." The "e.g." makes 2 days an example, not a set threshold.
  - Introduction, in the AASM list: "Maintaining home-base (local) sleep hours during short-trips where adaptation would be limited." No number given.
  - Nothing on multi-stop or back-to-back trips. Rates 1.5 h/day west, 1 h/day east (unchanged).
- **Lowden & Åkerstedt 1998**, Chronobiol Int 15(4):365–376, doi 10.3109/07420529808998696 (abstract via Europe PMC; full text not read): 19 flight attendants, Copenhagen → Los Angeles (−9 h), 50 h layover, flown twice: local sleep times vs home-base sleep hours. Jet lag and sleepiness were much lower during the layover with home-base hours, but not after getting home. The authors say retaining home-base sleep "may reduce jet lag during layover". Supports not adapting on a ~2-day stop; Rhythmic still sleeps on local night for practicality (a product choice), so it's cited for "don't shift", not for the sleep times.
- **Eastman & Burgess 2009** (PMC2829880, already cited): no guidance on short or back-to-back trips. One worked example (9-day trip) keeps a slightly earlier schedule while away to make the return easier. Noted, **not adopted**: stops of 2+ days adjust fully to local time.
- **No source** gives a rule for 2–4 day stops or chained trips. Carrying the estimate between trips (S3) is a heuristic that follows from C2.

## Source check (2026-12-09, melatonin, rules-2026.12.6)
Read directly unless marked. "Abstract only" and "via summary" items aren't relied on for any number the app shows.

**Timing curves (how melatonin moves the clock)**
- **Burgess, Revell & Eastman 2008**, J Physiol 586(2):639–647, PMC2375577 (full text). 3 mg, 3 days. Peak advance 4.6 h before the melatonin onset (DLMO), "in the afternoon"; peak delay 11.1 h after it, "shortly after the usual time of morning awakening". "A dead zone of minimal phase shift (less than 0.5 h) starting at about the DLMO and continuing through the first half of sleep." "If 3 mg of exogenous melatonin is taken just prior to usual bedtime, as a sleep aid, there are minimal phase advances of less than 0.5 h in 3 days." Melatonin near the end of sleep "could inadvertently delay the circadian clock". Erratum (J Physiol 586(6):1777) not read.
- **Burgess, Revell, Molina & Eastman 2010**, J Clin Endocrinol Metab 95(7):3325–3331, **PMC2928909** (full text; the earlier plan's PMC2928905 is a different paper). 0.5 mg: advance peak 3.3 h before DLMO, delay trough 13.6 h after. 0.5 mg "shows minimal phase shifts from about the time of the baseline DLMO to about the time of habitual wake". "Both PRCs show that taking melatonin at bedtime, as a sleep aid, will have a relatively minor effect on circadian phase." DLMO-to-bedtime averaged 2.7 h but ranged −0.3 to 5.8 h.
- **Revell et al. 2006**, J Clin Endocrinol Metab 91(1):54–59, PMC3841985 (author manuscript). Sleep advanced 1 h/day, morning bright light, afternoon melatonin: 3-day advance 1.7 h placebo, 2.5 h with 0.5 mg, 2.6 h with 3 mg; Table 1, 34 / 50 / 52 min/day. No significant sleepiness difference; the authors recommend 0.5 mg.
- **Revell & Eastman 2005**, J Biol Rhythms 20(4):353–365, PMC3841977 (author manuscript). "For 6 time zones east, bedtime in the new time zone is 6 h earlier, and thus taking melatonin at that time coincides with the maximum phase advance." With more or fewer zones the bedtime dose falls "at less optimal times". Fig. 3 (bar chart, read approximately): about 12 min/day in dim light, about 30–34 with intermittent bright light, about 50 with light plus 0.5 mg. The text says "almost 1 h/day". (Corrects the earlier plan, which put the 50 min/day in Fig. 1; Fig. 1 is the light and melatonin curves.) No westward melatonin advice.
- **Eastman & Burgess 2009**, Sleep Med Clin 4(2):241–255, PMC2829880. Advancing: "Take the 0.5 mg dose 2 h before the DLMO, 4.5 h before sleep or 9 h before the Tmin." "Melatonin taken 1 or 2 hours before usual sleep onset and in the first half of the usual sleep episode will not greatly phase shift the clock." Westward: left out of the plan, because "we have no experimental evidence that it would increase the phase delay produced by the bright light before bed", and 3 mg "could make him sleepy".
- **Lewy et al. 1998**, Chronobiol Int 15(1):71–83 (abstract only): the melatonin curve "appears to be about 12h out of phase with the PRC to light". Not cited for numbers.
- **Burgess et al. 2003**, J Biol Rhythms 18(4):318–328, PMC1262683: 3-day advance 0.6 h in dim light, 1.5 h with intermittent bright light, 2.1 h continuous (light only, no melatonin).
- **Our reading, not stated by the authors:**
  - Bedtime is about DLMO + 2.5–3 h. With the body clock r hours behind local time (eastward), local bedtime falls at about DLMO + 2.75 − r. That is the advance part of the curve for r of about 3 to 9 h, which is where the plan advances (S1 switches to moving later at 9.6 h).
  - Westward, local bedtime falls at DLMO + 2.75 + r: the low-effect zone, or the start of the delay part for large r. Never the advance part.
  - So a bedtime dose never works against the plan's direction.

**Melatonin for sleep after flying**
- **Herxheimer & Petrie 2002**, Cochrane Database Syst Rev CD001520 (current abstract via PMC8958662; status on the Cochrane Library couldn't be opened; last search 2008):
  - "taken close to the target bedtime at the destination (10pm to midnight), decreased jet‐lag from flights crossing five or more time zones";
  - "Daily doses of melatonin between 0.5 and 5mg are similarly effective, except that people fall asleep faster and sleep better after 5mg than 0.5mg. Doses above 5mg appear to be no more effective";
  - "The benefit is likely to be greater the more time zones are crossed, and less for westward flights";
  - taken "early in the day, it is liable to cause sleepiness and delay adaptation";
  - "people with epilepsy, and patients taking warfarin may come to harm".
  - It recommends melatonin for adults crossing 5 or more zones; "Travellers crossing 2‐4 time zones can also use it if need be."
- **CDC Yellow Book 2026, Jet Lag Disorder** (read in full):
  - "0.5–1 mg is often sufficient to produce a circadian shift. It is not recommended to take high-dose melatonin (>5mg)";
  - "taking it at the wrong time can increase misalignment";
  - "taking melatonin when endogenous melatonin is high (body clock time 12–5 a.m.) is not as effective";
  - eastward figure: "Take melatonin 90 min before bed";
  - arrival tips, eastward: "Take melatonin prior to bedtime (there is limited data on how melatonin interacts with other medications)";
  - the amount "may vary from what is printed on the label".
- **Morgenthaler et al. 2007 (AASM practice parameters)**, Sleep 30(11):1445–1459, PMC2082098 (abstract + AASM summary PDF): "Melatonin administered at the appropriate time is indicated to reduce symptoms of jet lag and improve sleep following travel across multiple time zones." Level: **Standard**. (Body text read via summary: doses 0.5–10 mg at bedtime; two westward trials of 12+ zones found benefit.)
- **Chan, Wang & Allman-Farinelli 2021**, Nutrients 13(3):961, PMC8002180 (full text). Meta-analysis: less self-reported jet lag eastbound (SMD −0.76, 5 studies) and westbound (−0.66, 4 studies). "Most studies examining melatonin were classified as having a high risk of bias"; no recommendation made.

**Safety**
- **NCCIH, Melatonin: What You Need To Know** (May 2024):
  - short-term use "appears to be safe for most people", and long-term safety "is lacking";
  - mild side effects: headache, dizziness, nausea, sleepiness;
  - "people with epilepsy and those taking blood thinner medications need to be under medical supervision";
  - pregnant or nursing: see a provider first;
  - children: speak with a provider first;
  - may stay active longer in older people.
- **MedlinePlus, Melatonin** (reviewed 12/03/2026; licensed text, so paraphrase only):
  - don't drive or use machinery for 4–5 hours after taking it (the only source giving a number);
  - avoid in pregnancy, while trying to conceive, and while breastfeeding;
  - interactions include anticoagulants and warfarin, anticonvulsants, fluvoxamine, sedatives, diabetes and blood-pressure medicines, immunosuppressants, and birth-control pills;
  - may worsen depression and bleeding disorders.
- **NHS, Melatonin** (reviewed 6 Nov 2026; paraphrased):
  - don't drive, cycle or use machinery after taking it, and wait until you no longer feel sleepy;
  - may not suit people with epilepsy, liver or kidney problems, or autoimmune conditions;
  - not usually used in pregnancy or breastfeeding;
  - interactions include warfarin, fluvoxamine, carbamazepine, sleeping pills, the combined pill, HRT and NSAIDs;
  - avoid alcohol.
- **Erland & Saxena 2017**, J Clin Sleep Med 13(2):275–281, PMC5263083: 31 supplements, content −83% to +478% of the label; more than 71% not within 10% of the label; 26% contained serotonin.
- **Cohen et al. 2023**, JAMA 329(16):1401–1402, PMC10130950: 25 gummies, 74–347% of the label, one with none; 22 of 25 mislabelled.
