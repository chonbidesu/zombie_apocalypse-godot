extends SceneTree
## Audit actual continuation separately from the campaign's terminal reload.
const Sim = preload("res://scripts/simulation.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const CONFIG := {"mode":"random", "difficulty":"medium", "width":30, "height":20,
	"malls":1, "forts":0, "zoos":0}
const SAVE := "user://b11-split.json"

class Trace extends Sim:
	var commands := []

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		commands.append([clock_step, a.id, command, target_id, data.duplicate(true)])
		super.execute(a, command, target_id, data)

	func learn(skill: String, actor_id: int = 0) -> String:
		var result := super.learn(skill, actor_id)
		if result.is_empty(): commands.append([clock_step, actor_id, skill])
		return result


func _initialize() -> void:
	for mode in Levels.Mode.values():
		for policy in Sim.BehaviourPolicy.values():
			for job in ["Private", "Corpse"]:
				if not compare(mode, policy, job):
					push_error("Could not run continuation probe")
					quit(1)
					return
	quit()


func compare(mode: int, policy: int, job: String) -> bool:
	var live := Trace.new()
	var copy := Trace.new()
	for s in [live, copy]:
		s.configure_simulation_levels(mode)
		s.behaviour_policy = policy
	if not live.start(307, job, CONFIG).is_empty(): return false
	live.advance(721)
	if live.save_to(SAVE) != OK or not copy.load_from(SAVE).is_empty(): return false
	live.commands.clear()
	var row := {"mode":Levels.Mode.find_key(mode), "policy":Sim.BehaviourPolicy.find_key(policy),
		"job":job, "seed":307, "before":diff(live, copy)}
	live.advance(360)
	copy.advance(119)
	copy.advance(241)
	row.midpoint = diff(live, copy)
	# Cross the later recovery deadline observed for actor 91 in LEGACY /
	# REVISED, as well as the first midnight in all eight cities.
	live.advance(360)
	copy.advance(360)
	row.after = diff(live, copy)
	row.live = live.commands.size()
	row.loaded = copy.commands.size()
	row.matched = 0
	for i in mini(row.live, row.loaded):
		if live.commands[i] != copy.commands[i]:
			row.first_mismatch = [live.commands[i], copy.commands[i]]
			break
		row.matched += 1
	print(JSON.stringify(row))
	return not live.commands.is_empty() and live.population_errors().is_empty() and copy.population_errors().is_empty()


func diff(live: Trace, copy: Trace) -> Dictionary:
	var fields := {}
	var largest := 0.0
	var tick_changes := []
	for a in live.actors:
		var b: Dictionary = copy.actors[a.id]
		if a == b: continue
		var keys: Dictionary = a.duplicate()
		keys.merge(b)
		for k in keys:
			if a.has(k) and b.has(k) and a[k] == b[k]: continue
			fields[k] = fields.get(k, 0) + 1
			if k in ["next_speech", "next_think"] and a.has(k) and b.has(k):
				largest = maxf(largest, absf(float(a[k]) - float(b[k])))
				if roundi(a[k] * 10) != roundi(b[k] * 10):
					tick_changes.append({"id":a.id, "field":k, "live":a[k], "loaded":b[k],
						"down":a.down, "ap":a.ap, "ready_at":a.ready_at, "recovery":a.recovery_mode,
						"live_ticket":live.npc_schedule.due_step(a.id), "loaded_ticket":copy.npc_schedule.due_step(a.id)})
	var changed := 0
	var unresolved := 0
	for b in live.blocks:
		if b == copy.blocks[b.id]: continue
		changed += 1
		# The loader eagerly generates descriptions. Compare a detached
		# block after the same local, independently seeded computation.
		var described: Dictionary = b.duplicate(true)
		live.ensure_descriptions(described)
		if described != copy.blocks[b.id]: unresolved += 1
	return {"actors":fields, "blocks":changed, "rng":live.rng.state == copy.rng.state,
		"after_descriptions":unresolved, "max_delta_ns":largest * 60.0e9, "changed_ticks":tick_changes,
		"metrics":live.metrics == copy.metrics, "clock":live.clock_step == copy.clock_step,
		"events":live.world_events.data() == copy.world_events.data()}
