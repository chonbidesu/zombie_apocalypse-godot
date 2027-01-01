"""B11 instrumented runs. Keep the Stage 10 CPU/renderer runner separate."""
import argparse
import concurrent.futures
import gzip
import hashlib
import itertools
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import uuid


PROJECT = Path(__file__).resolve().parents[1]
PREFIX = PROJECT / "reports" / "npc-behaviour-b11-"
ARMS = tuple(itertools.product(("LEGACY", "HYBRID"), ("ORIGINAL", "REVISED")))
HOLDOUTS = (10973, 84239)
CONTROL = "stationary-survivor"


def matrix():
    # Longer paired cities are specified before inspecting holdout results.
    for seed, days in [(10973, 30), (4815, 30), (84239, 7), (23, 7)]:
        yield "malton", "4000", seed, CONTROL, days
    yield "malton", "4000", 84239, "moving-zombie", 7
    for preset in ("medium", "hard", "easy"):
        for seed in (*HOLDOUTS, 307, 4815):
            yield "random", preset, seed, CONTROL, 60
    for profile in ("moving-survivor", "moving-zombie", "stationary-zombie"):
        for seed in HOLDOUTS:
            yield "random", "medium", seed, profile, 30


def cases():
    for world, preset, seed, profile, days in matrix():
        for mode, policy in ARMS:
            yield mode, policy, world, preset, seed, profile, days


def run(engine, project, folder, script, args=(), profile="", rendered=False, extra_env=None):
    folder.mkdir(parents=True)
    env = dict(os.environ, APPDATA=str(folder), LOCALAPPDATA=str(folder / "local"),
               NPC_COMPARISON_PLAYER=profile, NPC_DISABLE_WHACK="0")
    if extra_env:
        env.update(extra_env)
    flags = ["--disable-vsync", "--max-fps", "60"] if rendered else ["--headless"]
    log = folder / "engine.log"
    cmd = [engine, *flags, "--audio-driver", "Dummy", "--log-file", log,
           "--script", f"res://tests/{script}.gd", "--", *map(str, args)]
    result = subprocess.run(cmd, cwd=project, env=env, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    lines = log.read_text(encoding="utf-8").splitlines()
    errors = [line for line in lines if re.search("SCRIPT ERROR|^ERROR:", line)]
    if result.returncode or errors:
        raise RuntimeError(f"{log} exit={result.returncode} {errors[:3]}")
    return lines


def campaign(engine, batch, case):
    mode, policy, world, preset, seed, profile, days = case
    name = "_".join(map(str, (batch, *case))).replace("-", "_")
    folder = PROJECT / ".runtime" / name
    path = folder / "daily.jsonl"
    if not (folder / "verified").exists():
        print("Starting", name, flush=True)
        run(engine, PROJECT, folder, "npc_behaviour_comparison",
            (mode, seed, world, preset, days, name, policy), profile)
    rows = path.read_bytes().splitlines()
    last = json.loads(rows[-1])
    save = (folder / "Malton Reborn" / "campaign.json").read_bytes()
    if len(rows) != days + 1 or last["save_sha256"] != hashlib.sha256(save).hexdigest():
        raise ValueError(f"Missing observation or mismatched save in {folder}")
    (folder / "verified").touch()
    print("Verified", name, flush=True)
    return path


def archive(paths, label):
    with gzip.open(f"{PREFIX}{label}.jsonl.gz", "wb", compresslevel=6) as out:
        for path in paths:
            out.write(path.read_bytes())


def timings(paths):
    # Keep each unsorted frame interval, including the wake transition.
    samples = []
    for path in paths:
        for line in path.read_text(encoding="utf-8-sig").splitlines():
            row = json.loads(line)
            if row["rendered"]:
                folder = path.with_name(f"{path.stem}_{row['seed']}_{row['npcs']}_ui_{row['mode']}")
                data = (folder / "frames.csv").read_text().splitlines()
                row["intervals_us"] = list(map(int, data[1:]))
            samples.append(row)
    with open(f"{PREFIX}performance.jsonl", "w", encoding="utf-8", newline="\n") as out:
        for row in samples:
            print(json.dumps(row, separators=(",", ":")), file=out)


def regression(engine, batch, output_prefix=PREFIX):
    # Old UI and save fixtures write files under res://. Only use an isolated copy.
    base = PROJECT / ".runtime" / batch
    project = base / "project"
    project.mkdir(parents=True)
    for name in ("scripts", "tests", "assets", "shaders", ".godot/imported", ".godot/mono/temp/bin"):
        shutil.copytree(PROJECT / name, project / name)
    for pattern in ("*.tscn", "*.tres", "test-*.json", "*.csproj", ".godot/global_script_class_cache.cfg",
                    ".godot/uid_cache.bin", "project.godot"):
        for source in PROJECT.glob(pattern):
            shutil.copyfile(source, project / source.relative_to(PROJECT))
    config = project / "project.godot"
    original = config.read_text(encoding="utf-8")
    reference = PROJECT / "reports/world-simulation-stage-10-regression.jsonl"
    old = [json.loads(line) for line in reference.read_text(encoding="utf-8").splitlines()]
    rendered = {r["suite"] for r in old if r["rendered"]}
    hybrid = [r["suite"] for r in old if r["project_mode"] == "HYBRID"]
    standard = sorted(p.stem for p in (project / "tests").glob("*_test.gd"))
    extra = ["parallel_planner_test", "threaded_sleep_test", "world_simulation_validation_test"]
    results = []
    for mode, policy, suites in [("LEGACY", "ORIGINAL", standard + ["neighbourhood_comparison"]),
                                 ("HYBRID", "ORIGINAL", hybrid), ("LEGACY", "REVISED", extra)]:
        settings = original.replace('levels/mode="LEGACY"', f'levels/mode="{mode}"')
        config.write_text(settings.replace('behaviour_policy="ORIGINAL"', f'behaviour_policy="{policy}"'), encoding="utf-8")
        for suite in suites:
            folder = base / f"{mode}_{policy}_{suite}"
            print(folder.name, flush=True)
            try:
                lines = run(engine, project, folder, suite, rendered=suite in rendered)
                ok = True
            except RuntimeError as error:
                print(error, flush=True)
                lines = (folder / "engine.log").read_text(encoding="utf-8").splitlines()
                ok = False
            results.append(dict(suite=suite, mode=mode, policy=policy, rendered=suite in rendered,
                                ok=ok, log=[line for line in lines if line and not line.startswith("Godot Engine")]))
    with open(f"{output_prefix}regression.jsonl", "x" if output_prefix != PREFIX else "w", encoding="utf-8", newline="\n") as out:
        for result in results:
            print(json.dumps(result, separators=(",", ":")), file=out)
    probes(engine, base, output_prefix)
    if not all(r["ok"] for r in results):
        raise RuntimeError("Check the regression log")


def probes(engine, base, output_prefix=PREFIX):
    for label, script, args in [("replay", "npc_comparison_replay", ()),
                               ("original", "npc_behaviour_opportunities", ("ORIGINAL",)),
                               ("revised", "npc_behaviour_opportunities", ("REVISED",))]:
        lines = run(engine, PROJECT, base / label, script, args)
        with open(f"{output_prefix}{label}.jsonl", "x" if output_prefix != PREFIX else "w", encoding="utf-8", newline="\n") as out:
            for line in lines:
                if line.startswith("{"):
                    print(line, file=out)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("engine", type=Path)
    parser.add_argument("--workers", type=int, default=1, choices=range(1, 17))
    parser.add_argument("--batch", default="b11_" + uuid.uuid4().hex[:10])
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--regression", action="store_true")
    group.add_argument("--timings", nargs=8, type=Path, help="Stage 10 summary paths, in run order")
    args = parser.parse_args()
    if args.timings:
        return timings(args.timings)
    if not args.batch.isidentifier():
        parser.error("Use a new identifier for each batch")
    engine = args.engine.resolve(strict=True)
    print("Batch", args.batch, flush=True)
    if args.regression:
        return regression(engine, args.batch)
    with concurrent.futures.ThreadPoolExecutor(args.workers) as pool:
        paths = list(pool.map(lambda case: campaign(engine, args.batch, case), cases()))
    archive(paths, "campaigns")


if __name__ == "__main__":
    main()
