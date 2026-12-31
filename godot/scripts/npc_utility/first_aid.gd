extends RefCounted
## Local observations only. The resolver owns eligibility, effects and rewards.
const Field = preload("res://scripts/npc_utility/field_work.gd")
const KIT := "first_aid_kit"
const STOCK := 3


static func trained(a: Dictionary) -> bool:
	return a.job in ["Doctor", "Medic"] or "diagnosis" in a.human_skills or "first_aid" in a.human_skills


static func kits(a: Dictionary) -> int:
	var count := 0
	for item in a.inventory:
		if item.kind == KIT: count += 1
	return count


static func needs_help(s, a: Dictionary, other: Dictionary, diagnosis: bool) -> bool:
	if not other.human or other.down or (other.hp > s.max_hp(other) - 8 and not other.infected): return false
	if other.id == 0 and s.hostile_survivor(a): return false
	return other.id == a.id or diagnosis or other.hp <= 40 or other.infected


static func priority(t: Dictionary) -> int:
	return 200 * int(t.hp <= 12) + 100 * int(t.infected) + 60 - t.hp


static func patient(s, a: Dictionary, people: Array) -> Dictionary:
	var best := {}
	var diagnosis: bool = s.has_skill(a, "diagnosis")
	for t in people:
		if not needs_help(s, a, t, diagnosis): continue
		if best.is_empty() or priority(t) > priority(best): best = t
	return best


static func local(s, a: Dictionary, here: Dictionary, people: Array) -> bool:
	if s.item_kind(a, KIT).is_empty(): return false
	var t := patient(s, a, people)
	if t.is_empty(): return false
	if not trained(a) and not t.infected: return false
	if not a.inside and t.id != a.id and not Field.budget(s, a, here, "heal"): return false
	return s._try(a, "heal", t.id)


# Never inspect other interiors. Remember only the chosen street and ID.
static func visible_patient(s, a: Dictionary) -> Dictionary:
	var best := {}
	var diagnosis: bool = s.has_skill(a, "diagnosis")
	for site in s.npc_local_sites(a):
		for id in s.spatial.get(site.id, []):
			var t: Dictionary = s.actors[id]
			if t.inside or not needs_help(s, a, t, diagnosis): continue
			if best.is_empty() or priority(t) > priority(best): best = t
	return best


static func spare_for_xp(s, a: Dictionary) -> bool:
	if kits(a) < 2: return false
	# Fighters keep the damage they inflict. Learning First Aid later in
	# life is not a reason to spend a kit on the opponent.
	if a.infected or a.hp < s.max_hp(a) or a.job not in ["Doctor","Medic"]: return false
	# No human skill costs less than 75. A missing root already proves
	# there's work to fund, without scoring a whole neighbourhood per kit.
	if a.xp < 75 and ("construction" not in a.human_skills or "free_running" not in a.human_skills):
		return true
	var goal: String = s.npc_planner.progression_goal(s, a)
	return not goal.is_empty() and a.xp < s.skill_cost(a, goal)
