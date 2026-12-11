# Preset format cheat sheet

A summary of `PlanPreset` (`Packages/TrainCore/Sources/TrainCore/Services/Plans/PlanPreset.swift`),
the validator (`PresetValidator` in `PlanCatalog.swift`) and the hallmarks (`PresetHallmarks.swift`;
the rules and their evidence are in research doc §4). When this sheet and the code disagree, the code
wins, so update the sheet.

## File

- `Packages/TrainCore/Sources/TrainCore/Resources/plan-<id>.json`. It's picked up automatically and
  needs no registration.
- `schemaVersion: 1` (the format) and `version` (the content, starting at 1). Applied plans keep a snapshot, so editing a shipped preset only affects new applies.

## Top-level fields

| Field | Notes |
|---|---|
| `id`, `name` | Kebab-case id. The name is what the library shows. |
| `persona` | One plain sentence on who wants this plan. Required for built-ins. |
| `disciplines` | `["cardio"]`, `["strength"]` or both. Must match which tracks exist. Category is derived. |
| `level` | `foundational` / `building` / `challenging`. Describes the plan, never ranks the athlete. One level per preset, never scaled. |
| `goals` | Required for built-ins: what the plan is for, primary first (its library section). `race`, `endurance`, `strength`, `muscle`, `durability`, `health`. `race` exactly when `anchor` is `race`; race plans show only under Race. |
| `audience` | Required for built-ins. Tags, a group or `group.focus`: `womens-health` (`.pregnancy`, `.postpartum`, `.menopause`), `mens-health`, `life-stage` (`.age-50-plus`, `.returning`, `.teen`). A bare group = suits that group in general: a general adult plan lists both `mens-health` and `womens-health`. A focus = written for that situation; add one only when the plan's design really targets it (a focus search shows nothing else). |
| `extraEquipment` | Optional, rare. Equipment is **derived** from the lifts (library `equipment`), group members (any one covers the card) and cardio types (Bike, Elliptical, Swim). List only what that misses: `dumbbells`, `kettlebell`, `barbell`, `cable-machine` (cable station or home multi-gym), `machines` (selectorized, Smith, sled), `bench`, `pull-up-bar`, `bands`, `small-gear`, `bike`, `elliptical`, `pool`. |
| `prerequisites`, `goodFit`, `notFor` | One short line each, two or three per list. `notFor` should point to the better preset by name. See **Promo copy rules**. |
| `tagline`, `summary` | Required for built-ins ("missing promo copy"). `summary` is **at most 3 sentences** (a test enforces it). See **Promo copy rules**. |
| `research` | Anchors into `docs/research/TRAINING_PLAN_RESEARCH.md`, e.g. `…md#27-time-efficient-sessions` (GitHub slug of the heading). |
| `sources` | `[{title, url}]`, shown on the plan page as "Built on". |
| `anchor` | `start` (athlete picks a start date) or `race` (counts back from race day). |
| `event` | Required on bundled race plans: `5k`, `10k`, `half-marathon`, `marathon`. The final week must hold a `Race` session of that distance (±2 %). |
| `lengthWeeks` | Weeks, or `0` for **steady** (repeats its cycle forever). |
| `unit` | `mi` or `km`. |
| `phases` | `[{name, weeks: [from, to]}]`, 1-based, inclusive, contiguous, covering every week. Names: `base`, `build`, `peak`, `taper`, `race`, `steady`. |
| `lightWeeks` | 1-based weeks. **Fixed plans only**: a steady plan can't have light weeks or a progressive ladder. On a light week strength drops one set and keeps the target weight. |
| `freshStart` | Optional (#47). `true` = Apply seeds no targets from old records (stale after a break); each lift's first full session in the plan sets its target. For return-from-break plans. |
| `sessionCapMinutes` | Optional lift-day budget. H13 checks it against the lift-time estimate. |
| `preferences` | Optional settings the plan suggests (#46): `training` (type → counts toward training), `keyWorkouts` (type → key by default), `weekStartDay` (1 = Sunday), `liftTraining` (library lift id → counts). Apply shows only the ones that differ and the athlete confirms. Use it instead of copy that sends people to Settings. |
| `cardio.weeks` | `[{week, sessions: [...]}]`, numbered 1…lengthWeeks (steady: 1…n, cycled). |
| `strength` | `{base: [...], phaseRules?: {phaseName: rule}}`. |

## Promo copy rules

The plan page shows `tagline`, `persona`, `summary`, "A good fit if" (`goodFit`), "Not the plan for
you if" (`notFor`) and "Before you start" (`prerequisites`). The reader is a non-technical athlete
deciding whether to pick the plan, reading once on a phone. The `plan-copy-scorer` and
`plan-copy-editor` agents (`.claude/agents/`) apply these same rules.

- **`summary` is at most 3 sentences.** It says what a week looks like and how the plan moves. It
  doesn't explain why each choice was made.
- **Bullets are one short line** (about 12 words), with no trailing explanation. Cut a bullet that
  doesn't help someone decide, and don't repeat the persona or summary.
- **How-to detail belongs in session and strength `notes`**, not the promo copy: superset pairings,
  readiness checks, how to pick a weight. The notes are shown with the sessions.
- **Copy never covers for a missing app feature.** If the copy has to explain something the app
  can't express (e.g. a gated session), cut it and raise a phase 7 follow-up issue that lists every preset
  that would use the feature. Don't keep it in another field.
- **Plain words.** No jargon (Daniels, antagonist, threshold, VO₂max, posterior chain), no colon
  splices, no "Tip:", no parenthetical asides, no em dashes, no marketing lines. The one allowed colon
  is a `notFor` line ending `: try <Plan>`.
- **Facts match the JSON** (days, minutes, miles, weeks, kit), and hybrid plans mention both halves.
- **Safety stays.** Red flags and "see a physio" lines survive in `notFor` or `prerequisites`.

## Cardio session

`{day 0–6 from the athlete's week start, type, name?, distance? (in unit), duration? (min), key?, notes?}`
- Needs a distance or a duration.
- `type` is an `ExerciseType` raw value: `Run`, `Easy Run`, `Long Run`, `Tempo Run`, `Interval Run`,
  `Recovery Run`, `Race`, `Walk`, `Bike`, `Swim`, `Hike`, `Elliptical`, `Other`.
- `key: true` gives the ⚡ marker. The athlete can change it, and the app never infers it.
- `optional: true` marks a session optional (#44): labelled "Optional", and skipping it is never
  missing the plan. The athlete can change it.

## Strength item

`{id (unique), day 0–6, lift | group (exactly one), sets, reps, progression?, primer?, notes?}`
- `lift` is a library id from `StrengthExerciseLibrary.json`. `group` is a built-in group id from
  `StrengthMovementGroups.json`.
- Built-ins use the catalog only, never custom lifts, and **never invent weights**: targets come from
  the athlete's own records.
- `sets`/`reps` go together, with reps 1–20 (H10). Time and distance lifts (e.g. `ab-circuit`,
  `plank`) plan a target instead and may leave them out.
- `progression`:
  - `{"kind": "hold"}`
  - `{"kind": "stepEvery", "weeks": n}`: the target steps up every n weeks.
  - `{"kind": "wave", "steps": n}`: reps +1 a week for n weeks, then the weight steps up. `steps: 3`
    fits three build weeks and a light week.
- `phaseRules` values: `full`, `maintain`, `lightOnce`, `primerOnly`, `off`. Hybrid plans default to
  maintain at peak, a light day in the taper and the primer in race week.
- `superset`: items on the same day sharing a key (`"A"`, `"B"`…) are a superset (#41): two for a
  pair, more for a circuit. The board labels them A1/A2… and keeps them together, H13's estimate
  rests once per round, and the review page shows them. Don't repeat the pairing in `notes`. Older
  files' `A1:` / `A2:` note labels still count for the estimate.
- `optional: true` marks a lift optional (#44), as for cardio. A day of only optional lifts shows
  as "+ 1 optional" in the library, not as a lift day.
- **Phase-scoped items** (`phases`, `phaseChanges`) are for custom plans. Don't use them in built-ins.

## Hallmarks at a glance (research §4 has the evidence)

| Rule | What it checks | Foundational / building / challenging |
|---|---|---|
| H1 | Week-over-week volume ramp vs the higher of the previous two weeks | ≤ 20 / 25 / 25 % |
| H2 | Building weeks before a light week or taper | 3 / 4 / 5 |
| H3 | A light week is ≤ 90 % of the week before | all |
| H4 | Race plans taper (length and 30–75 % volume) | all |
| H5 | Long-run share of the week | ≤ 50 / 35 / 30 % |
| H6 | ⚡ sessions per week (and one non-key if ≥ 3) | ≤ 2 / 3 / 3 |
| H7 | Hybrid strength maintains (or less) at peak, taper and race | all |
| H8 | No lower-body lift the day before a ⚡ session | all |
| H9 | ≥ 2 lift days a week | all |
| H10 | Sets × reps with reps 1–20 (time and distance lifts exempt) | all |
| H11 | ≥ 4 direct sets per region (push, pull, quads, posterior); race-prep hybrids exempt | — / ≥ 4 / ≥ 4 |
| H12 | *Advisory:* ≥ 6 pressing sets → include a shoulder-health item | all |
| H13 | Each lift day fits `sessionCapMinutes` | when set |

Lift-time model (H13): 3 min warm-up. A straight set is 45 s of work + 90 s rest. A superset is
n × 45 s + (n − 1) × 15 s + 75 s per round (a pair: 2 × 45 s + 15 s + 75 s). Region counting (H11): pattern first, then muscle group.
Single-leg work counts toward both leg regions, and power lifts count toward pulling. Rear-delt and
cuff work have no pattern, so they count as Push.

## Checking a preset

```bash
cd Packages/TrainCore
swift run plan-lint --bundled Sources/TrainCore/Resources/plan-<id>.json   # errors block; notes advise; prints lift-day minutes
swift test                                                                 # validator + hallmarks over every bundled preset
```
