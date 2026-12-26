import Foundation

/// Evidence metadata for every scheduling rule. Shown behind the optional "Why?" sheet,
/// and mirrored in docs/EVIDENCE.md. Rule *values* live in `RuleParameters`.
public struct Rule: Codable, Hashable, Sendable, Identifiable {
    public enum Basis: String, Codable, Sendable {
        /// Directly supported by the cited guidance/research (still general guidance, not clinical validation).
        case sourceSupported = "Source-supported"
        /// A product default chosen within the range sources discuss; needs expert review.
        case proposedDefault = "Proposed default — needs review"
        /// Engineering simplification needed to make a schedule; not a scientific claim.
        case heuristic = "Heuristic"
    }

    public var id: String
    public var title: String
    public var plainExplanation: String
    public var basis: Basis
    public var sources: [String]
    public var evidenceType: String
    public var assumptions: String
    public var reviewed: String
}

public enum RuleBook {
    public static let version = "rules-2026.12.11"
    static let reviewed = "2026-12-26"

    static let cdc = "CDC Yellow Book 2026, Jet Lag Disorder — https://www.cdc.gov/yellow-book/hcp/travel-air-sea/jet-lag-disorder.html"
    static let eastman2005 = "Eastman et al. 2005, Sleep 28(1) — https://pmc.ncbi.nlm.nih.gov/articles/PMC1249488/"
    static let serkh2014 = "Serkh & Forger 2014, PLOS Comput Biol — https://journals.plos.org/ploscompbiol/article?id=10.1371/journal.pcbi.1003523"
    static let sack2010 = "Circadian travel review (PMC2829880) — https://pmc.ncbi.nlm.nih.gov/articles/PMC2829880/"
    static let gardiner2025 = "Gardiner et al. 2025, Sleep 48(4) — https://pmc.ncbi.nlm.nih.gov/articles/PMC11985402/"
    static let burke2015 = "Burke et al. 2015, Sci Transl Med — https://pmc.ncbi.nlm.nih.gov/articles/PMC4657156/"
    static let khalsa2003 = "Khalsa et al. 2003, J Physiol 549(3) — https://pmc.ncbi.nlm.nih.gov/articles/PMC2342968/"
    static let stHilaire2012 = "St Hilaire et al. 2012, J Physiol 590(13) — https://pmc.ncbi.nlm.nih.gov/articles/PMC3406389/"
    static let zulley1981 = "Zulley, Wever & Aschoff 1981, Pflügers Arch 391:314–318 — https://doi.org/10.1007/BF00581514"
    static let czeisler1980 = "Czeisler et al. 1980, Science 210:1264–1267 — https://pubmed.ncbi.nlm.nih.gov/7434029/"
    static let duffy1999 = "Duffy et al. 1999, J Investig Med 47(3) — https://pmc.ncbi.nlm.nih.gov/articles/PMC8530273/"
    static let waterhouse2007 = "Waterhouse et al. 2007, Lancet 369:1117–1129 — https://doi.org/10.1016/S0140-6736(07)60529-7"
    static let revell2005 = "Revell & Eastman 2005, J Biol Rhythms 20(4) — https://pubmed.ncbi.nlm.nih.gov/16077154/"
    static let lowden1998 = "Lowden & Åkerstedt 1998, Chronobiol Int 15(4):365–376 — https://doi.org/10.3109/07420529808998696"
    static let fda = "FDA, Spilling the Beans (2024) — https://www.fda.gov/consumers/consumer-updates/spilling-beans-how-much-caffeine-too-much"

    static let herxheimer2002 = "Herxheimer & Petrie 2002, Cochrane CD001520 — https://doi.org/10.1002/14651858.CD001520"
    static let aasm2007 = "Morgenthaler et al. 2007, Sleep 30(11) — https://pmc.ncbi.nlm.nih.gov/articles/PMC2082098/"
    static let burgess2008 = "Burgess, Revell & Eastman 2008, J Physiol 586(2) — https://pmc.ncbi.nlm.nih.gov/articles/PMC2375577/"
    static let burgess2010 = "Burgess et al. 2010, J Clin Endocrinol Metab 95(7) — https://pmc.ncbi.nlm.nih.gov/articles/PMC2928909/"
    static let revell2006 = "Revell et al. 2006, J Clin Endocrinol Metab 91(1) — https://pmc.ncbi.nlm.nih.gov/articles/PMC3841985/"
    static let chan2021 = "Chan et al. 2021, Nutrients 13(3):961 — https://pmc.ncbi.nlm.nih.gov/articles/PMC8002180/"
    static let nccih = "NCCIH, Melatonin: What You Need To Know — https://www.nccih.nih.gov/health/melatonin-what-you-need-to-know"
    static let nhsMelatonin = "NHS, Melatonin — https://www.nhs.uk/medicines/melatonin/"
    static let medlineplus = "MedlinePlus, Melatonin — https://medlineplus.gov/druginfo/natural/940.html"
    static let erland2017 = "Erland & Saxena 2017, J Clin Sleep Med 13(2) — https://pmc.ncbi.nlm.nih.gov/articles/PMC5263083/"
    static let cohen2023 = "Cohen et al. 2023, JAMA 329(16) — https://pmc.ncbi.nlm.nih.gov/articles/PMC10130950/"

    public static let all: [Rule] = [
        Rule(id: "S1", title: "Direction of shift",
             plainExplanation: "Travelling east usually means moving your body clock earlier; west, later. For very large eastward jumps the plan may move your clock later instead, because that can take a similar number of days.",
             basis: .proposedDefault, sources: [cdc, sack2010],
             evidenceType: "Clinical guidance + review; direction threshold is our calculation from CDC population averages",
             assumptions: "Choose the direction with fewer estimated days at 1 h/day (advance) vs 1.5 h/day (delay). Crossover ≈ 9.6 h east. Geography alone is not a validated decision rule; flagged as uncertain for shifts ≥ 10 h.",
             reviewed: reviewed),
        Rule(id: "S2", title: "Short stays and small changes",
             plainExplanation: "If you're somewhere for under 2 days, the plan doesn't try to move your body clock to local time. You still sleep on local night, within the usual limits, and the caffeine times protect that sleep. Any light advice is optional and points toward your next longer stop. Time changes under 2 hours get a simple local-time plan.",
             basis: .sourceSupported, sources: [cdc, lowden1998],
             evidenceType: "Clinical guidance (for short trips, e.g. less than 2 days, avoid adapting) + a small field study of airline crew on a 50 h layover",
             assumptions: "Source-supported for not adapting on a short stay; CDC gives 2 days as an example, not a set threshold. Sleeping on local night and the optional light are product choices. The < 2 h threshold for 'small change' is a proposed default.",
             reviewed: reviewed),
        Rule(id: "S3", title: "Trips in a row",
             plainExplanation: "When trips follow each other, the plan carries your estimated body clock from one trip to the next. At every stop of 2 days or more it aims for local time; whatever isn't done by the time you leave carries into the next trip. Each trip has its own plan, and one hands over to the next. A plan covers at most 2 days after its own landing: if the next trip's plan starts later than that, the days in between have no plan, and the next plan picks up from the carried estimate.",
             basis: .heuristic, sources: [cdc],
             evidenceType: "Product rule. No source covers chained trips; it follows from the average rates in rule C2.",
             assumptions: "Uses the C2 rates at each stop and holds during flights, connections and short stays. Direction at each stop is chosen by S1 from the carried estimate. A trip that leaves from somewhere the last one didn't land (a flight is missing) starts from usual sleep, because the body clock can't be known.",
             reviewed: reviewed),
        Rule(id: "C1", title: "Estimated body-clock low point",
             plainExplanation: "Your body clock's low point is estimated as about 3 hours before your usual wake time. It's an estimate from your habits, not a measurement.",
             basis: .heuristic, sources: [cdc],
             evidenceType: "Clinical guidance gives 2–4 h before habitual wake; midpoint used",
             assumptions: "Less reliable with irregular sleep, recent travel, alarms/forced waking.",
             reviewed: reviewed),
        Rule(id: "C2", title: "Estimated adjustment after arrival",
             plainExplanation: "After arrival, the plan assumes an average adjustment of about 1 hour per day when moving earlier and 1.5 hours per day when moving later. Individuals vary; this only positions the light windows.",
             basis: .sourceSupported, sources: [cdc],
             evidenceType: "Clinical guidance (population averages)",
             assumptions: "Not an individual prediction. No adjustment is assumed while travelling. Applies at every stop of 2 days or more. Holds during flights, connections and stops under 2 days.",
             reviewed: reviewed),
        Rule(id: "P1", title: "Shift sleep before you travel",
             plainExplanation: "On the two preparation days, bedtime and wake time move a little toward the destination while keeping your usual amount of sleep. The total move is at most 1 hour, so you set off rested rather than short of sleep. The light windows on these days matter: moving bedtime alone shifts your body clock much less.",
             basis: .sourceSupported, sources: [cdc, eastman2005, revell2005],
             evidenceType: "Clinical guidance (1 h/day for 2–3 days) + small lab study",
             assumptions: "Eastman 2005: 2 h/day gave no significantly larger advance than 1 h/day and worsened some sleep-log measures. Default 30 min/day ('gentle') is a proposed, more conservative choice. Rest first: the total pre-trip move is capped at 1 h (CDC allows up to 1 h/day for 2–3 days), and never before 21:00 or after an alarm before 04:00. Pre-trip shifting is a small share of a large time change; light after arrival does most of the work. The plan assumes the clock follows the sleep shift. That needs light: moving sleep 1 h/day earlier moved the clock only ~10 min/day in dim light, but ~30–35 min/day with bright light after waking (Revell & Eastman 2005, Fig. 3). Without the light, expect less pre-trip shift than the plan shows. Only when the estimated body clock has settled to local time by the start of the preparation days (always true for the first trip in a row).",
             reviewed: reviewed),
        Rule(id: "L1", title: "Timing of light",
             plainExplanation: "Light after your body clock's low point moves it earlier; light before it moves it later. So the plan schedules bright light on one side and keeps light low for about 6 hours on the other, depending on which way you need to shift. If that window falls while you're asleep, the sleep block tells you what to do if you're awake inside it.",
             basis: .sourceSupported, sources: [cdc, khalsa2003, stHilaire2012, revell2005, waterhouse2007, serkh2014, sack2010],
             evidenceType: "Clinical guidance, human light-response studies, review, published model",
             assumptions: "Reduce window 6 h (the width used in the Waterhouse 2007 light table; human light-response curves show no long insensitive gap). Prioritise 5 h and helpful 3 h are proposed defaults, not validated doses. Windows are anchored at the estimated low point (C1), which is itself an estimate. Windows follow the direction the estimate is moving now, and stop once it reaches local time. At stops under 2 days only optional light is shown. When the reduce window falls inside planned sleep it is not drawn in the light lane; the sleep block and the Now card name the time instead (rules-2026.12.8). Sleep on a flight is excluded: rule Z6 governs light there. On the first 2 evenings of a westward stop whose light block falls inside the traveller's estimated body night, that block also says why it is there, because sleepiness around the body clock's night is expected and the block is what holds it off. The body-night test, not a local-time one, is what makes the claim true: on a large westward shift the block can sit in the local afternoon (rules-2026.12.9).",
             reviewed: reviewed),
        Rule(id: "L2", title: "Daylight vs bright light",
             plainExplanation: "When the sun is up where you are, the plan suggests daylight outdoors. Otherwise it suggests bright indoor light. A phone or laptop screen is not equivalent to daylight. Never look at the sun, and don't reduce visibility while driving or doing anything safety-critical. Because a whole window is hard to use on a working day, the plan also names the best 30–60 min inside it, and what to do if you can't get outside then.",
             basis: .proposedDefault, sources: [cdc, eastman2005],
             evidenceType: "Guidance + lab protocol (intermittent ~5000 lux)",
             assumptions: "30–60 min outdoors is a practical suggestion, not an established equivalent dose. Sunrise/sunset is calculated for the airport location. The named slice is a proposed default inside the ranges the response curves give: advancing, Khalsa 2003 peaks about 4 h after the low point and Revell & Eastman 2005 about 2 h after, so the slice starts 2 h after it; delaying, the two put the deepest effect 4.6 h and 1–2 h before, so the slice starts 3 h before it. Naming a slice is a usability choice, not a measured optimum, and the rest of the window still helps. Only blocks on the ground name one: the timeline draws an in-flight block's times in the zone of the place last landed, so a clock time named there would contradict the slot it sits on (rules-2026.12.10). The indoor fallback is explicitly weaker than daylight (L2 already refuses to present a screen as equivalent).",
             reviewed: reviewed),
        Rule(id: "L3", title: "Dim light before bed",
             plainExplanation: "Keep lights low in the hour before planned sleep. Light advice stops when this hour starts, so it doesn't make falling asleep harder.",
             basis: .proposedDefault, sources: [cdc],
             evidenceType: "General sleep guidance",
             assumptions: "Takes precedence over light-seeking in that hour (rules-2026.11.3). Applies before sleep on a flight as well as on the ground (rules-2026.12.2). Light windows can otherwise fall at any hour the plan needs.",
             reviewed: reviewed),
        Rule(id: "Z1", title: "Protect a realistic sleep opportunity",
             plainExplanation: "Each night keeps your usual sleep length and stays on local night. After arrival, bedtime is at most 2 hours from your usual one, never before 21:00, and you never get up before 04:00 unless a flight needs it. Light timing does the rest of the shifting.",
             basis: .proposedDefault, sources: [cdc, sack2010],
             evidenceType: "Guidance principle; the step sizes are our defaults",
             assumptions: "Bedtime = usual local bedtime moved toward the body clock by (estimated gap − 2 h earlier shift / 3 h later shift), capped at 2 h, in 15 min steps. The 21:00 / 04:00 guardrails limit a shift but never move your own usual times. CDC advises timing sleep to the destination time zone; the 2 h cap and guardrails are product choices. 'Toward the body clock' uses the estimate carried from earlier trips.",
             reviewed: reviewed),
        Rule(id: "Z2", title: "Sleep on flights",
             plainExplanation: "The plan doesn't rely on sleeping on a flight during your biological daytime. Main sleep on a flight is only planned during your biological night, and only when the flight takes the place of a night in bed (see Z5).",
             basis: .heuristic, sources: [],
             evidenceType: "Product rule",
             assumptions: "Usable flight time excludes the first 30 min after departure and the last 45 min before landing.",
             reviewed: reviewed),
        Rule(id: "Z3", title: "Getting to the airport",
             plainExplanation: "Sleep before a flight ends at least 3 hours before departure.",
             basis: .heuristic, sources: [],
             evidenceType: "Practical assumption",
             assumptions: "3 h for check-in and travel. The first hour after landing is left free for arrival.",
             reviewed: reviewed),
        Rule(id: "Z4", title: "Sleep when you land at night",
             plainExplanation: "If you land during the local night, the plan has you go to bed about an hour after landing, and sleeping in up to 2 hours past your usual wake time is fine.",
             basis: .proposedDefault, sources: [cdc],
             evidenceType: "Guidance principle (time sleep to the destination; protect sleep); the timings are our defaults",
             assumptions: "Planned only when at least 3 h of sleep fits before the sleep-in limit. Lasts no longer than your usual sleep.",
             reviewed: reviewed),
        Rule(id: "Z5", title: "Rest on the plane, sleep in a bed",
             plainExplanation: "When a night in a bed follows soon after a flight, the plan doesn't schedule main sleep on that flight. It offers an optional rest instead, so you're ready to sleep at night when you arrive.",
             basis: .proposedDefault, sources: [cdc],
             evidenceType: "Product rule favouring sleep on local night",
             assumptions: "Flight or layover sleep becomes an optional rest (window up to 3 h, about 20–90 min suggested) when a ground night starts within 8 h of it, or when less than 3 h of it fits.",
             reviewed: reviewed),
        Rule(id: "Z6", title: "Flying west overnight: sleep later on the plane",
             plainExplanation: "When you need to move your body clock later, the plan keeps you awake with light on the flight until shortly before your body clock's low point, then has you sleep. Light before that point moves the clock later; light after it would move it earlier, the wrong way. The times come from your own usual sleep, and the sleep ends close to when your body expects to wake, because sleep that starts this late in your body's night tends to be short.",
             basis: .proposedDefault, sources: [cdc, sack2010, zulley1981, czeisler1980, duffy1999],
             evidenceType: "Guidance (time in-flight sleep to the destination) + light-timing principle (rule L1) + sleep length depends on body-clock phase at bedtime",
             assumptions: "Sleep starts 1 h before the estimated low point (rule C1; people on a normal rhythm fall asleep about 1.3 h before it). It ends at the earliest of: your usual sleep length, 2 h after your estimated body-clock wake (low point + 3 h, the same sleep-in as rule Z4), or 45 min before landing. The 1 h and 2 h are product choices. Eastward flights are unchanged: their sleep already ends near the low point, followed by light.",
             reviewed: reviewed),
        Rule(id: "Z7", title: "Rest before landing",
             plainExplanation: "If you've slept early on a long flight and there are still hours to go, the plan offers an optional rest shortly before landing. It's a chance to rest, not a must, and it can make the day after you land easier.",
             basis: .heuristic, sources: [],
             evidenceType: "Product rule",
             assumptions: "Offered when main sleep on a flight ends at least 3 h before the descent (landing − 45 min). The window is the last 1.5 h before the descent; about 20–90 min suggested. Thresholds are product choices, not evidence-based doses.",
             reviewed: reviewed),
        Rule(id: "N1", title: "Optional short naps",
             plainExplanation: "On long days, the plan shows a window where a short nap (about 20 minutes) is OK. The window is when it's fine to nap, not how long to sleep. Getting enough rest matters more than following the plan exactly. A window is also offered on the day after a night the plan itself schedules short, and on the day after a night the plan keeps you up past the middle of your body clock's night.",
             basis: .sourceSupported, sources: [cdc],
             evidenceType: "Clinical guidance (20–30 min naps; longer naps may disrupt night sleep)",
             assumptions: "Offered when a day is at least 1.5 h longer than your usual waking day (and at least 16 h), ending at least 5 h before main sleep. Up to 3 h, placed late in the allowed range. Thresholds are proposed defaults. A night shorter than the traveller's usual sleep by at least 30% of it, or 45 min, whichever is larger, makes the next day eligible even when it isn't a long day (rules-2026.12.9, fraction raised from 10% in rules-2026.12.11). A third trigger (rules-2026.12.11): if the plan starts a night's sleep later than halfway through that body night, or schedules no sleep in it at all, the day after is eligible. All three are product thresholds, not clinical ones, and no source supports the numbers. 30% and the halfway point were chosen together: at 30% the short-night trigger fires only on cut-short flight sleep, and the body-clock trigger is what covers an arrival night that is near-normal in length but ends deep in the body night, which is the case the first trip field check raised.",
             reviewed: reviewed),
        Rule(id: "K1", title: "Caffeine cutoff",
             plainExplanation: "Caffeine is fine earlier in the day if you already use it. Stop about 8 hours before planned sleep (10 if you're sensitive). 'Permitted' doesn't mean drink continuously.",
             basis: .proposedDefault, sources: [cdc, gardiner2025, fda],
             evidenceType: "Guidance (CDC example: 6 h) + small RCT (n=23 young men: 400 mg disrupted sleep even 12 h before bed; 100 mg showed no significant effect)",
             assumptions: "8 h is more conservative than CDC's 6 h example and isn't a universal safe threshold. Dose matters; FDA's 400 mg/day is a reference for most adults, not a target. Non-users are never told to start.",
             reviewed: reviewed),
        Rule(id: "K2", title: "No caffeine right before a nap",
             plainExplanation: "Caffeine isn't suggested in the hour before an optional nap window.",
             basis: .proposedDefault, sources: [],
             evidenceType: "Product rule",
             assumptions: "Avoids encouraging coffee just because a nap is far from night-time sleep.",
             reviewed: reviewed),
        Rule(id: "K3", title: "Evening caffeine can shift your clock",
             plainExplanation: "Caffeine in the evening has delayed body-clock timing in a small lab study. That's another reason the plan stops caffeine well before bed.",
             basis: .sourceSupported, sources: [burke2015],
             evidenceType: "Small lab study (n=5)",
             assumptions: "No specific shift per cup is modelled.",
             reviewed: reviewed),
        Rule(id: "M1", title: "Melatonin at bedtime (only if you use it)",
             plainExplanation: "If you use melatonin, the plan shows when to take it: 30 minutes before bed on the nights after you land, while your body clock is still catching up. After flying east, a bedtime dose falls in your body's early evening, so it helps you sleep and moves your clock earlier. After flying west it mainly helps you sleep. A low dose (0.5–1 mg) is usually enough; don't take more than 5 mg.",
             basis: .sourceSupported, sources: [herxheimer2002, cdc, aasm2007, burgess2008, burgess2010, revell2005, sack2010, chan2021],
             evidenceType: "Systematic review + clinical guideline + human melatonin phase-response studies",
             assumptions: "Source-supported for a dose near bedtime at the destination (Cochrane; AASM, Standard; CDC). Proposed default for the 30 min lead, the nights chosen, and including westward nights. Advice only: the body-clock estimate still uses the C2 rates, because the app can't know whether a dose was taken. Eastward bedtime falls on the advance part of the melatonin response curve when the body clock is about 3–9 h behind; the curve positions are estimates from your usual sleep, and people vary (DLMO-to-bedtime ranged −0.3 to 5.8 h in Burgess 2010). Westward benefit is smaller (Cochrane), and the researchers who built these curves leave melatonin out of westward plans. No doses before the trip, on flights, at stops under 2 days, or once the estimate reaches local time. Not medical advice: check with a doctor or pharmacist.",
             reviewed: reviewed),
        Rule(id: "M2", title: "Melatonin cautions",
             plainExplanation: MelatoninCaution.text,
             basis: .sourceSupported, sources: [nccih, nhsMelatonin, medlineplus, erland2017, cohen2023, cdc],
             evidenceType: "Official health information + product-testing studies",
             assumptions: "The 4–5 h no-driving figure is from MedlinePlus; NHS gives no number.",
             reviewed: reviewed),
        Rule(id: "M3", title: "Afternoon melatonin dose (test setting)",
             plainExplanation: "If you turn on the afternoon dose, then on days your body clock is moving earlier (after flying east, and the preparation days before an eastward trip) the plan shows one 0.5 mg dose about 4½ hours before your body clock's bedtime instead of the bedtime dose. Researchers use this timing to move the clock earlier. It's never before midday, and while your body clock is still far behind, the bedtime dose stays, because it already does the same job. This setting is being tested.",
             basis: .sourceSupported, sources: [sack2010, revell2006, burgess2010, herxheimer2002],
             evidenceType: "Human laboratory phase-shift studies",
             assumptions: "Source-supported for the dose and timing when advancing (Eastman & Burgess 2009; Revell 2006; Burgess 2010 curve). Proposed default for using it after landing as well as before the trip, the 12:00 floor, the 30 min fallback margin, and one dose a day. The lab studies paired the afternoon dose with bright morning light and a sleep schedule moved 1 h a day before travel. The plan's preparation moves bedtime by at most 1 h, so the extra shift will be smaller. The body clock's bedtime is estimated from your usual bedtime and the plan's estimate, and people vary. The estimate still uses the C2 rates, so the plan doesn't show a faster adjustment. 0.5 mg can still make you sleepy (no driving for 4–5 h). Test setting: may change or be removed.",
             reviewed: reviewed),
    ]

    public static func rule(_ id: String) -> Rule? { all.first { $0.id == id } }
}

/// The melatonin cautions (rule M2). One source of truth: the app's sheet and the plan pop-up show this text.
public enum MelatoninCaution {
    public static let paragraphs: [String] = [
        "Melatonin isn't right for everyone. Check with a doctor or pharmacist before using it, especially if you're pregnant, trying to get pregnant or breastfeeding; if you have epilepsy, a bleeding disorder, an autoimmune condition, liver or kidney problems, or depression; or if you take any medicine (for example blood thinners such as warfarin, seizure medicines, fluvoxamine, sleeping pills, diabetes or blood-pressure medicines, medicines that suppress the immune system, or hormonal contraception or HRT). It isn't for children unless a doctor advises it.",
        "It can make you sleepy. Don't drive or use machinery for 4–5 hours after a dose, or while you still feel sleepy, and avoid alcohol with it.",
    ]
    public static var text: String { paragraphs.joined(separator: "\n\n") }
}

/// Numeric parameters for a rule version. Changing any value requires bumping `RuleBook.version`.
public struct RuleParameters: Sendable {
    public var tminHoursBeforeWake = 3.0
    public var advanceRatePerDay = 1.0
    public var delayRatePerDay = 1.5
    public var smallChangeThreshold = 2.0
    public var largeShiftWarning = 10.0
    public var preparationDays = 2
    public var postArrivalDays = 2
    public var advanceSleepAllowance = 2.0
    public var delaySleepAllowance = 3.0
    public var airportBufferHours = 3.0
    public var arrivalBufferHours = 1.0
    public var flightSettleMinutes = 30.0
    public var flightDescentMinutes = 45.0
    public var bodyNightLateExtensionHours = 2.0
    public var napAwakeThresholdHours = 16.0
    public var napExtraAwakeHours = 1.5
    public var napMinGapBeforeSleepHours = 5.0
    public var napWindowMaxHours = 3.0
    public var caffeineCutoffHours = 8.0
    public var caffeineCutoffSensitiveHours = 10.0
    public var caffeineBeforeNapHours = 1.0
    public var windDownHours = 1.0
    public var shortStayDays = 2.0
    // Rest first (rules-2026.11.3)
    public var maxPreTravelShiftHours = 1.0
    public var groundMaxShiftHours = 2.0
    public var earliestBedtimeMinutes = 21.0 * 60
    public var earliestWakeMinutes = 4.0 * 60
    public var arrivalSleepInHours = 2.0
    public var arrivalSleepMinHours = 3.0
    public var flightMainSleepMinHours = 3.0
    public var flightSleepMinGapHours = 8.0
    public var restWindowMaxHours = 3.0
    public var noLightBeforeSleepHours = 1.0
    // rules-2026.12.1
    public var lightReduceHours = 6.0
    public var preLandingRestMinGapHours = 3.0
    public var preLandingRestHours = 1.5
    // rules-2026.12.2 (Z6): westward flight sleep starts 1 h before the estimated low point and
    // ends no more than 2 h after the estimated body-clock wake (same sleep-in as Z4).
    public var flightSleepLeadHours = 1.0
    public var flightSleepInHours = 2.0

    // rules-2026.12.4 (S3): the estimate counts as settled to a zone within this many hours.
    public var settledThresholdHours = 0.5

    // rules-2026.12.6 (M1, M3): optional melatonin.
    public var melatoninLeadMinutes = 30.0 // rules-2026.12.6 (M1)
    public var melatoninAfternoonHoursBeforeBodyBed = 4.5 // M3
    public var melatoninEarliestLocalMinutes = 12.0 * 60 // M3: never before midday
    public var melatoninAfternoonMarginMinutes = 30.0 // M3: otherwise keep the bedtime dose

    // rules-2026.12.9
    /// A night the plan schedules shorter than the traveller's usual sleep by at least this fraction of
    /// it, or by `shortNightMinDeficitHours`, whichever is larger, makes the next day eligible for an
    /// optional nap window even when it isn't a long day (rule N1, rules-2026.12.9; raised from 0.10 to
    /// 0.30 in rules-2026.12.11, when N1 gained the body-clock trigger below).
    public var shortNightDeficitFraction = 0.30
    public var shortNightMinDeficitHours = 0.75
    /// How many evenings after landing at a westward stop explain why the light block is there. Only
    /// evenings whose light block falls inside the estimated body night count (rules-2026.12.9).
    public var bodyNightLightExplainBlocks = 2

    /// N1's third trigger. The traveller counts as kept up past their body clock's midnight when the plan
    /// starts that night's sleep later than this fraction of their usual sleep into the body night. 0.5 is
    /// the midpoint of the body night, which scales with how long the traveller normally sleeps.
    public var napBodyMidpointFraction = 0.5

    // rules-2026.12.10
    /// Where inside a prioritise-light window to name the best 30–60 min (rule L2). Advancing, the
    /// response curves peak about 2 h (Revell & Eastman 2005) to 4 h (Khalsa 2003) after the estimated
    /// low point; delaying, they are deepest 1–2 h (Revell & Eastman) to 4.6 h (Khalsa) before it.
    /// These are proposed defaults inside those ranges, not a measured optimum.
    public var bestLightAfterTminHours = 2.0    // advancing: slice starts Tmin + 2 h
    public var bestLightBeforeTminHours = 3.0   // delaying: slice starts Tmin − 3 h
    public var bestLightSliceHours = 1.0

    public static let current = RuleParameters()
}
