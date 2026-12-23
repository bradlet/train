# Exercise Form Guides

> Status: **living reference** for the strength library's form guides (#42). Started 2026-12-20. It covers how the bundled guides in `Packages/TrainCore/Sources/TrainCore/Resources/StrengthExerciseLibrary.json` are written, the sources behind them, and which entries were written from which sources.
> Each guide is written **in our own words** from established coaching sources. Nothing is copied from a book's checklist or a website's text.

## What a guide is

Every library entry can carry three optional lists (`LibraryExercise.steps`, `cues`, `commonMistakes`). The app shows them on the Form Guide screen (`FormGuideView`), which opens from:
- the library detail;
- Strength → Progress lift detail;
- a board card's menu and the record sheet;
- each strength day on a plan's page.

Custom lifts carry the same lists. The athlete writes them, and they travel in `.trainplan` files.

```mermaid
flowchart LR
    J["StrengthExerciseLibrary.json<br/>steps · cues · commonMistakes"] --> L[LibraryExercise]
    U["UserLibraryExercise<br/>(athlete's own)"] --> L
    L --> G[FormGuideView]
    G --- A[Library detail]
    G --- B[Lift detail]
    G --- C[Card menu / record sheet]
    G --- D[Plan page]
```

## Writing rules

`FormGuide.validationProblems` and `BundledExerciseLibraryTests` enforce the measurable rules. The rest are editorial.

| Rule | Enforced |
|---|---|
| 3–8 steps, in order: setup → the movement → the way back | test |
| No blank lines and no leading or trailing spaces; each line ≤ 160 characters | test |
| Cues and mistakes only alongside steps; 1–3 of each, as many as the lift needs | test (lines), editorial (count) |
| **Sound like a coach, not a template.** Variants of one lift (curls, calf raises, bench variants, lunges) lead with what makes each different. Stock phrases ("brace your trunk", "under control") appear only where they earn their place, never as a step of their own, and no filler closing step. A cue is something a coach would shout ("Elbows to your back pockets"), not a restated step. Scaling tips are cues, not mistakes | editorial |
| Every lift a built-in plan uses has a guide (`PlanPreset.liftIDs`), and so do ≥ 90 % of entries | test |
| Imperative and plain: "Brace your trunk", not "The athlete should brace" | editorial |
| Breathing appears only where it matters (heavy squats, hinges, presses: breathe in and brace before each rep) | editorial |
| **Safety-relevant setups state the setup and when to stop.** This covers loaded hinges, heavy squats and bench presses (pins, a spotter or safeties), overhead pressing, Olympic lifts, jumps, Nordic curls and loaded carries. The stop condition is specific to the lift and worded for it ("Rack it the moment your lower back rounds"), never a stock "Stop the set if…" line, and other lifts don't carry one | editorial |
| No sets, reps, tempo prescriptions or loads: the plan sets those | editorial |
| No medical claims and no diagnosis. "Stop if you feel sharp pain" is fine; "this fixes back pain" is not | editorial |
| No pressure language and no brand names; American spelling, like the rest of the UI | editorial |
| Match the entry's `equipment` (a dumbbell guide never says barbell) and its metric (a timed hold says "hold", not "reps") | editorial |

## Sources

Evidence strength: these are **coaching-consensus technique references**, not trials. Exercise technique is taught, not tested head to head, so the guides follow the professional bodies' standard teaching.

- NSCA (2021). *Exercise Technique Manual for Resistance Training*, 4th ed. Human Kinetics. Step-by-step checklists for about 100 free-weight, machine and core exercises, by body region. **Professional body, coach consensus.** [Human Kinetics](https://us.humankinetics.com/products/exercise-technique-manual-for-resistance-training-4th-edition-with-hkpropel-online-video)
- Haff & Triplett, eds. (2016). *Essentials of Strength Training and Conditioning*, 4th ed. (NSCA). Ch. 15, exercise technique for free-weight and machine training, including spotting guidance. **Professional body textbook, coach consensus.**
- American Council on Exercise. *Exercise Library*: starting positions, step-by-step movement and form tips per exercise. **Professional body, practitioner level.** [ACE](https://www.acefitness.org/resources/everyone/exercise-library)
- NSCA. *Weightlifting for sports performance* (position statement): Olympic-lift technique and progressions. **Position statement.** [PDF](https://dxpprod.nsca.com/globalassets/about/position-statements/weighlifting-for-sports-performance.pdf) (also in TRAINING_PLAN_RESEARCH §6)
- McGill, S. *Ultimate Back Fitness and Performance* / *Back Mechanic*. Bird dog, curl-up and side-plank technique (the "big three") and spine-sparing hinging. **Researcher-practitioner books.**

## Coverage log

One row per reviewed batch: which entries were written, and from which sources.

| Batch | Entries | Sources | Reviewed |
|---|---|---|---|
| 1 | Every lift a built-in plan uses (67) | NSCA manual, Essentials ch. 15, ACE library; NSCA weightlifting statement for the Olympic lifts; McGill for the core | 2026-12-20 |
| 2 | The other 152 entries, by muscle group (quads & calves, glutes & hamstrings, chest & shoulders, back & biceps, arms & core, full body) | NSCA manual, Essentials ch. 15, ACE library; McGill for the core. Coach practice where neither covers a movement (devil press, Spanish squat, Svend and Tate press, Copenhagen plank, Bayesian curl) | 2026-12-21 |
| Accuracy check | All 219, each compared with at least one published how-to guide; 4 errors and 17 small fixes (bench safeties set below the touch point, leg-press calf-raise catches released and relocked, JM press rewritten, snatch bail both ways, scaling tips moved from mistakes to cues) | ACE, NSCA, ExRx, NASM, physiotherapy handouts; JM Blakely's own JM press description (EliteFTS); Catalyst Athletics for the snatch bail | 2026-12-21 |
