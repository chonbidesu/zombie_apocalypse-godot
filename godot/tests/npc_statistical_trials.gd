extends SceneTree
## Conditional probability experiment only. No city advancement or gameplay writes.
## Same actor, unchanging odds, a known budget, no wear or interruptions.

const Sim = preload("res://scripts/simulation.gd")
const SAMPLES := 50000


func _initialize() -> void:
	var city := Sim.new()
	if not city.start(4815).is_empty():
		quit(1)
		return
	var lab := {"type":"necrotech_lab", "ruin":0, "generator":true, "generator_hp":6}
	for power in [false, true]:
		lab.fuel_until = city.minute + int(power)
		var profile := city.search_profile(lab, {"inside":true})
		assert(profile.total > 0 and city.powered(lab) == power)
		_trial("lit_lab" if power else "unlit_lab", 1, 8, 0, profile.chance)
	var hunter: Dictionary = city.player().duplicate(true)
	hunter.human = false
	hunter.inside = false
	for skilled in [false, true]:
		hunter.zombie_skills = ["vigour_mortis", "death_grip"] if skilled else []
		var stats := city.barricade_attack_stats(hunter, {"unarmed":true})
		for strength in [4, 7]:
			_trial("trained" if skilled else "base", strength, 24, int(stats.hit), stats.structural)
	quit()


## Bins below goal store progress at exhaustion. Other bins store the first
## attempt on which the goal was reached. The two sets are disjoint.
func _distribution(goal: int, budget: int, chance: float) -> PackedFloat64Array:
	var mass := PackedFloat64Array()
	mass.resize(budget + 1)
	mass[0] = 1.0
	for step in range(1, budget + 1):
		if step >= goal: mass[step] = chance * mass[goal - 1]
		for progress in range(goal - 1, 0, -1):
			mass[progress] += chance * (mass[progress - 1] - mass[progress])
		mass[0] *= 1.0 - chance
	return mass


func _trial(label: String, goal: int, budget: int, hit: int, chance: float) -> void:
	var p := chance if hit == 0 else hit * chance / 100.0
	var mass := _distribution(goal, budget, p)
	var cdf := mass.duplicate()
	for i in range(1, mass.size()): cdf[i] += cdf[i - 1]
	assert(absf(cdf[-1] - 1.0) < 1e-10)
	for repeat in 3:
		for variant in 2:
			var batch := (variant + repeat) % 2 == 1
			var counts := PackedInt32Array()
			counts.resize(mass.size())
			var rng := RandomNumberGenerator.new()
			var stream := 83000 + 10 * repeat + int(batch)
			rng.seed = stream
			var started := Time.get_ticks_usec()
			if batch:
				for trial in SAMPLES:
					var u := (float(rng.randi()) + 0.5) / 4294967296.0
					counts[cdf.bsearch(u)] += 1
			else:
				for trial in SAMPLES:
					var result := 0
					for attempt in budget:
						if hit != 0 and rng.randi_range(1, 100) > hit: continue
						if rng.randf() >= chance: continue
						result += 1
						if result == goal:
							result = attempt + 1
							break
					counts[result] += 1
			var elapsed := Time.get_ticks_usec() - started
			var distance := 0.0
			for i in counts.size(): distance += absf(float(counts[i]) / SAMPLES - mass[i]) / 2
			assert(distance < 0.025)
			print(JSON.stringify({"scenario":label, "goal":goal, "budget":budget, "p":p,
				"stream":stream, "samples":SAMPLES, "batch":batch, "elapsed_us":elapsed,
				"expected":mass, "counts":counts, "total_variation":distance}))
