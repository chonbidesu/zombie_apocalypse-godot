"""Verify and tabulate B11 from the archived, unrounded daily observations."""
from collections import Counter
import csv
import gzip
import json
import re

from run_npc_comparison import ARMS, CONTROL, HOLDOUTS, PREFIX, PROJECT, cases


def rows(label):
    with open(f"{PREFIX}{label}.jsonl", encoding="utf-8") as source:
        return [json.loads(line) for line in source]


def reference(label):
    with open(PROJECT / f"reports/{label}.jsonl", encoding="utf-8") as source:
        return [json.loads(line) for line in source]


def ratio(n, d):
    return round(n / d, 5) if d else ""


def collect(groups):
    result = Counter()
    for g in groups:
        result.update(g)
    return result


def campaigns(times):
    fields = ("mode", "map", "preset", "seed", "day")
    def key(row):
        return tuple(row[k] for k in fields)
    old = {key(r):r for r in reference("world-simulation-stage-10-campaigns")}
    observer = {key(r):r for r in reference("world-simulation-stage-10-survivors")}
    previous = {key(r):r for r in reference("npc-behaviour-b10-campaigns") if r["stage"] == "B10"}
    ignored = {"advance_us", "static_bytes", "load_us", "staff", "medical", "stage"}
    new_fields = {"eligible", "eligible_marker", "actionable", "followed_week", "survived_week"}
    openings = {}
    table = []
    trends = Counter()
    hashes = 0
    late = {(r["simulation_mode"], r["policy"], r["seed"]):r for r in rows("late")}
    assert len(late) == 8
    with gzip.open(f"{PREFIX}campaigns.jsonl.gz", "rt", encoding="utf-8") as stream:
        for mode, policy, world, preset, seed, profile, days in cases():
            territory = Territory()
            for day in range(days + 1):
                r = json.loads(next(stream))
                assert key(r) == (mode, world, preset, seed, day)
                assert (r["policy"], r["profile"], r["whack_n_fak"]) == (policy, profile, True)
                if not day:
                    opening = [r[k] for k in ("rng", "total", "humans", "zombies", "dormant", "districts", "player")]
                    assert openings.setdefault((world, preset, seed, profile), opening) == opening
                    assert r["player"]["human"] == profile.endswith("survivor")
                if day == 1 and world == "malton" and profile == CONTROL and (mode, policy, seed) in times:
                    t = times[mode, policy, seed]
                    assert all(t[k] == r[k] for k in ("planner_calls", "routes", "actions", "rng"))
                if profile == CONTROL:
                    # Keep the same set of cities for every day of a curve.
                    if days >= 30:
                        trends[preset, mode, policy, day] += r["humans"]
                    for dataset in ([old, observer] if policy == "ORIGINAL" else [previous]):
                        prior = dataset.pop(key(r), {})
                        for k, value in prior.items():
                            if k in ignored or (k in ("save_bytes", "save_sha256") and day != days):
                                continue
                            if k == "revival":
                                actual = {name:n for name, n in r[k].items() if name not in new_fields}
                            elif dataset is observer and k == "cohort":
                                # The Stage 10 archive predates these two survivor-only XP subtotals.
                                actual = r[k].copy()
                                combat = actual.pop("standing_combat_xp", 0)
                                earned = actual.pop("standing_xp", 0)
                                assert 0 <= combat <= earned <= sum(r["human_xp"].values())
                            elif k == "exposure":
                                human = collect(g for name, g in r["behaviour"].items() if name.endswith("/survivor"))
                                actual = {name:human[name] for name in value}
                            else:
                                actual = r[k]
                            assert value == actual, (key(r), k)
                            if dataset is old and k == "save_sha256":
                                hashes += 1
                moves = r["player"]
                assert moves["walks"] + moves["blocked"] + moves["stands"] == (
                    day * 24 if profile.startswith("moving") else 0)
                assert opening[2] - r["human_losses"] + r["returns"] == r["humans"]
                if day == days:
                    assert re.fullmatch("[0-9a-f]{64}", r["save_sha256"]) and r["load_us"] > 0
                    assert not profile.startswith("moving") or moves["crossings"] > 0
                    if world == "malton" and days == 30:
                        t = late.pop((mode, policy, seed))
                        assert t["source_sha256"] == r["save_sha256"] and t["steps"] == 1200
                        assert all(t["initial"][k] == r[k] for k in ("humans", "zombies", "dormant", "revivifying", "deaths"))
                        assert t["initial"]["index_ok"] and t["final"]["index_ok"] and t["mode"] == "late"
                entry = checkpoint(r, territory)
                if entry:
                    table.append(entry)
        assert not stream.read()
    assert not old and not observer and not previous and hashes == 14 and not late
    print(len(openings), "matched starts, all Stage 10, survivor and B10 checkpoints,", hashes, "Stage 10 endpoint hashes")
    return table, trends


def write_trends(counts):
    panels = [("4000", "Original Malton", 30), ("easy", "Easy", 60),
              ("medium", "Medium", 60), ("hard", "Hard", 60)]
    colours = ["#516179", "#176f54", "#8a5297", "#bc4a0b"]
    svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="1120" height="718" viewBox="0 0 1120 718">',
           '<title>Daily standing human NPC count as a percentage of the opening count</title>',
           '<rect width="1120" height="718" fill="#ffffff"/>',
           '<g font-family="Segoe UI, sans-serif" font-size="15" fill="#23334a">',
           '<text x="32" y="39" font-weight="bold" font-size="23">Standing human NPCs relative to the opening count</text>']
    strokes = {}
    for i, (mode, policy) in enumerate(ARMS):
        x = 32 + 272 * i
        stroke = f'stroke="{colours[i]}" stroke-width="3.5" fill="none"'
        if policy == "ORIGINAL":
            stroke += ' stroke-dasharray="8 4"'
        strokes[mode, policy] = stroke
        svg.append(f'<path d="M{x} 74h34" {stroke}/><text x="{x+46}" y="79">{mode} / {policy}</text>')
    for i, (preset, label, days) in enumerate(panels):
        x, y = 84 + 546 * (i % 2), 144 + 282 * (i // 2)
        initial = counts[preset, *ARMS[0], 0]
        assert all(counts[preset, m, p, 0] == initial for m, p in ARMS)
        svg.append(f'<g transform="translate({x},{y})"><text y="-20" font-weight="bold" font-size="18">'
                   f'{label}</text><text x="440" y="-20" text-anchor="end">Start {initial:,}</text>')
        for pct in range(0, 101, 25):
            dy = 190 - 1.9 * pct
            svg.append(f'<path d="M0 {dy}h440" stroke="#d9e1e6"/>'
                       f'<text x="-10" y="{dy+5}" text-anchor="end">{pct}%</text>')
        for day in range(0, days+1, days//6):
            svg.append(f'<text text-anchor="middle" x="{440*day/days:.2f}" y="214">{day}</text>')
        for (mode, policy), stroke in strokes.items():
            points = " ".join(f"{440*d/days:.2f},{190*(1-counts[preset, mode, policy, d]/initial):.2f}"
                              for d in range(days+1))
            svg.append(f'<polyline points="{points}" {stroke} stroke-linejoin="round"/>')
        svg.append('</g>')
    svg.append('<text x="32" y="691">Game days since launch · Stationary Private · Two Malton cities through day 30 and four cities per preset through day 60</text></g></svg>')
    with open(f"{PREFIX}trends.svg", "w", encoding="utf-8", newline="\n") as out:
        print("\n".join(svg), file=out)


def controls():
    original = rows("original")
    for row in original:
        for g in row["behaviour"].values():
            g.pop("kit_shortage", None)
    assert original == reference("npc-behaviour-b0-opportunities")
    revised = rows("revised")
    assert revised == reference("npc-behaviour-b10-opportunities")
    for trial in revised:
        if trial["schedule"] == "ACTIVE":
            assert dict(trial, schedule="LEGACY") in revised
    tests = rows("regression")
    assert all(t["ok"] and not any(re.search("SCRIPT ERROR|^ERROR:", s) for s in t["log"]) for t in tests)
    suites = {(t["suite"], t["mode"], t["policy"]) for t in tests}
    assert {(p.stem, "LEGACY", "ORIGINAL") for p in (PROJECT / "tests").glob("*_test.gd")} <= suites
    assert {(r["suite"], "HYBRID", "ORIGINAL") for r in reference("world-simulation-stage-10-regression")
            if r["project_mode"] == "HYBRID"} <= suites
    assert {(s, "LEGACY", "REVISED") for s in ["parallel_planner_test", "threaded_sleep_test",
                                                "world_simulation_validation_test"]} <= suites
    assert sum(t["rendered"] for t in tests) == 12
    replay = rows("replay")
    assert {(r["mode"], r["policy"], r["job"]) for r in replay} == {
        (*arm, job) for arm in ARMS for job in ("Private", "Corpse")}
    print(len(tests), "successful regression processes,", len(original) + len(revised), "matching opportunities")
    for r in replay:
        assert r["live"] == r["loaded"] == r["matched"] > 0
        for when in ("before", "midpoint", "after"):
            diff = r[when]
            assert diff["rng"] and diff["clock"] and diff["events"] and diff["metrics"]
            assert not diff["after_descriptions"] and set(diff["actors"]) <= {"next_think", "next_speech"}
            if diff["changed_ticks"]:
                print("Transient offline ticket change", r["mode"], r["policy"], r["job"], diff["changed_ticks"])
                assert when == "before"
                for change in diff["changed_ticks"]:
                    assert change["down"] and change["recovery"] == "exhausted_rest"
                    assert change["field"] == "next_think" and change["live"] == change["ready_at"]
            else:
                assert diff["max_delta_ns"] < 1
    print(len(replay), "split replays,", sum(r["matched"] for r in replay), "identical ordered commands and purchases")


def performance():
    times = rows("performance")
    old = reference("world-simulation-stage-10")
    b10 = reference("npc-behaviour-b10-performance")
    days = {}
    for mode, policy in ARMS:
        arm = [r for r in times if (r["simulation_mode"], r["policy"]) == (mode, policy)]
        for r in arm:
            assert r["initial"]["index_ok"] and r["final"]["index_ok"] and r["npcs"] == 4000
            assert r["clock_mode"] == "DEADLINE" and r["whack_n_fak"]
            if r["mode"] == "day":
                assert r["steps"] == 14400 and r["load_us"] > 0
                days[mode, policy, r["seed"]] = r
                if policy == "REVISED" and r["seed"] == 4815:
                    assert r["save_sha256"] == next(x["save_sha256"] for x in b10
                                                    if x["simulation_mode"] == mode and x["stage"] == "B10")
            keys = ["actions", "planner_calls", "routes", "rng", "steps", "player_end_ap", "save_sha256"]
            if policy == "ORIGINAL":
                prev = next(x for x in old if all(x[k] == r[k] for k in ("simulation_mode", "seed", "mode", "rendered")))
                assert all(r.get(k) == prev.get(k) for k in keys)
            if not r["rendered"]:
                continue
            plain = next(x for x in arm if x["mode"] == r["mode"] and not x["rendered"])
            assert all(r.get(k) == plain.get(k) for k in keys + ["initial", "final"])
            frames = r["intervals_us"]
            assert r["drawn"] and len(frames) == r["frames"] and max(frames) == r["worst_us"]
            for p in [50, 95, 99]:
                assert sorted(frames)[(p * len(frames) - 1) // 100] == r[f"p{p}_us"]
        assert len(arm) == 6 and {(r["seed"], r["mode"], r["rendered"]) for r in arm} == {
            (23, "day", False), (4815, "day", False), (4815, "sleep", False), (4815, "sleep", True),
            (4815, "play", False), (4815, "play", True)}
    print(len(times), "timed workloads, including", sum(t["rendered"] for t in times), "frame traces")
    return days


class Territory:
    """Replay daily bands. Count a side's recovery only after its own observed loss."""
    def __init__(self):
        self.last = {}
        self.lost = set()
        self.red = set()
        self.displaced = set()
        self.streak = Counter()
        self.counts = Counter()
        self.recovered = set()
        self.retaken = set()

    def update(self, r):
        safe = ("GREEN", "YELLOW")
        bad = ("RED", "GREY")
        for i, (band, _, hunters, _) in enumerate(r["districts"]):
            if band in bad and self.last.get(i, band) not in bad:
                self.lost.add(i)
                self.counts["loss"] += 1
            if band in safe and i in self.lost:
                self.lost.remove(i)
                self.counts["recovery"] += 1
                self.recovered.add(i)
                self.streak[i, "human"] = 1
            elif band in safe and self.streak[i, "human"]:
                self.streak[i, "human"] += 1
            else:
                self.streak[i, "human"] = 0
            if self.streak[i, "human"] == 3:
                self.counts["held_three"] += 1
            if band in safe and i in self.red:
                self.red.remove(i)
                self.displaced.add(i)
                self.counts["red_loss"] += 1
            if band == "RED" and hunters:
                self.red.add(i)
                if i in self.displaced:
                    self.displaced.remove(i)
                    self.counts["retake"] += 1
                    self.retaken.add(i)
                    self.streak[i, "zombie"] = 1
                elif self.streak[i, "zombie"]:
                    self.streak[i, "zombie"] += 1
            else:
                self.streak[i, "zombie"] = 0
            if self.streak[i, "zombie"] == 3:
                self.counts["red_three"] += 1
            self.last[i] = band
        assert self.counts["loss"] == r["collapses"] and self.counts["recovery"] == r["recoveries"]
        assert Counter(self.last.values()) == r["classes"]
        assert sum(d[1] for d in r["districts"]) == r["humans"]
        assert sum(d[2] for d in r["districts"]) == r["zombies"] - r["seeking"]


def checkpoint(r, territory):
    groups = r["behaviour"]
    all_npcs = collect(groups.values())
    h = collect(g for k, g in groups.items() if k.endswith("/survivor"))
    z = collect(g for k, g in groups.items() if k.endswith("/zombie"))
    training = r["training"]
    stock = Counter(r["necrotech"])
    service = Counter(r["revival"])
    wall = Counter(r["walls"])
    starts = wall["builder_start"] + wall["pipe_start"]
    assert starts - wall["lost"] == sum(r["barricades"][1:])
    assert all_npcs["actor_steps"] == r["day"] * 14400 * r["total"]
    assert all_npcs["opening_ap"] + all_npcs["earned_ap"] == all_npcs["spent_ap"] + all_npcs["unused_ap"]
    assert all_npcs["commands"] + all_npcs["purchases"] == r["actions"]
    assert all_npcs["commands"] == sum(r["human_actions"].values()) + sum(r["zombie_actions"].values())
    by_level = collect(r["by_level"])
    assert all(by_level[k] == count for k, count in r["human_actions"].items())
    assert all_npcs["purchases"] == r["human_skills"] + r["zombie_skills"]
    assert all_npcs["xp"] == r["xp_earned"] == sum(r["human_xp"].values()) + sum(r["zombie_xp"].values())
    assert h["xp"] == sum(r["human_xp"].values()) == by_level["xp"]
    assert h["actors"] == r["humans"] and z["actors"] + r["seeking"] == r["zombies"]
    assert sum(r[k] for k in ("humans", "zombies", "dormant", "downed", "revivifying")) == r["total"]
    assert service["eligible_marker"] <= service["eligible"] <= r["seeking"]
    assert r["injections"] == h["syringes_consumed"] == r["player"]["injections"] + r["returns"] + r["revivifying"]
    assert service["still_standing"] + service["redied"] == r["returns"]
    assert service["survived_week"] <= service["followed_week"] <= service["followed_day"] <= r["returns"]
    assert service["survived_day"] <= service["followed_day"]
    territory.update(r)
    if r["day"] not in (0, 1, 3, 7, 14, 30, 60):
        return
    result = {k:r[k] for k in (
        "mode policy map preset seed profile day total humans zombies seeking dormant downed revivifying "
        "human_losses deaths player_deaths actions planner_calls routes local_actions assessments strategic_rounds "
        "strategic_actions human_skills zombie_skills constructors technicians held_safehouses functional_resources "
        "ruins collapses recoveries injections returns").split()}
    result.update(holdout=int(r["seed"] in HOLDOUTS), player_walks=r["player"]["walks"],
                  human_walks=r["player"]["human_walks"], player_crossings=r["player"]["crossings"],
                  player_injections=r["player"]["injections"])
    result.update({band:r["classes"].get(band, 0) for band in ("GREEN", "YELLOW", "ORANGE", "RED", "GREY")})
    result.update({k:territory.counts[k] for k in ("held_three", "red_loss", "retake", "red_three")})
    result.update(unique_recoveries=len(territory.recovered), unique_retakes=len(territory.retaken))
    for side, g, xp, commands, buyers, steps in [
            ("human", h, r["human_xp"], r["human_actions"], sum(training["first_skills"].values()), training["first_steps"]),
            ("zombie", z, r["zombie_xp"], r["zombie_actions"], training["zombie_buyers"], training["zombie_steps"])]:
        result.update({f"{side}_{key}":g[key] for key in
                       ("actor_steps", "spent_ap", "earned_ap", "capped_ap", "idle_cap_steps", "unused_ap", "sessions")})
        result.update({f"{side}_xp":sum(xp.values()), f"{side}_commands":sum(commands.values()),
                       f"{side}_xp_per_command":ratio(sum(xp.values()), sum(commands.values())),
                       f"{side}_buyers":buyers, f"{side}_first_steps":steps,
                       f"{side}_first_days":ratio(steps, buyers * 14400)})
    result.update(xp_per_survivor_day=ratio(h["xp"] * 14400, h["actor_steps"]), hunter_contacts=z["prey_contact"],
                  starts=starts, pipe_starts=wall["pipe_start"], reinforced=wall["builder_success"] - wall["builder_start"],
                  lost=wall["lost"], day_holds=r["defence"]["day_holds"], kits=r["standing_inventory"].get("first_aid_kit", 0),
                  syringes=r["standing_inventory"].get("syringe", 0), tech_doses=stock["syringes"])
    for g, fields in [(h, "ap_fight ap_travel ap_search ap_heal ap_barricade ap_revive "
                         "contact_armed contact_unarmed attacks hits first_aid_need kit_shortage heal_opportunity heals "
                         "whacks whack_wounds followup_kits zombie_care self_care survivor_care armed weapons loaded_rounds "
                         "retained_pistol_clip retained_shotgun_shell shots reloads tech_marker_arrivals syringes_consumed patient_safe"),
                      (stock, "starters scanner_carriers standing_assistants standing_techs at_least_three"),
                      (service, "eligible eligible_marker actionable waiting arrivals empty still_standing redied followed_day "
                                "survived_day followed_week survived_week")]:
        result.update({k:g[k] for k in fields.split()})
    return result


if __name__ == "__main__":
    if not __debug__:
        raise SystemExit("Run without -O to enable verification")
    controls()
    table, trends = campaigns(performance())
    write_trends(trends)
    with open(f"{PREFIX}checkpoints.csv", "w", newline="", encoding="utf-8") as out:
        writer = csv.DictWriter(out, fieldnames=list(table[0]), lineterminator="\n")
        writer.writeheader()
        writer.writerows(table)
    print("Wrote", len(table), "checkpoints")
