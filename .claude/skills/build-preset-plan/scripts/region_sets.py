#!/usr/bin/env python3
"""Weekly direct sets per region and per muscle for a preset or .trainplan.

Regions mirror the app's MuscleBalance plus hallmark H11's counting rules:
pattern first (group pattern, then library pattern), else the muscle group;
single-leg work counts toward both leg regions; a power lift also counts as
pulling. Use it in the audit (an existing plan) and the proposal (a draft).

Usage:
  python3 -I region_sets.py <plan.json|file.trainplan> [--repo <train repo>] [--json]
"""
import argparse, json, os, sys
from collections import defaultdict

PATTERN_REGIONS = {
    "horizontal push": ["Push"], "vertical push": ["Push"],
    "horizontal pull": ["Pull"], "vertical pull": ["Pull"],
    "squat": ["Quads"], "hinge": ["Posterior"], "calves": ["Posterior"],
    "single leg": ["Quads", "Posterior"], "power": ["Quads", "Posterior", "Pull"],
    "core": ["Core"],
}
MUSCLE_REGIONS = {
    "Chest": ["Push"], "Shoulders": ["Push"], "Triceps": ["Push"],
    "Back": ["Pull"], "Biceps": ["Pull"], "Forearms": ["Pull"],
    "Quads": ["Quads"], "Hamstrings": ["Posterior"], "Glutes": ["Posterior"], "Calves": ["Posterior"],
    "Core": ["Core"], "Full Body": ["Push", "Pull", "Quads", "Posterior"],
}
REGIONS = ["Push", "Pull", "Quads", "Posterior", "Core"]
H11_FLOOR = 4


def load_catalog(repo):
    res = os.path.join(repo, "Packages/TrainCore/Sources/TrainCore/Resources")
    library = {e["id"]: e for e in json.load(open(os.path.join(res, "StrengthExerciseLibrary.json")))}
    groups = {g["id"]: g for g in json.load(open(os.path.join(res, "StrengthMovementGroups.json")))}
    return library, groups


def load_plan(path, library, groups):
    data = json.load(open(path))
    if "formatVersion" in data:  # a .trainplan: its own groups and custom lifts join the catalog
        for lift in data.get("customLifts", []):
            library.setdefault(lift["id"], lift)
        for g in data.get("groups", []):
            groups.setdefault(g["id"], {"id": g["id"], "name": g["name"], "pattern": g.get("pattern"),
                                        "memberIDs": [m["libraryID"] for m in g["members"]]})
        data = data["plan"]
    return data


def item_regions_and_muscle(item, library, groups):
    pattern, muscle = None, item.get("muscleGroup")
    if item.get("group") in groups:
        g = groups[item["group"]]
        pattern = g.get("pattern")
        muscles = {library[m]["muscleGroup"] for m in g["memberIDs"] if m in library}
        muscle = muscle or (muscles.pop() if len(muscles) == 1 else f"group: {g['name']}")
    elif item.get("lift") in library:
        entry = library[item["lift"]]
        pattern, muscle = entry.get("pattern"), muscle or entry["muscleGroup"]
    regions = PATTERN_REGIONS.get(pattern) or MUSCLE_REGIONS.get((muscle or "").split(": ")[-1], [])
    return regions, muscle or "unknown"


def tally(plan, library, groups):
    regions, muscles = defaultdict(int), defaultdict(int)
    for item in plan.get("strength", {}).get("base", []):
        sets = item.get("sets") or 0
        r, m = item_regions_and_muscle(item, library, groups)
        for region in r:
            regions[region] += sets
        muscles[m] += sets
    return {"regions": {k: regions.get(k, 0) for k in REGIONS}, "muscles": dict(sorted(muscles.items()))}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("plan")
    ap.add_argument("--repo", default=os.getcwd(), help="Train repo root (default: cwd)")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()
    library, groups = load_catalog(args.repo)
    result = tally(load_plan(args.plan, library, groups), library, groups)
    if args.json:
        print(json.dumps(result, indent=2))
        return
    print("Regions (weekly direct sets; H11 floor is %d for building+):" % H11_FLOOR)
    for k, v in result["regions"].items():
        flag = "" if k == "Core" or v >= H11_FLOOR else "  <- below floor"
        print(f"  {k:<10}{v:>3}{flag}")
    print("Muscles:")
    for k, v in result["muscles"].items():
        print(f"  {k:<28}{v:>3}")


if __name__ == "__main__":
    sys.exit(main())
