"""Example: generated the Weekday Hybrid Base Performance pair (shared strength week, two cardio ladders).
Pattern for a new preset or sibling pair: one strength week, per-version cardio ladders, written to Resources. Run: python3 -I make_presets.py <TrainCore Resources dir>"""
import json, sys
out = sys.argv[1]

def item(id, day, lift=None, group=None, sets=3, reps=10, prog="hold", notes=None, steps=3):
    d = {"id": id, "day": day, "sets": sets, "reps": reps}
    if lift: d["lift"] = lift
    if group: d["group"] = group
    d["progression"] = {"kind": "wave", "steps": steps} if prog == "wave" else {"kind": "hold"}
    if notes: d["notes"] = notes
    return d

TUE, WED, THU, SAT, SUN = 1, 2, 3, 5, 6
strength = [
    item("bench", TUE, "dumbbell-bench-press", sets=4, reps=8, prog="wave", notes="A1: superset with the cable row."),
    item("row", TUE, "seated-cable-row", sets=4, reps=10, prog="wave", notes="A2: superset with the bench press."),
    item("face-pull", TUE, "face-pull", sets=2, reps=15, notes="B1: superset with external rotation. Shoulder health: light and smooth."),
    item("ext-rot", TUE, "band-external-rotation", sets=2, reps=15, notes="B2: a band or a cable at elbow height."),
    item("curl", TUE, "dumbbell-curl", sets=2, reps=10, notes="C1: superset with the pushdown."),
    item("pushdown", TUE, "triceps-pushdown", sets=2, reps=12, notes="C2"),
    item("squat", WED, "heels-elevated-goblet-squat", sets=3, reps=12, prog="wave", notes="After the tempo run. A1: superset with the ball leg curl."),
    item("ham-curl", WED, "stability-ball-hamstring-curl", sets=3, reps=10, notes="A2: a yoga or exercise ball works."),
    item("calf", WED, "single-leg-calf-raise", sets=3, reps=12, notes="B1: superset with the Pallof press."),
    item("pallof", WED, "pallof-press", sets=3, reps=10, notes="B2"),
    item("press", THU, "seated-dumbbell-shoulder-press", sets=3, reps=8, prog="wave", notes="A1: superset with the pulldown."),
    item("pulldown", THU, "lat-pulldown", sets=3, reps=10, prog="wave", notes="A2"),
    item("lateral", THU, "lateral-raise", sets=3, reps=15, notes="B1: superset with the rear-delt fly."),
    item("rear-delt", THU, "rear-delt-fly", sets=3, reps=15, notes="B2: shoulder health."),
    item("hammer", THU, "hammer-curl", sets=2, reps=12, notes="C1: superset with the overhead extension."),
    item("oh-triceps", THU, "overhead-triceps-extension", sets=2, reps=12, notes="C2"),
    item("split", SAT, "bulgarian-split-squat", sets=3, reps=8, prog="wave", notes="Per leg. Rest between legs, not between sets."),
    item("hinge", SAT, group="group-hinge-dumbbell-cable", sets=3, reps=10, prog="wave", notes="B1: rotates the dumbbell RDL, cable pull-through and hip thrust. Superset with the calf raise."),
    item("soleus", SAT, "bent-knee-single-leg-calf-raise", sets=3, reps=15, notes="B2: knee bent to work the soleus."),
    item("core-1", SUN, group="group-core-anti-extension", sets=2, reps=10, notes="A1: optional Sunday circuit, about 15 minutes. Superset with the flexion move."),
    item("core-2", SUN, group="group-core-flexion", sets=2, reps=12, notes="A2"),
    item("core-3", SUN, group="group-core-rotation", sets=2, reps=10, notes="B1: superset with external rotation."),
    item("sun-ext-rot", SUN, "band-external-rotation", sets=2, reps=15, notes="B2: light band work."),
]

EASY = "Easy, conversational."
def tempo(mins):
    return f"10 min easy, {mins} min comfortably hard, easy to finish."

# Base ladder (mi): per block, build week days and light week days. Mon, Tue, Wed, Thu, Fri.
base_blocks = [
    # build days, light days, tempo build, tempo light, strides
    ([3.5, 3, 3.5, 3, 3], [2.5, 2.5, 2.5, 2, 2.5], 15, 10, False),
    ([4, 3, 3.5, 3, 4.5], [3, 2.5, 3, 2, 3], 18, 12, True),
    ([4.5, 3.5, 4, 3.5, 4.5], [3, 3, 3, 3, 3], 20, 12, True),
    ([5, 4, 4, 4, 5], [3.5, 3, 3.5, 3, 3.5], 22, 15, True),
    ([6, 4, 4, 4, 6], [4, 3.5, 3.5, 3, 4], 25, 15, True),
    ([6, 4, 4, 4, 6], [4, 3.5, 3.5, 3, 4], 25, 15, True),
]
# Long-run ladder: Mon..Fri plus Saturday long run.
lr_blocks = [
    ([3, 3, 3.5, 3, 3, 5], [2.5, 2.5, 3, 2, 2.5, 3], 15, 10, False),
    ([3.5, 3, 3.5, 3, 3.5, 6], [3, 2.5, 3, 2, 2.5, 4], 18, 12, True),
    ([4, 3, 3.5, 3, 4, 7], [3, 2.5, 3, 2.5, 2.5, 5], 20, 12, True),
    ([4, 3.5, 4, 3.5, 3.5, 8], [3, 3, 3, 3, 3, 5], 22, 15, True),
    ([4.5, 3.5, 4, 3.5, 4, 9], [3.5, 3, 3, 3, 3, 6], 25, 15, True),
    ([5, 3.5, 4, 3.5, 3, 10], [3.5, 3, 3, 3, 3, 6.5], 25, 15, True),
]

def week(n, days, tempo_min, strides, light):
    s = []
    names = {0: "Monday easy", 1: None, 2: "Tempo", 3: None, 4: "Friday easy", 5: "Long run"}
    for d, dist in enumerate(days):
        if d == 2:
            s.append({"day": 2, "type": "Tempo Run", "name": "Tempo", "distance": dist, "key": True, "notes": tempo(tempo_min)})
        elif d == 5:
            s.append({"day": 5, "type": "Long Run", "distance": dist, "key": True,
                      "notes": "Easy and relaxed. Lift after, or later in the day." if not light else "Shorter this week. Easy."})
        else:
            note = EASY
            if d == 4 and strides: note = "Easy, then 6 × 20 s strides with full recovery."
            if d in (0, 4) and not light: note += " No lifting today, so this run grows."
            if d in (1, 3): note += " Lift after, or later in the day."
            s.append({"day": d, "type": "Easy Run", "distance": dist, "notes": note})
    return {"week": n, "sessions": s}

def cardio(blocks):
    weeks = []
    for b, (build, light, t, tl, strides) in enumerate(blocks):
        for k in range(3):
            weeks.append(week(b * 4 + k + 1, build, t, strides, False))
        weeks.append(week(b * 4 + 4, light, tl, strides, True))
    return {"weeks": weeks}

R = "docs/research/TRAINING_PLAN_RESEARCH.md"
sources = [
    {"title": "Daniels' Running Formula (Jack Daniels): step-and-hold mileage", "url": "https://us.humankinetics.com/products/daniels-running-formula-4th-edition"},
    {"title": "Fokkema et al. 2020: training volume and recreational runners' performance", "url": "https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7496388/"},
    {"title": "Iversen et al. 2021: time-efficient strength training", "url": "https://pmc.ncbi.nlm.nih.gov/articles/PMC8449772/"},
    {"title": "Zhang, Weakley et al. 2025: supersets vs traditional sets", "url": "https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12011898/"},
    {"title": "Lauersen et al. 2018: strength training prevents injuries, dose-dependently", "url": "https://pubmed.ncbi.nlm.nih.gov/30131332/"},
    {"title": "Andersson et al. 2017: shoulder injury prevention programme", "url": "https://bjsm.bmj.com/content/51/14/1073"},
]
research = [R + "#18-building-an-aerobic-base-at-low-to-moderate-volume",
            R + "#26-weekly-volume-and-frequency-for-trained-lifters",
            R + "#27-time-efficient-sessions",
            R + "#36-targeted-injury-prevention-what-the-evidence-does-and-doesnt-support"]

common = {
    "schemaVersion": 1, "version": 1,
    "disciplines": ["cardio", "strength"], "level": "building",
    "research": research, "sources": sources,
    "anchor": "start", "lengthWeeks": 24, "unit": "mi",
    "phases": [{"name": "base", "weeks": [1, 24]}],
    "lightWeeks": [4, 8, 12, 16, 20, 24],
    "strength": {"base": strength},
    "sessionCapMinutes": 30,
}

base = {
    "id": "weekday-hybrid-base-performance",
    "name": "Weekday Hybrid Base Performance",
    "persona": "Experienced lifters with a home gym who run every weekday and want both to keep improving, in strength sessions under 30 minutes.",
    "prerequisites": ["Running 4–5 days a week, about 15 miles", "A year or more of regular lifting", "Dumbbells and a cable station or bands"],
    "tagline": "Five weekday runs and four short lift days that grow slowly for six months.",
    "summary": "Easy runs Monday to Friday with one tempo run on Wednesday. Monday and Friday have no lifting, so those runs carry the growth. Weekly miles rise from 16 to 24 in Daniels-style steps: three weeks at one volume, then a light week. Four lift days of about 25 minutes, built from antagonist supersets: upper body Tuesday and Thursday, legs Wednesday (after the tempo) and Saturday. Every region gets at least 4 hard sets a week, with shoulder-health, hamstring and calf work included. Sunday is an optional 15-minute core circuit that rotates its moves. No barbell and no deadlifts.",
    "goodFit": ["You want running and strength to improve together, with no race in view", "Your lifting has to fit in 30 minutes", "You train at home with dumbbells and a cable station"],
    "notFor": ["You have a race in under 6 months: pick a race plan", "You're new to lifting: start with Strength Foundations", "You want barbell lifts"],
}
lr = {
    "id": "weekday-hybrid-base-performance-long-run",
    "name": "Weekday Hybrid Base Performance + Long Run",
    "persona": "Experienced lifters with a home gym who run every weekday, are ready for a Saturday long run, and want both to keep improving in strength sessions under 30 minutes.",
    "prerequisites": ["Running 5 days a week, about 20 miles", "A year or more of regular lifting", "Dumbbells and a cable station or bands"],
    "tagline": "The weekday hybrid base, plus a Saturday long run that grows from 5 to 10 miles.",
    "summary": "The same week as Weekday Hybrid Base Performance with a Saturday long run added. Saturday's leg session stacks after the run, so legs never fall the day before a key session. Weekly miles rise from about 20 to 29 in Daniels-style steps: three weeks at one volume, then a light week. The long run grows by a mile a block and stays under 35% of the week. Four lift days of about 25 minutes, built from antagonist supersets, plus an optional rotating Sunday core circuit. No barbell and no deadlifts.",
    "goodFit": ["You're ready to add a long run before a future marathon block", "Your lifting has to fit in 30 minutes", "You train at home with dumbbells and a cable station"],
    "notFor": ["You run under about 20 miles a week: start with Weekday Hybrid Base Performance", "You have a race in under 6 months: pick a race plan", "You want barbell lifts"],
}

order = ["schemaVersion","version","id","name","persona","disciplines","level","prerequisites","tagline","summary","goodFit","notFor","research","sources","anchor","lengthWeeks","unit","phases","lightWeeks","sessionCapMinutes","cardio","strength"]
for meta, blocks in ((base, base_blocks), (lr, lr_blocks)):
    p = {**common, **meta, "cardio": cardio(blocks)}
    p = {k: p[k] for k in order}
    open(f"{out}/plan-{p['id']}.json", "w").write(json.dumps(p, indent=2, ensure_ascii=False) + "\n")
    tot = [sum(x["distance"] for x in w["sessions"]) for w in p["cardio"]["weeks"]]
    print(p["id"], tot)
