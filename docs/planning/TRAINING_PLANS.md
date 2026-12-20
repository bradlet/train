# Training Plans — Steady Weeks to Structured Programs (design draft)

> Status: **shipped** (iteration 2, 2026-11-30: steady mode #20, program mode #33, library + preview #38, hybrid #34, presets #10). Iteration 1 drafted 2026-11-24. Supersedes the "starter templates" and "light week" items of [STRENGTH_ROADMAP.md](STRENGTH_ROADMAP.md) and generalises issue #10 (race plan presets).
> Vision fit: plans are the main way the app shows its hybrid opinion. A good plan places strength and cardio together, so the user doesn't have to work out how they interact.

## 1. The problem

Athletes manage a plan in one of two ways, and many switch between them over a year:

| | **Steady** | **Program** |
|---|---|---|
| Shape | The same week, repeated indefinitely | A multi-week arc: base → build → peak → taper, or 3 build weeks + 1 light |
| How it progresses | Small, occasional target bumps when the athlete feels ready | Progression decided in advance, week by week |
| Typical user | "I lift Mon/Thu and run 4× a week, always" | "12 weeks to my marathon", "a 6-week strength block" |
| What hurts today | No targets, no memory of how the week has evolved | Not possible at all for strength; cardio only has recurring series |

**The goal:** one plan system where both are first-class and moving between them is a single action that loses nothing. A steady week should grow into a program, and a finished program should settle back into a steady week, with no re-entry.

## 2. Core idea: a plan is a base week plus how it changes

Both modes use the same object. The only difference is the timeline.

- **Steady plan** = a base week that **repeats forever**. Changes are small edits to the base week, made by hand or by accepting a nudge.
- **Program** = a base week stretched over **N weeks**, with a **progression rule** per item, **phases**, and optional **per-week overrides**.

Progression is **computed, not copied**. Week 5's targets come from the base week plus the rules plus any overrides. So editing the base week (swapping a lift, moving a day) flows through every future week, instead of forcing the user to edit eight copies.

```mermaid
flowchart LR
    Base["Base week<br/>(the board / the weekly calendar)"]
    Rules["Progression rules<br/>per item"]
    Phases["Phases & light weeks"]
    Over["Per-week overrides<br/>(only where the athlete edited one week)"]
    Week["Week N as shown & recorded"]
    Base --> Week
    Rules --> Week
    Phases --> Week
    Over --> Week
```

A steady plan is simply a program with `length = ∞`, no rules, and no phases. It needs no separate code path.

## 3. Generic across cardio, strength, and hybrid

```mermaid
classDiagram
    class TrainingPlan {
        id
        name
        origin : preset id / custom
        anchor : startDate | raceDate
        length : weeks | forever
        phases [Phase]
        tracks [PlanTrack]
        status : active | paused | finished
    }
    class PlanTrack {
        discipline : cardio | strength
        items [PlanItem]
    }
    class PlanItem {
        weekday
        prescription
        progression : ProgressionRule?
        overrides [weekIndex: prescription]
    }
    class CardioPrescription {
        type
        distance? / duration?
        isKeyWorkout
    }
    class StrengthPrescription {
        liftKey
        sets x reps (or range)
        target value?
        priority (lane order)
    }
    class ProgressionRule {
        hold | linear(+x per week) | percent | stepEvery(n) | wave
        lightWeekBehaviour
    }
    class Phase {
        name : base | build | peak | taper | light | race
        weeks range
    }
    TrainingPlan "1" --> "1..2" PlanTrack
    PlanTrack "1" --> "*" PlanItem
    PlanItem --> CardioPrescription
    PlanItem --> StrengthPrescription
    PlanItem --> ProgressionRule
    TrainingPlan --> Phase
```

- **Cardio plan:** one cardio track, for example issue #10's race plans. It generalises `ExerciseSeriesSpec`, whose "every N occurrences" progression is a `ProgressionRule.stepEvery`.
- **Strength plan:** one strength track. **The strength board is this track's base-week editor.** The board doesn't go away; it becomes the plan's face.
- **Hybrid plan:** both tracks on **one shared week axis and one set of phases**, so strength tapers when running peaks without the athlete arranging it.

**How plans reach the calendar:**
- **Cardio** keeps the existing rule that recurring plans are eager inserts of concrete `Exercise` rows. A plan materialises its sessions, tagged with a `planID` (the same way `seriesID` works today), and plan edits regenerate the future, unrecorded rows.
- **Strength** stays template-based. The board shows the **active week**, computed on the fly. Records store `slotID` (decided: a record remembers which card it was logged from) plus `planWeekIndex`, so past weeks can be shown as they were.

> ⚠️ This asymmetry (materialised cardio vs computed strength) is deliberate: cardio sessions are dated objects the user moves around the calendar, while strength is a weekly template. Section 9, question 1 asks whether to keep it.

## 4. Steady mode UX: "my week, gently evolving"

1. **Optional targets per card.** A card can carry a target, such as `185 lb`, `3×8–10`, `12 reps` or `45 s`. With no target, a lift is trend-only, which matches the earlier decision.
2. **Recording against a target** is one glance. The record sheet shows `Target 185 · Last 185` and the stepper starts on the target.
3. **Subtle nudges, never automatic changes.**
   - After the target is met **2 sessions in a row** (default), the card gets a small `↑ 190?` chip. One tap accepts it; a long press offers *Not yet*, which snoozes it for 2 weeks.
   - With a rep range (`3×8–12`): once the athlete records "top of range", the nudge proposes the next weight and resets reps to the bottom. This is double progression without per-set logging.
   - **Stall nudge:** the same target missed 3 times in a row offers *Drop to 175?*, worded gently. Sessions the athlete marks *Light session* never count toward a stall.
   - Nudges are **dismissible** and appear only on the card and in the record sheet, never as notifications.
4. **Plan changelog.** Every target change is remembered (`Squat 185 → 190, Nov 3`). The lift's progress chart draws the **target as a step line** behind the recorded points, so the plan's evolution and the results sit in one picture.
5. **Light sessions, not a one-off light week** (superseded 2026-12-07, see [research §2.5](../research/TRAINING_PLAN_RESEARCH.md#25-deloads)). The manual *Take a light week* toggle was removed. A pre-planned light week belongs to a plan (one fewer set, same target). An easy day the athlete chooses is a *Light session* marked on the record, which nudges ignore.

## 5. Program mode UX: "a plan with an arc"

1. **Week header** above the board and the Cardio weekly calendar: `Week 3 of 8 · Build`, with a thin **phase timeline** (base ▮▮ build ▮▮▮ peak ▮ taper ▮). Swipe or tap to preview future weeks. Past weeks are read-only with their records; future weeks show computed targets.
2. **Progression per item**, chosen when building the plan or from a card's *Plan* menu:
   - *Hold* (default for accessories)
   - *Add x per week*
   - *Add x every N weeks*
   - *Percent wave*
   - *Light every Nth week* (default 3:1)

   Presets choose these for you, and most users never open this.
3. **Edit scope**, borrowed from recurring calendar events. Editing a card in a program asks once: **This week only · This and later weeks · Whole plan**. The default is "this and later". The answer decides between an override and a base-week or rule edit.
   - **Cardio (2026-12-11, #50):** "This and later" and "Whole plan" also write the change into the applied plan's own snapshot (`TrainingPlan.carryCardioEdit`), the way Replace Lift does for strength. A steady plan's top-up weeks and Run It Again then keep the edit. A day move inside the week moves the snapshot session too. The bundled preset never changes.
   - **This Week Only (2026-12-14):** to change several things for one busy week, the athlete pulls the This Week Only lever on Cardio → Plan or Strength → Plan. While it's on, moves, skips, this-week edits of any cardio session or strength card, and sessions or lifts added for this week only are staged. A review lists them by day, with the date the week goes back to normal, and nothing is written until the athlete confirms. Card menus shrink to what the mode does. Strength moves and skips are week-keyed overrides, so the template never changes, and a plan card's sets × reps use its `PlanWeekOverride`. The per-card "This week only" scope choice stays for single edits. See [DATA_MODEL](../DATA_MODEL.md#this-week-only).
   - **Steady plans grow by consent (2026-12-11, #49):** after three full weeks of every planned run done at or past plan, the Cardio plan header offers more miles. A sheet shows the proposed +5 % or +10 % per run (half-unit steps, at least half a unit), lets the athlete leave runs out, and shows the week's total before and after. Only Confirm changes anything: the snapshot and the runs laid out after this week. Not Yet keeps it quiet for three weeks, as does confirming.
4. **When life happens**, a missed or partial week is detected when the next week starts. A single non-blocking banner offers:
   - **Repeat the week**, which shifts the remaining plan out by a week. This is the default for strength.
   - **Carry on**, which keeps the dates. This is the default when the plan is anchored to a race.
   - (The "Make it a light week" option was removed, with the manual light week; see research §2.5.)
   - **Repeat a Week (2026-12-11, #48):** from the plan header, at any time, the athlete can pause progression by repeating this week or going back to last week's load. Runs and strength both replay. A start-dated plan moves its remaining weeks and end a week later. A race plan keeps race day and gives up next week instead, only when that's a base, build or peak week that isn't light. Undo Last Nudge reverts it.
5. **Finishing a program (2026-12-08):** from the last week, the plan header's menu offers *What next?* Settle Into It and Run It Again each open a **confirmation sheet** that lists, line by line, what will change (`PlanSettleSummary`, `PlanRunAgainSummary`). Nothing happens until the athlete confirms.
   - **Past the end, nothing moves until the athlete chooses.** The plan stays active with the header "Finished · choose what's next".
     - `StrengthPlanWeek` **holds** the last full week: the last week that isn't light and runs the full strength rule, so never the taper's cut.
     - Cards keep showing that week's sets × reps and targets, with no nudges, and records aren't stamped.
     - Placement (`phaseWeek`) stays on the plan's last week, so no card moves.
     - The same hold covers a gap a nudge leaves between weeks.
   - **Settle into it** writes that held week into the cards, which become the athlete's own (a steady week). Lifts the plan parked in Offloaded that were never added are removed, along with their cards; their records stay. Settle is how a finished plan ends; Stop isn't offered past the end.
   - **Run it again** restarts the same program next week and **reuses the plan's cards**. Each card keeps its day, order and notes, goes back to the active lane, and its target is rebased on what was lifted. The new run's first phase then parks its later-phase lifts again.
   - **Pick the next plan.** Applying it stops this one (keeping its sessions) and backs up what it replaces.
6. **Stopping early:** the confirmation (`PlanStopSummary`) states what will happen, with counts.
   - Keep turns the unrecorded sessions into the athlete's own.
   - Remove deletes every unrecorded session, missed past ones included.
   - Lifts stay with this week's targets and sets (or the last full week's, in a light week).
   - Lifts parked for a phase the athlete won't reach are removed.
   - Recorded workouts and lifts are never removed.
   - A plan with no unrecorded sessions gets a single Stop.

## 6. Fluidity: moving between modes

```mermaid
stateDiagram-v2
    [*] --> Empty
    Empty --> Steady: build on the board / apply a steady preset
    Empty --> Program: apply a program preset
    Steady --> Program: "Make this a block" (choose length + preset progression;<br/>current targets become week 1)
    Program --> Steady: "Settle into it" at the end (held last full week),<br/>or "Stop plan" (this week's computed targets become the base)
    Program --> Program: "Run it again" (rebased) / pick next program
    Steady --> Steady: nudges accepted, edits
    Program --> Program: nudge a week later / earlier (dates shift)
```

**Invariants that make moving between modes safe:**
- Switching modes **never deletes records** and never changes history. Records hang off lifts and slots, not plan weeks.
- **"Stop program" keeps the athlete where they are.** The current week's computed targets become the steady base, so nothing jumps backwards.
- **"Make this a block"** starts from the athlete's *current* targets, so a program never asks them to re-enter weights.
- The board stays the editor throughout. The only visible difference between modes is the week header.

## 7. Hybrid plans: one arc, two disciplines

- **Phase coupling defaults.** These are an opinionated starting point, and every one can be edited.

| Phase | Cardio | Strength default |
|---|---|---|
| Base | Volume building | 2–3×/week, full progression |
| Build | Quality sessions added | 2×/week, progression continues |
| Peak | Key sessions | 1–2×/week **maintenance**: heavy, low volume, no new progression |
| Taper | Reduced volume | 1× light |
| Race week | Race | Optional primer only |
| Light (3:1) | Reduced | Light week, aligned across both tracks |

- **Placement awareness.** Presets mark their key sessions (athletes can change them, since key workouts are always athlete-defined). Building or applying a hybrid plan uses the hint rules from [STRENGTH_ROADMAP.md](STRENGTH_ROADMAP.md) (H2) as placement constraints: lower-body work stacks on key days (key workout first) and stays off the day before key workouts. See idea S1 in [STRENGTH_IDEAS.md](STRENGTH_IDEAS.md).
- **Pairing existing plans.** You can *attach* a strength plan to an active cardio plan (for example, add the "Runner's strength 2×" plan to a 16-week marathon plan). The phases line up by end date, and the strength track adopts the cardio plan's phases.

## 8. Presets (folding in issue #10)

- **One bundled, schema-versioned JSON format for every discipline.** Presets declare their tracks, phases, rules, and parameters.
- **Parameters asked at apply time**, kept to 3 questions or fewer:
  - start date or race date
  - which weekdays are available
  - an optional baseline: current weekly miles for cardio, or "use my recent records" for strength targets
- **First presets** (provisional until the research in #10; §10 replaces this list's level handling):
  - **Race plans** (#10): 5k, 10k, half, and marathon, built from the reference books.
  - **Strength:** *Runner's strength 2×* (steady), *Minimum effective dose* (steady, ~20 min), *6-week strength block* (program, 3:1).
  - **Hybrid:** *Half marathon + strength*, and *Base season hybrid* (steady).
- **Apply flow:** pick a preset, answer the parameters, preview the weeks with the phase timeline, then apply. Strength items merge into the board through the existing append-and-skip-duplicates rules, and the athlete can undo the whole application.

## 9. Open questions

> **Decided 2026-11-26** (with #20; any can be revisited):
> 1. **Keep the asymmetry.** Cardio stays materialised; strength stays a computed template.
> 2. **A plan doesn't own the board.** Cards outside a program are extras.
> 3. **One active cardio track and one active strength track.** A hybrid plan fills both.
> 4. **Nudge defaults:** met 2 sessions in a row, then +5 lb upper / +10 lb lower (2.5 / 5 kg), +1 rep, +15 s, or the distance stepper's increment. A stall after 3 misses offers one step down, and *Not yet* snoozes for 2 weeks. Not configurable for now.
> 5. **Light weeks:** ~~targets ×0.9~~ → **one fewer set, same target** (2026-12-07, research §2.5).
> 6. **`ExerciseSeriesSpec` stays** as the "repeat one session" tool.
>
> **Built in #20 (steady mode):**
> - targets on single-lift cards (Edit Plan), recording that starts on the target, and the nudges above
> - `StrengthTargetChange` as the changelog, drawn as a dashed step line on the lift chart
> - ~~*Take a Light Week* (board ⋯ menu)~~, removed 2026-12-07: plan light weeks and athlete-marked *Light sessions* replace it
>
> **Not yet:** double progression (it needs reps recorded with weight) and targets on group cards. Program mode is #33, hybrid plans are #34, and presets are #10.


1. **Keep the cardio/strength asymmetry?** The alternative is computing cardio weeks on the fly as well. That gives cleaner plan edits but is a big change to the current eager-series design.
2. **Should a plan own the board?** When a strength program is active, should cards outside the plan be allowed? Proposal: yes, as "extras" that aren't part of the plan.
3. **Multiple active plans:** limit to one active plan per discipline, or one hybrid plan? Proposal: one active cardio track and one active strength track, which a hybrid plan fills together.
4. **Nudge thresholds:** are 2 met sessions and +5 lb upper / +10 lb lower (2.5 / 5 kg) the right defaults, and should they be configurable at all?
5. ~~**Light-week scaling:** cut load (~85–90%), cut volume (one fewer set), or let the preset decide?~~ Decided 2026-12-07: cut volume (one fewer set), keep the target ([research §2.5](../research/TRAINING_PLAN_RESEARCH.md#25-deloads)).
6. **Is `ExerciseSeriesSpec` absorbed** into `TrainingPlan` over time, or does it stay as the lightweight "repeat this one session" tool?

## 10. Iteration 2 decisions (2026-11-30): program mode, library, presets

> Scope: #33 (program mode), #38 (plan library and calendar preview), #34 (hybrid), #10 (research + presets).

### Presets target one level, never scaled
Every preset declares **one** `level` (foundational · building · challenging) and its **prerequisites**. The level names mirror the exercise library's movement difficulty: they describe how demanding the *plan* is, never rank the athlete — a seasoned athlete short on time may well want a foundational plan. (The research literature, and plans applied before the rename, say novice · intermediate · advanced; `PlanLevel` still decodes those.) Plans are not scaled to other levels: rules that hold at one level can't hold at another (a challenging marathon plan keeps the long run under ~25 % of weekly volume; a foundational plan peaking at 35 mi/week still needs a 20-mile long run). Different levels are different presets. Apply-time parameters are only dates and an optional long-run weekday — never a volume scaler.

### The plan link and the uniform nudge
Cardio plan sessions are ordinary `Exercise` rows with `planID`, `planWeekIndex` and `planDayOffset` (the day in the plan week as laid out). The plan stores `startDate` plus a list of **shifts** `(fromWeek, days)`.

```mermaid
flowchart LR
    Start["plan.startDate"] --> Exp["expectedDate(week, day) = start + 7·week + day + Σ shifts(fromWeek ≤ week)"]
    Shifts["plan.shifts"] --> Exp
    Exp --> Moved{"session.date ≠ expectedDate?"}
    Moved -- yes --> M["'moved' mark · Reset to plan"]
    Moved -- no --> On["on plan"]
```

- **Moving one session** only changes its `date`. The link stays; the session is marked *moved*.
- **Nudging the plan** (±1 week from week *k*) appends a shift and adds the same delta to every **unrecorded** session with `planWeekIndex ≥ k`. A moved session keeps its own offset, because its date and its expected date move together. Recorded sessions never move. Undo removes the shift.
- Strength needs no row changes: its plan week is computed from the same calendar, so a shift moves it too.
- Missed-week **Repeat the week** is the same primitive (shift from the missed week by +7).

### Replacing a lift on a plan card
An athlete who doesn't like a planned movement swaps it with **Replace Lift…** (Replace Group… on a group card) from the card's menu, and stays on the plan. `PlanCardReplacer` changes only the card's identity (name, library id or group, muscle group).
- **Kept:** the link (`planID` + `planItemID`), day, order, sets × reps and notes, so progression, phase rules and light weeks carry on.
- **Target:** rebased so **this week asks for the new lift's last value**: `base = value − StrengthPlanWeek.progressionOffset(…)`, using the new lift's step. The change is logged under the new lift. With no history, or for a group, the card follows the trend.
- **Overrides:** one-week target overrides from this week on are dropped, because they were in the old lift's units. Their sets, reps and skips stay.
- **Snapshot:** the plan's snapshot (`specData`) learns the swap, so "Run it again" keeps it. The bundled preset never changes.
- **Never touched:** records. The old lift's history stays on the old lift, and a session already logged on the slot this week still ticks it.
- **Refused:** a lift or group the same day already plans (active section) is refused, with a notice and never a duplicate.

### Preset format
One schema-versioned JSON file per preset, `TrainCore/Resources/plan-<id>.json`. Cardio is written **explicitly per week** (race plans are irregular; the plan you read is the plan you get). Strength is a base week with per-item progression rules and the §7 phase coupling. Presets carry promo copy (tagline, summary, good fit / not for), prerequisites, and links to the research doc. Presets never invent weights: strength targets come from the athlete's own records, else the card is trend-only.

The applied preset is **snapshotted** on the `TrainingPlan`, so an app update never changes a running plan.

**Every preset has a persona line (decided and built 2026-11-30).** Alongside the brief description, a preset carries a `persona` field: one plain-text sentence saying **who would want this plan**. The discipline mix (endurance / strength / hybrid) doesn't do that job. Two hybrid plans can suit very different athletes:
- *Marathon + Strength Maintenance:* "Marathoners chasing a time who lift only to stay durable. Running comes first, at all costs."
- *10K + Hypertrophy:* "Lifters who want a balanced week that still puts muscle gain first, with a 10K as the running goal."

The library row (under the name) and the plan page (under the tagline) show this line, so the athlete can tell whether a plan matches their priorities before reading the details. How it's built:
- the discipline mix is `PlanPreset.category` (`PlanCategory`), **computed from `disciplines`** rather than stored, so the two can't disagree and the JSON doesn't repeat it;
- `PresetValidator` requires a persona line ("no persona line");
- the view reads `personaLine`, which hides a blank line and the category word ("endurance") that snapshots applied before the line existed hold in `persona`.

### Validation and hallmarks
`PresetValidator` checks structure (ids exist in the library, phases cover the length, sessions have a size). `PresetHallmarks` turns the research's findings into per-level lint rules (volume ramp, cutback cadence, taper, long-run share, easy share, strength maintenance at peak, no lower-body lane the day before a key session) and runs over every bundled preset in the unit tests.

### Library and preview
A **Plans** item in Cardio → Plan and Strength → Plan opens one shared library, filtered to that discipline plus hybrids; Home's hybrid week shows the active plan's header.

### Plan discovery: goal first (2026-12-08)
The library grew busy: discipline and race chips plus level chips, and 13 of 22 presets were race plans that filled the list for anyone not racing. More facets are coming (equipment, audience), so discovery now runs on one generic query.

- **Goal first.** A goal picker (*All · Race · Endurance · Strength · Muscle · Durability · Health*, with counts) leads. Every preset names `goals` (`PlanGoal`, required on built-ins, primary first); `race` belongs to race-anchored plans alone (`PresetValidator.goalProblems`).
- **Race prep shows only when asked for.** Browsing every goal lists plans by primary goal and collapses race prep into distance chips (5K · 10K · Half · Marathon, with counts). Any other goal never includes race plans.
- **One Filters line.** A Filters button (badged with the count set) opens `PlanFiltersSheet`: discipline, level (its "describes the plan" caption moved here), days a week, length, equipment and audience. Under the goal picker, one summary line shows what's set and clears it.
- **Equipment is derived, never tagged** (`PlanFacets.equipment`): from each lift's library `equipment`, each group card's members (any one member's gear covers the card), and cardio types (Bike, Elliptical, Swim → pool). Coarse items (`PlanEquipment`); a requirement another already implies is dropped; `extraEquipment` covers the rare miss. **Equipment never hides a plan**: with it set, plans the athlete can equip rank first and the rest say "Needs barbell & plates". The plan page lists "What you'll need".
- **Audience is two-level and tags, never gates** (`PlanAudience`): a group (Women's health · Men's health · Life stage) optionally narrowed to a focus (Pregnancy, Postpartum, Perimenopause & menopause · Age 50+, Returning after a break, Teen athletes), stored as `womens-health.postpartum`. A plan can carry several, and **every built-in must carry at least one** (`PresetValidator`, "no audience"). A bare group tag means the plan suits anyone in that group in general: every general adult plan carries both Men's health and Women's health. A focus means the plan is written for that situation. Picking a group matches every tag in it; **a focus matches only that focus**, so a postpartum search never surfaces a general plan. Audience describes who the athlete is; how hard or race-focused a plan is stays in Level and Goal. Audience never hides a plan from the default list. Rows badge only focuses (a bare group says nothing that sets a plan apart), and the plan page lists every tag under "Suits".
- **Equipment items (2026-12-08):** a home multi-gym (a Bowflex, a cable station) is `cable-machine` ("Cable machine / multi-gym"), apart from the commercial `machines` (selectorized, Smith, sled).
- **Audience coverage, 2026-12-08:** all 22 built-ins suit both Men's and Women's health; First 5K and Strength Foundations are also tagged Returning after a break. No plan yet targets Pregnancy, Postpartum, Perimenopause & menopause, Age 50+ or Teen athletes, and Men's health has no focuses yet (tracked in a GitHub issue).
- **Ready for a profile.** `PlanQuery` is Codable and UI-free. An onboarding questionnaire (planned) only has to produce the default query; matching won't change.
- Lists of goal, audience and equipment values decode leniently (`LenientRawValue`): an unknown value from a newer `.trainplan` is dropped, not fatal.

```mermaid
flowchart LR
    P[PlanPreset] --> F[PlanFacets<br/>goals · audience · category · level<br/>event · length · days · equipment]
    Q[PlanQuery<br/>goal picker + Filters sheet<br/>later: onboarding profile] --> M[PlanMatcher]
    F --> M
    M --> S[sections · goal counts · race counts]
    M --> R[rows: unmet equipment]
    S --> V[PlanLibraryView]
    R --> V
``` A plan's page is its promo (who it's for, prerequisites, volume by phase, sources) plus a **preview over the athlete's calendar**: the weekly calendar with the plan's sessions as dashed ghost cards beside existing ones, and neutral conflict / placement markers (never pressure colours). The preview and Apply share one materializer, so they can't drift.

### Custom plans and schedule backups (2026-12-03)
Built-in presets are **immutable**: bundled JSON that nothing writes. The athlete's own plans are `CustomPlan` rows. Each holds a `PlanPreset` snapshot with a `custom-<uuid>` id, so applying, previewing and the "Active" badge work exactly as for a preset. `CustomPlanStore` is their only write path.
- **Duplicate** (any plan's page) copies it into a custom plan and opens the **editor** (`CustomPlanEditorView` over the pure `CustomPlanDraft`). The editor covers:
  - The name.
  - Repeating or fixed. A fixed plan's length is the sum of its **phases** (built-in kinds only: Base, Build, Peak, Taper, Race). Resizing or removing a phase splices weeks at that phase, so later weeks keep their sessions.
  - **Light weeks**: one fewer set on every lift, same weights (research §2.5).
  - Each week's cardio sessions.
  - The strength week: lifts or groups from the library, with sets × reps.

  It doesn't author progression rules or phase strength rules; a duplicate keeps its own.
- **Per-phase strength (2026-12-07).** In a fixed plan with phases, the strength week can be shown for one phase. A lift can then sit that phase out or take different sets × reps there, and a lift can be added for that phase only. This is stored on the item:
  - `PresetStrengthItem.phases` lists the phases the lift runs in; `nil` means every phase.
  - `phaseChanges` holds the sets × reps per phase. A phase never changes the target.

  Both fields are keyed by **phase index**, because two phases can share a kind. Only `CustomPlanDraft` writes them, and it re-indexes when a phase is removed. `StrengthPlanWeek` applies a phase's sets × reps before progression, the phase rule, the light week and overrides.
  - **On the board**, a lift outside this week's phase waits in its day's **offloaded** section with a "Joins wk N · Phase" badge (`StrengthPlanWeek.joinsLabel`). The badge shows even before the plan starts (`StrengthPlanWeek.phaseWeek`).
  - **Phase changes**: `PlanPhaseBoard.reconcile` runs when the plan is applied and whenever the phase changes, and it acts only on cards whose membership changed.
    - A lift whose phase **ends** moves out by itself; dropping work never needs a go-ahead.
    - A lift whose phase **starts** stays offloaded and is flagged as **waiting**, because the plan never adds work on its own. The flags are a highlighted "New in Build" card with **Add to week**, a board banner ("Build starts: 2 lifts are ready to add", with Add All and Review), and a dot on the day chip.
    - Any move the athlete makes calls `PlanPhaseBoard.settle`, which records the phase in `StrengthExercise.planPhaseIndex`. So their choices stand until the next boundary, such as dragging a lift in early.
  - A plan with phase-scoped lifts keeps its own phases, so it never lines up with a cardio plan.
- **Before a plan starts: the "pre" phase (2026-12-16).** Any strength plan applied for a later date leaves this week's board alone, because a new athlete read it as a bug when the lifts changed at once while the runs sat a month out. The weeks before the start act as an implied phase in which none of the plan's lifts run:
  - At Apply, the plan's new cards wait in their day's **offloaded** section with a "Starts Jan 11" badge (`PlanPhaseBoard.placeBeforeStart`, `planPhaseIndex` = `awaitingStart`). A later-phase lift keeps its "Joins wk N · Phase" badge. Cards the plan adopts or reuses stay where they are (`placedBeforeStart`).
  - The athlete's cards the plan replaces **stay in the week** until it starts. They are marked `StrengthExercise.retiresWithPlanID` and show an "Until Jan 11" badge (`StrengthPlanWeek.retiresLabel`).
  - On the start date, `reconcile` moves the waiting cards into their lanes **by themselves**, because Apply was the go-ahead. That is the one place the plan adds work, and a later phase's lifts still wait for Add to week. The marked cards are removed then (`PlanPhaseBoard.retiring`); their records stay.
  - The athlete's moves before the start stand: a card dragged into the week early, or one offloaded on purpose (which then waits at the start like a phase starting).
  - Stopping or undoing before the start clears the marks, so the athlete's week stays as it was, and removes the plan's waiting cards (`isParked`).
- Custom items may carry what the bundled catalog can't supply: `name`, `muscleGroup` and `metric` for the athlete's own lifts, and `target`, which is the athlete's own week-0 number (presets still never invent weights). `PresetValidator(mode: .custom)` checks structure only, and hallmarks aren't enforced: the athlete decides.
- Custom plans and backups are listed under **My Plans** at the top of the library.

**Apply replaces, within the plan's span; backing up is the athlete's choice** (#52). Cardio plans affect only cardio, strength plans only strength, and hybrids both:

```mermaid
flowchart TD
    A[Apply / Restore] --> B{"ScheduleReplacement.make<br/>anything replaced, or a plan to stop?"}
    B -- no --> E[Apply the plan]
    B -- yes --> C["Confirm: what's replaced"]
    C -- Back Up & Apply --> D["ScheduleSwap.clear(keepBackup: true):<br/>stop running plans in those tracks<br/>(their later sessions stay, unlinked)<br/>→ save “Schedule backup Dec 3, 2026” → remove replaced"]
    C -- Apply Without Backup --> D2["ScheduleSwap.clear(keepBackup: false):<br/>same, but what's replaced is kept only in memory"]
    D --> E
    D2 --> E
    E --> F["Undo: undoApply + restore what was replaced<br/>(ScheduleSwapResult.replaced), deleting any backup"]
```

- **Cardio:** every unrecorded session from the day the athlete joins the plan (its first day, or today for a plan joined mid-way) to its last (a steady plan: its materialised horizon), the athlete's own or another plan's.
- **Strength:** every active board card, except the athlete's own cards the plan takes over (same lift or group, same day). Offloaded cards stay. For a plan that starts after this week, the cards aren't removed at Apply: `ScheduleSwap.clear(keepCardsUntilStart:)` hands them back as `retiring`, and they go on the start date (see "Before a plan starts"). The backup still holds them, Undo restores only what went at once, and the confirmation says "…will be replaced when the plan starts Jan 11." Restoring a backup still replaces at once.
- **Never touched:** recorded sessions and strength records.
- In My Plans, swiping one of the athlete's plans or backups offers **Delete**, which asks first.
- The backup is a custom plan of kind `backup`, anchored to its original first week. Its page offers **Restore Schedule**, which puts the sessions and cards back as the athlete's own (unlinked, with their targets) through the same confirm-and-back-up flow. Restoring can be undone the same way.

### You're on this plan, and Reset to Plan Default (2026-12-11, #51)

- A plan's page knows when it's the athlete's running plan (an active `TrainingPlan` with the page's `presetID`, built-in or custom). It shows a **You're on this plan** badge and no Apply; the library row reads **Active · Edited** once it's been changed.
- "Edited" is measured against the plan as first applied, `TrainingPlan.appliedSpecData` (the snapshot plus each card's sets × reps and optional flag as laid down, so an adopted card's own sets aren't an edit). An app update that changes a bundled preset isn't an edit. `PlanEdits.summary` lists:
  - plan-wide cardio edits (scoped edits, Ready for more miles);
  - a lift swapped with Replace Lift;
  - sets × reps changed for every week, and the optional flag;
  - one-week changes for this week or later (earlier ones are history).
- An edited plan offers **Reset to Plan Default**, confirmed with those lines. `PlanReset` keeps the athlete's place: the plan week, dates, nudges and repeats stay. The snapshot goes back to as applied; upcoming unrecorded runs are laid out again from it (a repeated week as its replay, never before today, never over a recorded run), which also undoes single-session moves; lifts swap back through `PlanCardReplacer` (target rebased); upcoming overrides are cleared. Recorded work and targets stay.

### Event plans (2026-12-04)
A race-anchored preset (`anchor: race`) is **race prep**, and names its race in `event` (`PlanEvent`: `5k` · `10k` · `half-marathon` · `marathon`). `PresetValidator` requires the event on bundled race plans, refuses it on start-anchored ones, and checks that the final week's race matches its distance. A custom race plan may leave it out and reads as "Race". In the library, race plans carry a flag badge naming the event (`PlanCopy.eventBadge`), and race prep is a goal of its own with distance chips (see "Plan discovery: goal first"); My Plans follows it too. A plan's page names the date picker for its event ("Marathon day").

There is a cardio marathon and a hybrid marathon at every level:

| Level | Cardio | Hybrid |
|---|---|---|
| Foundational | First Marathon | First Marathon + Strength |
| Building | Marathon Builder | Marathon + Strength Maintenance |
| Challenging | Marathon Performance | Marathon Performance + Strength |

**A too-soon race joins mid-plan.** The athlete picks race day and the plan counts back from it. When the race is closer than the plan is long, the plan's first week is already past. The athlete then joins at the week the race date implies, and the weeks keep their numbers ("Week 11 of 18 · Peak"). Nothing is ever laid before today.

**A start plan can start at a chosen week (#40).** A fixed start-anchored plan's page offers **Start at**, listing every week with what it asks for (`PlanStartWeek.options`, labelled by `PlanCopy.startWeekLabel`: phase, light, miles, long run, required lift sets after phase rules and the light-week cut). An athlete who is already partway fit, such as one moving between sibling plans, joins where the load matches theirs instead of at week 1. The chosen week N falls on the start date, so week 0 moves back N weeks (`PlanParameters.startWeek`). From there it is the race join: the weeks keep their numbers, the weeks before are skipped, and targets rebase. A start date in the future leaves today inside a skipped week, so `PlanCalendar.firstWeek` (`TrainingPlan.joinedWeek`) treats every date before the joined week as *before* the plan ("Starts Mon, Dec 21"), never as a plan week. Race and steady plans have no choice, and Run It Again starts from week 1.

```mermaid
flowchart LR
    R[Race day] --> S["startDate = race week − (length − 1) weeks<br/>(PlanMaterializer.startDate)"]
    C["Start date + chosen week N"] --> T["startDate = start week − N weeks"]
    S --> Q{"startDate before this week?"}
    T --> P["firstWeek = N<br/>(PlanCalendar.firstWeek)"]
    P --> Q2{"today inside week ≥ N?"}
    Q2 -- yes --> J
    Q2 -- no --> L
    Q -- no --> F["firstWeek = 0: the whole plan"]
    Q -- yes --> J["firstWeek = the week containing today<br/>(PlanMaterializer.firstWeek)"]
    J --> L["Sessions from the join date on only<br/>(PlanLayout.joinDate)"]
    L --> A["Apply: TrainingPlan.joinedWeek = firstWeek"]
```

- **The page says where you join** (`PlanJoin`, `PlanCopy.joinNote`): which week, how many weeks of which phases are skipped, and what the joined week asks for ("about 28 mi with a long run of 13 mi"). A chosen start week reads "You'll start at week N of L…" (`PlanJoin.isRace` is false). It's information, not a warning, and never in pressure colours. The preview pages from the join week.
- **Skipped weeks are never missed.** `MissedWeekDetector.check(firstWeek:)` ignores weeks before `joinedWeek`, and the header's phase timeline greys them out.
- **The past is never replaced.** `ScheduleReplacement` starts its span at `PlanLayout.joinDate`.
- **Strength starts on the athlete's own last value.** `PlanApplier.seedTargets` rebases each card's week-0 target so the joined week asks for the last value (`StrengthPlanWeek.baseTarget`, the same rule Replace Lift uses). Attaching strength to a running cardio plan joins at that plan's current week in the same way.
- `PlanParameters.now` is `nil` for a backup restore, which goes back exactly where it was.

### Plan files: sharing as `.trainplan` (2026-12-06)
Plans are how schedules travel. A `.trainplan` file holds one plan, self-contained, to share with another athlete, hand to an agent to tune, or read with any other tool. Files are the **only** channel: the app never fetches, browses or deep-links plans from the network. A community library, if one exists, is a separate product that trades these files. So the format is open and documented here.

```mermaid
flowchart LR
    S["Share My Schedule…<br/>(tracks, start week, N weeks)"] --> P["ScheduleSnapshot.save<br/>→ a custom plan (removes nothing)"]
    P --> X["Share Plan File<br/>(any plan's page)"]
    X --> F[".trainplan<br/>(PlanFile.make)"]
    F --> I["Open in Train / Import Plan…<br/>(PlanFile.read → preview)"]
    I --> M["Add → My Plans<br/>(CustomPlanStore.importPlan)"]
    M --> A["Apply as usual:<br/>preview → backup → Undo"]
```

- **Snapshot.** `ScheduleReplacement.make(disciplines:spanStart:weeks:…)` picks the unrecorded cardio sessions in the chosen weeks and every active board card. `ScheduleSnapshot` saves them through the backup conversion (`ScheduleBackup.preset`) as a `custom` plan named "My schedule <date>", keeping trailing empty weeks as rest weeks. The strength board is a weekly template, so strength is always one week.
- **Export.** `PlanFile.make` embeds the movement groups the plan's strength items name and every custom lift (`user-` id) that the plan or those groups name. Rotation state (block anchors, held or paused lifts), records and CloudKit ids never go in.
- **Import.** `PlanFile.decode` refuses files that are too large (1 MB), use a newer `formatVersion` or `schemaVersion`, exceed the caps (104 weeks, 21 sessions a week, 80 strength items, 50 groups, 200 custom lifts), or fail `PresetValidator(mode: .custom)`. Research hallmarks come back as **notes**, shown neutrally and never blocking the import. `CustomPlanStore.importPlan` reuses a group or lift the athlete already has (by id, else by name), creates any that are missing with the file's id (so re-importing never duplicates), and adds the plan with a fresh `custom-` id. **Importing never applies.**
- **Opening a file.** `Info.plist` exports `com.bradlet.train.plan` (conforms to `public.json`, extension `trainplan`) and registers Train as its owner. `TrainApp.onOpenURL` → `PlanRouter.openPlanFile` → the library's import preview. Import Plan… in the library accepts `.trainplan` and plain `.json`.

**The format** (`formatVersion` 1). Keys are sorted, the JSON is pretty-printed, and dates are ISO 8601:

| Key | What |
|---|---|
| `formatVersion` | `1`. Changes are additive; a newer file is refused, never misread. |
| `exportedAt` | When the file was written. |
| `plan` | A `PlanPreset` (schema v1), exactly the format of `TrainCore/Resources/plan-*.json`. Every key below is required, but may be empty: `schemaVersion`, `id`, `version`, `name`, `persona`, `disciplines`, `level`, `prerequisites`, `tagline`, `summary`, `goodFit`, `notFor`, `anchor`, `lengthWeeks` (0 = steady), `phases`. Optional: `event`, `unit` (`mi`/`km`), `lightWeeks`, `cardio`, `strength`, `research`, `sources`. |
| `groups` | `[{id, name, pattern?, members: [{libraryID, name, muscleGroup, primaryMetric}]}]` |
| `customLifts` | Library entries (`id`, `name`, `description`, `muscleGroup`, `secondaryMuscleGroups`, `equipment`, `difficulty`, `primaryMetric`), plus optional `pattern` and the form guide (#42): `steps`, `cues` and `commonMistakes`, each a list of strings, left out when empty. Importing keeps the guide on a new lift. |

Inside `plan`: cardio days count from the athlete's week start (0–6). `distance` is in the plan's `unit`, `duration` in minutes, and `key: true` marks a key session (the athlete can change it). A strength item names a `lift` (library id) or a `group`, with `sets`/`reps`, and optionally `progression`, `notes`, `name`/`muscleGroup`/`metric` (for lifts outside the bundled catalog) and `target` (in the lift's internal unit: lb, count, seconds or miles).

```json
{
  "exportedAt" : "2026-12-06T18:00:00Z",
  "formatVersion" : 1,
  "groups" : [],
  "customLifts" : [],
  "plan" : {
    "anchor" : "start", "disciplines" : ["cardio", "strength"], "goodFit" : [], "id" : "custom-…",
    "level" : "foundational", "lengthWeeks" : 1, "name" : "My schedule Dec 6, 2026", "notFor" : [],
    "persona" : "", "phases" : [{ "name" : "base", "weeks" : [1, 1] }], "prerequisites" : [],
    "schemaVersion" : 1, "summary" : "A snapshot of 2 cardio sessions and 1 strength card.",
    "tagline" : "My schedule as of Dec 6, 2026.", "unit" : "mi", "version" : 1,
    "cardio" : { "weeks" : [{ "week" : 1, "sessions" : [
      { "day" : 1, "type" : "Easy Run", "distance" : 4 },
      { "day" : 3, "type" : "Tempo Run", "duration" : 40, "key" : true, "notes" : "20 min steady" }
    ] }] },
    "strength" : { "base" : [
      { "id" : "item-1", "day" : 2, "lift" : "back-squat", "sets" : 3, "reps" : 5, "metric" : "weight", "target" : 185 }
    ] }
  }
}
```

**Validating outside the app.** `cd Packages/TrainCore && swift run plan-lint <file>...` checks a `.trainplan` exactly as importing it would, or a bare preset JSON as an athlete's own plan. With `--bundled`, a bare preset is checked as a built-in: promo copy and persona are required, and hallmarks are rules. It prints `error:` and `note:` lines, then `OK` or `FAILED`, and exits non-zero on problems (`PlanLint`).

### Sources
Endurance presets build on the principles of *Daniels' Running Formula*, *Advanced Marathoning* (Pfitzinger & Douglas), *80/20 Running* (Fitzgerald) and *Hansons Marathon Method* — original plans, never copies of their tables. The research dump with source links lives in `docs/research/`.
