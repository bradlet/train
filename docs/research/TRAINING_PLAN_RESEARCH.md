# Training Plan Research: Endurance, Strength and Hybrid

> Status: **living reference** for athletic-training evidence. Started for #10 (2026-11-30), last extended 2026-12-20 (exercise-technique sources for the form guides, in EXERCISE_FORM.md; returning to training after childbirth, §3.7; hallmarks H11–H13 and the H10 time-lift exemption; aerobic base at low volume, trained-lifter volume and frequency, time-efficient sessions, exercise selection, targeted injury prevention). It informs the bundled presets in `Packages/TrainCore/Sources/TrainCore/Resources/plan-*.json`, the `PresetHallmarks` lint (§4) and any feature that prescribes training (light weeks, targets, placement).
> **Keep adding to it.** When research is done for a training feature, put the findings here, under the section they belong to, with a **For Train:** line on what we decided, and add each source to §6. Prefer meta-analyses, trials and position stands, and label coach consensus and practitioner sources as such.
> Every claim links to its source. Book summaries describe the books' **principles** in our own words. The presets are **original plans built on those principles, never copies** of the published schedules.
> Evidence strength varies. Each section says when a guideline is coaching practice rather than a trial result.

## Contents
1. [Endurance training](#1-endurance-training)
2. [Strength training](#2-strength-training)
3. [Hybrid (concurrent) training](#3-hybrid-concurrent-training)
4. [Hallmarks → lint rules](#4-hallmarks--lint-rules)
5. [How this shapes the presets](#5-how-this-shapes-the-presets)
6. [Sources](#6-sources)

---

## 1. Endurance training

### 1.1 Periodisation: base → build → peak → taper
All four primary books organise a race build into phases with a different job each:
- **Base:** aerobic volume and durability.
- **Build:** threshold work and race-specific quality.
- **Peak:** the most specific sessions.
- **Taper:** shed fatigue while keeping fitness.

How each book frames it:
- **Daniels' Running Formula** splits a season into four phases. It moves from foundation and injury-prevention work through early quality and transition quality to final quality, and prescribes intensities from the VDOT tables ([Human Kinetics, 4th ed.](https://us.humankinetics.com/products/daniels-running-formula-4th-edition)).
- **Advanced Marathoning** (Pfitzinger & Douglas) groups weeks into mesocycles: endurance, then lactate threshold + endurance, then race preparation, then the taper. Its plans are organised by weekly-mileage band (up to 55, 55–70, 70–85 and 85+ mi/week) and come in 18- and 12-week versions ([Human Kinetics, 3rd ed.](https://us.humankinetics.com/products/advanced-marathoning-3rd-edition)).
- **Hansons Marathon Method** builds "cumulative fatigue" through many days of moderate running rather than one very long run. It caps the long run at 16 miles, to simulate "the last 16 miles of the marathon, not the first" ([Luke Humphrey, *The 16 Miler*](https://lukehumphreyrunning.com/hansons-marathon-method-the-16-miler/); [book listing, VeloPress 2nd ed.](https://www.barnesandnoble.com/w/hansons-marathon-method-luke-humphrey/1122001544)). The second edition adds a lower-mileage "Just Finish" plan for newer runners.
- **80/20 Running** (Fitzgerald) organises plans around an intensity budget (§1.2) rather than mileage alone ([Penguin Random House](https://penguinrandomhouse.com/books/316683/8020-running-by-matt-fitzgerald)).

```mermaid
flowchart LR
    B["Base<br/>volume, easy running,<br/>strides"] --> Bu["Build<br/>threshold & race-specific<br/>quality, long run grows"]
    Bu --> P["Peak<br/>most specific sessions,<br/>volume plateaus"]
    P --> T["Taper<br/>volume −40–60 %,<br/>intensity kept"]
    T --> R(("Race"))
    Bu -.->|"every 3–4 weeks"| C["Cutback week"]
    C -.-> Bu
```

### 1.2 Intensity distribution: mostly easy
- Elite endurance athletes do about 75–80 % of their training at low intensity, around 5 % at threshold and 15–20 % at high intensity. The "polarised" model came from analyses of elite rowers and cross-country skiers ([Stöggl & Sperlich 2015, *Front. Physiol.*](https://www.frontiersin.org/articles/10.3389/fphys.2015.00295/full)).
- Across 175 recorded intensity distributions of high-level athletes, **pyramidal** and polarised patterns were the most common, and they shift with the phase of the season ([Sperlich et al. 2023, *Front. Sports Act. Living*](https://www.frontiersin.org/journals/sports-and-active-living/articles/10.3389/fspor.2023.1258585/pdf); [Perspectives on TID, *IJSPP* 2019](https://pubmed.ncbi.nlm.nih.gov/31484159/)).
- A 2024 meta-analysis found polarised training better than other distributions for VO₂peak, mostly in interventions under 12 weeks, with no clear advantage on other performance measures ([Silva Oliveira et al. 2024, *Sports Med.*](https://link.springer.com/content/pdf/10.1007/s40279-024-02034-z.pdf)).
- Fitzgerald's *80/20 Running* turns this into a rule for recreational runners: keep about 80 % of running easy (conversational, below the ventilatory threshold). He names the most common mistake as "moderate" easy days run too hard ([PRH](https://penguinrandomhouse.com/books/316683/8020-running-by-matt-fitzgerald); [LetsRun review](https://letsrun.com/news/2014/11/book-review-8020-running-matt-fitzgerald)).

**For Train:** the app never infers intensity (*the athlete decides what is hard*). Presets therefore express intensity only through the **⚡ key flag** on their hard sessions, and the lint limits how many key sessions a week may hold.

### 1.3 How fast volume can grow (the "10 % rule")
- **The 10 % rule is a heuristic, not a law.** In the GRONORUN randomised trial (532 novices), a graded 13-week program built on the 10 % rule had the same injury rate (20.8 %) as a standard 8-week program (20.3 %) ([Buist et al. 2008, *AJSM*](https://research.rug.nl/en/publications/no-effect-of-a-graded-training-program-on-the-number-of-running-r/); [trial design](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC1821023/)).
- **Big jumps look riskier for novices.** Novices who raised weekly distance by more than 30 % over two weeks appeared more vulnerable to distance-related injuries (HR 1.59, CI 0.96–2.66, not significant) ([Nielsen et al. 2014, *JOSPT*](https://vbn.aau.dk/da/publications/excessive-progression-in-weekly-running-distance-and-risk-of-runn)).
- A systematic review rated the evidence linking load changes to running injury as **very limited** ([Damsted et al. 2018](https://pubmed.ncbi.nlm.nih.gov/30534459/)).

**For Train:** cap the week-over-week ramp more tightly for novices than for advanced runners, measured against the highest of the previous two weeks, so returning from a cutback week isn't counted as a "jump".
- **Daniels' step-and-hold principle** (book principle, summarised in our own words): hold a weekly volume for about **3–4 weeks** before increasing it, and when you do, add **no more than about a mile per weekly run** (e.g. 5 runs a week → at most about +5 mi), within a cap of about 10 mi for any one step. This is coach guidance, not a trial result, and the secondary sources word it slightly differently ([Outside, *The myth of the 10 percent rule*](https://www.outsideonline.com/health/running/training-advice/running-101/myth-of-the-10-percent-rule/?scope=anon); [RunnersConnect](https://runnersconnect.net/?p=6471); [Daniels' Running Formula](https://us.humankinetics.com/products/daniels-running-formula-4th-edition)).
- **For Train:** slow-build base presets use **step-and-hold blocks**: three weeks at one volume, a light week, then a step up well inside Daniels' cap. A steady (repeating) plan can't step or carry light weeks, so a long base build is a long fixed, start-anchored plan. When it ends, the athlete can run it again or settle into it.

### 1.4 The long run and its share of the week
- The long-run cap of about 25–30 % of weekly mileage is widely attributed to Daniels. A common tiered reading keeps the long run to ≤30 % under 40 mi/week, and to ≤25 % or 150 minutes (whichever is shorter) above that ([Outside / Running 101](https://www.outsideonline.com/health/running/training-advice/running-101/mastering-the-long-run/?scope=anon); [Strength Running](https://strengthrunning.com/2016/02/how-long-should-my-long-run-be-relative-to-my-weekly-mileage/)).
- The figure is secondhand. Pfitzinger's plans imply roughly 20–25 % in the higher-mileage plans and about 35 % in the shortest ([BeginnerTriathlete discussion](https://beginnertriathlete.com/discussion/forums/thread-view.asp?tid=107410)).
- Hansons avoids the problem by capping the long run at 16 miles ([Humphrey](https://lukehumphreyrunning.com/hansons-marathon-method-the-16-miler/)).
- **Why this differs by level** (decided with the product owner, 2026-11-30): a first-time marathoner peaking at about 35 mi/week who still needs a long run near 20 miles **cannot** keep a 25 % rule. This is why Train's presets target **one level each and are never scaled**. The lint's long-run cap is set per level.

### 1.5 Quality sessions
Each book's emphasis, summarised from the books ([Daniels](https://us.humankinetics.com/products/daniels-running-formula-4th-edition), [Pfitzinger](https://us.humankinetics.com/products/advanced-marathoning-3rd-edition), [Hansons](https://www.barnesandnoble.com/w/hansons-marathon-method-luke-humphrey/1122001544)):

| Session | Purpose | Typical form |
|---|---|---|
| Strides | Economy, leg speed, little fatigue | 4–8 × 20 s quick, full recovery |
| Threshold / tempo ("T", "LT") | Raise lactate threshold | 20–40 min "comfortably hard", or cruise intervals |
| Intervals ("I", VO₂max) | Aerobic power | 3–5 min reps, near 5K effort, equal jog |
| Repetitions ("R", speed) | Economy, speed | 200–400 m fast, full recovery |
| Marathon pace ("M") | Race specificity | Long-run segments or midweek runs at goal pace |
| Long run | Endurance, durability, fuelling | Easy, sometimes with a finishing segment |

Hansons calls its key days "something of substance" (speed, strength and tempo). Pfitzinger adds a mid-week medium-long run. Daniels sets every pace from the VDOT table.

### 1.6 Cutback weeks
- Periodic lighter weeks every 3–4 weeks are standard practice in the books' plans. The evidence for them is **coaching consensus**, not trials. Strength coaches describe the same idea as a "deload" (§2.5).
- **How much lighter:** practitioner guidance cuts weekly volume by roughly **20–40 %** (some sources range from 15 % to 50 %) and keeps a little intensity, for example by shortening the quality session rather than dropping it ([RunnersConnect](https://runnersconnect.net/why-planned-down-weeks-are-important/); [USA Triathlon](https://usatriathlon.org/articles/training-tips/the-importance-of-recovery-weeks-and-rest-days)). Practitioners disagree on whether intensity should stay. These are practitioner sources, not trials.
- **What's missing:** a 2026-12 search found no trial comparing 3:1, 4:1 or 2:1 loading against no cutback in runners. The closest controlled evidence comes from the taper (§1.7) and from overreaching studies. In those, athletes who were *functionally overreached* after a 3-week overload block gained **less** from the taper than those who were only fatigued ([Aubry et al. 2014](https://pubmed.ncbi.nlm.nih.gov/25134000/)). A review found no clear evidence that deliberately overreaching is needed for a performance gain ([Functional overreaching review, 2020](https://pubmed.ncbi.nlm.nih.gov/32064575/)). Read together, these favour lightening the load *before* fatigue builds up too far over pushing hard and relying on a rebound.
- **For Train:** programs carry `lightWeeks`. The lint requires one at least every 3 (foundational), 4 (building) or 5 (challenging) weeks of building, and a light week has to be lighter than the week before.

### 1.7 Taper
- The best-supported taper lasts **two weeks** and cuts volume **41–60 %**, reduced progressively, **without lowering intensity or frequency** ([Bosquet et al. 2007, meta-analysis](https://pubmed.ncbi.nlm.nih.gov/17762369/)).
- A 2023 meta-analysis limited to endurance athletes agrees: a taper of 21 days or less with a progressive 41–60 % volume reduction ([Wang et al. 2023, *PLoS One*](https://pmc.ncbi.nlm.nih.gov/articles/PMC10171681/)).
- Shorter races need shorter tapers: about a week for 5K/10K, one to two for a half, two to three for a marathon, as in the books' plans.

### 1.8 Building an aerobic base at low-to-moderate volume
For a recreational runner with no race on the calendar, the question is what moves aerobic fitness most when sessions are capped at 30–40 minutes.
- **Volume is the strongest marker.** In a prospective cohort of about 1,000 recreational runners, low weekly volume (<40 km/wk) went with slower marathon times and high volume (>65 km/wk) with faster ones. For the half, >32 km/wk and a long run over 21 km went with faster times. Neither was linked to more injuries ([Fokkema et al. 2020, *Scand J Med Sci Sports*](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7496388/)). This is **observational**: fitter runners may simply train more.
- In 494 male marathon finishers, **monthly volume** was the strongest predictor of marathon time. Volume mattered mainly once the distance per run passed a certain length, so many very short runs count for less than the total suggests ([Hokkaido Marathon study, PubMed 36207466](https://pubmed.ncbi.nlm.nih.gov/36207466/)). Also observational.
- **Keep it mostly easy.** Over 5 months, sub-elite runners randomised to about 80 % low-intensity training improved a 10.4 km race more than runners doing about 67 % low and 25 % moderate, with the same amount of hard work in both groups (trial, n = 12) ([Esteve-Lanao et al. 2007, *JSCR*](https://doi.org/10.1519/R-19725.1)). A review found no convincing evidence that adding more high-intensity work to an established base improves long-term performance ([Seiler 2010, *IJSPP*](https://pubmed.ncbi.nlm.nih.gov/20861519/)).
- **For Train:** a base-building preset grows **easy time** first. Runs get longer on days without lifting, and a weekend easy run (later a long run) is added before any second key session. There is one ⚡ session a week (threshold), and strides are optional. These fit §1.2 and H6.

---

## 2. Strength training

### 2.1 Principles and progression models
- The ACSM position stand names **progressive overload, specificity and variation** as the core principles.
  - Novices should train all major muscles **2–3 days a week** (full body).
  - Periodisation pays off mainly after about **6 months** of continuous training ([ACSM 2009 position stand](https://pubmed.ncbi.nlm.nih.gov/19204579/); [full text PDF](https://sfu.ca/~ryand/kin343/ACSMresistance.pdf)).
- **Novice linear progression:**
  - A novice can add load almost every session (the "novice effect"). The classic layout is three full-body sessions a week built on squat, press, bench and deadlift, about 3×5, with roughly 5 lb jumps ([Rippetoe, *Novice Effect*](https://startingstrength.com/contentfiles/novice_effect_rippetoe.pdf); [summary of the program](https://barbell-logic.com/starting-strength-novice-linear-progression/)).
  - When session-to-session jumps stall, the lifter is an intermediate and needs weekly or block progression.
- **Intensity for strength:** a mean of about **60 % 1RM** gave the largest strength gains in untrained people, and about **80 %** in trained people. The best frequency was **3 days a week (untrained)** and **2 days a week (trained)** per muscle group, at about **4 sets** per muscle group ([Rhea et al. 2003, meta-analysis](https://pubmed.ncbi.nlm.nih.gov/12618576/)).

```mermaid
flowchart LR
    N["Novice<br/>add load each session<br/>3× full body"] -->|"stalls session to session"| I["Intermediate<br/>weekly steps, waves,<br/>3:1 blocks"]
    I -->|"stalls week to week"| A["Advanced<br/>block periodisation,<br/>planned deloads"]
```

### 2.2 Hypertrophy (bodybuilding)
- **Volume:** muscle growth rises with weekly sets per muscle ([Schoenfeld, Ogborn & Krieger 2017, dose-response meta-analysis](https://www.pubmed.gov/27433992/)).
  - Beyond moderate volumes the extra benefit is muscle-specific and small.
  - 12–20 vs >20 weekly sets differed only for the triceps ([review of moderate vs high volume](https://jhk.termedia.pl/A-Systematic-Review-of-the-Effects-of-Different-Resistance-Training-Volumes-on-Muscle,158681,0,2.html)).
- **Frequency:**
  - Training a muscle **at least twice a week** beat once a week ([Schoenfeld et al. 2016](https://pubmed.ncbi.nlm.nih.gov/27102172/)).
  - When volume is equated, frequency matters little, so its main job is to spread volume across the week ([frequency review](https://pubmed.ncbi.nlm.nih.gov/30236847/)).
- **Load:** growth is similar across a wide range of loads when sets are taken close to failure, while **heavy loads give the most strength** ([Schoenfeld et al. 2017, low vs high load](https://pubmed.ncbi.nlm.nih.gov/28834797/)).

**For Train:** a hypertrophy preset uses moderate reps (6–12) on an upper/lower split, trains each region twice a week, and progresses as a wave (reps rise, then load).

### 2.3 Maximal strength and the minimum effective dose
For powerlifters:
- About **3–6 hard working sets of 1–5 reps per lift per week**, over 1–3 sessions, at >80 % 1RM and RPE 7.5–9.5, can still produce meaningful 1RM gains over 6–12 weeks.
- A single top set is the bare minimum, but its gains are less likely to be meaningful ([Androulakis-Korakakis et al. 2021, *Front. Sports Act. Living*](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8435792/)).

**For Train:** this underpins a "Minimum Effective Dose" preset (two short sessions a week) and the maintenance rule in hybrid peaks (§3.4).

### 2.4 Olympic lifting and power
- Weightlifting **derivatives** (pulls, hang variations, jump shrugs, mid-thigh pulls) teach the full lifts and build power without the technical catch. Suchomel and colleagues propose sequencing them over the year ([Suchomel, Comfort & Stone 2015, *Sports Med.*](https://link.springer.com/content/pdf/10.1007%2Fs40279-015-0314-y.pdf)).
- The NSCA position statement supports weightlifting movements for sport performance ([NSCA, *Weightlifting for sports performance*](https://dxpprod.nsca.com/globalassets/about/position-statements/weighlifting-for-sports-performance.pdf)).
- Beginner weightlifting programs commonly run **3 non-consecutive days a week**. Experienced lifters train 5–6 days, with technique practised often at moderate loads ([BarBend on frequency](https://barbend.com/weightlifting-frequency); [Lift Vault overview](https://liftvault.com/programs/olympic/)). These are practitioner sources, not trials.

**For Train:**
- A "Power & Olympic Lift Primer" practises the lifts 3× a week at low reps (1–3), pairs them with a squat and a pull, and progresses slowly.
- The app records one weight per session, so the target follows the top working weight.

### 2.5 Deloads
- An international Delphi panel of strength and physique coaches defines deloading as "a period of reduced training stress designed to mitigate physiological and psychological fatigue, promote recovery, and enhance preparedness". It is usually done by cutting volume (fewer reps or sets), and it is common in practice although its prevalence hasn't been measured ([Bell et al. 2023, *Sports Med. Open*](https://pmc.ncbi.nlm.nih.gov/articles/PMC10511399/)).
- **How coaches deload.** The same panel reached consensus (≥70 %, most items 100 %) on the following.
  - **Volume:** a deload can cut sets, reps or whole training days, down to a "minimum effective dose".
  - **Load:** load "could remain the same during the deload, but the volume may drop" (95 %), and can stay high (81 %).
  - **Effort:** stopping further from failure is another option (100 %).
  - **Exercises:** exercise selection can stay unchanged and the main multi-joint lifts stay in. Assistance work can be dropped (86 %).
  - **Timing:** deloads can be pre-planned *or* autoregulated, taken "when athletes feel physically and mentally fatigued regardless of training week" (100 %). Either the coach or the athlete can schedule them.
  - **Hybrid athletes:** deload frequency "may depend on other sports training" (100 %).
- **Interviews** with 18 coaches found deloads typically last **5–7 days** and come **every 4–6 weeks**, with wide variation. The main levers were fewer sets and reps and lower effort or load ([Bell et al. 2022, *Front. Sports Act. Living*](https://www.frontiersin.org/articles/10.3389/fspor.2022.1073223/pdf)).
- **A survey** of 204 coaches found most cut volume for planned deloads, and the cuts were usually small (0–25 %) ([De Marco et al. 2024](https://pubmed.ncbi.nlm.nih.gov/39446750/)).
- **Trials are scarce.**
  - In resistance-trained adults, a **full week off** midway through 9 weeks gave **no extra hypertrophy, power or local endurance** and **slightly less lower-body strength** than training straight through ([Coleman et al. 2024, *PeerJ*](https://pmc.ncbi.nlm.nih.gov/articles/PMC10809978/)).
  - A registered trial of *reduced-volume* deloads in untrained people reports similar gains in strength and size with or without them ([NCT06825052](https://clinicaltrials.gov/study/NCT06825052)).
  - So a deload is a fatigue-management tool, with low risk when it cuts volume. It is not a proven driver of gains, and stopping altogether costs a little strength.
- **Autoregulation:** adjusting load to the day's readiness (RPE- or velocity-based) gives strength gains similar to fixed-percentage loading ([Hickmott et al. 2022, meta-analysis](https://pmc.ncbi.nlm.nih.gov/articles/PMC8762534)). Letting the athlete go easy on a given day doesn't cost progress.
- **For Train** (decided 2026-12-07; supersedes #20's ×0.9 targets):
  - A plan's light week cuts **volume**: one fewer set and the **same target weight**. This is the same lever as the peak maintenance rule (§3.4).
  - A blanket ×0.9 load cut was the least-backed option, and it rounds to weights the athlete's equipment may not make.
  - The manual "Take a Light Week" toggle is removed. A pre-planned light week belongs to a plan, where it lines up with the cardio cutback.
  - An autoregulated easy day is something the athlete marks on the session they recorded. It is tagged light, so target nudges ignore it.

### 2.6 Weekly volume and frequency for trained lifters
- **Weekly volume matters more than frequency.** A narrative review for time-limited trainees recommends **at least 4 hard sets per muscle a week** in the 6–15 RM range, and puts weekly volume ahead of frequency ([Iversen et al. 2021, *Sports Med.*](https://pmc.ncbi.nlm.nih.gov/articles/PMC8449772/)). Muscle growth rises with weekly sets (§2.2).
- **Strength:** when volume is equated, training frequency had no significant effect on strength gains. Higher frequency helped only because it allowed more volume ([Grgic et al. 2018, *Sports Med.*](https://pubmed.ncbi.nlm.nih.gov/29470825/); [Ralston et al. 2018, *Sports Med. Open*](https://pmc.ncbi.nlm.nih.gov/articles/PMC6081873/)).
- **The newest meta-regressions** (67 studies) find volume and frequency affect hypertrophy and strength differently. Strength shows sharper diminishing returns to volume, and **only strength** shows a consistent benefit from higher frequency ([Pelland et al. 2026, *Sports Med.*](https://doi.org/10.1007/s40279-025-02344-w); [preprint](https://sportrxiv.org/index.php/server/preprint/view/460)).
- **Maintenance is cheap.** After 16 weeks of training, one-third of the original weekly volume kept muscle size in young adults for 32 weeks, and strength was largely kept even with no training (trial) ([Bickel et al. 2011, *MSSE*](https://pubmed.ncbi.nlm.nih.gov/21131862/)).
- **Effort:** hypertrophy improved the closer sets were taken to failure, while strength gains were similar across reps-in-reserve ranges (exploratory meta-regression, RIR estimated) ([Robinson et al. 2024, *Sports Med.*](https://doi.org/10.1007/s40279-024-02069-2)).
- **For Train:** a muscle trained once a week isn't wrong in itself. The thing to check is **weekly hard sets per region**, and a second exposure is mainly a way to fit those sets into short sessions (and helps strength a little). A plan audit counts direct sets per region per week. Below about 4 is flagged as too little to build on, and is acceptable only for maintenance.

### 2.7 Time-efficient sessions
- **Supersets** cut session time while keeping total reps and volume load about the same (meta-analysis). **Antagonist pairs** (e.g. press + row) allowed *more* reps than traditional sets. Same-muscle pairs reduced volume load. Supersets feel harder (higher RPE) ([Zhang, Weakley et al. 2025, *Sports Med.*](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12011898/); [Robbins et al. 2010, review](https://pubmed.ncbi.nlm.nih.gov/20733520/)).
- Supersets, drop sets and rest-pause can roughly halve session time at similar volume. Warm-ups can be limited to sets specific to the exercise, and multi-joint lifts give the most per set ([Iversen et al. 2021](https://pmc.ncbi.nlm.nih.gov/articles/PMC8449772/)).
- **For Train:** time-capped presets pair antagonists (push + pull, quads + hamstrings) and say so in the card notes. A session's length is estimated as sets × (≈45 s work + rest). With antagonist pairs, rest is counted once per pair. The estimate is checked against the persona's cap.

### 2.8 Exercise selection: are "advanced" movements needed?
- **Machines vs free weights:** across 13 studies (1,016 people), direct comparisons found **no difference** in strength, jump or hypertrophy. Each modality did better on tests in its own modality, so specificity matters ([Haugen et al. 2023, *BMC Sports Sci Med Rehabil*](https://pmc.ncbi.nlm.nih.gov/articles/PMC10426227/)).
- **Variation:** *systematic* exercise variation can help regional hypertrophy and dynamic strength, but excessive or random rotation and redundant exercises may compromise gains ([Kassiano et al. 2022, *JSCR*](https://pubmed.ncbi.nlm.nih.gov/35438660/)).
- **Training status** isn't defined by exercise complexity. Proposed models classify lifters (beginner → highly advanced) from training history, continuity and strength levels ([Santos Junior et al. 2021, *Strength Cond J*](https://www.researchgate.net/profile/Evaldo-Junior-3/publication/349287497_Classification_and_Determination_Model_of_Resistance_Training_Status/links/6029329b299bf1cc26c4894e/Classification-and-Determination-Model-of-Resistance-Training-Status.pdf)).
- Olympic lifts and their derivatives serve **power and rate of force development** (§2.4). They aren't needed for strength, size or running economy, which heavy basic lifts improve (§3.3).
- **For Train:** a preset's level describes its volume, progression and structure, not exotic movements. A "challenging" plan can be built from basic dumbbell and machine lifts. Group rotation (#24) should be systematic: one slot, close variants, held across a block.

---

## 3. Hybrid (concurrent) training

### 3.1 The interference effect, then and now
- **Hickson 1980:** doing strength and endurance training together at high volume (strength 5×/week plus endurance 6×/week) made strength plateau and fall after about 7 weeks, while VO₂max gains were unaffected ([Hickson 1980](https://pubmed.ncbi.nlm.nih.gov/7193134/)).
- **Wilson et al. 2012** (21 studies) found concurrent training trailed strength-only training for hypertrophy, strength and power. The interference grew with the frequency and duration of the endurance work, and showed up with **running but not cycling** ([meta-analysis](https://pesquisa.bvsalud.org/sms/resource/pt/mdl-22002517)).
- **Schumann et al. 2022** (43 studies, an update) concluded that concurrent training **does not compromise hypertrophy or maximal strength**. Only explosive strength was blunted, and mainly when both were done **in the same session** rather than ≥3 h apart ([*Sports Med.*](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8891239/)).

```mermaid
flowchart TB
    H["1980 · Hickson<br/>interference after ~7 wks<br/>(very high volume)"] --> W["2012 · Wilson<br/>interference grows with endurance<br/>frequency & duration; running > cycling"]
    W --> S["2022 · Schumann<br/>no loss of size or max strength;<br/>explosive strength blunted in same session"]
    S --> T["Train's rule: hybrid by default,<br/>separate hard sessions, legs away from key days"]
```

### 3.2 Order and spacing
- Strength gains were smaller when strength and aerobic sessions were **back to back (0 h)** than with **6 h or 24 h** between them. VO₂max improved most with 24 h. The authors advise **at least 6 h** between contradictory qualities ([Robineau et al. 2016, *JSCR*](https://pubmed.ncbi.nlm.nih.gov/25546450/)).
- When both happen in one session, doing resistance first favoured lower-body strength ([intra-session sequence meta-analysis](https://pubmed.ncbi.nlm.nih.gov/28917030/)).
- **For Train:** this matches #25's placement rules. Lower-body work stacks on a key day (key workout first, lift later) or moves away from it, and never lands the day before a key session.

### 3.3 Strength makes endurance athletes better
- Heavy or explosive strength training improves **running economy** and speed or power at VO₂max. Heavy strength training is recommended for cycling economy, and no study reports harm to economy ([Rønnestad & Mujika 2014](https://pubmed.ncbi.nlm.nih.gov/23914932/)).
- Across 24 studies, strength training improved running economy by about **2–8 %**. The authors suggest **2–3 sessions a week** of mixed modalities for middle- and long-distance runners, with no harm to body composition ([Blagrove et al. 2018, *Sports Med.*](https://link.springer.com/article/10.1007/s40279-017-0835-7)).
- Strength training improved time-trial performance, economy and power in competitive endurance athletes ([Beattie et al. 2014, *Sports Med.*](https://pubmed.ncbi.nlm.nih.gov/24532151/)).

### 3.4 Maintenance during the peak
- **Cyclists:** after 12 weeks of heavy strength training twice a week, **one session a week** for 13 weeks of the competition period kept the gains in muscle size and strength, and further improved performance determinants ([Rønnestad et al. 2010, *Eur J Appl Physiol*](https://pubmed.ncbi.nlm.nih.gov/20799042/)).
- **Soccer players:** one session a week kept strength and sprint gains over 12 weeks, where one every second week did not ([Rønnestad et al. 2011, *JSCR*](https://nih.brage.unit.no/nih-xmlui/bitstream/handle/11250/171044/raastad%20JStrengthCondRes%202011.pdf?sequence=1)).
- **For Train:** this is the §7 coupling in TRAINING_PLANS.md (decided earlier, now cited):

  | Phase | Strength |
  |---|---|
  | Peak | Maintenance: heavy, one fewer set, no new progression |
  | Taper | One light day |
  | Race week | Primer only |

### 3.5 Durability and longevity (why the app is hybrid by default)
- **Injuries:** strength training cut sports injuries to about a third (RR 0.315), while stretching showed no protective effect ([Lauersen et al. 2014, *BJSM*](https://pubmed.ncbi.nlm.nih.gov/24100287/)).
- **Mortality:** muscle-strengthening activity was associated with 10–17 % lower all-cause and cardiovascular mortality, with the most benefit around 30–60 min/week. Combined with aerobic activity it was associated with **40 % lower all-cause mortality** ([Momma et al. 2022, *BJSM*](https://pubmed.ncbi.nlm.nih.gov/35228201/)).
- **Guidelines:** WHO recommends 150–300 min of moderate aerobic activity **plus muscle-strengthening on 2 or more days a week** for all adults ([Bull et al. 2020, WHO guidelines](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7719906/)).
- **For Train:** this is the evidence under the product vision. Every endurance preset's page points to a strength pairing, and every hybrid and strength preset has at least two lift days a week.

### 3.6 Targeted injury prevention: what the evidence does and doesn't support
- **General strength training is dose-dependent.** Across six trials (7,738 participants), strength training cut injuries to about a third (RR 0.338). In an exploratory analysis, more volume meant fewer injuries ([Lauersen et al. 2018, *BJSM*](https://pubmed.ncbi.nlm.nih.gov/30131332/)).
- **Shoulders:** a 10-minute programme (internal-rotation mobility, external-rotation strength, scapular strength) done 3× a week in the warm-up cut shoulder problems by 28 % in 660 elite handball players (cluster RCT) ([Andersson et al. 2017, *BJSM*](https://bjsm.bmj.com/content/51/14/1073)). That trial covered **throwing athletes**, so applying it to lifters is an **extrapolation**. For people who already have rotator-cuff-related shoulder pain, exercise therapy reliably reduces pain and improves function, with low certainty about which type or load is best ([Specific modes of exercise for RCRSP, 2025 meta-analysis](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12011739/)).
- **Hamstrings:** programmes including the Nordic hamstring exercise roughly halved hamstring injuries (RR 0.49, 15 studies, mostly field sports with sprinting) ([van Dyk et al. 2019, *BJSM*](https://bjsm.bmj.com/content/53/21/1362)). Evidence for distance runners specifically is lacking.
- **Runners:** across nine RCTs in endurance runners, exercise-based prevention programmes **did not** reduce injury risk or rate versus running alone. A post hoc analysis suggests supervised programmes, with better compliance, did reduce risk; seven of the nine studies were low quality ([Wu et al. 2024, *Sports Med.*](https://pmc.ncbi.nlm.nih.gov/articles/PMC11127851/)). Calf and soleus strength work for runners is **coach consensus**, supported only by observational links between weakness and Achilles tendinopathy or MTSS.
- **Low back:** for chronic low back pain, resistance training ranked high for function, alongside Pilates and motor-control work (network meta-analysis, **low-quality evidence**; the journal later published an expression of concern) ([Owen et al. 2020, *BJSM*](https://pubmed.ncbi.nlm.nih.gov/31666220/)). A second network meta-analysis didn't single out resistance training ([2021, *J Physiother*](https://pubmed.ncbi.nlm.nih.gov/34538747/)). Exercise helps, but no particular hinge variant is proven best or worst. Avoiding the deadlift is a valid athlete preference, not something the evidence demands.
- **For Train:** prevention comes mainly from **enough total strength volume, done consistently** (Lauersen). Specific "prehab" items are cheap insurance, labelled by how strong their evidence is:
  - Shoulder external-rotation and scapular work in any plan with ≥6 weekly pressing sets: extrapolated trial.
  - Posterior-chain work (hamstrings or hip extension) in runner hybrids: field-sport trials.
  - Calf work in runner hybrids: coach consensus.

### 3.7 Returning to training after childbirth (postpartum)
For women a few months past giving birth, cleared at their postnatal check, who trained before but haven't trained regularly through pregnancy and recovery. Most of this evidence is **consensus and guideline**, because trials of how to *progress* postpartum training barely exist. Every guideline says so.
- **Guidelines say exercise is safe and wanted, and say little about dose.**
  - ACOG encourages women to continue or begin exercise postpartum and names physical activity as a factor in preventing postpartum depression ([ACOG Committee Opinion 804, 2020](https://pubmed.ncbi.nlm.nih.gov/32217980/)).
  - WHO 2020 has, for the first time, specific recommendations for postpartum women: regular aerobic *and* muscle-strengthening activity, the same 150 min/week aerobic target as other adults ([Bull et al. 2020](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7719906/)).
  - The IOC expert group's evidence summary treats the postpartum period as the year after birth, and finds little evidence on strenuous or high-impact exercise in it ([Bø et al. 2017, IOC Part 3](https://pubmed.ncbi.nlm.nih.gov/28642221/)).
- **The mental-health case is the strongest.**
  - In RCTs, exercise-only interventions reduced postpartum depressive symptoms by a moderate amount (19 RCTs, n = 1,778, SMD −0.52, **moderate certainty**) and cut the odds of postpartum depression by 45 % (4 RCTs) ([Deprato et al. 2025, *BJSM*](https://pubmed.ncbi.nlm.nih.gov/39500542/)).
  - **Dose:** a moderate reduction needed about **350 MET-min/week**, "eg, 80 min of moderate intensity exercise such as brisk walking … or resistance training". That is a small, reachable dose. Meta-regression, so it's an estimate.
- **Return-to-running: ≥12 weeks, test first, walk-run start** (guideline and Delphi consensus, not trials).
  - The UK guideline advises waiting until **at least 12 weeks** postnatal, then passing a **load and impact check**. The check is walking 30 min, single-leg balance 10 s, single-leg squat ×10 a side, jogging on the spot 1 min, 10 forward bounds, 10 hops a leg and a single-leg "running man" ×10, all **without pain, heaviness, dragging or leaking**. Strength tests aim for 20 reps of the single-leg calf raise, the single-leg bridge, the single-leg sit-to-stand and side-lying abduction, and weakness there directs strength work rather than barring running ([Goom, Donnelly & Brockwell 2019](https://athleticsni.org/download/files/Returning_to_running_postnatal_guideline_for_medical_health_and_fitness_professionals_managing_this_population.05.pdf); [infographic, Donnelly et al. 2020, *BJSM*](https://pubmed.ncbi.nlm.nih.gov/32376675/)).
  - The same guideline's early timeline puts walking, pelvic floor and basic core work from week 0, squats, lunges and bridging from about week 2–4, and **power walking and light resistance work (deadlift technique starting no heavier than a baby in a car seat) from week 6–8**. Return to running uses a couch-to-5K style walk-run (e.g. 1 min run / 90 s walk for 20 min). It builds volume before intensity, roughly 10 % a week, but allows bigger percentage jumps when the absolute step is a minute or two. **Heaviness, dragging, leaking or moderate pain** mean cut back. Buggy running waits until the baby is 6–9 months old.
  - Two international Delphi studies (≥75 % agreement among ~100 clinicians) agree. On readiness, a minimum 3 weeks of rest and recovery is followed by an individualised timeline and gradual progression, with screening first ([Christopher et al. 2024, *BJSM*](https://doi.org/10.1136/bjsports-2023-107489)). On programme design, they recommend **starting with walk-run**, gradual increases in duration and intensity, and **strength training alongside**, with training **modified for pelvic or musculoskeletal symptoms, sleep, mental health, lactation or energy availability** ([Deering et al. 2024, *BJSM*](https://doi.org/10.1136/bjsports-2023-107490)).
- **Pelvic floor muscle training (PFMT) works; specific "core rehab" is less proven.**
  - In the first year postpartum, PFMT reduced the odds of urinary incontinence by 37 % (7 RCTs, **moderate certainty**) and of pelvic organ prolapse by 56 % (1 RCT). Abdominal training reduced inter-rectus distance (**low certainty**) ([Beamish et al. 2025, *BJSM*](https://pubmed.ncbi.nlm.nih.gov/39694630/)).
  - For diastasis recti, abdominal exercise gives a **small, not clinically significant** narrowing (moderate certainty, 6 trials) ([Benjamin et al. 2023, *Physiotherapy*](https://pubmed.ncbi.nlm.nih.gov/36934466/)). Evidence for any *specific* programme, curl-ups or transversus drills, is very low ([Gluppe, Engh & Bø 2021](https://pubmed.ncbi.nlm.nih.gov/34391661/)). So there's no evidence base for banning or prescribing particular ab exercises. Gentle abdominal work is reasonable, and symptoms (doming, pain) are the guide.
- **Breastfeeding:** maternal exercise didn't affect breastfed infants' weight gain (4 RCTs, n = 170, limited evidence) ([Daley et al. 2012, *Pediatrics*](https://pubmed.ncbi.nlm.nih.gov/22711727/)).
- **Time is the barrier, and short bouts count.**
  - Lack of time and childcare are the most common barriers to activity after childbirth (systematic review of qualitative studies, small) ([Burton et al. 2019, *Phys Ther Rev*](https://doi.org/10.1080/10833196.2019.1632049)).
  - Exercise accumulated in shorter bouts gave the same fitness, blood-pressure and metabolic benefits as one continuous session (19 studies, meta-analysis, high risk of bias) ([Murphy et al. 2019, *Sports Med.*](https://pmc.ncbi.nlm.nih.gov/articles/PMC6745307/)).
- **Incline walking is vigorous without impact.** At the same oxygen cost, walking up an 11 % grade produced **lower** peak ground-reaction force and loading rate than running, and no more than flat walking (trial, n = 20 young adults, **extrapolated** to postpartum women) ([Swain et al. 2016, *JSCR*](https://pubmed.ncbi.nlm.nih.gov/27003452/)).
- **Restarting weights after months off.** No study gives a "percentage of pre-pregnancy weight" to restart at, so Train doesn't invent one.
  - Strength falls with the length of a training break, more so in inactive people (103 studies, meta-analysis) ([Bosquet et al. 2013, *Scand J Med Sci Sports*](https://pubmed.ncbi.nlm.nih.gov/23347054/)).
  - Postpartum women who resumed resistance and aerobic training from 4 weeks gained 34–221 % in maximal strength over 16 weeks and lost less lean mass than controls (small RCT, n = 20) ([Lovelady et al. 2009, *MSSE*](https://pubmed.ncbi.nlm.nih.gov/19727023/)).
  - Choosing load by effort gives strength gains similar to fixed percentages (§2.5, [Hickmott et al. 2022](https://pmc.ncbi.nlm.nih.gov/articles/PMC8762534)). The guideline's early anchor for hinging is **no heavier than a baby in a car seat** (Goom).
- **For Train** (decided 2026-12-08 with the product owner, two tiers, "Postpartum Return I" and "II"):
  - **Postpartum presets are a ladder.** Tier I starts about 2–3 months after birth with home equipment (bodyweight, a band, light dumbbells). Tier II follows it with a home pulley and a third lift day. Neither is a race plan.
  - **Cardio leads with walking, uphill where possible** (Swain), because it's vigorous enough to train fitness without impact load.
    - **Running enters as walk-run, no earlier than week 5 of tier I** (≈12+ weeks postpartum for the persona). Its notes repeat the guideline's gate: past 12 weeks and passing the hop and jog check without heaviness, leaking or pain, otherwise keep it a brisk uphill walk.
    - Tier I ends on walk-run intervals. Tier II takes them to a **continuous easy run**, as the consensus advises (walk-run first, then gradual).
  - **Strength is a functional minimum.** These mothers already lift and carry a baby all day, so lift days stay short, use straight sets (**no supersets**, which feel harder, §2.7) and are balanced (squat, hinge, push, pull, carry). Weekly set floors (H11) aren't chased.
  - **Ab work:** tier I is gentle and not crunch-based. Tier II may add flexion (crunch-type) work, which the evidence doesn't rule out (Gluppe, Benjamin).
  - **Pelvic-floor training is left out of the plans** (product decision): it belongs with the athlete's own care, not her training plan, although the evidence for it is good (Beamish).
  - **Restart weights by effort, not a percentage.** The copy says to pick a weight you could lift about 15 times for a set of 10, to start lighter than before pregnancy, and to lower any old target the plan shows (it seeds from past records). Hinges start no heavier than a car seat.
  - **Sessions stay short.** Lift days are ≤15 minutes, and the weekly total reaches about the 350 MET-min dose that helped mood (Deprato).
  - **The copy names the stop signs** (heaviness, dragging, leaking or pain mean drop back a step and see a pelvic-health physio). It also suggests counting walks as training in Settings → My Training, since walks are excluded on a fresh install.
---

## 4. Hallmarks → lint rules

`PresetHallmarks` (`Packages/TrainCore/Sources/TrainCore/Services/Plans/PresetHallmarks.swift`) runs these rules over every bundled preset in the unit tests. Advisory rules (H12) print as `plan-lint` notes but never block a built-in. `plan-lint` also prints each lift day's estimated minutes (H13's estimate) for every plan with strength. Thresholds are **per level**, because presets are never scaled. Train names its levels foundational · building · challenging, which map onto the literature's novice · intermediate · advanced.

**Weekly volume** = distance in miles + time-only minutes ÷ 10 (a nominal 10 min/mi, used only for the lint).

| ID | Rule | Foundational | Building | Challenging | Basis |
|---|---|---|---|---|---|
| H1 | Week-over-week volume increase vs the higher of the previous two weeks | ≤ 20 % | ≤ 25 % | ≤ 25 % | §1.3 ([Nielsen](https://vbn.aau.dk/da/publications/excessive-progression-in-weekly-running-distance-and-risk-of-runn), [Buist](https://research.rug.nl/en/publications/no-effect-of-a-graded-training-program-on-the-number-of-running-r/)) |
| H2 | Most consecutive building weeks before a light week or the taper (programs) | 3 | 4 | 5 | §1.6, §2.5 ([Bell](https://pmc.ncbi.nlm.nih.gov/articles/PMC10511399/)) |
| H3 | A light week is lighter than the week before it (cardio volume ≤ 90 %) | ✓ | ✓ | ✓ | §1.6 |
| H4 | Race plans end in a taper. Its length fits the distance: ≥1 week up to the half, ≥2 weeks for the marathon. The taper's average volume, with race week counted without the race, is 30–75 % of the peak week | ✓ | ✓ | ✓ | §1.7 ([Bosquet](https://pubmed.ncbi.nlm.nih.gov/17762369/), [Wang](https://pmc.ncbi.nlm.nih.gov/articles/PMC10171681/)) |
| H5 | Long run as a share of its week's distance (outside the taper) | ≤ 50 % | ≤ 35 % | ≤ 30 % | §1.4 ([Daniels via Outside](https://www.outsideonline.com/health/running/training-advice/running-101/mastering-the-long-run/?scope=anon)) |
| H6 | Key (⚡) sessions per week, and at least one non-key session when a week has 3 or more | ≤ 2 | ≤ 3 | ≤ 3 | §1.2 ([Stöggl & Sperlich](https://www.frontiersin.org/articles/10.3389/fphys.2015.00295/full), [80/20](https://penguinrandomhouse.com/books/316683/8020-running-by-matt-fitzgerald)) |
| H7 | Plans with cardio and strength move strength to maintenance or less in peak, taper and race phases | ✓ | ✓ | ✓ | §3.4 ([Rønnestad 2010](https://pubmed.ncbi.nlm.nih.gov/20799042/)) |
| H8 | No lower-body strength lane the day before a ⚡ key session | ✓ | ✓ | ✓ | §3.2 ([Robineau](https://pubmed.ncbi.nlm.nih.gov/25546450/), [Schumann](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8891239/)) |
| H9 | Strength and hybrid presets have ≥ 2 lift days a week | ✓ | ✓ | ✓ | §2.1, §3.5 ([ACSM](https://pubmed.ncbi.nlm.nih.gov/19204579/), [WHO](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7719906/)) |
| H10 | Every strength item planned in sets × reps has them, with reps 1–20. Time and distance lifts (e.g. Ab Circuit) plan a target instead and are exempt | ✓ | ✓ | ✓ | low-friction recording (product rule) |
| H11 | Direct weekly sets per region (push, pull, quads, posterior) in the base week. Single-leg work counts for both leg regions, and power pulls count as pulling. Race-prep hybrids are exempt, because their lifting supports the race | — | ≥ 4 | ≥ 4 | §2.6 ([Iversen](https://pmc.ncbi.nlm.nih.gov/articles/PMC8449772/)) |
| H12 | *Advisory:* ≥ 6 weekly pressing sets come with a shoulder-health item (face pull, external rotation, rear-delt fly, Y-T-W, pull-apart). Reported as a note, never a block, because the evidence is extrapolated | ✓ | ✓ | ✓ | §3.6 ([Andersson](https://bjsm.bmj.com/content/51/14/1073)) |
| H13 | When a plan sets `sessionCapMinutes`, every lift day's estimate fits it. Estimate: 3 min warm-up; a straight set is 45 s of work + 90 s rest; a superset (items sharing a `superset` key, #41) is n × 45 s + (n − 1) × 15 s + 75 s per round, so a pair is 2 × 45 s + 15 s + 75 s | ✓ | ✓ | ✓ | §2.7 ([Iversen](https://pmc.ncbi.nlm.nih.gov/articles/PMC8449772/), [Zhang/Weakley](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12011898/)) |

## 5. How this shapes the presets

```mermaid
flowchart TB
    subgraph Endurance
      E1["First 5K · foundational · 8 wk"]
      E2["10K Builder · building · 10 wk"]
      E3["First Half · foundational · 12 wk"]
      E4["Half Marathon PR · building · 12 wk"]
      E5["First Marathon · foundational · 18 wk"]
      E6["Marathon Builder · building · 18 wk"]
      E7["Marathon Performance · challenging · 18 wk"]
      E8["Aerobic Base · building · steady"]
    end
    subgraph Strength
      S1["Strength Foundations · foundational · 8 wk"]
      S2["Upper/Lower Hypertrophy · building · 8 wk"]
      S3["Strength Block · building · 6 wk"]
      S4["Power & Olympic Lift Primer · building · 8 wk"]
      S5["Minimum Effective Dose · foundational · steady"]
    end
    subgraph Hybrid
      H1["Runner's Strength 2× · foundational · steady, attachable"]
      H2["Half Marathon + Strength · building · 12 wk"]
      H3["First Marathon + Strength · foundational · 18 wk"]
      H4["Marathon + Strength Maintenance · building · 18 wk"]
      H5["Marathon Performance + Strength · challenging · 18 wk"]
      H6["Base Season Hybrid · building · steady"]
      H7["10K + Hypertrophy · building · 10 wk"]
      H8["Weekday Hybrid Base Performance · building · 24 wk"]
      H9["…+ Long Run · building · 24 wk"]
      H10["Postpartum Return I · foundational · 12 wk"]
      H11["Postpartum Return II · foundational · 12 wk"]
      H10 --> H11
    end
```

How the evidence lands in the presets:
- **Endurance presets** are mostly easy running with one or two ⚡ sessions a week (§1.2), plus strides and cutback weeks (§1.6). The long run grows within the level's share (§1.4), and each plan ends in a taper sized to its distance (§1.7). Foundational plans come from the Hansons "Just Finish" spirit and Daniels' early phases. Building and challenging plans add Pfitzinger-style medium-long runs and threshold mesocycles. **No schedule is copied from a book.**
- **Strength presets:**
  - Novices progress linearly with full-body sessions (§2.1).
  - Intermediates use weekly steps or waves with a 3:1 or 4:1 deload rhythm (§2.1, §2.5).
  - Hypertrophy work is moderate-rep, with each region trained twice a week (§2.2).
  - The minimum-dose plan follows §2.3, and the Olympic primer follows §2.4.
  - Weights always start from the athlete's own records.
- **Hybrid presets** put lower-body lifting on easy or key days (stacked after the run), never the day before a key session (§3.2). They lift 2–3× a week in base and build, drop to maintenance at peak, and keep one light day in the taper (§3.4). The cardio and strength light weeks fall together.
- **Weekday Hybrid Base Performance** (and its **+ Long Run** sibling) is the first preset built through the plan-review process, for a time-capped, experienced lifter running every weekday. Running uses step-and-hold blocks (§1.3, §1.8). Strength is four lift days of about 25 minutes built from antagonist supersets (§2.7), with at least 4 weekly sets per region (§2.6) and shoulder, hamstring and calf work (§3.6). Movements are dumbbell, cable and bodyweight only, with no deadlifts (§2.8). The two versions share one strength week, and the long-run version starts at a mileage the base version reaches, so an athlete can switch between them (#40).
- **Postpartum Return I → II** follow §3.7: a two-step ladder for mothers about 2–3 months after birth. Weekends are free, and lift days are three straight-set lifts of about 14 minutes. Cardio is uphill walking, then walk/run from week 5 behind the guideline's 12-week and hop/jog gate (tier I), then continuous easy runs (tier II), with a light week every fourth week. Weights restart by effort, not a percentage of pre-pregnancy loads. The copy names the stop signs and suggests counting walks as training.

## 6. Sources

**Books (principles summarised, never copied)**
- Daniels, J. *Daniels' Running Formula*, 4th ed. Human Kinetics, 2021. [Publisher](https://us.humankinetics.com/products/daniels-running-formula-4th-edition)
- Pfitzinger, P. & Douglas, S. *Advanced Marathoning*, 3rd ed. Human Kinetics, 2019. [Publisher](https://us.humankinetics.com/products/advanced-marathoning-3rd-edition)
- Fitzgerald, M. *80/20 Running*. Penguin Random House, 2014. [Publisher](https://penguinrandomhouse.com/books/316683/8020-running-by-matt-fitzgerald)
- Humphrey, L., Hanson, K. & Hanson, K. *Hansons Marathon Method*, 2nd ed. VeloPress, 2016. [Listing](https://www.barnesandnoble.com/w/hansons-marathon-method-luke-humphrey/1122001544) · [The 16 Miler](https://lukehumphreyrunning.com/hansons-marathon-method-the-16-miler/)
- Rippetoe, M. *Practical Programming for Strength Training* / the novice effect. [Starting Strength PDF](https://startingstrength.com/contentfiles/novice_effect_rippetoe.pdf)

**Endurance**
- Stöggl & Sperlich (2015). The training intensity distribution among well-trained and elite endurance athletes. *Front. Physiol.* [Link](https://www.frontiersin.org/articles/10.3389/fphys.2015.00295/full)
- Sperlich et al. (2023). Training intensity distribution in elite endurance athletes. *Front. Sports Act. Living.* [Link](https://www.frontiersin.org/journals/sports-and-active-living/articles/10.3389/fspor.2023.1258585/pdf)
- Perspectives and determinants for training-intensity distribution in elite endurance athletes (2019). *IJSPP.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/31484159/)
- Silva Oliveira et al. (2024). Polarized training: systematic review and meta-analysis. *Sports Med.* [PDF](https://link.springer.com/content/pdf/10.1007/s40279-024-02034-z.pdf)
- Buist et al. (2008). No effect of a graded training program on running-related injuries in novice runners. *AJSM.* [Record](https://research.rug.nl/en/publications/no-effect-of-a-graded-training-program-on-the-number-of-running-r/) · [Design](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC1821023/)
- Nielsen et al. (2014). Excessive progression in weekly running distance and risk of running-related injuries. *JOSPT.* [Record](https://vbn.aau.dk/da/publications/excessive-progression-in-weekly-running-distance-and-risk-of-runn)
- Damsted et al. (2018). Training load changes and running-related injuries: a systematic review. [PubMed](https://pubmed.ncbi.nlm.nih.gov/30534459/)
- Bosquet et al. (2007). Effects of tapering on performance: a meta-analysis. *MSSE.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/17762369/)
- Wang et al. (2023). Effects of tapering in endurance athletes: systematic review and meta-analysis. *PLoS One.* [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC10171681/)
- Aubry et al. (2014). Functional overreaching: the key to peak performance during the taper? *MSSE.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/25134000/)
- Functional overreaching in endurance athletes: a necessity or cause for concern? (2020). *Sports Med.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/32064575/)
- Practitioner sources on Daniels' step-and-hold mileage guidance: [Outside](https://www.outsideonline.com/health/running/training-advice/running-101/myth-of-the-10-percent-rule/?scope=anon), [RunnersConnect](https://runnersconnect.net/?p=6471)
- Practitioner sources on cutback weeks: [RunnersConnect](https://runnersconnect.net/why-planned-down-weeks-are-important/), [USA Triathlon](https://usatriathlon.org/articles/training-tips/the-importance-of-recovery-weeks-and-rest-days)
- Fokkema et al. (2020). Training for a (half-)marathon: training volume and longest endurance run related to performance and running injuries. *Scand J Med Sci Sports.* [PMC](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7496388/)
- Interactions between monthly training volume, frequency and running distance per workout on marathon time (Hokkaido Marathon). [PubMed](https://pubmed.ncbi.nlm.nih.gov/36207466/)
- Esteve-Lanao, Foster, Seiler & Lucía (2007). Impact of training intensity distribution on performance in endurance athletes. *JSCR.* [DOI](https://doi.org/10.1519/R-19725.1)
- Seiler (2010). What is best practice for training intensity and duration distribution in endurance athletes? *IJSPP.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/20861519/)
- Long-run share discussions: [Outside](https://www.outsideonline.com/health/running/training-advice/running-101/mastering-the-long-run/?scope=anon), [Strength Running](https://strengthrunning.com/2016/02/how-long-should-my-long-run-be-relative-to-my-weekly-mileage/), [BeginnerTriathlete](https://beginnertriathlete.com/discussion/forums/thread-view.asp?tid=107410)

**Strength**
- ACSM (2009). Progression models in resistance training for healthy adults. *MSSE.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/19204579/)
- Rhea et al. (2003). A meta-analysis to determine the dose response for strength development. *MSSE.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/12618576/)
- Schoenfeld, Ogborn & Krieger (2017). Weekly resistance training volume and muscle mass. *J Sports Sci.* [PubMed](https://www.pubmed.gov/27433992/)
- Schoenfeld et al. (2016). Resistance training frequency and hypertrophy. *Sports Med.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/27102172/)
- Resistance training frequency and hypertrophy: a review (2018). [PubMed](https://pubmed.ncbi.nlm.nih.gov/30236847/)
- Schoenfeld et al. (2017). Strength and hypertrophy adaptations between low- vs high-load training. *JSCR.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/28834797/)
- Moderate vs high volume and muscle mass: a systematic review. *J Hum Kinet.* [Link](https://jhk.termedia.pl/A-Systematic-Review-of-the-Effects-of-Different-Resistance-Training-Volumes-on-Muscle,158681,0,2.html)
- Androulakis-Korakakis et al. (2021). The minimum effective training dose required for 1RM strength in powerlifters. *Front. Sports Act. Living.* [PMC](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8435792/)
- Bell et al. (2023). Integrating deloading into strength and physique sports training programmes: a Delphi consensus. *Sports Med. Open.* [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC10511399/)
- Bell et al. (2022). "You can't shoot another bullet until you've reloaded the gun": coaches' perceptions, practices and experiences of deloading. *Front. Sports Act. Living.* [PDF](https://www.frontiersin.org/articles/10.3389/fspor.2022.1073223/pdf)
- De Marco et al. (2024). Coaches' reductions in resistance training during deloads, tapers and travel: a survey. [PubMed](https://pubmed.ncbi.nlm.nih.gov/39446750/)
- Coleman et al. (2024). Gaining more from doing less? The effects of a one-week deload period during supervised resistance training. *PeerJ.* [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC10809978/)
- Effects of deloading periods in resistance training on muscular strength and hypertrophy (registered trial). [NCT06825052](https://clinicaltrials.gov/study/NCT06825052)
- Hickmott et al. (2022). The effect of load and volume autoregulation on muscular strength and hypertrophy: a meta-analysis. *Sports Med. Open.* [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC8762534)
- Iversen, Norum, Schoenfeld & Fimland (2021). No time to lift? Designing time-efficient training programs for strength and hypertrophy: a narrative review. *Sports Med.* [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC8449772/)
- Grgic et al. (2018). Effect of resistance training frequency on gains in muscular strength: a systematic review and meta-analysis. *Sports Med.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/29470825/)
- Ralston et al. (2018). Weekly training frequency effects on strength gain: a meta-analysis. *Sports Med. Open.* [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC6081873/)
- Pelland, Remmert, Robinson, Hinson & Zourdos (2026). The resistance training dose response: meta-regressions exploring the effects of weekly volume and frequency on muscle hypertrophy and strength gain. *Sports Med.* 56(2). [DOI](https://doi.org/10.1007/s40279-025-02344-w) · [Preprint](https://sportrxiv.org/index.php/server/preprint/view/460)
- Bickel, Cross & Bamman (2011). Exercise dosing to retain resistance training adaptations in young and older adults. *MSSE.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/21131862/)
- Robinson et al. (2024). Exploring the dose–response relationship between estimated resistance training proximity to failure, strength gain, and muscle hypertrophy. *Sports Med.* [DOI](https://doi.org/10.1007/s40279-024-02069-2)
- Zhang, Weakley et al. (2025). Superset versus traditional resistance training prescriptions: a systematic review and meta-analysis. *Sports Med.* [PMC](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12011898/)
- Robbins, Young & Behm (2010). Agonist–antagonist paired set resistance training: a brief review. *JSCR.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/20733520/)
- Haugen et al. (2023). Effect of free-weight vs. machine-based strength training on maximal strength, hypertrophy and jump performance. *BMC Sports Sci Med Rehabil.* [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC10426227/)
- Kassiano et al. (2022). Does varying resistance exercises promote superior muscle hypertrophy and strength gains? *JSCR.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/35438660/)
- Santos Junior et al. (2021). Classification and determination model of resistance training status. *Strength Cond J.* [PDF](https://www.researchgate.net/profile/Evaldo-Junior-3/publication/349287497_Classification_and_Determination_Model_of_Resistance_Training_Status/links/6029329b299bf1cc26c4894e/Classification-and-Determination-Model-of-Resistance-Training-Status.pdf)
- Suchomel, Comfort & Stone (2015). Weightlifting pulling derivatives. *Sports Med.* [PDF](https://link.springer.com/content/pdf/10.1007%2Fs40279-015-0314-y.pdf)
- NSCA. Weightlifting for sports performance (position statement). [PDF](https://dxpprod.nsca.com/globalassets/about/position-statements/weighlifting-for-sports-performance.pdf)
- Practitioner sources on weightlifting frequency: [BarBend](https://barbend.com/weightlifting-frequency), [Lift Vault](https://liftvault.com/programs/olympic/); novice LP summary: [Barbell Logic](https://barbell-logic.com/starting-strength-novice-linear-progression/)

**Exercise technique**
- Form-guide sources (NSCA *Exercise Technique Manual*, *Essentials* ch. 15, ACE Exercise Library, McGill) and the writing rules live in [EXERCISE_FORM.md](EXERCISE_FORM.md).

**Hybrid and health**
- Hickson (1980). Interference of strength development by simultaneously training for strength and endurance. *Eur J Appl Physiol.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/7193134/)
- Wilson et al. (2012). Concurrent training: a meta-analysis examining interference of aerobic and resistance exercises. *JSCR.* [Record](https://pesquisa.bvsalud.org/sms/resource/pt/mdl-22002517)
- Schumann et al. (2022). Compatibility of concurrent aerobic and strength training for skeletal muscle size and function. *Sports Med.* [PMC](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8891239/)
- Intra-session exercise sequence and the interference effect: a meta-analysis (2018). [PubMed](https://pubmed.ncbi.nlm.nih.gov/28917030/)
- Robineau et al. (2016). Specific training effects of concurrent aerobic and strength exercises depend on recovery duration. *JSCR.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/25546450/)
- Rønnestad & Mujika (2014). Optimizing strength training for running and cycling endurance performance. *Scand J Med Sci Sports.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/23914932/)
- Blagrove, Howatson & Hayes (2018). Effects of strength training on the physiological determinants of middle- and long-distance running performance. *Sports Med.* [Springer](https://link.springer.com/article/10.1007/s40279-017-0835-7)
- Beattie et al. (2014). The effect of strength training on performance in endurance athletes. *Sports Med.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/24532151/)
- Rønnestad, Hansen & Raastad (2010). In-season strength maintenance training increases well-trained cyclists' performance. *Eur J Appl Physiol.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/20799042/)
- Rønnestad et al. (2011). Strength maintenance in professional soccer players. *JSCR.* [PDF](https://nih.brage.unit.no/nih-xmlui/bitstream/handle/11250/171044/raastad%20JStrengthCondRes%202011.pdf?sequence=1)
- Lauersen, Bertelsen & Andersen (2014). Exercise interventions to prevent sports injuries. *BJSM.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/24100287/)
- Momma et al. (2022). Muscle-strengthening activities and mortality: a meta-analysis. *BJSM.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/35228201/)
- Bull et al. (2020). WHO 2020 guidelines on physical activity and sedentary behaviour. *BJSM.* [PMC](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7719906/)
- Lauersen, Andersen & Andersen (2018). Strength training as superior, dose-dependent and safe prevention of acute and overuse sports injuries. *BJSM.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/30131332/)
- Andersson, Bahr, Clarsen & Myklebust (2017). Preventing overuse shoulder injuries among throwing athletes: a cluster-randomised controlled trial in 660 elite handball players. *BJSM.* [Article](https://bjsm.bmj.com/content/51/14/1073)
- Specific modes of exercise to improve rotator cuff-related shoulder pain: systematic review and meta-analysis (2025). [PMC](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12011739/)
- van Dyk, Behan & Whiteley (2019). Including the Nordic hamstring exercise in injury prevention programmes halves the rate of hamstring injuries. *BJSM.* [Article](https://bjsm.bmj.com/content/53/21/1362)
- Wu et al. (2024). Do exercise-based prevention programs reduce injury in endurance runners? A systematic review and meta-analysis. *Sports Med.* [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC11127851/)
- Owen et al. (2020). Which specific modes of exercise training are most effective for treating low back pain? Network meta-analysis. *BJSM* (expression of concern published). [PubMed](https://pubmed.ncbi.nlm.nih.gov/31666220/)
- Some types of exercise are more effective than others in people with chronic low back pain: a network meta-analysis (2021). *J Physiother.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/34538747/)

**Postpartum**
- ACOG (2020). Physical activity and exercise during pregnancy and the postpartum period. Committee Opinion No. 804. *Obstet Gynecol.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/32217980/)
- Bø et al. (2017). Exercise and pregnancy in recreational and elite athletes: 2016/17 evidence summary from the IOC expert group meeting. Part 3: exercise in the postpartum period. *BJSM.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/28642221/)
- Goom, Donnelly & Brockwell (2019). Returning to running postnatal: guidelines for medical, health and fitness professionals managing this population. [PDF](https://athleticsni.org/download/files/Returning_to_running_postnatal_guideline_for_medical_health_and_fitness_professionals_managing_this_population.05.pdf)
- Donnelly et al. (2020). Infographic. Guidance for medical, health and fitness professionals to support women in returning to running postnatally. *BJSM.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/32376675/)
- Christopher et al. (2024). Clinical and exercise professional opinion of return-to-running readiness after childbirth: an international Delphi study and consensus statement. *BJSM* 58(6):299–312. [DOI](https://doi.org/10.1136/bjsports-2023-107489)
- Deering et al. (2024). Clinical and exercise professional opinion on designing a postpartum return-to-running training programme: an international Delphi study and consensus statement. *BJSM* 58(4):183–195. [DOI](https://doi.org/10.1136/bjsports-2023-107490)
- Deprato et al. (2025). Impact of postpartum physical activity on maternal depression and anxiety: a systematic review and meta-analysis. *BJSM* 59(8):550–561. [PubMed](https://pubmed.ncbi.nlm.nih.gov/39500542/)
- Beamish et al. (2025). Impact of postpartum exercise on pelvic floor disorders and diastasis recti abdominis: a systematic review and meta-analysis. *BJSM* 59(8):562–575. [PubMed](https://pubmed.ncbi.nlm.nih.gov/39694630/)
- Benjamin et al. (2023). Conservative interventions may have little effect on reducing diastasis of the rectus abdominis in postnatal women: a systematic review and meta-analysis. *Physiotherapy.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/36934466/)
- Gluppe, Engh & Bø (2021). What is the evidence for abdominal and pelvic floor muscle training to treat diastasis recti abdominis postpartum? *Braz J Phys Ther.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/34391661/)
- Daley et al. (2012). Maternal exercise and growth in breastfed infants: a meta-analysis of randomized controlled trials. *Pediatrics.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/22711727/)
- Burton et al. (2019). The biopsychosocial barriers and enablers to being physically active following childbirth: a systematic literature review. *Phys Ther Rev.* [DOI](https://doi.org/10.1080/10833196.2019.1632049)
- Murphy, Lahart, Carlin & Murtagh (2019). The effects of continuous compared to accumulated exercise on health: a meta-analytic review. *Sports Med.* [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC6745307/)
- Bosquet et al. (2013). Effect of training cessation on muscular performance: a meta-analysis. *Scand J Med Sci Sports.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/23347054/)
- Lovelady et al. (2009). Effect of exercise training on loss of bone mineral density during lactation. *MSSE.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/19727023/)
- Swain et al. (2016). Impact forces of walking and running at the same intensity. *JSCR.* [PubMed](https://pubmed.ncbi.nlm.nih.gov/27003452/)
