"""Validate the experienced-city trials and publish daily and final cohort data."""

import argparse
import csv
import json
from pathlib import Path


def check_day(r):
    events = r["events"]
    counts = r["opening"]
    mixed = r["policy"].startswith("mixed")
    for side in ("human", "zombie"):
        split = mixed or (side == "human" and r["policy"] == "survivors")
        tiers = [counts.get(side + str(n), 0) for n in (0, 3, 8)]
        if tiers != ([1000, 500, 500] if split else [2000, 0, 0]):
            raise ValueError(f"Unexpected opening {counts}")
    if sum(x[0] for x in r["weapons"].values()) != r["commands"].get("attack", 0):
        raise ValueError("Attack count mismatch")
    if sum(x[2] for x in r["weapons"].values()) != r["income"].get("attack", 0):
        raise ValueError("Attack XP mismatch")
    if sum(events.get(k, 0) for k in ("low_ap", "no_local_marker", "no_visible_waiter", "visible_waiter")) \
            != events.get("service_checks", 0):
        raise ValueError("Unaccounted service check")
    if not 0 <= r["same_waiters"] <= r["local_waiters"] <= r["local_markers"] <= r["stocked_techs"]:
        raise ValueError("Inconsistent service census")
    if sum(group["injections"] for group in r["cohorts"].values()) != r["injections"]:
        raise ValueError("Unaccounted injection")
    if sum(group["standing"] for key, group in r["cohorts"].items() if key.startswith("human")) \
            != r["survivors_inside"] + r["survivors_outside"]:
        raise ValueError("Inconsistent standing survivor count")
    if r["queue"] != r["seeking"] or r["queue"] < r["at_marker"]:
        raise ValueError("Inconsistent queue")


def load(roots, days):
    runs, openings, budgets = {}, {}, {}
    for root in roots:
        paths = sorted(root.glob("*/*/trial.jsonl"))
        if not paths:
            raise ValueError(f"No trial files in {root}")
        for path in paths:
            rows = [json.loads(line) for line in path.read_text(encoding="utf8").splitlines()]
            if len(rows) != days:
                raise ValueError(f"Incomplete {path}")
            mode, seed, policy = path.parents[1].name.split("_", 2)
            key = mode, int(seed), policy
            for day, r in enumerate(rows, 1):
                if (r["mode"], r["seed"], r["policy"], r["day"]) != (*key, day):
                    raise ValueError(f"Trial metadata mismatch {path}")
                if openings.setdefault(seed, r["opening_rng"]) != r["opening_rng"]:
                    raise ValueError(f"Unmatched opening RNG {path}")
                for group, cost in r["costs"].items():
                    if budgets.setdefault((seed, group), cost) != cost:
                        raise ValueError(f"Unmatched opening XP spend {path}")
                check_day(r)
            if key in runs and rows != runs[key]:
                raise ValueError(f"Conflicting duplicate {path}")
            runs[key] = rows
    return runs


def reduce_runs(runs):
    daily, cohorts, weapons = [], [], []
    for (mode, seed, policy), rows in sorted(runs.items()):
        label = dict(mode=mode, seed=seed, policy=policy)
        for r in rows:
            out = dict(**label, day=r["day"])
            out["standing"] = r["survivors_inside"] + r["survivors_outside"]
            for k in ("actions rng opening_rng constructors running_constructors equipped_constructors "
                      "links repeat_links link_suburbs held_safehouses vsb_entries heavy ransackers ruins "
                      "ever_ruined ever_repaired technicians stocked_techs armed_scanners known_markers "
                      "local_markers local_waiters same_waiters injections queue at_marker lost_3d fighters farmers").split():
                out[k] = r[k]
            for k in ("human_losses human_injections marker_injections service_checks low_ap no_local_marker "
                      "no_visible_waiter visible_waiter service_steps patrol_steps waiter_scans marker_scans "
                      "syringe_searches indoor_attacks street_attacks collective_attacks hunt_exits hunt_steps "
                      "whack_heals repeat_heals ruin_repairs room_repairs repair_ap").split():
                out[k] = r["events"].get(k, 0)
            # This diagnostic was introduced for the four matched medical arms.
            out["scanner_drops"] = r["events"].get("scanner_drops", 0) if policy.startswith("stock") else ""
            for k in ("attack", "heal", "extract", "revive", "reload", "enter", "leave", "search", "barricade"):
                out[k + "_actions"] = r["commands"].get(k, 0)
            for k in ("attack", "heal", "extract", "revive"):
                out[k + "_xp"] = r["income"].get(k, 0)
            out["human_xp"] = sum(r["income"].values())
            daily.append(out)
        final = rows[-1]
        for tier, data in sorted(final["cohorts"].items()):
            cohorts.append(dict(**label, day=final["day"], tier=tier, count=final["opening"][tier],
                                historical_xp=final["costs"].get(tier, 0), **data))
        for item, (attempts, hits, xp, kills) in sorted(final["weapons"].items()):
            weapons.append(dict(**label, day=final["day"], weapon=item, attempts=attempts,
                                damaging_hits=hits, xp=xp, kills=kills))
    return daily, cohorts, weapons


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("roots", type=Path, nargs="+")
    parser.add_argument("--days", type=int, default=10)
    parser.add_argument("--out", type=Path, default=Path(__file__).resolve().parents[1] / "reports")
    args = parser.parse_args()
    results = reduce_runs(load(args.roots, args.days))
    args.out.mkdir(parents=True, exist_ok=True)
    for kind, rows in zip(("daily", "cohorts", "weapons"), results):
        path = args.out / f"experienced-city-{kind}.csv"
        with path.open("w", encoding="utf8", newline="") as dest:
            writer = csv.DictWriter(dest, fieldnames=rows[0].keys(), lineterminator="\n")
            writer.writeheader()
            writer.writerows(rows)
        print(f"Wrote {len(rows)} rows to {path}")


if __name__ == "__main__":
    main()
