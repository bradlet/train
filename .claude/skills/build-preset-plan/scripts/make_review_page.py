#!/usr/bin/env python3
"""Builds the review page for one preset or a set of sibling presets.

Everything on the page comes from the preset JSON, plan-lint and an evidence
file, so nothing is typed in twice:
  - week grid (week 1 cardio + the strength week, superset pairs, ⚡ keys)
  - lift-day minutes, parsed from `swift run plan-lint` (never re-estimated)
  - the weekly-volume ladder, light weeks marked, siblings as dashed lines
  - sets per region (and per muscle), optionally against a "before" plan
  - the evidence trail (R-IDs → change → source → research section)

Usage:
  python3 -I make_review_page.py --plans plan-a.json [plan-b.json …] \\
      --evidence evidence.json --out page.html [--before old.trainplan] \\
      [--week-start Mon] [--repo <train repo root>]

evidence.json:
  {"items": [{"id": "R1", "need": "…", "change": "…", "section": "§3.6",
              "sources": [{"title": "Andersson 2017", "url": "https://…", "strength": "RCT, extrapolated"}]}],
   "notes": ["Equipment and choices bullet", "…"]}
"""
import argparse, json, os, re, subprocess, sys

sys.dont_write_bytecode = True  # keep __pycache__ out of the repo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import region_sets  # noqa: E402

DAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
PAIR = re.compile(r"^([A-Z][12])\b")


def lint_minutes(repo, path):
    """Lift-day minutes from plan-lint's 'lift days:' line: {day: minutes}."""
    out = subprocess.run(["swift", "run", "-q", "plan-lint", os.path.abspath(path)],
                         cwd=os.path.join(repo, "Packages/TrainCore"), capture_output=True, text=True).stdout
    line = next((l for l in out.splitlines() if "lift days:" in l), "")
    return {int(d): int(m) for d, m in re.findall(r"day (\d) ~(\d+) min", line)}, out


def label(item, library, groups):
    if item.get("group") in groups:
        g = groups[item["group"]]
        members = ", ".join(library[m]["name"] for m in g["memberIDs"] if m in library)
        return f'{g["name"]} (rotates: {members})'
    return library.get(item.get("lift"), {}).get("name") or item.get("name") or item.get("lift", "?")


def version(path, repo, library, groups):
    plan = region_sets.load_plan(path, library, groups)
    per_unit = 1 / 1.609344 if plan.get("unit") == "km" else 1
    minutes, lint_out = lint_minutes(repo, path)
    weeks = plan.get("cardio", {}).get("weeks", [])
    ladder = []
    for w in weeks:
        vol = sum(s.get("distance", 0) * per_unit if s.get("distance") else (s.get("duration", 0) / 10) for s in w["sessions"])
        long_run = sum(s.get("distance", 0) * per_unit for s in w["sessions"] if s["type"] == "Long Run")
        ladder.append({"w": w["week"], "mi": round(vol, 1), "light": w["week"] in (plan.get("lightWeeks") or []), "lr": round(long_run, 1)})
    week1 = weeks[0]["sessions"] if weeks else []
    items = plan.get("strength", {}).get("base", [])
    days = []
    for d in range(7):
        runs = [{"type": s["type"], "mi": s.get("distance"), "min": s.get("duration"), "key": bool(s.get("key")), "notes": s.get("notes", "")}
                for s in week1 if s["day"] == d]
        lifts = []
        day_items = [i for i in items if i["day"] == d]
        # Superset labels (#41): letter by first appearance, number by order.
        letters, counts, pairs = {}, {}, {}
        for i in day_items:
            key = i.get("superset")
            if key and sum(1 for j in day_items if j.get("superset") == key) > 1:
                letters.setdefault(key, "ABCDEFGHIJ"[len(letters)])
                counts[key] = counts.get(key, 0) + 1
                pairs[i["id"]] = f"{letters[key]}{counts[key]}"
        for i in day_items:
            m = PAIR.match(i.get("notes") or "")
            sx = f'{i["sets"]}×{i["reps"]}' if i.get("sets") else "target"
            lifts.append({"name": label(i, library, groups), "sx": sx, "pair": pairs.get(i["id"]) or (m.group(1) if m else ""),
                          "wave": (i.get("progression") or {}).get("kind") == "wave"})
        days.append({"runs": runs, "lifts": lifts, "min": minutes.get(d, 0)})
    return {"name": plan["name"], "persona": plan.get("persona", ""), "summary": plan.get("summary", ""),
            "prereq": plan.get("prerequisites", []), "level": plan.get("level", ""), "length": plan.get("lengthWeeks", 0),
            "anchor": plan.get("anchor", ""), "cap": plan.get("sessionCapMinutes"), "days": days, "ladder": ladder,
            "sets": region_sets.tally(plan, library, groups), "lint": lint_out.strip().splitlines()}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--plans", nargs="+", required=True)
    ap.add_argument("--evidence", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--before")
    ap.add_argument("--week-start", default="Mon", choices=DAYS)
    ap.add_argument("--repo", default=os.getcwd())
    args = ap.parse_args()
    library, groups = region_sets.load_catalog(args.repo)
    start = DAYS.index(args.week_start)
    data = {
        "dayNames": DAYS[start:] + DAYS[:start],
        "versions": [version(p, args.repo, library, groups) for p in args.plans],
        "before": region_sets.tally(region_sets.load_plan(args.before, library, groups), library, groups) if args.before else None,
        "evidence": json.load(open(args.evidence)),
    }
    template = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/review_page.html")).read()
    open(args.out, "w").write(template.replace("/*DATA*/null", json.dumps(data, ensure_ascii=False))
                              .replace("__TITLE__", data["versions"][0]["name"]))
    for v in data["versions"]:
        print(v["name"], "| lift minutes:", {data["dayNames"][d]: x["min"] for d, x in enumerate(v["days"]) if x["min"]})


if __name__ == "__main__":
    sys.exit(main())
