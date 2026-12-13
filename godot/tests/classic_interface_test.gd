extends SceneTree

const GameScene = preload("res://main.tscn")
const Sim = preload("res://scripts/simulation.gd")
const C = preload("res://scripts/catalog.gd")

var game
var sim := Sim.new()
var settings
var p: Dictionary
var checks: int
var failures: int

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	settings = root.get_node("PlayerSettings")
	var original_style: String = settings.interface_style()
	_switch_style("modern")
	sim.start(991)
	for actor: Dictionary in sim.actors:
		actor.down = true
		actor.dormant = true
	p = sim.player()
	p.down = false
	p.human = true
	p.inside = true
	p.human_skills = ["shopping","bargain_hunting","necro_employment","lab_experience"]
	p.inventory.clear()
	p.equipped = -1
	var block: Dictionary = sim.current_block(p)
	block.type = "mall"
	block.barricade = 0
	block.ruin = 0
	block.generator = true
	block.generator_hp = C.GENERATOR_HP
	block.fuel_until = sim.minute+100
	_add_item("map")
	var scanner := _add_item("dna_extractor")
	var shotgun := _add_item("shotgun")
	var shell := _add_item("shotgun_shell")
	var pistol_one := _add_item("pistol")
	var pistol_two := _add_item("pistol")
	var clip_one := _add_item("pistol_clip")
	var clip_two := _add_item("pistol_clip")
	shotgun.ammo = 0
	pistol_one.ammo = 0
	pistol_two.ammo = 0
	p.equipped = shotgun.uid

	var nearby_zombie: Dictionary = sim.actors[1]
	nearby_zombie.x = p.x
	nearby_zombie.y = p.y
	nearby_zombie.inside = true
	nearby_zombie.human = false
	nearby_zombie.down = true
	sim.reindex()
	sim._reset_npc_runtime()
	game = GameScene.instantiate()
	game.get_node("GameMusic").free()
	game.sim = sim
	root.add_child(game)
	game.set_process(false)
	sim.sound_requested.disconnect(game.game_sounds.play_effect)
	await process_frame

	_choose(game.page.get_node("ModernMallStore"),"drugstore")
	_ready_action()
	game.dispatch("search")
	_check(sim.messages.back().text.contains("the drugstore"),"Modern searches its selected store")

	_switch_style("urban_dead")
	var stores := _classic("ClassicMallStore") as OptionButton
	_check(stores != null and stores.get_selected_metadata() == "" and stores.item_count == C.MALL_STORES.size()+1,
		"Classic offers general search and all stores independently of Modern")
	var search := _classic("ClassicAction_search") as Button
	await process_frame
	var ap: int = p.ap
	_ready_action()
	var point := search.get_global_rect().get_center()
	_click(point)
	_click(point,true)
	_check(game.modal.is_empty() and p.ap == ap-1 and not sim.messages.back().text.contains("drugstore"),
		"Rapid clicks on general search spend AP once and do not open the map or inherit the Modern store")
	_choose(stores,"gun_store")
	_ready_action()
	_press("ClassicAction_search")
	_check(sim.messages.back().text.contains("the gun store"),"Classic searches the chosen gun store")
	_switch_style("modern")
	_check(game.page.get_node("ModernMallStore").get_selected_metadata() == "drugstore",
		"Classic store changes leave the Modern store selection intact")
	_switch_style("urban_dead")
	_check((_classic("ClassicMallStore") as OptionButton).get_selected_metadata() == "gun_store",
		"Classic remembers its own store selection when switching styles")

	_use_item(clip_two)
	_check(pistol_one.ammo == 6 and pistol_two.ammo == 0 and _carried(clip_one) and not _carried(clip_two),
		"Using a selected magazine loads a compatible pistol without choosing a weapon or target first")
	_use_item(clip_one)
	_check(pistol_two.ammo == 6 and p.equipped == shotgun.uid,"A second magazine reaches the other unloaded pistol")
	_use_item(shell)
	_check(shotgun.ammo == 1,"A Classic inventory shell loads a shotgun without an attack target")

	nearby_zombie.down = false
	nearby_zombie.hp = 50
	shotgun.ammo = 0
	block.barricade = 3
	game.refresh()
	var targets := _classic("ClassicAttackTarget") as OptionButton
	_check(targets.item_count == 3,"An empty equipped firearm allows nearby zombies and barricades as targets")
	_choose(targets,game.CLASSIC_ZOMBIE)
	_choose(_classic("ClassicAttackWeapon"),pistol_two.uid)
	_ready_action()
	_press("ClassicAttackButton")
	_check(pistol_two.ammo == 5 and shotgun.ammo == 0 and p.equipped == shotgun.uid,
		"Classic attacks with the selected pistol alongside the Modern equipped shotgun")

	var drop := _classic("ClassicDropSelect") as OptionButton
	_choose(drop,pistol_two.uid)
	var attack_select := _classic("ClassicAttackWeapon") as OptionButton
	var actions_scroll := _classic("ClassicActionsScroll")
	sim.clock_step = (sim.minute/C.RECOVERY_MINUTES+1)*C.RECOVERY_MINUTES*C.CLOCK_STEPS_PER_MINUTE-1
	ap = p.ap
	sim.advance_steps(1)
	game._refresh_dashboard()
	_check(p.ap == ap+1 and _classic("ClassicDropSelect") == drop and drop.get_selected_metadata() == pistol_two.uid and
		_classic("ClassicAttackWeapon") == attack_select and attack_select.get_selected_metadata() == pistol_two.uid and
		_classic("ClassicActionsScroll") == actions_scroll and
		str(_classic("ClassicStatus").text).contains("%d AP" % p.ap),
		"The half-hour AP grant updates the status while keeping existing controls and selections")
	_add_item("book")
	game.refresh()
	_check((_classic("ClassicDropSelect") as OptionButton).get_selected_metadata() == pistol_two.uid,
		"A real inventory rebuild keeps the chosen drop item by ID")
	_check(not game.page.get_node("ModernMallStore").visible,"Rebuilt Modern controls remain hidden in Classic")

	var next_zombie: Dictionary = sim.actors[2]
	next_zombie.x = p.x
	next_zombie.y = p.y
	next_zombie.inside = true
	next_zombie.human = false
	next_zombie.down = false
	next_zombie.hp = 50
	sim.reindex()
	game.refresh()
	_check((_classic("ClassicAttackTarget") as OptionButton).item_count == 3,"Two zombies still have one attack choice")
	_ready_action()
	_press("ClassicItem_%d" % scanner.uid)
	var dna_event: Dictionary = sim.messages.back()
	_check(dna_event.has("dna_report") and nearby_zombie.tagged_until > sim.minute and next_zombie.tagged_until <= sim.minute,
		"Classic scanner directly samples the first unscanned zombie")
	_check(sim.player_action_target("attack",-1,{"classic_stack":true}) == next_zombie.id,
		"The scanned zombie moves behind the unscanned zombie in the stack")
	_classic("ClassicEvents").meta_clicked.emit("dna:%d" % dna_event.id)
	_check(game.modal == "dna","Classic event links open the DNA report")
	game.modal = ""
	sim.advance_steps(1)
	game.refresh()
	_ready_action()
	_press("ClassicItem_%d" % scanner.uid)
	_check(next_zombie.tagged_until > sim.minute,"The next use samples the next zombie in the stack")
	block.type = "necrotech_lab"
	p.human_skills.append("necronet")
	game.refresh()
	_ready_action()
	_press("ClassicAction_scan")
	_check(game.modal.is_empty() and _classic("NecroNetGrid").get_child_count() == 81 and sim.scan_cells[40].count == 2,
		"Classic shows the nine-square-wide NecroNet grid inline, with both DNA tags counted")
	await _capture_report("classic-necronet.png")
	_press("ClassicReportClose")

	var spare := _add_item("syringe")
	var syringe := _add_item("syringe")
	game.refresh()
	_ready_action()
	_press("ClassicItem_%d" % syringe.uid)
	_check(nearby_zombie.human and nearby_zombie.down and _carried(spare) and not _carried(syringe) and _classic("ClassicItemTargetSelect") == null,
		"Classic revivifies the first standing zombie directly from the chosen syringe")
	_ready_action()
	_press("ClassicAction_DumpBody")
	_check(not nearby_zombie.inside and next_zombie.inside,"Dump moves the next corpse outside without a target menu")
	nearby_zombie.human = false
	nearby_zombie.inside = false
	p.inside = false
	sim.reindex()
	game.refresh()
	_ready_action()
	_press("ClassicItem_%d" % spare.uid)
	_check(nearby_zombie.human and nearby_zombie.down and not _carried(spare),"Classic can also revivify a downed zombie")

	var flare := _add_item("flare_gun")
	game.refresh()
	_use_item(flare)
	_check(not _carried(flare) and p.last_action == "flare","Classic inventory can fire a signal flare outdoors")
	var radio := _add_item("radio")
	game.refresh()
	_use_item(radio)
	_check(game.modal == "message" and game.message_command == "tune" and game.message_data.uid == radio.uid,
		"Classic inventory opens the tuning dialog for the selected radio")
	game.modal = ""
	_switch_style("modern")
	var modern_clip := _add_item("pistol_clip")
	_ready_action()
	game._item_menu(modern_clip)
	var menus: Array = game.find_children("*","PopupMenu",false,false)
	var menu := menus[0] as PopupMenu
	_check(not menu.is_item_disabled(0),"Modern's magazine Use menu accepts a compatible pistol without equipping it")
	menu.id_pressed.emit(0)
	menu.hide()
	_check(pistol_two.ammo == 6 and not _carried(modern_clip),"Modern's ammo menu loads the compatible pistol")

	nearby_zombie.down = false
	nearby_zombie.hp = 50
	_switch_style("urban_dead")
	var gift := _add_item("book")
	game.refresh()
	_press("ClassicItem_%d" % gift.uid)
	_check(_classic("ClassicNearbyTarget") == null and _classic("ClassicTarget_request") != _classic("ClassicTarget_give"),
		"Request and Give have their own target selectors")
	_choose(_classic("ClassicTarget_give"),nearby_zombie.id)
	_ready_action()
	_press("ClassicAction_give")
	_check(not _carried(gift) and not sim.item_kind(nearby_zombie,"book").is_empty(),
		"Classic can give the selected inventory item to a nearby survivor")

	p.human = false
	p.zombie_skills = ["vigour_mortis"]
	nearby_zombie.human = true
	nearby_zombie.down = false
	nearby_zombie.hp = 50
	game.refresh()
	_choose(_classic("ClassicAttackTarget"),nearby_zombie.id)
	var weapons := _classic("ClassicAttackWeapon") as OptionButton
	_check(weapons.is_item_disabled(1),"Classic shows that Bite requires Neck Lurch")
	p.xp = 200
	_check(sim.learn("neck_lurch").is_empty(),"A zombie can learn Neck Lurch")
	game.refresh()
	weapons = _classic("ClassicAttackWeapon") as OptionButton
	_check(not weapons.is_item_disabled(1),"Learning Neck Lurch enables Bite in Classic")
	_choose(weapons,-2)
	_ready_action()
	_press("ClassicAttackButton")
	_check(p.last_action == "bite","Classic dispatches a Bite rather than a claw attack")

	p.zombie_skills.append("scent_death")
	game.refresh()
	_ready_action()
	_press("ClassicAction_smell")
	_check(game.modal.is_empty() and _classic("ScentDeathGrid").get_child_count() == 121,
		"Classic shows Scent Death as an eleven-square-wide inline grid")
	await _capture_report("classic-scent-death.png")
	_press("ClassicReportClose")
	_check(_classic("ClassicReport") == null,"Closing the inline report returns to the location view")
	_check(str(_classic("ClassicQuit").text) == "Quit","Classic uses the Quit label")
	_press("ClassicQuit")
	_check(game.modal == "quit" and game.overlay.find_children("*","Button",true,false).filter(
		func(button: Button): return button.text in ["Quit to Menu","Quit to Desktop"]).size() == 2,"Quit offers both destinations")
	game.modal = ""
	game.refresh()
	_press("ClassicMenu_4")
	_check(game.modal == "map","The dedicated Classic Map button still opens the city map")
	_switch_style(original_style)
	game.queue_free()
	await process_frame
	print("CLASSIC INTERFACE CHECKS: ",checks," FAILURES: ",failures)
	quit(0 if failures == 0 else 1)

func _switch_style(style: String) -> void:
	settings.config.set_value("graphics","interface_style",style)
	settings.interface_style_changed.emit()

func _classic(control_name: String) -> Node:
	return game.page.get_node("ClassicInterface").find_child(control_name,true,false)

func _press(control_name: String) -> void:
	var button := _classic(control_name) as Button
	_check(button != null and not button.disabled,control_name+" is available")
	if button != null and not button.disabled: button.pressed.emit()

func _choose(dropdown: OptionButton, value: Variant) -> void:
	for index in range(dropdown.item_count):
		if dropdown.get_item_metadata(index) != value: continue
		dropdown.select(index)
		dropdown.item_selected.emit(index)
		return
	_check(false,dropdown.name+" has no option for "+str(value))

func _click(position: Vector2, double_click: bool = false) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.pressed = pressed
		event.double_click = double_click and pressed
		root.push_input(event,true)

func _add_item(kind: String) -> Dictionary:
	sim.give_item(p,kind)
	return p.inventory.back()

func _carried(item: Dictionary) -> bool:
	return not sim.item_by_uid(p,item.uid).is_empty()

func _ready_action() -> void:
	p.busy_until = sim.now()
	game._update_action_controls()

func _capture_report(filename: String) -> void:
	var output := OS.get_environment("MALTON_PLAYTEST_OUTPUT")
	if output.is_empty() or DisplayServer.get_name() == "headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(output.path_join(filename)) == OK,"Captured "+filename)

func _use_item(item: Dictionary) -> void:
	_ready_action()
	_press("ClassicItem_%d" % item.uid)
	_press("ClassicUseItem")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("FAIL: "+message)
