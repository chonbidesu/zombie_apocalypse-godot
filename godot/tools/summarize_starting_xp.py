"""Reduce one or more starting_xp_trials.ps1 directories to paired, audited CSVs."""

import argparse
import csv
import json
from math import ceil
from pathlib import Path
from statistics import median
from typing import NamedTuple


class Starter(NamedTuple):
    id: int
    job: str
    grant: int
    earned: int
    initial_life: int
    peak: int
    spent: int
    route: int
    first: str
    build_at: int
    lab_at: int
    deaths: int
    first_loss: int
    standing: int
    revived: int


def progression(group):
    """Only earnings as a survivor count here. First-life figures exclude later XP."""
    earnings = sorted(a.earned for a in group)
    continuous = [a for a in group if not a.deaths]
    return dict(
        starters=len(group),
        grants=sum(a.grant > 0 for a in group),
        grant_xp=sum(a.grant for a in group),
        standing=sum(a.standing for a in group),
        never_died=len(continuous),
        never_died_100=sum(a.earned >= 100 for a in continuous),
        died_below_100=sum(a.first_loss >= 0 and a.initial_life + a.grant < 100 for a in group),
        zero_earned=sum(x == 0 for x in earnings),
        median_xp=median(earnings),
        p95_xp=earnings[ceil(len(group) * .95) - 1],
        human_xp=sum(earnings),
        human_spent=sum(a.spent for a in group),
        earned_100=sum(x >= 100 for x in earnings),
        initial_life_100=sum(a.initial_life + a.grant >= 100 for a in group),
        initial_life_route=sum(a.initial_life + a.grant >= a.route for a in group),
        route_unbought=sum(a.initial_life + a.grant >= a.route and a.build_at < 0 for a in group),
        peak_100=sum(a.peak >= 100 for a in group),
        first_running=sum(a.first == "free_running" for a in group),
        first_pistol=sum(a.first == "pistol_training" for a in group),
        first_lab=sum(a.first == "lab_experience" for a in group),
        first_construction=sum(a.first == "construction" for a in group),
        trained=sum(a.build_at >= 0 for a in group),
        builders=sum(a.build_at >= 0 and a.standing for a in group),
        lab_trained=sum(a.lab_at >= 0 for a in group),
    )


def collect(roots, days):
    runs = {}
    for root in roots:
        paths = sorted(root.glob("*/*/trial.jsonl"))
        if not paths:
            raise ValueError(f"No trial files in {root}")
        for path in paths:
            rows = [json.loads(line) for line in path.read_text(encoding="utf8").splitlines()]
            mode, seed, policy = path.parents[1].name.split("_", 2)
            key = mode, int(seed), policy
            for day, row in enumerate(rows, 1):
                if (row["mode"], row["seed"], row["policy"]) != key or row["day"] != day:
                    raise ValueError(f"Trial metadata mismatch in {path} at day {day}")
            # Accept a restarted trial only if all repeated observations are identical.
            old = runs.get(key, [])
            common = min(len(old), len(rows))
            if old[:common] != rows[:common]:
                raise ValueError(f"Inconsistent duplicate run for {key}")
            runs[key] = rows if len(rows) >= len(old) else old
    incomplete = [key for key, rows in runs.items() if not rows or len(rows) != days]
    if incomplete:
        raise ValueError(f"Expected {days} days for {incomplete}")
    return runs


def check_grants(policy, seed, group, recipients):
    if policy.startswith("random"):
        chosen = [a.id for a in group if a.grant]
        if len(chosen) != 500 or chosen != recipients.setdefault(seed, chosen):
            raise ValueError(f"Different XP recipients for {seed} {policy}")
        valid = all(a.grant in (0, int(policy.removeprefix("random"))) for a in group)
    elif policy in ("specialists", "specialists_syringe"):
        awards = {"Scout": 100, "NecroTech Lab Assistant": 75}
        valid = all(a.grant == awards.get(a.job, 0) for a in group)
    else:
        valid = policy in ("control", "priority") and not any(a.grant for a in group)
    if not valid or any(a.route <= 0 for a in group):
        raise ValueError(f"Invalid grant or route for {seed} {policy}")


def summarize(runs):
    openings, recipients = {}, {}
    daily, occupations = [], []
    for (mode, seed, policy), rows in sorted(runs.items()):
        label = dict(mode=mode, seed=seed, policy=policy)
        for row in rows:
            group = [Starter(*a) for a in row["starter_rows"]]
            opening = row["opening_rng"], [(a.id, a.job) for a in group]
            if [a.id for a in group] != list(range(1, 2001)) or opening != openings.setdefault(seed, opening):
                raise ValueError(f"Opening roster or RNG mismatch for {label}")
            check_grants(policy, seed, group, recipients)
            figures = progression(group)
            events = row["events"]
            if (figures["grants"] != row["grants"] or figures["grant_xp"] != row["grant_xp"]
                    or figures["trained"] != row["skills"].get("construction", 0)
                    or figures["builders"] != row["constructors"]
                    or figures["standing"] != row["survivors_inside"] + row["survivors_outside"]
                    or figures["human_xp"] != sum(row["income"].values())
                    or row["queue"] != row["seeking"]
                    or sum(a.revived for a in group) != events.get("human_injections", 0)):
                raise ValueError(f"Inconsistent population or transaction totals for {label} day {row['day']}")
            # A revived starter can still be waiting to stand. A seeker must be upright.
            lost = events.get("human_losses", 0) - events.get("human_injections", 0)
            if not row["at_marker"] <= row["queue"] <= lost <= len(group) - figures["standing"]:
                raise ValueError(f"Inconsistent losses for {label} day {row['day']}")
            result = dict(**label, day=row["day"], **figures)
            for key in ("actions opening_rng rng running_constructors equipped_constructors technicians "
                        "stocked_techs revival_capacity injections queue at_marker lost_3d held_safehouses "
                        "vsb_entries heavy connected_refuges links repeat_links ever_links link_suburbs "
                        "ransackers ruins staffed_ruins ever_ruined ever_repaired").split():
                result[key] = row[key]
            for key in ("human_losses human_injections marker_injections syringe_searches "
                        "builder_attempts room_repairs ruin_repairs repair_ap").split():
                result[key] = events.get(key, 0)
            for key in ("attack", "heal", "extract", "revive", "repair", "repair_generator", "read",
                        "search", "barricade"):
                result[key + "_actions"] = row["commands"].get(key, 0)
                result[key + "_xp"] = row["income"].get(key, 0)
            daily.append(result)
        for job in sorted({a.job for a in group}):
            members = [a for a in group if a.job == job]
            route, = {a.route for a in members}
            occupations.append(dict(**label, day=rows[-1]["day"], job=job, route_xp=route, **progression(members)))
    return daily, occupations


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("roots", nargs="+", type=Path)
    parser.add_argument("--days", type=int, default=10)
    parser.add_argument("--out", type=Path, default=Path(__file__).resolve().parents[1] / "reports")
    args = parser.parse_args()
    daily, occupations = summarize(collect(args.roots, args.days))
    args.out.mkdir(parents=True, exist_ok=True)
    for name, rows in (("daily", daily), ("occupations", occupations)):
        path = args.out / f"starting-xp-{name}.csv"
        with path.open("w", encoding="utf8", newline="") as dest:
            writer = csv.DictWriter(dest, fieldnames=rows[0].keys(), lineterminator="\n")
            writer.writeheader()
            writer.writerows(rows)
        print(f"Wrote {len(rows)} rows to {path}")


if __name__ == "__main__":
    main()
