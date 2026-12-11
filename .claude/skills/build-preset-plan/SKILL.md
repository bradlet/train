---
name: build-preset-plan
description: Design and build a new built-in training plan (a bundled preset in Train's plan library) from a persona or idea, backed by cited research and reviewed with the user in two rounds. Use this whenever the user wants a new built-in or library plan, a preset for a kind of athlete ("a plan for busy parents who lift", "a 3-day version of X"), a sibling or variant of an existing preset, or an evidence review of a plan's design, even if they don't say "preset". Also covers turning an athlete's .trainplan export into a built-in.
---

# Building a built-in preset plan

You're designing a plan that ships in Train's library for everyone who fits a persona. The usual
input is **an idea or a persona** ("experienced lifters who run every weekday and have 30 minutes
to lift"). Sometimes there's an athlete's `.trainplan` as a starting point; treat it as raw material
for the persona, not the thing being shipped. **The user is the reviewer**: they're product owner
for the library, so check decisions with them on behalf of the persona.

Why the process looks like this: a preset is advice the app gives to strangers, so every choice
needs evidence, has to fit what the app can express, and needs a human sign-off before it ships.
Two review rounds catch the two kinds of mistake: wrong requirements, and a wrong plan.

```mermaid
flowchart LR
  B[0 Brief] --> G[1a Gap analysis] --> R[1b Research] --> Q[2 Requirements & risks] --> V1{{3 Review}}
  V1 --> D[4 Draft plan] --> V2{{5 Review}} --> S[6 Build & show] --> F[7 Follow-ups] --> C[8 Copy pass]
  C --> V3{{Review copy}}
```

Stop for the reviewer at 3, 5 and the end of 8, and keep going everywhere else. Keep a short friction log in the
scratchpad (what slowed you down or what the reviewer corrected) and use it in phase 7.

## Scope: plans, not app changes

A run produces preset JSON, research-doc updates, a test and a review page. Library entries,
movement groups, schema fields, hallmark rules and UI are **app changes**. They have their own
review and testing burden, and the reviewer wants to decide on them separately, so raise them as
follow-ups (phase 7) instead of building them in passing. Design within today's limits: library
lifts, built-in groups, and what the preset format supports. If the persona truly needs something
missing, say so at phase 3 or 5 and let the reviewer choose.

## Read first

- `docs/research/TRAINING_PLAN_RESEARCH.md`, all of it. It's the source of truth for training
  evidence, and §4 maps to the lint.
- `references/preset-format.md`: the fields, the validator's rules, the hallmark thresholds and
  what the format can't express. It saves re-reading the Swift.
- The "Training plans", "Built-in presets" and "Presets are bundled JSON" notes in `CLAUDE.md`.

## 0. Brief

Draft a one-paragraph brief, then ask only what you can't infer, all in one message. It becomes
the preset's `persona`, `prerequisites`, `goodFit` and `notFor`, so it should be concrete:
- **Who and why:** training background, the goal and its horizon (race date or base building), and
  what they'd do next (a sibling or harder preset later?).
- **Category, level and shape:** endurance, strength or hybrid; foundational, building or
  challenging (the plan's demands, not the athlete's rank); fixed length or steady; start-dated or
  race-dated.
- **Goals and audience:** the library's goal (race, endurance, strength, muscle, durability,
  health; primary first) and its audience: the groups it suits (a general adult plan suits both
  `mens-health` and `womens-health`) plus a focus only when the plan is truly written for it (e.g.
  `womens-health.postpartum`, `life-stage.returning`). These decide where athletes find it.
- **Constraints:** equipment *with realistic limits* (a home dumbbell set tops out around 50 lb,
  which caps goblet squats and favours single-leg work), session time caps for each discipline,
  days that should stay free or light, common injuries or movements to avoid.

Offer sensible defaults rather than open questions ("I'd assume dumbbells plus a cable stack, a
30-minute cap and Monday off; correct me"). If there's a `.trainplan`, read it first: it answers
many of these. Ask about anything in it that looks accidental, so it isn't mistaken for a choice.

## 1a. Gap analysis (no new claims yet)

- Run `python3 -I .claude/skills/build-preset-plan/scripts/catalog.py`. Name the closest existing
  presets and say what this one does that they don't. A preset that duplicates one already in the
  library adds clutter, not value. If it's a near-duplicate, suggest editing or forking that
  preset instead.
- Check that the shape fits the format (`references/preset-format.md`). A slow progressive build
  needs a fixed plan, because steady plans can't step up or have light weeks. Supersets are a
  `superset` key on the items. A session or lift can be marked `optional`. Built-in groups may include equipment the persona
  lacks.
- If there's a starting plan:
  - Run `swift run plan-lint <file>` (in `Packages/TrainCore`) and
    `python3 -I .claude/skills/build-preset-plan/scripts/region_sets.py <file>`.
  - Note the volume, sets per region and per muscle, push vs pull balance, coverage of shoulder,
    posterior chain, calves and core, and the progression and light weeks.
- Output: numbered **research questions** (Q1…), limited to what this persona needs and the doc
  doesn't yet answer.

## 1b. Research (answer only those questions)

- Search the research doc first, then the web (independent searches in parallel). Prefer
  meta-analyses, trials and position stands.
- Label how strong each claim is: trial or meta-analysis, observational, coach consensus,
  practitioner, or *extrapolated* (a trial in another population). The reviewer needs to know how
  far to trust each one.
- Open or verify every link before using it. Search summaries misattribute journals and invent
  plausible IDs, and a dead citation undermines the whole document. If a PubMed ID won't confirm,
  cite the DOI.
- PubMed and BMJ often block page fetches (cookie walls, 403). Verify through NCBI E-utilities
  instead:
  - `curl "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi?db=pubmed&id=<PMIDs>&rettype=abstract&retmode=text"`
    returns titles, DOIs and abstracts, and `esearch.fcgi` finds a PMID.
  - Read a downloaded PDF with `uv run --with pypdf`.
  - This caught two companion papers whose DOIs the search summaries had swapped.
- Persona plans often want a ladder (a tier for now and a tier for "after this one"). Ask at
  phase 0 whether this is one plan or a sequence.
- Write findings into the doc **before** presenting them, so it stays the single source of truth.
  Use the matching section, a **For Train:** line, §6 sources and the status-line date. Commit
  following the repo's conventions (e.g. `docs(research): …`).

## 2. Requirements and risks

List **R1…Rn**, injury risk first. Each one states what the plan must do for this persona, why
(claim, evidence strength, linked source, doc section), and how it will show up in the design. For
a starting plan, each R is also a gap in it. Add what you checked and found *not* to matter, and
answer any side questions the reviewer asked, with citations. Keep it scannable: tables for
numbers, a short paragraph per R.

## 3. Review: brief and requirements

The reviewer replies by ID. Ask the one or two decisions the draft depends on. Collect any scope
additions (a sibling version, issues to file, library ideas). Library ideas are app changes and go
to phase 7.

## 4. Draft plan

Show the plan concretely enough to judge:
- **The week:** a day × cardio × strength table, with superset pairs marked and each lift day's
  estimated minutes. Use the lift-time model in `references/preset-format.md`, and keep every day
  under the cap with some headroom.
- **Sets per region and per muscle**, against H11's floor and before → after for a starting plan.
  Two exposures a week for legs is usually how a time-capped plan reaches the floor.
- **Endurance ladder:** step-and-hold blocks (three weeks at one volume, then a light week), within
  Daniels' cap and H1. Keep mostly easy running and one ⚡ session unless the level calls for more.
  Lift days keep their runs short, and growth goes on days without lifting.
- **Siblings:** when the persona will grow out of the plan (e.g. adding a long run), propose a
  sibling. Share the strength week, and start the second ladder at a volume the first one reaches,
  so switching is smooth.
- Library lifts only, one level, never scaled. Level describes volume and structure, not how
  exotic the lifts are.
- End with numbered **open questions**.

## 5. Review: the draft

Apply the answers and confirm the name. Anything that changes the app stays a follow-up unless the
reviewer explicitly asks for it now.

## 6. Build and show

- **Generate the JSON from a script** in the scratchpad, never by hand. Siblings stay in sync, and
  rebuilding after feedback is one command. `references/make_presets_example.py` shows the pattern.
  Set `sessionCapMinutes` when there's a time budget, give superset items a shared `superset` key,
  and fill `research` and `sources`. Write the promo copy to the **Promo copy rules** in
  `references/preset-format.md` (summary at most 3 sentences). Phase 8 polishes it.
- **Validate:**
  - `swift run plan-lint --bundled <plan-*.json>` must show no errors. Read the lift-day line,
    any H12 note, and the `goals · audience · equipment` line: the equipment is derived from the
    lifts, so check it matches the persona's kit (a "Gym machines" on a home-gym plan means a lift
    needs swapping).
  - `swift test` runs the validator and hallmarks over every preset.
  - Add one focused test in `BundledPlanCatalogTests` for this preset's own promises (its free days,
    its ladder steps, sibling overlap), so a later edit can't quietly break them.
- **Research doc:** add the preset to the §5 diagram, plus one bullet on how the evidence shaped it.
- **Review page (Artifact):**
  - Write an `evidence.json` (R-IDs → need → change → sources with strength → section, plus a few
    "choices" notes).
  - Run
    `python3 -I .claude/skills/build-preset-plan/scripts/make_review_page.py --plans <json…> --evidence evidence.json --out <scratchpad>/review.html [--before <starting plan>]`.
  - Publish the HTML. The page takes its lift minutes from `plan-lint`, so the page, the copy and
    the lint can't disagree. If your summary text quotes a time, take it from there too.
- **Simulator check (follow the `verify` skill):**
  - Copy `assets/PresetShotDriver.swift` to `TrainUITests/ZZPresetShotDriver.swift`, fill in the ids
    and the scratchpad path, run it, and read the PNGs.
  - Check the card subtitle, the promo copy, the weekly-distance chart, the strength week and the
    calendar preview.
  - **Delete the driver.** It's a tool, not a test.
- Commit in small steps per the repo's conventions. Push only when asked.

## 7. Follow-ups

List what the format couldn't express and any library, group, lint or UI ideas the run raised.
Say why each matters, and offer to file issues. Build only what the reviewer asks for. If the run
taught something about this process, update this skill.

## 8. Copy pass

The promo copy (`tagline`, `persona`, `summary`, `goodFit`, `notFor`, `prerequisites`) is what a
non-technical athlete reads before choosing. Bulky, jargon-heavy or AI-sounding copy loses them, so
every new or changed preset goes through two tightly scoped agents in `.claude/agents/`:
`plan-copy-scorer` (scores, never rewrites) and `plan-copy-editor` (rewrites from a score, never
scores). Both apply the **Promo copy rules** in `references/preset-format.md`.

1. **Propose.** Write `<scratchpad>/copy/<id>.json` with `current` and `proposed` copy for each
   preset. Keep how-to detail in session notes, and list any copy that only exists to cover for a
   missing app feature. Those become phase 7 issues, not copy.
2. **Score.** Run one `plan-copy-scorer` per preset, in parallel. Give it the copy file and the
   preset JSON path, plus any phrase a test pins. The scorer quotes workaround copy (hard rule 7);
   cut it, and file or update the phase 7 issue it points at, listing every preset that would use
   the feature.
3. **Edit.** For any score under 4, a failed hard rule, or a fact error, run one
   `plan-copy-editor` with the scorer's report. Write its output to `<id>.r2.json` and re-score.
   Stop after two edit rounds. Anything still under 4 goes to the reviewer flagged, not into a
   third loop.
4. **Review.** Publish a before → after page with the final scores and the flagged items. The
   reviewer requests changes by plan id. Apply them by hand or with one more editor pass.
5. **Apply.** Replace only those six fields in the preset JSON. Edit the strings in place, because
   the files mix inline and multi-line arrays and a full re-dump churns them. Then re-run
   `plan-lint`, `swift test` (it caps summaries at 3 sentences) and the simulator check of the
   plan page.

If the agent types aren't registered yet (they load at session start), run each one as a
`general-purpose` agent told to read and follow its `.claude/agents/plan-copy-*.md` file exactly.
