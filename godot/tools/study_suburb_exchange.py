"""Exercise adjacency pressure with supplied, completed crossings. Offline only."""
from collections import Counter
from dataclasses import asdict, dataclass
import json
from math import isclose


# Fixture value. Fit any live transition odds from measured work.
PRESSURE_WEIGHT = 5


@dataclass(frozen=True)
class District:
    band: str
    humans: int
    hunters: int
    maintained_windows: int = 0

    @property
    def margin(self):
        total = self.humans + self.hunters
        return (self.humans - self.hunters) / total if total else 0.0


@dataclass(frozen=True)
class Crossing:
    origin: str
    destination: str
    humans: int
    hunters: int


def measure_exchange(districts, borders, crossings):
    """Apply all completed crossings to the same opening census."""
    human_net, hunter_net = Counter(), Counter()
    human_sent, hunter_sent = Counter(), Counter()
    for trip in crossings:
        if trip.origin not in districts or trip.destination not in districts or trip.origin == trip.destination:
            raise ValueError("Invalid endpoint")
        if (trip.origin, trip.destination) not in borders:
            raise ValueError("Crossing uses a closed or missing border")
        if trip.humans < 0 or trip.hunters < 0:
            raise ValueError("Crossing contains negative people")
        human_sent[trip.origin] += trip.humans
        hunter_sent[trip.origin] += trip.hunters
        human_net[trip.origin] -= trip.humans
        human_net[trip.destination] += trip.humans
        hunter_net[trip.origin] -= trip.hunters
        hunter_net[trip.destination] += trip.hunters

    result = {}
    for name, before in districts.items():
        if min(before.humans, before.hunters, before.maintained_windows) < 0:
            raise ValueError("District counts must be non-negative")
        if human_sent[name] > before.humans or hunter_sent[name] > before.hunters:
            raise ValueError("Departures exceed opening stock")
        after = District(before.band, before.humans + human_net[name], before.hunters + hunter_net[name])
        drift = after.margin - before.margin
        towards_centre = (
            before.band == "GREEN" and drift < 0 and before.humans > before.hunters
            or before.band == "GREY" and drift > 0 and before.hunters > before.humans
        )
        odds = abs(drift) * PRESSURE_WEIGHT
        if towards_centre:
            odds /= 1 + before.maintained_windows
        chance = odds / (1 + odds)
        result[name] = {
            "humans":after.humans, "hunters":after.hunters,
            "human_net":human_net[name], "hunter_net":hunter_net[name],
            "exchange_chance":{
                "humanward":chance if drift > 0 else 0.0,
                "hunterward":chance if drift < 0 else 0.0,
                "stay":1 - chance
            }
        }
    return result


def check(condition, message):
    if not condition:
        raise AssertionError(message)


def fixture(name, districts, borders, crossings):
    result = measure_exchange(districts, borders, crossings)
    check(result == measure_exchange(districts, borders, reversed(crossings)), "Order changed the window")
    for side in ("humans", "hunters"):
        check(sum(getattr(d, side) for d in districts.values()) == sum(r[side] for r in result.values()),
              f"Lost {side}")
    for r in result.values():
        chances = r["exchange_chance"].values()
        check(all(0 <= p <= 1 for p in chances) and isclose(sum(chances), 1), "Invalid chances")
    return {"case":name, "opening":{k:asdict(v) for k, v in districts.items()},
            "borders":sorted(borders), "crossings":[asdict(trip) for trip in crossings], "result":result}


def run_fixtures():
    pair = {("west", "east"), ("east", "west")}
    clash = [Crossing("west", "east", 20, 5), Crossing("east", "west", 5, 20)]
    young = fixture("opposed ends", {"west":District("GREEN", 80, 20), "east":District("GREY", 20, 80)},
                    pair, clash)
    held = fixture("maintained ends", {"west":District("GREEN", 80, 20, 7),
                                      "east":District("GREY", 20, 80, 7)}, pair, clash)
    allied = fixture("adjacent refuges", {"west":District("GREEN", 80, 20), "east":District("GREEN", 80, 20)},
                      pair, [clash[0], Crossing("east", "west", 20, 5)])
    middle_borders = {("west", "centre"), ("centre", "west"), ("east", "centre"), ("centre", "east")}
    middle = fixture("opposed flows at one district",
                     {"west":District("GREEN", 80, 20), "centre":District("ORANGE", 50, 50),
                      "east":District("GREY", 20, 80)}, middle_borders,
                     [Crossing("west", "centre", 20, 5), Crossing("centre", "west", 5, 20),
                      Crossing("east", "centre", 5, 20), Crossing("centre", "east", 20, 5)])
    empty = fixture("empty and isolated GREY", {"west":District("GREEN", 80, 20), "east":District("GREY", 0, 0)},
                    set(), [])
    for district, direction in (("west", "hunterward"), ("east", "humanward")):
        check(isclose(young["result"][district]["exchange_chance"][direction], 0.60), "Wrong pull")
        check(isclose(held["result"][district]["exchange_chance"][direction], 3 / 19), "Wrong retention")
    for row, sites in ((allied, ("west", "east")), (middle, ("centre",)), (empty, ("west", "east"))):
        for site in sites:
            check(row["result"][site]["exchange_chance"]["stay"] == 1, "Created pull from balanced or absent flow")
    for districts, borders, trips, error in (
        ({"west":District("GREEN", 80, 20), "east":District("GREY", 0, 0)}, pair,
         [Crossing("west", "east", 10, 0), Crossing("east", "west", 1, 0)], "opening stock"),
        ({"west":District("GREEN", 80, 20), "east":District("GREY", 0, 0)}, set(),
         [Crossing("west", "east", 10, 0)], "closed or missing border"),
        ({"west":District("GREEN", 80, 20), "centre":District("ORANGE", 50, 50),
          "east":District("GREY", 20, 80)}, middle_borders | pair,
         [Crossing("west", "east", 50, 0), Crossing("west", "centre", 40, 0)], "opening stock"),
    ):
        try:
            measure_exchange(districts, borders, trips)
        except ValueError as failure:
            check(error in str(failure), "Unexpected rejection")
        else:
            raise AssertionError(f"Accepted an invalid crossing: {error}")
    return [young, held, allied, middle, empty]


if __name__ == "__main__":
    for row in run_fixtures():
        print(json.dumps(row, sort_keys=True))
