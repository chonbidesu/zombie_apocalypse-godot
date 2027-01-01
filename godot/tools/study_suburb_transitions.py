"""Offline S0 prototype for suburb band transitions. It never advances a city."""
import argparse
from bisect import bisect_left
from collections import Counter, defaultdict
from dataclasses import dataclass
import gzip
import io
import json
from math import isclose, log
from pathlib import Path
from random import Random
from statistics import mean

from run_npc_comparison import CONTROL, HOLDOUTS, PROJECT
from run_statistical_s0 import archived_campaigns, require
from study_npc_statistics import PRIOR, strata


BANDS = ("GREEN", "YELLOW", "ORANGE", "RED", "GREY")
FEATURES = ("local", "dwell", "adjacent", "dwell_and_adjacent")
DRAW_SEED = 48217


def border_graph(grid, width, height):
    """Shared edges in first-appearance suburb order, as in SuburbIndex."""
    index = {label: i for i, label in enumerate(dict.fromkeys(grid))}
    adjacency = [set() for _ in index]
    for y in range(height):
        for x in range(width):
            here = index[grid[y * width + x]]
            neighbours = [(x + 1, y), (x, y + 1)]
            for col, row in neighbours:
                if col >= width or row >= height:
                    continue
                there = index[grid[row * width + col]]
                if here != there:
                    adjacency[here].add(there)
                    adjacency[there].add(here)
    return tuple(tuple(sorted(edges)) for edges in adjacency)


def graphs():
    atlas = json.loads((PROJECT / "assets/maps/malton.json").read_text(encoding="utf-8"))
    require(all(b["id"] == i for i, b in enumerate(atlas["blocks"])), "Malton block order")
    return {
        "malton": border_graph([b["suburb"] for b in atlas["blocks"]], atlas["width"], atlas["height"]),
        "random": border_graph([(x // 10, y // 10) for y in range(20) for x in range(30)], 30, 20),
    }


def neighbour_states(districts, adjacent):
    greens = greys_with_hunters = greys_without_hunters = red_hunters = 0
    for id in adjacent:
        band, _, hunters, _ = districts[id]
        greens += band == "GREEN"
        greys_with_hunters += band == "GREY" and hunters > 0
        greys_without_hunters += band == "GREY" and hunters == 0
        red_hunters += band == "RED" and hunters > 0
    return tuple(min(2, n) for n in (greens, greys_with_hunters, greys_without_hunters, red_hunters))


@dataclass(frozen=True, slots=True)
class Observation:
    city: tuple
    day: int
    suburb: int
    band: str
    local: tuple
    dwell_days: int
    borders: tuple
    outcome: str

    def groups(self):
        root = self.city[:-1]
        period = (*root, bisect_left((3, 7, 14, 30), self.day))
        colour = (*period, self.band)
        local = (*colour, self.local)
        dwell = bisect_left((1, 3, 7), self.dwell_days)
        return root, period, colour, local, (*local, dwell), (*local, self.borders), (*local, dwell, self.borders)


def observations():
    adjacency = graphs()
    for (mode, policy, world, preset, seed, profile, _), daily in archived_campaigns().items():
        if profile != CONTROL:
            continue
        edges = adjacency[world]
        require(len(edges) == len(daily[0]["districts"]), (world, "suburb order"))
        dwell = [1] * len(edges)
        for yesterday, today in zip(daily, daily[1:]):
            before, after = yesterday["districts"], today["districts"]
            for id, (previous, current) in enumerate(zip(before, after, strict=True)):
                band, *counts = previous
                outcome = current[0]
                yield Observation((mode, policy, preset, seed), today["day"], id, band,
                                  strata(band, counts)[-1][1:], dwell[id],
                                  neighbour_states(before, edges[id]), outcome)
                dwell[id] = dwell[id] + 1 if band == outcome else 1


class BandForecast:
    def __init__(self, training):
        self.counts = defaultdict(Counter)
        for example in training:
            for key in example.groups():
                self.counts[key][example.outcome] += 1

    def update(self, key, prior, weight=PRIOR):
        counts = self.counts.get(key, {})
        denominator = sum(counts.values()) + weight
        return tuple((counts.get(band, 0) + weight * p) / denominator for band, p in zip(BANDS, prior, strict=True))

    def predict(self, example):
        root, period, colour, local, dwell, adjacent, both = example.groups()
        base = self.update(root, (0.2,) * len(BANDS), weight=len(BANDS))
        for key in (period, colour, local):
            base = self.update(key, base)
        duration = self.update(dwell, base)
        return dict(zip(FEATURES, (base, duration, self.update(adjacent, base), self.update(both, duration)), strict=True))

    @staticmethod
    def draw(probabilities, rng):
        draw = rng.random()
        for band, probability in zip(BANDS, probabilities, strict=True):
            draw -= probability
            if draw < 0:
                return band
        return BANDS[-1]


def brier(probabilities, outcome):
    return sum((p - (band == outcome)) ** 2 for band, p in zip(BANDS, probabilities, strict=True))


def verify_sampler():
    probabilities = (0.11, 0.27, 0.21, 0.08, 0.33)
    rng = Random(DRAW_SEED)
    duplicate = Random(DRAW_SEED)
    counts = Counter()
    for _ in range(20000):
        band = BandForecast.draw(probabilities, rng)
        require(band == BandForecast.draw(probabilities, duplicate), "Sampler did not replay")
        counts[band] += 1
    require(all(abs(counts[b] / 20000 - p) < 0.012 for b, p in zip(BANDS, probabilities, strict=True)),
            "Categorical sampler distribution")
    require(neighbour_states([["GREY", 0, 0, 0], ["GREY", 0, 1, 0]], (0, 1)) == (0, 1, 1, 0),
            "Occupied and empty GREY distinction")


def evaluate(path):
    verify_sampler()
    train, test = [], []
    for example in observations():
        (test if example.city[-1] in HOLDOUTS else train).append(example)
    require({x.city[-1] for x in train} == {23, 307, 4815} and
            {x.city[-1] for x in test} == set(HOLDOUTS), "Archived seed split")
    require(len(test) == 23440, "Archived suburb-day count")
    model = BandForecast(train)
    rng = Random(DRAW_SEED)
    losses = defaultdict(Counter)
    spells = defaultdict(Counter)
    with path.open("xb") as raw, gzip.GzipFile(fileobj=raw, filename="", mode="wb", mtime=0) as compressed:
        with io.TextIOWrapper(compressed, encoding="utf-8", newline="\n") as output:
            for example in test:
                predictions = model.predict(example)
                target = BANDS.index(example.outcome)
                stats = losses[example.city]
                stats["n"] += 1
                stats["persistence"] += 2 * (example.outcome != example.band)
                for label, p in predictions.items():
                    require(min(p) > 0 and isclose(sum(p), 1), "Improper forecast probability")
                    stats[label] += brier(p, example.outcome)
                    stats[label + "_log"] -= log(p[target])
                combined = predictions["dwell_and_adjacent"]
                origin = BANDS.index(example.band)
                duration = ("1", "2-3", "4-7", "8+")[bisect_left((1, 3, 7), example.dwell_days)]
                spell = spells[example.band, duration]
                spell.update(n=1, left=int(example.outcome != example.band), estimated=1 - combined[origin])
                row = {"city":example.city, "day":example.day, "suburb":example.suburb, "origin":example.band,
                       "local":example.local, "dwell_days":example.dwell_days, "borders":example.borders,
                       "outcome":example.outcome, "probabilities":predictions, "draw":model.draw(combined, rng)}
                print(json.dumps(row, separators=(",", ":")), file=output)
    print(f"{len(train)} development and {len(test)} comparison suburb-days across {len(losses)} archived cities")
    for label in ("persistence", *FEATURES):
        per_city = [s[label] / s["n"] for s in losses.values()]
        print(label, "macro Brier", round(mean(per_city), 6),
              "pooled Brier", round(sum(s[label] for s in losses.values()) / len(test), 6),
              "pooled log loss", round(sum(s[label + "_log"] for s in losses.values()) / len(test), 6)
              if label != "persistence" else None,
              "better cities than local", sum(s[label] < s["local"] for s in losses.values()))
    for (band, dwell), spell in sorted(spells.items()):
        print(band, dwell, spell["n"], "observed change", round(spell["left"] / spell["n"], 6),
              "predicted", round(spell["estimated"] / spell["n"], 6))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True, help="New .jsonl.gz backtest path")
    evaluate(parser.parse_args().output)
