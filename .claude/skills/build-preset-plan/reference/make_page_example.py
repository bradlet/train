"""Builds the review page from the two bundled preset JSONs."""
import json, sys
res, out = sys.argv[1], sys.argv[2]
base = json.load(open(f"{res}/plan-weekday-hybrid-base-performance.json"))
lr = json.load(open(f"{res}/plan-weekday-hybrid-base-performance-long-run.json"))
lib = {e["id"]: e for e in json.load(open(f"{res}/StrengthExerciseLibrary.json"))}
groups = {g["id"]: g for g in json.load(open(f"{res}/StrengthMovementGroups.json"))}

def label(item):
    if item.get("lift"): return lib[item["lift"]]["name"]
    g = groups[item["group"]]
    return g["name"] + " (rotates: " + ", ".join(lib[m]["name"] for m in g["memberIDs"]) + ")"

def minutes(items):
    # 45 s work per set; a superset pair rests 75 s per round, a single 90 s; light accessory pairs 30 s.
    secs, done = 180, set()
    by = {i["id"]: i for i in items}
    for i in items:
        n = i.get("notes", "")
        tag = n[:2] if n[:2] in ("A1","A2","B1","B2","C1","C2") else None
        if tag and tag[1] == "1":
            partner = next((j for j in items if j.get("notes","").startswith(tag[0]+"2")), None)
            rest = 30 if i["reps"] >= 15 else 75
            rounds = i["sets"]
            per = 45 * (2 if "Per leg" in n else 1)
            secs += rounds * (per + 15 + 45 * (2 if partner and "Per leg" in partner.get("notes","") else 1) + rest)
            done |= {i["id"], partner["id"] if partner else None}
        elif i["id"] not in done and not (tag and tag[1] == "2"):
            per = 90 if "Per leg" in n else 45
            secs += i["sets"] * (per + (45 if i["day"] == 6 else 90))
    return round(secs / 60)

items = base["strength"]["base"]
days = []
for d in range(7):
    its = [i for i in items if i["day"] == d]
    days.append({"items": [{"name": label(i), "sx": f'{i["sets"]}×{i["reps"]}', "notes": i.get("notes",""),
                            "prog": i["progression"]["kind"]} for i in its],
                 "min": minutes(its) if its else 0})

def ladder(p):
    return [{"w": w["week"], "mi": round(sum(s["distance"] for s in w["sessions"]),1),
             "light": w["week"] in p["lightWeeks"],
             "lr": next((s["distance"] for s in w["sessions"] if s["type"]=="Long Run"), 0),
             "tempo": next(s["notes"] for s in w["sessions"] if s["type"]=="Tempo Run")} for w in p["cardio"]["weeks"]]

def week1(p):
    return [[{"type": s["type"], "mi": s["distance"], "key": s.get("key", False), "notes": s["notes"]}
             for s in p["cardio"]["weeks"][0]["sessions"] if s["day"] == d] for d in range(7)]

data = {"days": days, "base": {"ladder": ladder(base), "week1": week1(base), "name": base["name"], "summary": base["summary"], "persona": base["persona"], "prereq": base["prerequisites"]},
        "lr": {"ladder": ladder(lr), "week1": week1(lr), "name": lr["name"], "summary": lr["summary"], "persona": lr["persona"], "prereq": lr["prerequisites"]}}
html = open(sys.argv[3]).read().replace("/*DATA*/null", json.dumps(data, ensure_ascii=False))
open(out, "w").write(html)
print([d["min"] for d in days])
