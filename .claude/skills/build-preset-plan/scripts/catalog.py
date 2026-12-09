#!/usr/bin/env python3
"""Lists the bundled presets for the gap analysis: who each is for and how it's built.

Usage: python3 -I catalog.py [--repo <train repo root>]
"""
import argparse, glob, json, os

ap = argparse.ArgumentParser()
ap.add_argument("--repo", default=os.getcwd())
args = ap.parse_args()
rows = []
for path in sorted(glob.glob(os.path.join(args.repo, "Packages/TrainCore/Sources/TrainCore/Resources/plan-*.json"))):
    p = json.load(open(path))
    disc = set(p["disciplines"])
    category = "hybrid" if disc == {"cardio", "strength"} else ("endurance" if "cardio" in disc else "strength")
    weeks = p.get("cardio", {}).get("weeks", [])
    runs = max((len(w["sessions"]) for w in weeks), default=0)
    lift_days = len({i["day"] for i in p.get("strength", {}).get("base", [])})
    length = "steady" if p["lengthWeeks"] == 0 else f'{p["lengthWeeks"]} wk'
    rows.append((category, p["level"], p.get("event") or "-", length, f"{runs} runs/{lift_days} lift", p.get("sessionCapMinutes") or "-", p["id"], p["persona"]))
order = {"endurance": 0, "strength": 1, "hybrid": 2}
levels = {"foundational": 0, "building": 1, "challenging": 2}
for r in sorted(rows, key=lambda r: (order[r[0]], levels[r[1]], r[6])):
    print(f"{r[0]:<9} {r[1]:<12} {r[2]:<13} {r[3]:<7} {r[4]:<14} cap {str(r[5]):<3} {r[6]}\n          {r[7]}")
