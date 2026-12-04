#!/usr/bin/env python3
"""Собирает длительности запусков baseline и optimized через GitHub CLI (gh) и считает сводку.
Использование: python3 scripts/collect_runs.py [--limit 200] [--csv results.csv]
Метрики: wall = время от старта запуска до завершения (мин); runner_min = сумма длительностей job (раннер-мин)."""
import argparse, csv, json, statistics as st, subprocess
from datetime import datetime

def gh(*a): return json.loads(subprocess.check_output(["gh", *a], text=True))
def ts(s): return datetime.fromisoformat(s.replace("Z", "+00:00"))

def runs(wf, limit):
    return gh("run", "list", "--workflow", wf, "--branch", "bench", "--limit", str(limit), "--status", "completed",
              "--json", "databaseId,headSha,displayTitle,conclusion,startedAt,updatedAt")

def runner_minutes(rid):
    repo = gh("repo", "view", "--json", "nameWithOwner")["nameWithOwner"]
    jobs = gh("api", f"repos/{repo}/actions/runs/{rid}/jobs?per_page=100")["jobs"]
    return sum((ts(j["completed_at"]) - ts(j["started_at"])).total_seconds() for j in jobs if j.get("completed_at")) / 60

def pct(v, p): v = sorted(v); return v[min(len(v) - 1, int(p * len(v)))]

ap = argparse.ArgumentParser(); ap.add_argument("--limit", type=int, default=200); ap.add_argument("--csv", default="results.csv")
a = ap.parse_args()
data = {}
for wf in ("baseline", "optimized"):
    for r in runs(wf, a.limit):
        if r["conclusion"] != "success": continue
        wall = (ts(r["updatedAt"]) - ts(r["startedAt"])).total_seconds() / 60
        kind = r["displayTitle"].split("kind=")[-1] if "kind=" in r["displayTitle"] else "?"
        data.setdefault(r["headSha"], {})[wf] = dict(wall=wall, rm=runner_minutes(r["databaseId"]), kind=kind)
pairs = {k: v for k, v in data.items() if len(v) == 2}   # только коммиты, измеренные обоими пайплайнами
with open(a.csv, "w", newline="") as f:
    w = csv.writer(f); w.writerow(["sha", "kind", "base_wall", "opt_wall", "base_runner_min", "opt_runner_min"])
    for k, v in pairs.items(): w.writerow([k[:8], v["baseline"]["kind"], *(round(x, 2) for x in (v["baseline"]["wall"], v["optimized"]["wall"], v["baseline"]["rm"], v["optimized"]["rm"]))])
print(f"Коммитов в сравнении: {len(pairs)}")
for name, key in (("wall, мин", "wall"), ("раннер-мин", "rm")):
    for wf in ("baseline", "optimized"):
        v = [p[wf][key] for p in pairs.values()]
        print(f"{name:11s} {wf:9s} mean={st.mean(v):6.1f} median={st.median(v):6.1f} p90={pct(v,.9):6.1f}")
    b = st.mean(p["baseline"][key] for p in pairs.values()); o = st.mean(p["optimized"][key] for p in pairs.values())
    print(f"  η (по среднему) = {(b-o)/b*100:.1f} %")
