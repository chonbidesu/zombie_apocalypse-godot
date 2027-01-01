"""Offline design study. Compare next-day forecasts with B11, never modify a campaign."""
import argparse
from bisect import bisect_left
from collections import Counter, defaultdict
import csv
import gzip
import json
from math import comb
from pathlib import Path
from statistics import mean, median
import uuid

from run_npc_comparison import CONTROL, HOLDOUTS, PREFIX, PROJECT, cases, run


OUT = PROJECT / "reports" / "npc-statistical-"
OUTCOMES = ("humans", "hunters", "held")
PRIOR = 12


def observations():
    with gzip.open(f"{PREFIX}campaigns.jsonl.gz", "rt", encoding="utf-8") as stream:
        for mode, policy, world, preset, seed, profile, days in cases():
            previous = None
            for day in range(days + 1):
                row = json.loads(next(stream))
                if (row["mode"], row["policy"], row["map"], row["preset"], row["seed"], row["profile"],
                    row["day"]) != (mode, policy, world, preset, seed, profile, day):
                    raise ValueError("Unexpected B11 matrix")
                if profile != CONTROL:
                    continue
                if previous:
                    # Day is the END of the predicted interval. Only expose yesterday's state.
                    group = (mode, policy, preset, bisect_left((3, 7, 14, 30), day))
                    for (band, *levels), (_, *later) in zip(previous, row["districts"], strict=True):
                        delta = tuple(b - a for a, b in zip(levels, later, strict=True))
                        yield group, seed, band, tuple(levels), delta
                previous = row["districts"]
        if stream.read():
            raise ValueError("Extra B11 records")


def strata(band, levels):
    return "age", ("band", band), ("local", *(bisect_left((0, 4, 12), n) for n in levels))


class Transitions:
    def __init__(self):
        self.n = 0
        self.directions = [Counter() for _ in OUTCOMES]
        self.joint = Counter()
        self.invalid = {}

    def add(self, delta):
        self.n += 1
        self.joint[delta] += 1
        for buckets, change in zip(self.directions, delta):
            buckets[direction(change)] += 1

    def impossible(self, levels):
        # Even a JOINT draw can imply negative stocks or more held sites than standing humans.
        if levels not in self.invalid:
            h, z, s = levels
            self.invalid[levels] = sum(n for (dh, dz, ds), n in self.joint.items()
                                       if min(h + dh, z + dz, s + ds) < 0 or s + ds > h + dh)
        return self.invalid[levels]


def direction(change):
    return (change > 0) - (change < 0)


def evaluate():
    tables = defaultdict(Transitions)
    examples = []
    for group, seed, band, levels, delta in observations():
        keys = strata(band, levels)
        if seed in HOLDOUTS:
            examples.append((group, seed, keys, levels, delta))
        else:
            for key in keys:
                tables[group, key].add(delta)
    scores = defaultdict(Counter)
    for group, seed, keys, levels, delta in examples:
        mode, policy, preset, _ = group
        score = scores[mode, policy, preset, seed]
        score["district_days"] += 1
        prior = tables[group, "age"]
        for key, label in zip(keys, ("age", "band", "local")):
            counts = tables[group, key]
            weight = PRIOR / prior.n
            denom = counts.n + PRIOR
            bad = counts.impossible(levels) + weight * prior.impossible(levels)
            score[f"{label}_impossible"] += bad / denom
            for i, name in enumerate(OUTCOMES):
                # Three-class Brier score. A perfect forecast scores 0 and a certain error scores 2.
                for event in (-1, 0, 1):
                    p = (counts.directions[i][event] + weight * prior.directions[i][event]) / denom
                    score[f"{label}_{name}"] += (p - (event == direction(delta[i]))) ** 2
    result = []
    for (mode, policy, preset, seed), score in sorted(scores.items()):
        n = score.pop("district_days")
        result.append(dict(mode=mode, policy=policy, preset=preset, seed=seed, district_days=n,
                           **{k: round(v / n, 8) for k, v in score.items()}))
    with open(f"{OUT}forecasts.csv", "w", newline="", encoding="utf-8") as out:
        writer = csv.DictWriter(out, fieldnames=list(result[0]), lineterminator="\n")
        writer.writeheader()
        writer.writerows(result)
    print(len(examples), "held-out district-days across", len(result), "campaigns")
    def brier(row, label):
        return mean(row[f"{label}_{name}"] for name in OUTCOMES)
    for mode, policy in sorted({(r["mode"], r["policy"]) for r in result}):
        subset = [r for r in result if (r["mode"], r["policy"]) == (mode, policy)]
        weights = [r["district_days"] for r in subset]
        for label in ("age", "band", "local"):
            total = sum(brier(r, label) * w for r, w in zip(subset, weights))
            invalid = sum(r[f"{label}_impossible"] * w for r, w in zip(subset, weights))
            print(mode, policy, label, f"Brier {total/sum(weights):.5f} impossible {invalid/sum(weights):.2%}")
    print("Local improves on band", sum(brier(r, "local") < brier(r, "band") for r in result))


def check_trials():
    groups = defaultdict(list)
    for line in Path(f"{OUT}trials.jsonl").read_text(encoding="utf-8").splitlines():
        row = json.loads(line)
        p, n, goal = row["p"], row["budget"], row["goal"]
        # Independent check of the Godot recurrence using the binomial and first passage laws.
        exact = [comb(n, i) * p**i * (1-p)**(n-i) if i < goal else
                 comb(i-1, goal-1) * p**goal * (1-p)**(i-goal) for i in range(n+1)]
        pairs = zip(exact, row["expected"], row["counts"], strict=True)
        distance = 0
        for probability, stored, observed in pairs:
            if abs(probability - stored) > 1e-7:
                raise ValueError("Incorrect probability table")
            distance += abs(probability - observed / row["samples"]) / 2
        if sum(row["counts"]) != row["samples"] or distance >= 0.025:
            raise ValueError("Invalid histogram or excessive sampling error")
        groups[row["scenario"], goal].append(row)
    if len(groups) != 6:
        raise ValueError("Incomplete probability controls")
    for (name, goal), rows in groups.items():
        times = []
        rates = []
        for batch in (False, True):
            samples = [r for r in rows if r["batch"] == batch]
            if len(samples) != 3:
                raise ValueError("Missing repetitions")
            times.append(median(r["elapsed_us"] for r in samples))
            rates.append(sum(sum(r["counts"][goal:]) for r in samples) / sum(r["samples"] for r in samples))
        print(name, goal, f"expected {sum(rows[0]['expected'][goal:]):.3%} loop {rates[0]:.3%}",
              f"table {rates[1]:.3%} median us {times} ratio {times[0]/times[1]:.2f}")


def check_profile(suffix):
    refs = {}
    for source in ("performance", "late"):
        for line in Path(f"{PREFIX}{source}.jsonl").read_text(encoding="utf-8").splitlines():
            r = json.loads(line)
            if r["simulation_mode"] == "HYBRID" and (r["mode"] == "day" or
                                                     (r["mode"] == "late" and suffix == "profile")):
                refs[r["mode"], r["policy"], r["seed"]] = r
    for line in Path(f"{OUT}{suffix}.jsonl").read_text(encoding="utf-8").splitlines():
        r = json.loads(line)
        key = r["case"], r["policy"], r["seed"]
        ref = refs.pop(key)
        if r["routes"] != ref["routes"] or r["far_actions"] != ref["strategic_actions"]:
            raise ValueError(f"B11 mismatch {key}")
        if not (r["execute_us"] <= r["resolve_us"] <= r["collective_us"] <= r["elapsed_us"]):
            raise ValueError(f"Invalid nested times {key}")
        print(*key, f"far resolution {r['resolve_us']/r['elapsed_us']:.2%}",
              f"commands {r['execute_us']/r['elapsed_us']:.2%} routes {r['far_routes']/r['routes']:.2%}")
    if refs:
        raise ValueError(f"Missing profiles {list(refs)}")


def profile(engine, batch):
    args = [batch] if batch else ()
    for case, suffix, params, expected in [("trials", "trials", (), 36),
                                           ("profile", "profile" if batch else "opening", args, 8 if batch else 4)]:
        folder = PROJECT / ".runtime" / (case + "_" + uuid.uuid4().hex[:10])
        lines = run(engine.resolve(strict=True), PROJECT, folder, "npc_statistical_" + case, params)
        data = [line for line in lines if line.startswith("{")]
        if len(data) != expected:
            raise ValueError(f"Check {folder}")
        Path(f"{OUT}{suffix}.jsonl").write_text("\n".join(data) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", type=Path, help="Optional Godot executable to re-profile existing HYBRID")
    parser.add_argument("--batch", help="B11 campaign batch to also profile day-30 saves")
    options = parser.parse_args()
    if options.batch and not options.engine:
        parser.error("--batch requires --engine")
    if options.engine:
        profile(options.engine, options.batch)
    evaluate()
    check_trials()
    check_profile("opening" if options.engine and not options.batch else "profile")
