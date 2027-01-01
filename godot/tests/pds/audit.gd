extends RefCounted
## Offline census and drift checks. Classification describes possible PDS use,
## not a new permission gate for the game's shared resolver.
const C = preload("res://scripts/catalog.gd")
const Extended = preload("res://scripts/extended_rules.gd")
const Fixture = preload("res://tests/pds/fixture.gd")

# Item buttons are only one source of actions. The shared resolver also
# recognizes passive gear, ingredients and weapon-specific alternatives.
const USES := {
	"first_aid_kit": ["heal"], "syringe": ["revive"], "toolbox": ["repair", "repair_generator", "repair_radio"],
	"portable_generator": ["generator"], "fuel_can": ["fuel"], "length_of_pipe": ["barricade"],
	"flare_gun": ["flare"], "flak_jacket": ["passive_armour"], "pistol_clip": ["reload"],
	"shotgun_shell": ["reload"], "fire_axe": ["search"], "crowbar": ["break"]
}

const FAMILIES := {
	"player-only": ["view_map", "locate", "lookout", "phone", "inspect"],
	"local-only": ["equip", "drop", "request", "give", "say", "gesture", "smell", "scan",
		"tag", "broadcast", "tune", "tune_transmitter", "read", "drink", "eat", "decorate",
		"smash_decorations", "wear", "flare", "groan", "bellow", "scout", "wait"],
	"aggregate-capable": ["move", "enter", "leave", "close", "jump", "dump", "drag", "stand",
		"attack", "bite", "feed", "heal", "revive", "extract", "search", "reload", "manufacture",
		"barricade", "break", "repair", "ransack", "ruin", "generator", "fuel", "repair_generator",
		"destroy_generator", "install_radio", "repair_radio", "destroy_radio"]
}


static func _match_arms(source: String, indent: String) -> Array:
	var keys := []
	for line in source.split("\n"):
		if not line.begins_with(indent + '"'): continue
		for key in line.strip_edges().get_slice(":", 0).split(","):
			keys.append(key.strip_edges().trim_prefix('"').trim_suffix('"'))
	keys.sort()
	return keys


static func catalog(s: Fixture) -> Dictionary:
	# The core resolver has no exported command enum. Check both the deny-by-default
	# list and the top-level execute arms. Fail closed when the source shape drifts.
	var source := FileAccess.get_file_as_string("res://scripts/simulation.gd")
	var core = JSON.parse_string(source.get_slice("func reason(", 1).get_slice("func act(", 0)
		.get_slice("if command not in ", 1).get_slice(": return \"Unknown action.\"", 0))
	var errors := []
	var actions := {}
	for family in FAMILIES:
		for command in FAMILIES[family]:
			if actions.has(command): errors.append("duplicate " + command)
			actions[command] = {"family": family, "player_cooldown": s.recovery(command),
				"resolver": "extended" if command in Extended.COMMANDS else ("act" if command == "view_map" else "execute"),
				"items": []}
	var arms := _match_arms(source.get_slice("func execute(", 1).get_slice("match command:", 1)
		.get_slice("_: text = Extended.perform", 0), "  ")
	var extended := _match_arms(FileAccess.get_file_as_string("res://scripts/extended_rules.gd")
		.get_slice("static func perform(", 1).get_slice("static func _set_speech", 0), "  ")
	var declared := Extended.COMMANDS.duplicate()
	declared.sort()
	if not core is Array: core = []
	core.sort()
	if core != arms or core.is_empty(): errors.append("core reason/execute drift")
	if declared != extended: errors.append("extended command/perform drift")
	var required: Array = core + declared + ["view_map"]
	for name in required + C.ACTION_RECOVERY.keys():
		if not actions.has(name): errors.append("unclassified " + name)
	for name in actions:
		if required.count(name) != 1: errors.append("missing or ambiguous resolver " + name)
	var items := {}
	for kind in C.ITEMS:
		var item: Dictionary = C.ITEMS[kind]
		var uses: Array = USES.get(kind, []).duplicate()
		if item.has("damage"): uses.append_array(["equip", "attack"])
		if item.has("capacity"): uses.append("reload")
		if item.has("action"):
			uses.append(item.action)
		if uses.is_empty(): errors.append("unmapped item " + kind)
		for use in uses:
			if use == "passive_armour": continue
			if not actions.has(use): errors.append("unknown action for " + kind)
			else: actions[use].items.append(kind)
		items[kind] = uses
		if item.has("ammo_kind") and not C.ITEMS.has(item.ammo_kind): errors.append("ammo " + kind)
	var prices := {}
	for skill in C.SKILLS:
		var entry: Dictionary = C.SKILLS[skill]
		if entry.requires != "" and not C.SKILLS.has(entry.requires): errors.append("prerequisite " + skill)
		prices[skill] = {"requires": entry.requires, "min_level": entry.min_level, "side": entry.side}
		for job in ["Private", "Doctor", "Consumer"]:
			prices[skill][job] = s.skill_cost({"job": job}, skill)
	return {"actions": actions, "skills": prices, "items": items, "errors": errors,
		"core": core.size(), "extended": declared.size()}


static func geography(s: Fixture) -> Dictionary:
	var districts := {}
	var types := {}
	var susceptible := 0
	var majority := 0
	var empty := 0
	var errors := []
	s.scan("audit.geography", s.blocks.size())
	for site in s.blocks:
		var kind: String = site.type
		var district: String = site.get("suburb", s.world_title)
		if not districts.has(district):
			districts[district] = {"blocks": 0, "susceptible": 0, "markers": 0}
		var row: Dictionary = districts[district]
		row.blocks += 1
		row.markers += int(site.revive_point)
		var eligible := s.can_be_ransacked(site)
		if site.revive_point and not site.fort.is_empty(): errors.append(["marker in fort", site.id])
		row.susceptible += int(eligible)
		susceptible += int(eligible)
		if not types.has(kind):
			types[kind] = {"count": 0, "building": s.is_building(site), "susceptible": eligible,
				"doors": s.has_doors(site), "generator": s.can_host_generator(site), "dark": s.is_dark_building(site)}
			if kind not in C.BUILDINGS + C.OUTDOORS: errors.append(["unknown type", kind])
		types[kind].count += 1
	for district in districts:
		var row: Dictionary = districts[district]
		row.majority = 1 + int(row.susceptible / 2) if row.susceptible > 0 else null
		if row.majority == null: empty += 1
		else: majority += row.majority
		if s.world_mode == "malton" and (row.markers != 2 or row.blocks != 100):
			errors.append(["district", district])
	return {"districts": districts, "types": types, "susceptible": susceptible, "majority": majority,
		"empty": empty, "errors": errors, "blocks": s.blocks.size()}
