---
name: build-preset-plan
description: Build a new built-in training plan (bundled preset) for Train, or review and improve an athlete's plan, through an evidence-backed, athlete-reviewed process. Use when asked to create a built-in plan, turn a .trainplan or schedule into a preset, review a plan's weaknesses, or design a plan for a persona.
---

# Building a built-in plan

This process turns an athlete's plan (a `.trainplan` export) or a persona into an
improved, cited **built-in preset**. Every claim is sourced, and the athlete reviews the
plan twice. First used for *Weekday Hybrid Base Performance* (December 2026).

**Scope: this process makes plans, not app changes.** A run produces preset JSON, research-doc
updates and a review page. Anything that needs the app or its data to change is a **follow-up
the athlete decides on**: library entries, movement groups, schema fields, hallmark rules or UI.
Propose these in phase 7 (and file issues when asked). Don't build them in passing. Build
inside the preset's limits: library lifts, built-in groups, and what the preset schema supports
today.

Read first: `docs/research/TRAINING_PLAN_RESEARCH.md` (all of it; §4 is the lint), the
"Training plans", "Built-in presets" and "Presets are bundled JSON" notes in `CLAUDE.md`, and
the preset most like the one requested (`Packages/TrainCore/Sources/TrainCore/Resources/plan-*.json`).

```mermaid
flowchart LR
  I[0 Intake] --> A[1a Audit] --> R[1b Research] --> W[2 Weaknesses] --> F1{{3 Athlete review}}
  F1 --> P[4 Proposal] --> F2{{5 Athlete review}} --> B[6 Build + visualise] --> X[7 Follow-ups]
```

Stop and wait for the athlete at 3 and 5. Everything else runs without stopping. Keep a short
friction log in the scratchpad (anything that slowed the run or that the athlete had to correct)
for phase 7.

## 0. Intake

Ask everything in one message, with the plan file read first. The answers become the preset's
`persona`, `prerequisites`, `goodFit` and `notFor`.
- **Goal and horizon:** a race and its date, or base building? What comes next (e.g. "a
  marathon block later")?
- **History:** years of lifting and running, current weekly miles, past races.
- **Injuries and dislikes:** e.g. low back, so no deadlifts; shoulder pain. Movements they
  won't do, and ones they enjoy.
- **Equipment, with limits:** heaviest dumbbell, machines and their stack weight, what the
  cables reach, barbell or not, balls, bands or sliders. *Max loads change exercise choice*:
  55 lb dumbbells make 20-rep goblet squats a ceiling.
- **Time:** lifting cap per session, cardio cap on lift days vs other days, and the weekend.
- **Week shape:** week start, days they won't lift, the light or free days they need to stay
  consistent, and any days they're unlikely to train.
- Anything in the export that looks accidental (a missing run, an odd week). Confirm it
  before treating it as a weakness.

## 1a. Audit (no new claims)

- `cd Packages/TrainCore && swift run plan-lint <file>`. This prints hallmark notes and each
  lift day's estimated minutes.
- Count **direct weekly sets per region and per muscle** (`PresetHallmarks.regionSets` gives
  the four regions; do muscles by hand). Note the push vs pull balance and whether shoulder
  health (H12), hamstrings, calves and core are covered.
- Check the plan against every rule in the research doc, and against the intake.
- **Check what the app can express** before designing:
  - Steady (`lengthWeeks: 0`) plans repeat one cycle and **can't have light weeks or
    progression**, so a slow build has to be a long, fixed, start-anchored plan.
  - Supersets exist only as card notes labelled `A1:`/`A2:` (H13 reads these; #41).
  - No strength day can be marked optional, so the library card counts it as a lift day.
  - Built-in groups may include equipment the persona lacks (e.g. barbell members). Use
    single lifts instead.
  - Time and distance lifts plan a target, not sets × reps (H10 exempts them).
- Output: a numbered list of **research questions** (Q1…), each tied to something in the plan.

## 1b. Research (answer only those questions)

- Search the research doc first, then the web. Run independent searches in parallel.
- Prefer meta-analyses, trials and position stands. **Label the strength of every claim:**
  trial or meta-analysis, observational, coach consensus, practitioner, or extrapolated (a trial
  in a different population).
- **Verify every link** before writing it down. Search summaries get journals wrong and omit
  PMIDs. If a PMID can't be confirmed, use the DOI.
- Write findings into the research doc **before** presenting them: put them in the matching
  section, add a **For Train:** line, add each source to §6 and update the status-line date.
  Commit as `docs(research): …`.

## 2. Weaknesses

Rank them **W1…Wn, injury risk first**. Each one gives the claim, how strong the evidence is,
a linked source, and what it means for this plan. Also list what you checked and found **not**
to be a problem, and answer any side questions the athlete asked (cited). Keep it scannable:
tables for set counts, one short paragraph per weakness.

## 3. Athlete review

The athlete replies by ID (agree / disagree / adjust). Ask the one or two specific questions
the proposal depends on (equipment, preferences). Note any **scope additions** they make
(a second version of the plan, issues to file, library ideas). Library ideas are follow-ups
(phase 7), not part of the build.

## 4. Proposal

- **Week table** (day × cardio × strength), with superset pairs marked and each lift day's
  estimated minutes. Use the `SessionTimeEstimate` model: 3 min warm-up; a straight set is
  45 s of work + 90 s rest; a superset pair is 2 × 45 s + 15 s + 75 s per round. Give every
  day a time under the athlete's cap.
- **Sets per region and per muscle, before → after.** Aim for ≥ 4 for every region (H11) and
  both legs twice a week where time allows.
- **Running ladder:** step-and-hold blocks (three weeks at one volume, then a light week),
  well within Daniels' cap and H1. Keep ~80 % easy and one ⚡ session unless the level says
  otherwise. Keep lift-day runs within the cardio cap, and put growth on days without lifting.
- **Built-in preset:**
  - Library lifts only. Presets never invent weights, and the athlete's own lifts are
    swapped in after applying, with *Replace Lift…*.
  - One level, never scaled. Level describes volume and structure, not how exotic the lifts
    are.
  - Check for overlap with existing presets. Name the closest one and say how the new one
    differs.
  - If the athlete will want to switch between versions (e.g. with and without a long run),
    propose **siblings**: one strength week shared, two cardio ladders, the second starting at
    a mileage the first reaches.
- End with **numbered open questions**.

## 5. Athlete review

Apply their answers. Confirm the name. Turn each scope addition that changes the app into a
phase-7 follow-up, unless they explicitly ask for it to be done now.

## 6. Build and visualise

- **Generate preset JSON from a script** in the scratchpad. This keeps siblings in sync and
  makes rebuilds trivial. Adapt `reference/make_presets_example.py`.
  - Set `sessionCapMinutes` when the persona has a time budget (H13 enforces it).
  - Pair supersets with `A1:`/`A2:` note prefixes.
  - Fill `research` (anchors into the doc) and `sources`.
- Validate:
  - `swift run plan-lint --bundled <each plan-*.json>` must show no errors. Read the
    lift-day line and any H12 note.
  - Run `swift test`: the bundled-catalog, validator and hallmark suites run over every
    preset.
  - Add one focused test in `BundledPlanCatalogTests` for the preset's own promises (its
    days, its ladder, sibling overlap).
- Update the research doc: add the preset to the §5 mermaid diagram, plus one bullet on how
  the evidence shaped it.
- Commit as small Conventional Commits, straight to `main`.
- **Review page (Artifact):** adapt `reference/review_page_template.html` with
  `reference/make_page_example.py`. It should show:
  - a version toggle when there are siblings
  - the week grid with superset pairs, ⚡ key sessions and lift minutes
  - the 24-week ladder, with light weeks in teal and the sibling as a dashed line
  - sets per region, before → after
  - an evidence trail mapping W-ID → change → source → doc section
  
  Take the minutes from `plan-lint`, never from a second estimate. Copy that disagrees with
  the estimate is a bug.
- **Simulator check:** follow the `verify` skill.
  - Write a temporary XCUITest driver that runs with `-uiTestSeed`, opens Cardio →
    `cardio.plans` → `plans.card.<id>` and swipes through the page, saving screenshots to
    the scratchpad.
  - Read the PNGs, then **delete the driver**.
  - Check the card subtitle, the promo copy, the weekly-distance chart, the strength week
    and the calendar preview.

## 7. Follow-ups and wrap-up

- List what the app couldn't express, and the library, group or lint ideas the run raised.
  For each, say why it matters and offer to file an issue. Implement only if the athlete asks.
- Push only when the athlete asks.
- Tell the athlete how to use their own version: apply the preset, then use *Replace Lift…*
  for their own lifts.
- If the run taught something new about the process, update this skill.
