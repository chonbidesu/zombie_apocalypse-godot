extends RefCounted

const Catalog = preload("res://scripts/catalog.gd")
const Aid = preload("res://scripts/npc_utility/first_aid.gd")
const Pref = preload("res://scripts/npc_utility/preferences.gd")

const HUMAN_CORE: Array[String] = ["free_running", "construction"]
const PISTOL: Array[String] = ["firearms", "pistol_training", "advanced_pistol"]
const SHOTGUN: Array[String] = ["firearms", "shotgun_training", "advanced_shotgun"]
const AXE: Array[String] = ["hand_to_hand", "axe_proficiency"]
const KNIFE: Array[String] = ["hand_to_hand", "knife_combat"]
const MELEE: Array[String] = ["hand_to_hand"]
const SURVIVAL: Array[String] = ["first_aid", "body_building"]
const REVIVAL: Array[String] = ["necro_employment", "lab_experience", "necronet"]
const MEDICAL: Array[String] = ["diagnosis", "surgery"]
const CIVILIAN: Array[String] = ["shopping", "bargain_hunting", "scout_safehouse", "tagging", "radio_operation"]
const HUNTER: Array[String] = ["headshot"]
const ROT: Array[String] = ["brain_rot", "flesh_rot"]
const RETURN_TO_LIFE: Array[String] = ["lurching_gait", "ankle_grab"]
const ZOMBIE_CORE: Array[String] = [
	"memories", "ransack", "vigour_mortis", "lurching_gait", "ankle_grab", "death_grip",
	"feeding_groan", "tangling_grasp", "neck_lurch", "rend_flesh",
	"digestion", "infectious_bite", "scent_fear", "scent_trail", "scent_blood",
	"feeding_drag", "scent_death", "bellow", "death_rattle", "flailing_gesture",
]


# Pick a strategically eligible skill before checking XP, so the actor saves
# for that unlock instead of spending on whatever it can afford this instant.
static func target_skill(actor: Dictionary, level: int, weapon_track: String, clinic: bool) -> String:
	var owned: Array = actor.human_skills if actor.human else actor.zombie_skills
	if not actor.human:
		if actor.get("wants_revive", false): return _next_in(RETURN_TO_LIFE, owned, level)
		var upgrade: String = _next_in(ZOMBIE_CORE, owned, level)
		if upgrade.is_empty() and actor.get("prefers_undead", false):
			return _next_in(ROT, owned, level)
		return upgrade
	# Starting technicians need their working revival skill before general training.
	if actor.get("npc_necro_start", actor.get("job", "") in ["NecroTech Lab Assistant", "Scientist"]) and "necro_employment" in owned and "lab_experience" not in owned:
		return "lab_experience"
	var skill: String = _next_in(PISTOL, owned, level) if actor.get("job", "") in ["Private", "Police Officer"] else ""
	if not skill.is_empty(): return skill
	skill = _next_in(HUMAN_CORE, owned, level)
	if not skill.is_empty():
		return skill
	var combat: Array[String] = MELEE
	match weapon_track:
		"pistol": combat = PISTOL
		"shotgun": combat = SHOTGUN
		"axe": combat = AXE
		"knife": combat = KNIFE
	# Buy the first usable combat bonus, then branch into the assigned role.
	if combat[0] not in owned:
		return _next_in(combat, owned, level)
	if clinic:
		skill = _next_in(REVIVAL, owned, level)
		if not skill.is_empty():
			return skill
	skill = _next_in(SURVIVAL, owned, level)
	if not skill.is_empty(): return skill
	if actor.get("job", "") in ["Doctor", "Medic"]:
		skill = _next_in(MEDICAL, owned, level)
		if not skill.is_empty(): return skill
	skill = _next_in(combat, owned, level)
	if not skill.is_empty(): return skill
	skill = _next_in(HUNTER, owned, level)
	return skill if not skill.is_empty() else _next_in(CIVILIAN, owned, level)


# Rank useful next steps, including ones the actor is still saving for.
# Ties follow insertion order. No RNG, routes, remote interiors or role roster.
static func survivor_goal(s, a: Dictionary, weapon: String) -> String:
	var owned: Array = a.human_skills
	var level: int = s.level(a)
	var here: Dictionary = s.current_block(a)
	var wall: int = s.barricade_strength(here)
	var builder := false
	var medic := false
	var technician := false
	var wounded := false
	for other in s.occupants(here, a.inside):
		if other.id == a.id or not other.human or other.down: continue
		builder = builder or s.has_skill(other, "construction")
		medic = medic or s.has_skill(other, "first_aid")
		technician = technician or s.has_skill(other, "lab_experience")
		wounded = wounded or Aid.needs_help(s, a, other, "diagnosis" in owned)

	var clinic: bool = not a.get("npc_known_clinics", []).is_empty()
	var marker: bool = not a.get("npc_known_markers", []).is_empty()
	var hospital := false
	var roof := false
	for site in s.npc_local_sites(a):
		var kind: String = s.visible_type(site, a)
		clinic = clinic or kind == "necrotech_lab"
		hospital = hospital or kind in ["hospital", "infirmary"]
		roof = roof or (site.id != here.id and s.is_building(site) and site.ruin == 0)
		marker = marker or site.revive_point

	var doctor: bool = a.job in ["Doctor", "Medic"]
	var gunner: bool = a.job in ["Private", "Police Officer", "Guard"]
	var assistant: bool = a.get("npc_necro_start", false) or a.job in ["NecroTech Lab Assistant", "Scientist"]
	var scanner: bool = not s.item_kind(a, "dna_extractor").is_empty()
	var dose: bool = not s.item_kind(a, "syringe").is_empty()
	var kits := Aid.kits(a)
	var tools: bool = not s.item_kind(a, "toolbox").is_empty()
	var danger: bool = a.infected or a.hp <= 35 or here.get("last_pounding", -9999) >= s.minute - 30
	var gun: bool = weapon in ["pistol", "shotgun"]
	var accurate: bool = gun and weapon + "_training" in owned
	var reliable: bool = accurate or (weapon == "axe" and "axe_proficiency" in owned) \
		or (weapon == "knife" and "knife_combat" in owned) or (scanner and "necro_employment" in owned) \
		or (kits > 0 and "first_aid" in owned and (hospital or wounded))

	# A weak entrance is a job for the first local builder. A staffed or
	# over-barricaded shelter makes access and other professions more useful.
	var scores := {}
	var weak: bool = a.inside and s.can_barricade(here) and wall < 8
	scores.construction = 35 + 32 * int(weak) + 16 * int(tools) + 12 * int(reliable) \
		+ 15 * int(a.job in ["Firefighter", "Engineer"]) + 17 * int(weak and danger) - 43 * int(builder)
	scores.free_running = 47 + 16 * int(roof) + 24 * int(wall > 10 or not a.inside) + 12 * int(danger)
	scores.body_building = 42 + 41 * int(danger) + 8 * int(a.hp < s.max_hp(a))
	if gun:
		var upgrade := _next_in(PISTOL if weapon == "pistol" else SHOTGUN, owned, level)
		if not upgrade.is_empty(): scores[upgrade] = (55 if accurate else 89) + 12 * int(gunner)
	elif weapon == "axe" and "axe_proficiency" not in owned:
		scores[_next_in(AXE, owned, level)] = 84
	elif weapon == "knife" and "knife_combat" not in owned:
		scores[_next_in(KNIFE, owned, level)] = 78
	else:
		# Hand-to-Hand cannot raise a proficient axe above its hit cap.
		scores.hand_to_hand = 36 if reliable or weapon.is_empty() else 73

	var care: int = 26 + 30 * int(doctor) + 17 * int(hospital) + 17 * int(kits > 0) \
		+ 21 * int(wounded) + 10 * int(reliable) - 18 * int(medic)
	scores.first_aid = care + 14 * int("diagnosis" in owned)
	scores.diagnosis = care + 12 * int("first_aid" in owned)
	if a.inside and here.type in ["hospital", "infirmary"] and s.powered(here):
		scores.surgery = care + 14
	var service: int = 20 + 27 * int(clinic) + 18 * int(marker) + 30 * int(scanner or dose) \
		+ 12 * int(reliable) - 26 * int(technician)
	scores.necro_employment = service
	scores.lab_experience = service + 30 + 70 * int(assistant)
	if "lab_experience" in owned and clinic: scores.necronet = 46 + 20 * int(marker)
	if here.type == "mall": scores[_next_in(["shopping", "bargain_hunting"], owned, level)] = 69
	if reliable: scores.headshot = 45
	# Specialise first. Keep a path into the other professions even when
	# the room already has a worker or the current weapon is exhausted.
	var fighter: bool = gunner or a.job in ["Firefighter","Consumer","Scout"]
	var axe: bool = not s.item_kind(a, "fire_axe").is_empty()
	if "axe_proficiency" not in owned and axe:
		scores[_next_in(AXE, owned, level)] = 108 if fighter else 73
	if owned.size() >= 3:
		scores.construction = maxi(scores.construction, 91)
		scores.first_aid = maxi(scores.first_aid, 62)
		scores.necro_employment = maxi(scores.necro_employment, 76)
		scores.lab_experience = maxi(scores.lab_experience, 82)
		scores.diagnosis = maxi(scores.diagnosis, 52)
		if "axe_proficiency" not in owned and not axe: scores[_next_in(AXE, owned, level)] = 64
		if gunner: scores[_next_in(PISTOL, owned, level)] = 75

	# Break close choices after accounting for the shelter's current needs.
	# The ordinary eligibility and purchase checks still own every unlock.
	scores.construction += 3 * Pref.level(s, a, Pref.Trait.DEFENCE) - 4
	var medicine := 3 * Pref.level(s, a, Pref.Trait.CARE) - 4
	scores.first_aid += medicine
	scores.diagnosis += medicine
	var revival := 3 * Pref.level(s, a, Pref.Trait.REVIVAL) - 4
	scores.necro_employment += revival
	scores.lab_experience += revival

	var goal := ""
	var affordable := ""
	for skill: String in scores:
		if skill.is_empty() or not _eligible(skill, owned, level): continue
		if goal.is_empty() or scores[skill] > scores[goal]: goal = skill
		if a.xp >= s.skill_cost(a, skill) and (affordable.is_empty() or scores[skill] > scores[affordable]):
			affordable = skill
	# Save for a useful unlock over a marginal purchase, but don't let an
	# expensive cross-class goal block a practical alternative.
	if not affordable.is_empty() and scores[affordable] >= 40: return affordable
	if not goal.is_empty(): return goal
	return _next_in(CIVILIAN, owned, level)


static func _eligible(skill: String, owned: Array, level: int) -> bool:
	var definition: Dictionary = Catalog.SKILLS[skill]
	var prerequisite: String = definition.requires
	return skill not in owned and level >= int(definition.min_level) and (prerequisite.is_empty() or prerequisite in owned)


static func _next_in(track: Array[String], owned: Array, level: int) -> String:
	for skill in track:
		if _eligible(skill, owned, level): return skill
	return ""
