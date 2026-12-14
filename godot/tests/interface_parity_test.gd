extends SceneTree

const GameScene = preload("res://main.tscn")
const Sim = preload("res://scripts/simulation.gd")
const C = preload("res://scripts/catalog.gd")

var game
var sim: Sim
var player: Dictionary
var classic: bool
var checks: int
var failures: int

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var settings = root.get_node("PlayerSettings")
	var saved_style: String = settings.interface_style()
	var outcomes := {}
	for style: String in ["modern","urban_dead"]:
		classic = style == "urban_dead"
		settings.config.set_value("graphics","interface_style",style)
		outcomes[style] = await _play()
	settings.config.set_value("graphics","interface_style",saved_style)
	_check(outcomes.modern == outcomes.urban_dead,"The same actions produce matching AP, ammo, loot and character outcomes")
	print("INTERFACE PARITY CHECKS: ",checks," FAILURES: ",failures)
	quit(0 if failures == 0 else 1)

func _play() -> Dictionary:
	sim = Sim.new()
	sim.start(991)
	for actor: Dictionary in sim.actors:
		actor.down = true
		actor.dormant = true
	player = sim.player()
	player.down = false
	player.human = true
	player.inside = false
	player.dormant = false
	player.x = 4
	player.y = 4
	player.human_skills = ["shopping","bargain_hunting","lab_experience","necro_employment"]
	player.zombie_skills.clear()
	player.inventory.clear()
	player.equipped = -1
	var home := Vector2i(player.x,player.y)
	var mall: Dictionary = sim.current_block(player)
	mall.type = "mall"
	mall.name = "Lantern Square Mall"
	mall.barricade = 0
	mall.ruin = 0
	mall.generator = true
	mall.generator_hp = C.GENERATOR_HP
	mall.fuel_until = sim.minute+100
	var street: Dictionary = sim.block_at(home.x+1,home.y)
	street.type = "street"
	street.generator = false
	street.ruin = 0
	var ruined: Dictionary = sim.block_at(home.x-1,home.y)
	ruined.generator = false
	ruined.ruin = 3
	var ally := _place_actor(1,true,28)
	var zombie := _place_actor(2,false,50)
	sim.reindex()
	sim._reset_npc_runtime()
	var pistol := _add_item("pistol")
	pistol.ammo = 0
	var clip := _add_item("pistol_clip")
	var first_aid := _add_item("first_aid_kit")
	var zombie_aid := _add_item("first_aid_kit")
	var syringe := _add_item("syringe")
	_add_item("flare_gun")
	_add_item("gps_unit")
	_add_item("binoculars")
	_add_item("radio")
	_add_item("book")
	game = GameScene.instantiate()
	game.get_node("GameMusic").free()
	game.sim = sim
	root.add_child(game)
	game.set_process(false)
	sim.sound_requested.disconnect(game.game_sounds.play_effect)

	var outcomes := {}
	var east_tile: Button = _map_tile(1,0,street.id)
	var east_block: Control = east_tile.get_parent() if classic else east_tile
	var expected_tile := Rect2(338,264,150,150) if classic else Rect2(252,214,106,106)
	_check(east_block.get_global_rect() == expected_tile,"The interface uses square map tiles at its expected scale and position")
	if classic:
		_check(_classic("ClassicMapFrame").get_global_rect() == Rect2(20,100,484,474),"Classic uses the wider field report map")
		var location := _classic("ClassicLocationText") as Control
		var events := _classic("ClassicEvents") as Control
		var actions := _classic("ClassicActionsScroll") as Control
		_check(location.position.x > 520 and location.position.y < events.position.y and events.position.y < actions.position.y,
			"Classic stacks location, activity and actions in the right column")
		_check(east_block.get_node("StreetArtwork").texture.resource_path == "res://assets/blocks/streets.png",
			"Classic uses the original workspace street art")
		for tile: Array in [[0,0,mall.id,game.CLASSIC_BLOCK_POWERED],[1,0,street.id,game.CLASSIC_BLOCK_INTACT],[-1,0,ruined.id,game.CLASSIC_BLOCK_RUINED]]:
			var style := _map_tile(tile[0],tile[1],tile[2]).get_theme_stylebox("normal") as StyleBoxFlat
			_check(style.bg_color == tile[3] and style.shadow_size > 0,"The raised nameplate uses the block state colour")
	await _click(_map_tile(1,0,street.id),"Neighbourhood move east")
	_check(Vector2i(player.x,player.y) == home+Vector2i(1,0),"The map advances to the adjacent block")
	_ready_action()
	await _click(_map_tile(-1,0,mall.id),"Neighbourhood move west")
	_check(Vector2i(player.x,player.y) == home,"The map can return to the mall entrance")
	await _act("enter")
	_check(player.inside,"The Enter action moves the player inside")
	var center := _map_tile(0,0,mall.id)
	var population := center.get_parent() if classic else center.get_node("Population")
	_check(center.tooltip_text.contains(sim.display_name(ally)) and center.tooltip_text.contains("1 zombie"),
		"Both map modes expose full survivor names and zombie counts in the tile tooltip")
	for fill: Color in [game.MAP_SURVIVOR_CHIP,game.MAP_ZOMBIE_CHIP]:
		_check(population.get_children().any(func(node: Node):
			return node is Panel and node.get_theme_stylebox("panel").bg_color == fill),
			"Map population labels have a solid background")
	var mall_store := _control("ClassicMallStore","ModernMallStore") as OptionButton
	_choose(mall_store,"")
	await _act("search")
	outcomes.general_search = sim.messages.back().text
	_check(player.last_action == "search" and not outcomes.general_search.contains("gun store"),"General mall search is available after Shopping")
	_choose(_control("ClassicMallStore","ModernMallStore"),"gun_store")
	await _act("search")
	outcomes.store_search = sim.messages.back().text
	_check(outcomes.store_search.contains("the gun store"),"Both store selectors drive the search result")
	await _capture("classic-mall" if classic else "modern-mall")
	if classic:
		_classic("ClassicLocationText").meta_clicked.emit("profile:%d" % ally.id)
	else:
		game.animation_time += 1.0
		for visual: Dictionary in game.actor_buttons: game.position_actor_sprite(visual)
		await _click(game.page.get_node("SceneActors/Actor_%d" % ally.id),"Open survivor profile",MOUSE_BUTTON_RIGHT)
	_check(game.modal == "actor_skills" and game.profile_actor_id == ally.id,"The same survivor profile is available")
	await _close_modal()

	await _click(_inventory_item(pistol),"Select pistol")
	await _act("equip","ClassicEquip")
	_check(player.equipped == pistol.uid,"Equipping from either inventory sets the same firearm")
	if classic:
		await _click(_inventory_item(clip),"Select pistol magazine")
		_ready_action()
		await _click(_classic("ClassicUseItem"),"Use pistol magazine")
	else: await _act("reload")
	_check(pistol.ammo == 6 and sim.item_by_uid(player,clip.uid).is_empty(),"Reload fills the pistol and consumes the magazine")

	if classic:
		_choose(_classic("ClassicAttackTarget"),game.CLASSIC_ZOMBIE)
		_choose(_classic("ClassicAttackWeapon"),pistol.uid)
	else: await _select_actor(zombie.id)
	await _act("attack","ClassicAttackButton",zombie.id)
	_check(pistol.ammo == 5,"Attacking the selected zombie uses the same loaded weapon")
	outcomes.combat = [pistol.ammo,zombie.hp]

	if classic:
		await _click(_inventory_item(first_aid),"Select first aid kit")
		_choose(_classic("ClassicItemTargetSelect"),ally.id)
	else: await _select_actor(ally.id)
	await _act("heal","ClassicUseItem",ally.id)
	_check(ally.hp > 28 and sim.item_by_uid(player,first_aid.uid).is_empty(),"Healing treats the selected ally")
	zombie.hp = 38
	game.refresh()
	if classic:
		await _click(_inventory_item(zombie_aid),"Select a second first aid kit")
		_choose(_classic("ClassicItemTargetSelect"),game.CLASSIC_ZOMBIE)
	else: await _select_actor(zombie.id)
	await _act("heal","ClassicUseItem",zombie.id)
	_check(zombie.hp > 38 and sim.item_by_uid(player,zombie_aid.uid).is_empty(),"Both interfaces can treat a standing zombie with first aid")
	if classic:
		_ready_action()
		await _click(_inventory_item(syringe),"Use revivification syringe")
	else:
		await _select_actor(zombie.id)
		await _act("revive","",zombie.id)
	_check(zombie.human and zombie.down and sim.item_by_uid(player,syringe.uid).is_empty(),"Revive treats the same standing zombie")
	outcomes.treatment = [ally.hp,zombie.human,zombie.down,player.ap]

	if classic:
		var speech := _classic("ClassicText_say") as LineEdit
		speech.text = "Stay inside tonight."
		await _act("say")
		_check(game.modal.is_empty() and player.speech == "Stay inside tonight." and speech.text.is_empty(),
			"Classic speaks inline and clears the submitted draft")
	else:
		await _act("say")
		_check(game.modal == "message","Modern opens the communication form")
		var speech := game.overlay.find_children("*","LineEdit",true,false)[0] as LineEdit
		speech.text = "Stay inside tonight."
		for button: Button in game.overlay.find_children("*","Button",true,false):
			if button.text != "Send / apply": continue
			await _click(button,"Send speech")
			break
		_check(game.modal.is_empty() and player.speech == "Stay inside tonight.","Modern submits the same speech through its form")
	outcomes.speech = [player.speech,player.ap]
	await _click(_control("ClassicHistory","History"),"History")
	_check(game.modal == "history","History opens the shared activity log")
	await _close_modal()
	await _click(_control("ClassicMenu_0","Skills"),"Skills")
	_check(game.modal == "skills","Skills opens the skill tree")
	await _close_modal()
	await _click(_control("ClassicMenu_4","Map [M]"),"Map")
	_check(game.modal == "map","The city map opens from both interfaces")
	await _close_modal()
	for saving: bool in [true,false]:
		var mode: String = "Save" if saving else "Load"
		await _click(_control("ClassicMenu_5" if saving else "ClassicMenu_8",mode),mode)
		_check(is_instance_valid(game.slot_chooser) and game.slot_chooser.saving == saving,mode+" opens the correct slot chooser")
		if is_instance_valid(game.slot_chooser): game.slot_chooser.closed.emit()
		await process_frame
	await _act("leave")
	_check(not player.inside,"Leave leads out through the same entrance")
	await _act("flare")
	_check(player.last_action == "flare" and sim.item_kind(player,"flare_gun").is_empty(),"An outdoor signal consumes a flare gun")
	_ready_action()
	await _click(_control("ClassicMenu_2","RestButton"),"Begin resting")
	_check(sim.resting and not sim.sleeping,"Rest starts the shared recovery cycle")
	await _click(_control("ClassicMenu_2","RestButton"),"Cancel resting")
	_check(not sim.resting,"The recovery cycle can be cancelled")
	await _click(_control("ClassicMenu_3","SleepButton"),"Sleep")
	_check(sim.sleeping,"Sleep starts in both interfaces")
	await _click(_control("ClassicMenu_3","RestButton"),"Wake")
	_check(not sim.sleeping,"Wake returns to the dashboard")

	ally.inside = false
	var witness := _place_actor(3,true,50)
	witness.inside = false
	var bystander := _place_actor(4,true,50)
	sim.reindex()
	game.refresh()
	if classic: _choose(_classic("ClassicAttackTarget"),ally.id)
	else: await _select_actor(ally.id)
	var ammo: int = pistol.ammo
	await _act("attack","ClassicAttackButton",ally.id)
	_check(pistol.ammo == ammo-1 and player.last_action == "attack","A human can attack another survivor from either interface")
	_check(sim.hostile_survivor(ally) and sim.hostile_survivor(witness) and not sim.hostile_survivor(bystander) and sim.threats(),
		"The victim and local witnesses turn hostile, while an NPC inside the mall does not")
	_check(sim.trust_level(witness,player) == -100 and sim.reason(witness,"attack",player.id,{"unarmed":true},true).is_empty(),
		"Witness hostility enables retaliation against the player")
	witness.dormant = false
	witness.ap = 50
	witness.busy_until = sim.now()
	sim._npc_turn(witness)
	_check(witness.last_action == "attack","A hostile witness retaliates on their next turn")
	var hostility_save := "user://interface-parity-hostility-%s.json" % ("classic" if classic else "modern")
	var restored := Sim.new()
	_check(sim.save_to(hostility_save) == OK and restored.load_from(hostility_save).is_empty(),"Witness hostility survives a save and load")
	var restored_witness: Dictionary = restored.actors[witness.id]
	var deadline: int = int(restored_witness.hostile_to_player_until)
	_check(deadline == sim.minute+3*1440,"Hostility lasts three full game days")
	restored.minute = deadline-2160
	_check(restored.trust_level(restored_witness,restored.player()) == -50 and restored.hostile_survivor(restored_witness),
		"Trust recovers gradually while the witness remains hostile")
	restored.minute = deadline
	_check(restored.trust_level(restored_witness,restored.player()) == 0 and not restored.hostile_survivor(restored_witness),
		"The witness becomes neutral after three full days")
	outcomes.survivor_combat = [ally.hp,player.hp,pistol.ammo,deadline]

	player.human = false
	player.zombie_skills = ["vigour_mortis","neck_lurch"]
	sim.reindex()
	outcomes.stand_health = []
	outcomes.stand_ap = []
	var stand_cases := [
		[[],[],0,50,10],
		[["body_building"],["death_lurch"],0,60,10],
		[[],["flesh_rot","lurching_gait"],5,60,15],
		[["body_building"],["flesh_rot","ankle_grab"],0,60,1],
		[[],["death_lurch","ankle_grab"],5,50,6]
	]
	for stand_case: Array in stand_cases:
		var expected_hp: int = stand_case[3]
		var expected_cost: int = stand_case[4]
		player.human_skills = stand_case[0]
		player.zombie_skills = stand_case[1]
		player.ap = 50
		player.hp = 1
		sim.die(player,stand_case[2])
		game.refresh()
		var stand := _action("stand")
		_check(stand.disabled,"Stand is unavailable during the death cooldown")
		_check(stand.text.contains("(%d AP)" % expected_cost if classic else "· %d" % expected_cost),
			"Stand shows its %d AP cost" % expected_cost)
		if classic: _check(_classic("ClassicEvents").text.is_empty(),"Downed Classic hides activity")
		else: _check(not game.log_view.visible,"Downed Modern hides activity")
		player.ready_at = sim.minute
		await _act("stand")
		_check(not player.down and player.hp == expected_hp and player.ap == 50-expected_cost,
			"A killed zombie stands at full health for %d AP" % expected_cost)
		_check(player.headshot == 0,"Standing clears the Headshot penalty")
		outcomes.stand_health.append(player.hp)
		outcomes.stand_ap.append(50-player.ap)
	player.zombie_skills.append_array(["vigour_mortis","neck_lurch"])
	game.refresh()
	if classic:
		_choose(_classic("ClassicAttackTarget"),ally.id)
		_choose(_classic("ClassicAttackWeapon"),-2)
	else: await _select_actor(ally.id)
	await _act("bite","ClassicAttackButton",ally.id)
	_check(player.last_action == "bite","The same unlocked Bite attacks the selected survivor")
	outcomes.bite = [ally.hp,player.ap]
	await _capture("classic-undead" if classic else "modern-undead")
	game.queue_free()
	await process_frame
	return outcomes

func _place_actor(id: int, human: bool, hp: int) -> Dictionary:
	var actor: Dictionary = sim.actors[id]
	actor.x = player.x
	actor.y = player.y
	actor.inside = true
	actor.human = human
	actor.down = false
	actor.hp = hp
	return actor

func _add_item(kind: String) -> Dictionary:
	sim.give_item(player,kind)
	return player.inventory.back()

func _ready_action() -> void:
	player.busy_until = sim.now()
	game._update_action_controls()

func _classic(node_name: String) -> Node:
	return game.page.get_node("ClassicInterface").find_child(node_name,true,false)

func _control(classic_name: String, modern_name: String) -> Node:
	if classic: return _classic(classic_name)
	var named: Node = game.page.find_child(modern_name,true,false)
	if named != null: return named
	for node: Button in game.page.find_children("*","Button",true,false):
		if node.visible and node.text == modern_name: return node
	return null

func _map_tile(dx: int,dy: int, block_id: int) -> Button:
	return _control("ClassicTile_%d_%d" % [dx,dy],"MapTile_%d" % block_id)

func _inventory_item(item: Dictionary) -> Button:
	return _control("ClassicItem_%d" % item.uid,"InventoryItem_%d" % item.uid)

func _action(command: String, classic_name: String = "", target: int = -2) -> Button:
	if classic: return _classic(classic_name if not classic_name.is_empty() else "ClassicAction_"+command)
	for action: Dictionary in game.action_controls:
		if action.command == command and (target == -2 or action.target == target): return action.node
	return null

func _act(command: String, classic_name: String = "", target: int = -2) -> void:
	_ready_action()
	await _click(_action(command,classic_name,target),command)

func _select_actor(id: int) -> void:
	game.animation_time += 1.0
	for visual: Dictionary in game.actor_buttons: game.position_actor_sprite(visual)
	await _click(game.page.get_node_or_null("SceneActors/Actor_%d" % id),"Select actor %d" % id)

func _choose(choice: OptionButton, value: Variant) -> void:
	if choice != null:
		for index: int in range(choice.item_count):
			if choice.get_item_metadata(index) != value: continue
			choice.select(index)
			choice.item_selected.emit(index)
			return
	_check(false,"Selection is available for "+str(value))

func _click(control: Button, description: String, mouse_button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await process_frame
	var available: bool = is_instance_valid(control) and control.is_visible_in_tree() and not control.disabled
	_check(available,description+" is clickable")
	if not available: return
	var parent := control.get_parent()
	while parent != null and not parent is ScrollContainer: parent = parent.get_parent()
	if parent is ScrollContainer:
		parent.ensure_control_visible(control)
		await process_frame
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = mouse_button
		event.position = point
		event.pressed = pressed
		root.push_input(event,true)
	await process_frame

func _close_modal() -> void:
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape,true)
	await process_frame

func _capture(file_name: String) -> void:
	var output: String = OS.get_environment("MALTON_PLAYTEST_OUTPUT")
	if output.is_empty() or DisplayServer.get_name() == "headless": return
	_ready_action()
	game._clear_scene_transition()
	game.animation_time += 1.0
	for visual: Dictionary in game.actor_buttons: game.position_actor_sprite(visual)
	await RenderingServer.frame_post_draw
	var screenshot := root.get_texture().get_image()
	_check(screenshot.save_png(output.path_join(file_name+".png")) == OK,"Captured "+file_name)

func _check(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("FAIL (%s): %s" % ["Classic" if classic else "Modern",message])
