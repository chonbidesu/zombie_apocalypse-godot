"""Reproduce and verify S0 controls without replacing B11 evidence."""
import argparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
import gzip
import hashlib
import io
import json
from pathlib import Path
import re
import subprocess
import uuid

from run_npc_comparison import ARMS, PREFIX, PROJECT, campaign, cases, regression, run
from verify_npc_comparison import campaigns, controls, performance, rows
from study_npc_statistics import check_profile, check_trials


REPORTS = PROJECT / "reports"
S0 = REPORTS / "statistical-s0-"
PROFILES = ("stationary-survivor", "moving-survivor", "stationary-zombie", "moving-zombie")
NOISY = {"advance_us", "static_bytes", "load_us", "s0"}


def require(condition, context):
    if not condition:
        raise ValueError(context)


def read_rows(path):
    with path.open(encoding="utf-8-sig") as source:
        return [json.loads(line) for line in source]


def archived_campaigns(batch=None):
    source = Path(f"{PREFIX}campaigns.jsonl.gz")
    archived = {}
    with gzip.open(source, "rb") as stream:
        for case in cases():
            data = [next(stream) for _ in range(case[-1] + 1)]
            archived[case] = [json.loads(line) for line in data]
            if batch:
                name = "_".join(map(str, (batch, *case))).replace("-", "_")
                folder = PROJECT / ".runtime" / name
                require((folder / "daily.jsonl").read_bytes().splitlines() ==
                        b"".join(data).splitlines(), f"{name} daily archive")
                with (folder / "Malton Reborn" / "campaign.json").open("rb") as save:
                    require(hashlib.file_digest(save, "sha256").hexdigest() ==
                            archived[case][-1]["save_sha256"], f"{name} terminal save")
        require(not stream.read(), "Extra B11 rows")
    return archived


def verify_archive(batch):
    controls()
    campaigns(performance())
    check_trials()
    check_profile("profile")
    ref = archived_campaigns(batch)
    print(f"Verified {len(ref)} B11 campaigns and {sum(map(len, ref.values()))} daily records"
          + (" against the local daily logs and terminal saves" if batch else ""))


def source_saves(engine, batch, workers):
    refs = {case: daily for case, daily in archived_campaigns().items() if case[2] == "malton" and case[-1] == 30}
    with ThreadPoolExecutor(workers) as pool:
        paths = pool.map(lambda case: campaign(engine, batch, case), refs)
        for (case, reference), path in zip(refs.items(), paths, strict=True):
            actual = read_rows(path)
            for current, expected in zip(actual, reference, strict=True):
                require(exact_fields(current, NOISY) == exact_fields(expected, NOISY),
                        (case, current["day"], "mature source reconstruction"))
    print(f"Reconstructed {len(refs)} B11 day-30 sources in batch {batch}.")


def timing_key(r):
    return tuple(r[k] for k in ("mode", "simulation_mode", "policy", "seed"))


def verify_timings(output_prefix):
    reference = {timing_key(r): r for r in rows("performance") + rows("late") if r["mode"] in ("day", "late")}
    runtime_only = {"wall_us", "simulation_us", "decision_us", "ap_us", "cpu_s", "achieved_speed",
                    "load_us", "static_bytes", "peak_private_bytes", "engine", "cpu", "threads"}
    observed = {}
    for label in ("clean", "audit", "profile"):
        samples = read_rows(Path(f"{output_prefix}{label}.jsonl"))
        require(len(samples) == 16 and {timing_key(r) for r in samples} == reference.keys(), label)
        for r in samples:
            key = timing_key(r)
            for metric, value in reference[key].items():
                if metric not in runtime_only:
                    require(r[metric] == value, (label, key, metric, r[metric], value))
            if label == "audit":
                observed[key] = r["initial_integrity"], r["final_integrity"], r["save_sha256"]
            if label == "profile":
                require(observed[key] == (r["initial_integrity"], r["final_integrity"], r["save_sha256"]),
                        (label, key, "ownership, route or save hash mismatch"))
                p = r["profile"]
                require(sum(p["exclusive_us"].values()) <= r["wall_us"], (key, "overlapping profile scopes"))
                require(sum(n for k, n in p["routes"].items() if k.endswith("/requests")) == r["routes"],
                        (key, "route attribution"))
                require(sum(n for k, n in p["routes"].items() if k.endswith("/astar")) == r["astar"],
                        (key, "A* attribution"))
                for tag, counter in (("local", "neighbourhood_rounds"), ("far", "strategic_rounds")):
                    require(p["work"].get(f"{tag}/block_calls", 0) - p["work"].get(f"{tag}/no_round", 0) ==
                            r.get(counter, 0), (key, tag, "block accounting"))
                for tag in ("active", "local", "far"):
                    totals = {kind: sum(n for k, n in p["work"].items()
                                        if k.startswith(tag + "/") and k.endswith("/" + kind))
                              for kind in ("attempt", "accepted", "rejected")}
                    require(totals["accepted"] + totals["rejected"] == totals["attempt"],
                            (key, tag, "attempt accounting"))
    print("Matched 16 archived windows in each pass, including 16 paired ownership, route and save hashes.")


def verify_regression(output_prefix):
    for label in ("original", "revised", "replay"):
        require(read_rows(Path(f"{output_prefix}{label}.jsonl")) == rows(label), f"S0 versus B11 {label}")
    fresh = read_rows(Path(f"{output_prefix}regression.jsonl"))
    metadata = ("suite", "mode", "policy", "rendered", "ok")
    require([{key: r[key] for key in metadata} for r in fresh] ==
            [{key: r[key] for key in metadata} for r in rows("regression")], "S0 suite matrix or result")
    print(f"{len(fresh)} regression passes, 420 opportunities and eight replay traces reproduced.")


def campaign_matrix():
    for seed, horizon in ((10973, 30), (84239, 7)):
        for mode, policy in ARMS:
            for profile in PROFILES:
                days = 60 if seed == 10973 and profile == "stationary-survivor" else horizon
                yield mode, policy, "random", "medium", seed, profile, days
            if mode == "HYBRID":
                yield mode, policy, "random", "medium", seed, "absent", horizon
    for mode, policy in ARMS:
        if mode == "HYBRID":
            for profile in (*PROFILES, "absent"):
                yield mode, policy, "malton", "4000", 4815, profile, 1


def campaign_probe(engine, batch, case, observe, resume):
    mode, policy, world, preset, seed, profile, days = case
    name = "_".join(map(str, (batch, *case, int(observe)))).replace("-", "_")
    folder = PROJECT / ".runtime" / name
    if resume:
        prior = [folder, *folder.parent.glob(name + "_retry_*")]
        saved = next((p for p in prior if (p / "verified").exists()), None)
        if saved:
            folder = saved
        elif folder.exists():
            folder = folder.with_name(f"{name}_retry_{uuid.uuid4().hex[:8]}")
    script = "npc_strategic_study" if profile == "absent" else "npc_behaviour_comparison"
    env = {"NPC_S0_CAMPAIGN": str(int(observe)), "NPC_COLLAPSE_STUDY": "",
           "NPC_FULL_RELEASE_XP": "", "NPC_STOP_ON_COLLAPSE": "0"}
    verified = folder / "verified"
    if not resume or not verified.exists():
        print("Starting", name, flush=True)
        run(engine, PROJECT, folder, script, (mode, seed, world, preset, days, folder.name, policy),
            profile=profile, extra_env=env)
    daily = read_rows(folder / "daily.jsonl")
    with (folder / "Malton Reborn" / "campaign.json").open("rb") as save:
        require(daily[-1]["save_sha256"] == hashlib.file_digest(save, "sha256").hexdigest(), name)
    require(len(daily) == days + 1 and all(("s0" in r) == observe for r in daily), name)
    verified.touch()
    print("Verified", name, flush=True)
    return daily


def exact_fields(r, exclude):
    return {k: v for k, v in r.items() if k not in exclude}


def verify_campaign_pairs(pairs):
    ref = archived_campaigns()
    keys = set()
    topology = {}
    observations = 0
    archived_days = 0
    archived_ends = 0
    for case, plain, metered in pairs:
        mode, policy, world, preset, seed, profile, days = case
        keys.add(tuple(case))
        require(len(plain) == len(metered) == days + 1, (case, "horizon"))
        archived_key = next((c for c in ref if c[:-1] == tuple(case[:-1])), None)
        previous_actions = 0
        for day, (a, b) in enumerate(zip(plain, metered, strict=True)):
            require(a["day"] == b["day"] == day, (case, "daily coverage"))
            for field, value in exact_fields(b, NOISY).items():
                require(a[field] == value, (case, day, field, "observer divergence"))
            require(a.keys() == b.keys() - {"s0"}, (case, day, "schema"))
            s0 = b["s0"]
            levels = s0["coverage"]
            require(sum(v["population"] for v in levels.values()) == b["total"], (case, day, "population"))
            require(sum(v["sites"] for v in levels.values()) == s0["width"] * s0["height"],
                    (case, day, "map coverage"))
            require(all(sum(v["states"]) == v["population"] for v in levels.values()), (case, day, "state coverage"))
            require(topology.setdefault((world, preset, seed), s0["topology_sha256"]) ==
                    s0["topology_sha256"], (case, day, "generated map mismatch"))
            commands = sum(s0["commands_since_census"].values())
            cumulative_commands = b["actions"] - b["human_skills"] - b["zombie_skills"]
            require(commands == cumulative_commands - previous_actions, (case, day, "command coverage"))
            previous_actions = cumulative_commands
            if profile == "absent":
                require(not b["planner_calls"] and levels["STRATEGIC"]["population"] == b["total"] and
                        b["study"]["arm"] == "" and "collapsed" not in b, (case, day, "absence or natural release"))
            if archived_key:
                old = ref[archived_key][day]
                ignore = NOISY | ({"save_sha256", "save_bytes"} if days != archived_key[-1] else set())
                for field, value in exact_fields(old, ignore).items():
                    require(a[field] == value, (case, day, field, "archive divergence"))
                archived_days += 1
                if days == archived_key[-1] == day:
                    archived_ends += 1
            observations += 1
    require(keys == set(campaign_matrix()), "Incomplete campaign matrix")
    print(f"{len(keys)} observed/plain pairs, {observations} paired daily records, "
          f"{archived_days} fresh B11 observations and {archived_ends} reproduced B11 terminal hashes.")


def run_campaigns(engine, batch, workers, output_prefix, resume):
    path = Path(f"{output_prefix}campaigns.jsonl.gz")
    require(not path.exists(), f"{path} exists")
    matrix = list(campaign_matrix())
    with ThreadPoolExecutor(workers) as pool:
        jobs = [(pool.submit(campaign_probe, engine, batch, case, False, resume),
                 pool.submit(campaign_probe, engine, batch, case, True, resume)) for case in matrix]
        # Retain individual process artifacts even when a paired audit fails.
        pairs = [(case, a.result(), b.result()) for case, (a, b) in zip(matrix, jobs, strict=True)]
    verify_campaign_pairs(pairs)
    with path.open("xb") as raw, gzip.GzipFile(fileobj=raw, filename="", mode="wb", mtime=0) as compressed:
        with io.TextIOWrapper(compressed, encoding="utf-8", newline="\n") as out:
            for case, plain, metered in pairs:
                print(json.dumps(dict(case=case, plain=plain, observed=metered), separators=(",", ":")), file=out)


def verify_seeds():
    registry = json.loads(Path(f"{S0}seeds.json").read_text(encoding="utf-8"))
    initial = {seed for group in registry["settings"].values() for seed in group["primary"] + group["reserve"]}
    require(len(initial) == 96 and all(len(group["primary"]) == len(group["reserve"]) == 12
                                     for group in registry["settings"].values()), "Validation seed registry")
    paths = subprocess.check_output(["git", "ls-tree", "-r", "--name-only", "-z", registry["audit_revision"],
                                     "godot/reports", "godot/docs", "godot/tools", "godot/tests"],
                                    cwd=PROJECT.parent).decode("utf-8").split("\0")
    pattern = re.compile(rb"(?<![0-9])(?:" + b"|".join(str(s).encode() for s in sorted(initial)) + rb")(?![0-9])")
    checked = 0
    for name in filter(None, paths):
        path = PROJECT.parent / name
        if not (path.suffix in {".json", ".jsonl", ".csv", ".md", ".gd", ".ps1", ".py", ".mjs", ".txt", ".gz"}):
            continue
        data = gzip.decompress(path.read_bytes()) if path.suffix == ".gz" else path.read_bytes()
        require(pattern.search(data) is None, f"Previously recorded validation seed in {name}")
        checked += 1
    for folder in (PROJECT / ".runtime").glob("*"):
        require(pattern.search(folder.name.encode()) is None, f"Previously run validation seed in {folder.name}")
    print(f"{len(initial)} distinct unopened seed IDs checked against {checked} tracked historical files and local run names.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("step", choices=("archive", "source-saves", "timings", "campaigns", "regression", "seeds",
                                         "verify-campaigns", "verify-regression"))
    parser.add_argument("--engine", type=Path)
    parser.add_argument("--batch", default="s0_" + uuid.uuid4().hex[:10])
    parser.add_argument("--archive-batch", help="Also verify the existing B11 batch's logs and actual terminal saves")
    parser.add_argument("--workers", type=int, default=1, choices=range(1, 17))
    parser.add_argument("--results", type=Path, default=REPORTS, help="Directory for this S0 batch's raw evidence")
    parser.add_argument("--resume", action="store_true", help="Reuse verified campaign pairs from this exact batch")
    args = parser.parse_args()
    if not __debug__:
        parser.error("Run without -O to enable archived B11 assertions")
    if not args.batch.isidentifier() or (args.archive_batch and not args.archive_batch.isidentifier()):
        parser.error("Use batch identifiers")
    if args.step in ("campaigns", "regression", "source-saves") and args.engine is None:
        parser.error("Supply the Godot executable with --engine")
    if args.resume and args.step != "campaigns":
        parser.error("--resume applies to campaigns")
    output_prefix = args.results / S0.name
    if args.step == "archive":
        verify_archive(args.archive_batch)
    elif args.step == "source-saves":
        source_saves(args.engine.resolve(strict=True), args.batch, args.workers)
    elif args.step == "timings":
        verify_timings(output_prefix)
    elif args.step == "campaigns":
        args.results.mkdir(parents=True, exist_ok=True)
        run_campaigns(args.engine.resolve(strict=True), args.batch, args.workers, output_prefix, args.resume)
    elif args.step == "regression":
        args.results.mkdir(parents=True, exist_ok=True)
        regression(args.engine.resolve(strict=True), args.batch, output_prefix)
    elif args.step == "seeds":
        verify_seeds()
    elif args.step == "verify-regression":
        verify_regression(output_prefix)
    else:
        with gzip.open(f"{output_prefix}campaigns.jsonl.gz", "rt", encoding="utf-8") as source:
            pairs = (json.loads(line) for line in source)
            verify_campaign_pairs((r["case"], r["plain"], r["observed"]) for r in pairs)


if __name__ == "__main__":
    main()
