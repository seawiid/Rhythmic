# Phase 5 — Optional melatonin → v0.6.0 (design + build plan)

Written 2026-12-09 (Opus, with the user). This is the coding spec for Phase 5 in `docs/NEXT-UPDATE.md`. Every decision is made here, so build exactly this. If something doesn't fit the code, stop and report back. Don't redesign it. Never name other jet-lag apps in tracked files, commits or the PR.

This spec and the updated `docs/NEXT-UPDATE.md` are uncommitted in the working tree when you start. Carry them onto the new branch and make them your first commit.

## Context

Melatonin was deferred in v1 because the sleep-promoting and clock-shifting uses need different doses and timing, and safety and product quality needed a review. The evidence review is now done (below). The user takes melatonin at bedtime and wanted to know whether that's right. The sources say it is for the nights after landing, especially eastward, and that's the design. The user also wants to try the afternoon dose the researchers use for moving the clock earlier, so it's included as an opt-in test setting (decision 6).

## Decisions (made with the user, 2026-12-09)

1. **Opt-in, off by default:** a setting "I use melatonin". With it off, every plan is exactly what it is today.
2. **One dose per night, at bedtime:** 30 min before planned sleep, on the nights in a bed after you land at a stop of 2 days or more, while the plan is still moving your body clock toward local time. It ends when the estimate reaches local time.
3. **Both directions.** Eastward, a bedtime dose falls in the body's late afternoon or early evening, so it helps sleep *and* moves the clock earlier. Westward it's a sleep aid with a smaller benefit; by the timing curves it doesn't push the clock the wrong way. Trips of 10 h or more east, which the plan moves later (rule S1), count as westward.
4. **No doses:**
   - before the trip (preparation nights or usual nights at home), except the afternoon test dose on eastward preparation days (decision 6);
   - on flights or layovers;
   - at stops under 2 days;
   - once the estimate has reached local time.
5. **Dose wording:** "A low dose: 0.5–1 mg is usually enough. Don't take more than 5 mg."
6. **Afternoon dose, as a test setting (added 2026-12-09 at the user's request, so they can try it).**
   - **Setting:** "Afternoon dose (test)", under "I use melatonin" and only shown when that's on. Off by default.
   - **When it's on:** on days when the plan is moving the body clock **earlier**, there is one 0.5 mg dose about **4.5 h before the body clock's bedtime**, instead of the bedtime dose. Those days are:
     - the eastward preparation days at home whose bedtime has moved earlier (P1);
     - stop days after landing.
   - **Why:** this is the timing the researchers use to advance the clock: "Take the 0.5 mg dose 2 h before the DLMO, 4.5 h before sleep" (Eastman & Burgess 2009). In the lab, with morning light, it gave about 50 vs 34 min/day (Revell 2006).
   - **Fallback:** if that time isn't at least 30 min before the planned bedtime dose, the bedtime dose stays. That happens while the body clock is still far behind, because the bedtime dose then already falls on the advance part of the curve.
   - **Never:**
     - more than one dose a day;
     - before 12:00 local (Cochrane: early in the day it "is liable to cause sleepiness and delay adaptation");
     - on a flight or during sleep;
     - on days when the plan moves the clock later (westward, or 10 h+ east via S1).
     Westward days keep the bedtime dose.
   - **Whether to keep it:** the user decides after testing. If they don't, remove the setting and M3 before a public release; the bedtime design doesn't depend on it.
7. **The body-clock model is unchanged.** It keeps the fixed rates (1 h/day earlier, 1.5 h/day later), because the app can't know whether a dose was taken. Melatonin adds timing advice only.
8. **Cautions** are shown once when the setting is turned on, and in the dose's details (text below).

## Evidence checked (2026-12-09) — for the user to review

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

## Rules (rules version `rules-2026.12.6`)

Set `RuleBook.version = "rules-2026.12.6"` and `RuleBook.reviewed` to the build date. Keep `RuleBook.all` and `docs/EVIDENCE.md` in step.

- **M1 — Melatonin at bedtime (only if you use it).**
  - **Explanation:** "If you use melatonin, the plan shows when to take it: 30 minutes before bed on the nights after you land, while your body clock is still catching up. After flying east, a bedtime dose falls in your body's early evening, so it helps you sleep and moves your clock earlier. After flying west it mainly helps you sleep. A low dose (0.5–1 mg) is usually enough; don't take more than 5 mg."
  - **Basis:** source-supported for a dose near bedtime at the destination (Cochrane; AASM, Standard; CDC). Proposed default for the 30 min lead, the nights chosen, and including westward nights.
  - **Sources:** cochrane2002, cdc, aasm2007, burgess2008, burgess2010, revell2005, sack2010 (PMC2829880), chan2021.
  - **Evidence type:** "Systematic review + clinical guideline + human melatonin phase-response studies".
  - **Assumptions:** "Advice only: the body-clock estimate still uses the C2 rates, because the app can't know whether a dose was taken. Eastward bedtime falls on the advance part of the melatonin response curve when the body clock is about 3–9 h behind; the curve positions are estimates from your usual sleep, and people vary (DLMO-to-bedtime ranged −0.3 to 5.8 h in Burgess 2010). Westward benefit is smaller (Cochrane), and the researchers who built these curves leave melatonin out of westward plans. No doses before the trip, on flights, at stops under 2 days, or once the estimate reaches local time. Not medical advice: check with a doctor or pharmacist."
- **M2 — Melatonin cautions.**
  - **Explanation:** the caution text below.
  - **Basis:** source-supported.
  - **Sources:** nccih, nhs, medlineplus, erland2017, cohen2023, cdc.
  - **Evidence type:** "Official health information + product-testing studies".
  - **Assumptions:** "The 4–5 h no-driving figure is from MedlinePlus; NHS gives no number."
- **M3 — Afternoon melatonin dose (test setting).**
  - **Explanation:** "If you turn on the afternoon dose, then on days your body clock is moving earlier (after flying east, and the preparation days before an eastward trip) the plan shows one 0.5 mg dose about 4½ hours before your body clock's bedtime instead of the bedtime dose. Researchers use this timing to move the clock earlier. It's never before midday, and while your body clock is still far behind, the bedtime dose stays, because it already does the same job. This setting is being tested."
  - **Basis:** source-supported for the dose and timing when advancing (Eastman & Burgess 2009; Revell 2006; Burgess 2010 curve). Proposed default for using it after landing as well as before the trip, the 12:00 floor, the 30 min fallback margin, and one dose a day.
  - **Sources:** sack2010 (PMC2829880), revell2006, burgess2010, herxheimer2002.
  - **Evidence type:** "Human laboratory phase-shift studies".
  - **Assumptions:** "The lab studies paired the afternoon dose with bright morning light and a sleep schedule moved 1 h a day before travel. The plan's preparation moves bedtime by at most 1 h, so the extra shift will be smaller. The body clock's bedtime is estimated from your usual bedtime and the plan's estimate, and people vary. The estimate still uses the C2 rates, so the plan doesn't show a faster adjustment. 0.5 mg can still make you sleepy (no driving for 4–5 h). Test setting: may change or be removed."
- **Source constants** to add (`static let`):
  - `herxheimer2002 = "Herxheimer & Petrie 2002, Cochrane CD001520 — https://doi.org/10.1002/14651858.CD001520"`
  - `aasm2007 = "Morgenthaler et al. 2007, Sleep 30(11) — https://pmc.ncbi.nlm.nih.gov/articles/PMC2082098/"`
  - `burgess2008 = "Burgess, Revell & Eastman 2008, J Physiol 586(2) — https://pmc.ncbi.nlm.nih.gov/articles/PMC2375577/"`
  - `burgess2010 = "Burgess et al. 2010, J Clin Endocrinol Metab 95(7) — https://pmc.ncbi.nlm.nih.gov/articles/PMC2928909/"`
  - `revell2006 = "Revell et al. 2006, J Clin Endocrinol Metab 91(1) — https://pmc.ncbi.nlm.nih.gov/articles/PMC3841985/"`
  - `chan2021 = "Chan et al. 2021, Nutrients 13(3):961 — https://pmc.ncbi.nlm.nih.gov/articles/PMC8002180/"`
  - `nccih = "NCCIH, Melatonin: What You Need To Know — https://www.nccih.nih.gov/health/melatonin-what-you-need-to-know"`
  - `nhsMelatonin = "NHS, Melatonin — https://www.nhs.uk/medicines/melatonin/"`
  - `medlineplus = "MedlinePlus, Melatonin — https://medlineplus.gov/druginfo/natural/940.html"`
  - `erland2017 = "Erland & Saxena 2017, J Clin Sleep Med 13(2) — https://pmc.ncbi.nlm.nih.gov/articles/PMC5263083/"`
  - `cohen2023 = "Cohen et al. 2023, JAMA 329(16) — https://pmc.ncbi.nlm.nih.gov/articles/PMC10130950/"`
  - Use `herxheimer2002` where M1 says cochrane2002.
- **`RuleParameters`:**
  - `public var melatoninLeadMinutes = 30.0 // rules-2026.12.6 (M1)`
  - `public var melatoninAfternoonHoursBeforeBodyBed = 4.5 // M3`
  - `public var melatoninEarliestLocalMinutes = 12.0 * 60 // M3: never before midday`
  - `public var melatoninAfternoonMarginMinutes = 30.0 // M3: otherwise keep the bedtime dose`
- **`EVIDENCE.md`:**
  - add M1, M2 and M3 rows (mark M3 "test setting");
  - replace the melatonin bullet in "Explicitly deferred" with: "**Melatonin on flights**: not in v0.6.0.";
  - add a "Source check (2026-12-09, melatonin, rules-2026.12.6)" section with the bullets under "Evidence checked" above;
  - bump the header to `rules-2026.12.6`.

### Caution text (one source of truth: `RuleBook` or a `MelatoninCaution` constant in `RhythmicCore`, used by both the app sheet and M2)

> Melatonin isn't right for everyone. Check with a doctor or pharmacist before using it, especially if you're pregnant, trying to get pregnant or breastfeeding; if you have epilepsy, a bleeding disorder, an autoimmune condition, liver or kidney problems, or depression; or if you take any medicine (for example blood thinners such as warfarin, seizure medicines, fluvoxamine, sleeping pills, diabetes or blood-pressure medicines, medicines that suppress the immune system, or hormonal contraception or HRT). It isn't for children unless a doctor advises it.
>
> It can make you sleepy. Don't drive or use machinery for 4–5 hours after a dose, or while you still feel sleepy, and avoid alcohol with it.
>
> Supplements often don't contain what the label says, so buy from a pharmacy.

Don't mention where melatonin is sold, or prescription rules, or how the rules differ by country, anywhere in the app or the rules (the user's decision, 2026-12-09).

## Engine design (`RhythmicCore`)

### 1. Preferences — `Models/Preferences.swift`
- Add `public var usesMelatonin: Bool` and `public var melatoninAfternoonDose: Bool` (both default `false`), plus `init` parameters with those defaults. The afternoon setting only counts when `usesMelatonin` is on, and turning `usesMelatonin` off in the app also turns it off.
- Saved preferences without these keys must decode: add a custom `init(from:)` that uses `decodeIfPresent(…) ?? false` for both, and keep every existing key's behaviour (including ignoring `homeZoneID` / `showHomeTime`). `Store.load` falls back to an empty state if decoding fails, which would wipe the user's settings, so test this.
- `Preferences` is part of `planID`, so turning the setting on or off regenerates plans. Nothing else needed.

### 2. Block kind — `Models/Plan.swift`
- Add `case melatonin` to `BlockKind`, lane `.caffeine` (the side lane), with the comment `// timing advice, only when the traveller opted in (M1)`.
- The app's `switch`es over `BlockKind` must handle it (compiler-driven).

### 3. Builder — `Planning/Planner.swift`, in `makeBlocks()` after sleeps are final
Only when `prefs.usesMelatonin`. For every sleep piece `s` in the final `sleeps` list:
- **Which nights:** `s.segmentID == nil` and `s.rules.contains("Z1")`. That covers stop nights and Z4 arrival nights, and excludes preparation nights, nights at home and flight or layover sleep.
- **Body clock still adjusting, at a stop of 2 days or more:** `let (sign, gentle) = track.lightState(at: s.span.start)`, and require `sign != 0 && !gentle`.
- **Span:**
  - Z4 arrival night (`s.rules.contains("Z4")`): `[s.start, s.start + 15 min]`. The traveller has just landed and may be on the way from the airport, so the dose is taken once in bed.
  - Otherwise: `[s.start − melatoninLeadMinutes, s.start]`.
- **Block:**
  - `kind: .melatonin`, `title: "Melatonin"`, `rules: ["M1", "M2"]`, `optional: false`, `segmentID: nil`;
  - `detail` (Z4): "Take it once you're in bed: a low dose, 0.5–1 mg is usually enough. Don't drive for 4–5 h after.";
  - `detail` (otherwise): "Take it now, 30 min before bed: a low dose, 0.5–1 mg is usually enough. Don't drive for 4–5 h after.";
  - `recommendedMinutes: nil`;
  - id: `"melatonin-<start>"` via `block(...)`.
### 3b. Afternoon dose (M3) — same place, only when `prefs.usesMelatonin && prefs.melatoninAfternoonDose`
Work night by night over the final `sleeps`, deciding at most one dose per night. The afternoon dose belongs to the night it comes before.
- **Candidate nights:**
  - **(a) stop nights:** the M1 nights above, where additionally `sign > 0`;
  - **(b) eastward preparation nights:** `s.segmentID == nil` and `s.rules.contains("P1")`, for trip `k` with `track.p1[k]` having `sign > 0` and `step > 0`, and `track.lightState(at: s.span.start)` not gentle. (Only nights whose bedtime has actually moved carry "P1".)
- **Body clock's bedtime for that night:**
  - `zone` = the stop's zone for (a), or trip `k`'s origin for (b);
  - `evening` = `Zone.startOfLocalDay(s.span.start.adding(hours: -12), zone)`;
  - `m = track.misalignment(zone: zone, at: s.span.start)`;
  - `bodyBed = sched.usualBedtime(on: evening, zone: zone).adding(hours: m)`.
  On a preparation night this is the moved bedtime; after flying east it's later than local bedtime.
- **Dose time:**
  - `t = bodyBed − melatoninAfternoonHoursBeforeBodyBed`;
  - then `t = max(t, 12:00 local on evening in zone)`.
- **Use the afternoon dose only if all of these hold:**
  - `t ≤ s.span.start − (melatoninLeadMinutes + melatoninAfternoonMarginMinutes)`, i.e. at least 30 min before the bedtime dose would be;
  - the stop's arrival (for (a)) is before `t`;
  - `t` is not inside any flight segment or any sleep piece;
  - `t` is after the end of the previous ground sleep.
- **Otherwise:**
  - (a) keeps its M1 bedtime dose (or the Z4 in-bed dose);
  - (b) gets no dose.
- **Block:**
  - span `[t, t + 15 min]`, `kind: .melatonin`, `title: "Melatonin"`, `rules: ["M3", "M2"]`;
  - `detail`: "Take 0.5 mg now, about 4½ hours before your body clock's bedtime. This low dose helps move your clock earlier. It can make you sleepy: don't drive for 4–5 h after.";
  - id `"melatonin-<start>"`.
  - No M1 block on that night.
- Nights with `sign < 0` (westward, or 10 h+ east planned later) never get M3, only M1.

### 3c. Slicing
- Slicing and `joinTouchingLight` are unchanged (melatonin isn't joinable). A dose that falls on a hand-off belongs to the slice that contains its start, the same clip as other blocks. Check that a 30 min block cut by a boundary doesn't appear in two plans as two pieces; if it does, keep it whole in the slice that holds `s.start`.
- With `usesMelatonin == false` the output must be **byte-identical** to rules-2026.12.5 apart from `ruleVersion`/`id`. With `melatoninAfternoonDose == false`, the doses are exactly the M1 design.

### 4. Reminders — `Notifications/NotificationPlanner.swift`
- For each `.melatonin` block: `Raw(date: b.start, priority: 3, title: "Melatonin", body: <see below>)`.
  - Normal night: "Take your melatonin now. Bed in 30 minutes."
  - Z4 night: "Take your melatonin once you're in bed."
  - Afternoon dose (M3): "Take 0.5 mg melatonin now to help move your body clock earlier. Don't drive for 4–5 hours."
- Priority 3 so it leads when merged with "Bedtime in 30 minutes" (same instant). The merged result reads e.g. title "Melatonin", body "Take your melatonin now. Bed in 30 minutes. Bedtime in 30 minutes." That repeats itself, so special-case the merge: when a melatonin reminder merges with a bedtime reminder, the body is "Take your melatonin now, then dim the lights and start winding down." plus the bedtime reminder's "last night" sentence if present.
- The Z4 reminder fires at sleep start, which the "nothing during main sleep" filter (`TimeSpan.contains` is start-inclusive) would drop. Exempt `.melatonin` reminders from that filter.
- Optional nudges still never notify; melatonin isn't optional (the user opted in).

### 5. Warnings
None added. Cautions live in M2 and the app sheet.

## App changes (`App/Rhythmic`)
- **Settings (`SetupViews.swift`):** a new section "Melatonin" after Caffeine.
  - Toggle "I use melatonin".
  - Footer: "Off unless you use it. The plan then shows when to take it, at bedtime after you land. It doesn't change how fast your body clock is estimated to adjust."
  - Turning it on opens a sheet (`.presentationDetents([.medium, .large])`) with the caution text and two buttons, "Turn on" and "Cancel". It's only set if the user taps "Turn on". Turning it off needs no confirmation.
  - Add a "Melatonin cautions" row under the toggle, when on, that reopens the text read-only.
  - When "I use melatonin" is on, also show a toggle "Afternoon dose (test)", off by default.
    - Footer: "For trips east. On days your body clock is moving earlier, including the days before you leave, the plan shows one 0.5 mg dose about 4½ hours before your body clock's bedtime instead of the bedtime dose. It can make you sleepy in the afternoon. Being tested: it may change or be removed."
    - No extra confirmation; the cautions were already accepted.
    - Turning "I use melatonin" off turns it off too.
- **Onboarding:** don't add it there. It stays a setting.
- **Timeline (`TimelineView.swift`, `Theme.swift`):**
  - Show `.melatonin` in the side (caffeine) lane as a compact marker: icon `pills.fill`, no text label. It's drawn above any caffeine block it overlaps, at its exact time, and the minimum tap height is the existing small-block minimum.
  - `TimelineLayout.caffeineLane` already picks it up through the lane. Make sure overlapping side-lane items both render (melatonin on top) rather than one hiding the other.
  - Colours: a muted violet (light `0xE6E0F2` / dark `0x3A3350`, accent `0x5B4B8A` / `0xC9BCF0`).
  - Legend name "Melatonin".
- **Tap pop-up (`BlockDetail`):** title, detail, then a "Cautions" disclosure with the caution text. No sources, matching v0.3.5.
- **NOW card:** no change (it follows the main lane).
- **"How this plan works" (`AboutPlan`, `PlanView.swift`):**
  - When the setting is on, add: "Melatonin: 30 minutes before bed on the nights after you land, while your body clock catches up."
  - When the afternoon dose is also on, add: "Afternoon dose (test): on days your body clock is moving earlier, one 0.5 mg dose about 4½ hours before your body clock's bedtime instead."
  - In "Not included in this version", change "Melatonin, adjusting after missed sleep…" to "Adjusting after missed sleep, sleep tracking or wearables, and live airline delays." The legend list gains `.melatonin` only when the setting is on.

## Test trips and expected results (demo sleep 22:00–05:00, gentle, melatonin on)

Record the actual dose times in `docs/TEST-TRIPS.md` (a "Melatonin (rules-2026.12.6)" note per trip). If a count below differs, stop and report.

- **Trip C, outbound** (SIN → DOH → EBB, lands Thu 10 Dec 23:55 EAT; westward, later): the Z4 arrival night has a dose at sleep start (about Fri 00:55 EAT, in bed). The Fri 11 and Sat 12 Entebbe nights (return plan's slice) have doses 30 min before bed. No dose on Sun 13 night (the estimate reaches EAT about Sun 16:00, and the traveller is flying).
- **Trip C, return** (lands SIN Mon 14 Dec 14:55; eastward, earlier, about 5 h): doses 30 min before bed on Mon 14, Tue 15 and Wed 16 (the Wed dose is inside the plan if bedtime is before Thu 00:00 SGT). No dose on the Tue 8 / Wed 9 preparation nights.
- **Trip A1** (SIN → LHR, lands Sun 6 Dec 05:55; westward): doses on the London nights in A1's plan. None on Thu 3 to Sat 5 (preparation and travel).
- **Trip D:** no doses in Entebbe after the estimate reaches local time (about Sat 9 Jan early morning); none in Addis or Windhoek on trips 2 and 3 (0 h and −1 h, nothing to shift); none on the Windhoek preparation nights; doses on the SIN nights after Mon 18 Jan.
- **Out-and-back short (engine only):** no dose in London (stop under 2 days).
- **Melatonin off:** every test trip identical to rules-2026.12.5.
- **Afternoon dose on** (record actual times in `docs/TEST-TRIPS.md`; the times below are rough, from dose ≈ 17:30 local + hours the body clock is still behind):
  - **Trip C, return (east about 5 h):** the first SIN night(s) keep the bedtime dose (body clock still about 4–5 h behind). Later nights get an afternoon or early-evening dose that moves about 1 h earlier each day, around 20:00–21:00 by Wed 16.
  - **Trip C, outbound, and trip A1 (westward):** unchanged from the bedtime design.
  - **Trip D:** if trip 4 (Windhoek → Singapore, east) has preparation nights moving earlier, those days get an afternoon dose around 17:00 Windhoek time. The SIN nights after Mon 18 Jan follow the trip C return pattern.
  - **Out-and-back short:** no doses.

## Engine tests (`RhythmicCore/Tests`, new `MelatoninTests.swift`)
1. **Off changes nothing:** the golden tests pass unchanged with `usesMelatonin == false` (they already ignore `id` and `ruleVersion`).
2. **On, across the six golden sleep profiles × trips A1, B, C (both), D and the out-and-back:**
   - every `.melatonin` block ends at the start of a ground main sleep with rule Z1, or (Z4) starts at one;
   - at most one per night;
   - none before the first arrival of the trip whose stop it is;
   - none inside a flight;
   - none at a short stop;
   - none after the stop's `settleAt`;
   - no other block changes compared with the plan with melatonin off.
3. **Counts for trip C** as above (demo profile).
4. **Large eastward jump** (≥ 10 h east, planned later by S1): doses still appear (westward case); none on any night where `track.lightState` is 0.
5. **Decoding:** a `Preferences` JSON without `usesMelatonin` decodes to `false`; one with `homeZoneID` still decodes.
6. **Reminders:**
   - a melatonin reminder exists at each dose and leads a merged bedtime reminder with the special-cased body;
   - the Z4 dose reminder isn't dropped by the during-sleep filter;
   - with the setting off, the reminders are identical to today's.
7. **Plan id** changes when either setting changes.
8. **Afternoon dose**, across the six golden sleep profiles × all trips, plus one eastward trip from home with preparation ("standard" and "gentle"):
   - never more than one `.melatonin` block per night;
   - every M3 dose is on a day with `sign > 0`, at or after 12:00 local, at least 60 min before that night's sleep start, and not inside a flight or a sleep;
   - nights with `sign < 0` are identical to the M3-off plan;
   - with `preTravelShift == .off`, no preparation-day doses;
   - the dose time follows each profile's own bedtime (a 01:00 sleeper's dose is later than a 22:00 sleeper's), so it isn't fixed to the demo profile;
   - with `melatoninAfternoonDose` on but `usesMelatonin` off, no doses at all.
9. **Afternoon reminder** exists at each M3 dose and isn't merged into a bedtime reminder.

## Build order (Sonnet)
1. Stash the Team ID change in `project.pbxproj`. Branch `feature/melatonin` from `main` (v0.5.0). First commit: this spec + `docs/NEXT-UPDATE.md`.
2. Preferences + decoding test (commit).
3. `BlockKind.melatonin`, Builder, RuleParameters, version bump; golden tests still pass with it off (commit).
4. RuleBook M1/M2, the caution constant, `EVIDENCE.md` (commit).
5. NotificationPlanner + tests (commit).
6. `MelatoninTests` (commit).
7. App: setting + sheet, timeline marker, pop-up, AboutPlan; `docs/TEST-TRIPS.md` notes (commit).

## Verification
- `cd RhythmicCore && swift test`: all green, including the golden tests.
- Simulator (iPhone 17 Pro Max), You → Testing → Add test trips. Check:
  - turning the setting on shows the sheet and Cancel leaves it off;
  - with it on, trip C's return nights in Singapore and Entebbe nights show the pill marker 30 min before sleep;
  - the pop-up shows the dose and cautions;
  - "How this plan works" changes;
  - with it off, nothing shows;
  - with "Afternoon dose (test)" on, trip C's later Singapore days show the marker in the late afternoon or evening instead of before bed.

  Note the results in `docs/TEST-TRIPS.md`. Trip C only shows in the Trips list until 15 Dec; after that, check it in the engine tests only.
- Tag the tested tip `v0.6.0-beta.1`, open the PR (no other app names), and ask the user to review the evidence section. Never merge it yourself. After the user merges, tag `main` `v0.6.0`.

## Critical files
- `RhythmicCore/Sources/RhythmicCore/Models/Preferences.swift`, `Models/Plan.swift`
- `RhythmicCore/Sources/RhythmicCore/Planning/Planner.swift`, `Planning/RuleBook.swift`
- `RhythmicCore/Sources/RhythmicCore/Notifications/NotificationPlanner.swift`
- `App/Rhythmic/Views/SetupViews.swift`, `Views/TimelineView.swift`, `Views/Theme.swift`, `Views/PlanView.swift`
- `docs/EVIDENCE.md`, `docs/TEST-TRIPS.md`, `docs/NEXT-UPDATE.md`
