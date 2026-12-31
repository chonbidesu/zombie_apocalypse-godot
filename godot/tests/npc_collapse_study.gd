extends "res://tests/npc_behaviour_diagnostic.gd"
## Counterfactual openings for the B9 follow-up. Never loaded by the game.
## All arms keep the same real roster, normal action resolver and daily audit.

class Study extends Observer:
	const ASSISTANT := "NecroTech Lab Assistant"
	var arm := OS.get_environment("NPC_COLLAPSE_STUDY")
	var release_xp := maxi(100, int(OS.get_environment("NPC_FULL_RELEASE_XP")))
	var other_jobs := 0
	var humans_at_start := 0
	var zombies_at_start := 0
	var initial := 0
	var eligible := 0
	var sleep_starts := {}
	var fatal_starts := {}
	var specialists := {}

	func _actor(first: String, last: String, adjective: String, job: String, x: int, y: int, human: bool, inside: bool) -> Dictionary:
		if not actors.is_empty() and human and job != ASSISTANT and arm == "labs":
			other_jobs += 1
			if other_jobs % 7 == 0: job = ASSISTANT
		return super._actor(first, last, adjective, job, x, y, human, inside)

	func _setup_player(a: Dictionary, occupation: String) -> void:
		# Start with the new profession's ordinary equipment only.
		super._setup_player(a, a.job if arm == "labs" else occupation)

	func _index_new_roster() -> void:
		for a in actors:
			if a.id and a.human: humans_at_start += 1
		zombies_at_start = actors.size() - 1 - humans_at_start
		for a in actors:
			if not a.id or a.human or a.dormant: continue
			if arm in ["cold", "xp", "skills"] and initial >= maxi(1, zombies_at_start / 20):
				a.dormant = true
				a.down = true
				a.hp = 0
			else: initial += 1
		eligible = initial if arm in ["xp", "skills"] else zombies_at_start
		super._index_new_roster()

	func reanimate_bodies() -> void:
		# Freeze eligibility before the first midnight draw. The denominator
		# never shrinks with deaths. Spending XP never takes back eligibility.
		if arm in ["xp", "skills"]:
			var xp := 0
			var trained := 0
			for r in records:
				if not r.id or r.cohort != "human": continue
				xp += r.human_xp
				if r.human_skill_purchases: trained += 1
			var fraction := minf(1.0, float(xp) / (release_xp * humans_at_start))
			if arm == "skills": fraction = minf(fraction, 2.0 * trained / humans_at_start)
			eligible = initial + floori((zombies_at_start - initial) * fraction)
		super.reanimate_bodies()

	func _daily_reset(a: Dictionary, step: int, deferred_site: int = -1) -> void:
		if a.dormant and a.id > humans_at_start + eligible:
			# Skip just the stir roll for an original, never-awakened corpse.
			a.tagged_until = 0
			a.tagged_skills.clear()
			refill(a, step)
			return
		super._daily_reset(a, step, deferred_site)

	func _begin_npc_recovery(a: Dictionary) -> void:
		if a.id and a.human and not a.down and not records.is_empty() and a.get("recovery_mode","") == "":
			var b := current_block(a)
			var kind := "street"
			if a.inside:
				kind = "wall" if b.barricade else ("closed" if doors_closed(b) else "open")
				for other in occupants(b, true):
					if not other.human and not other.down and not other.wants_revive: kind = "contact"
			records[a.id].bed = kind
			bump(sleep_starts, kind)
		super._begin_npc_recovery(a)

	func observe_loss(a: Dictionary) -> void:
		super.observe_loss(a)
		var r := records[a.id]
		if npc_is_offline(a): bump(fatal_starts, r.get("bed", "unknown"))
		r.erase("bed")
		if has_skill(a, "construction"): bump(specialists, "builders")
		if has_skill(a, "lab_experience"): bump(specialists, "technicians")

	func sample() -> Dictionary:
		var row := super.sample()
		if row.has("error"): return row
		row.study = {"arm":arm, "initial":initial, "eligible":eligible, "release_xp":release_xp,
			"starts":sleep_starts.duplicate(), "fatal":fatal_starts.duplicate(), "lost":specialists.duplicate()}
		return row


func create_city() -> City:
	return Study.new()
