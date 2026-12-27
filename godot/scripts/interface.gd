extends Control

var start_tutorial := false
var tutorial_step := 0
var tutorial_opening := true
var tutorial_appendix := false
var appendix_side := "human"
var initial_world_mode: String = "malton"
var map_origin: Vector2i = Vector2i(-1,-1)
var city_overview: bool = false
var new_world_mode: String = "malton"
var new_world_config: Dictionary = {}
var new_seed: int = Sim.DEFAULT_SEED
var new_occupation: String = "Private"
var new_difficulty: String = "medium"
var new_game_error: String = ""

const Sim = preload("res://scripts/simulation.gd")
const Feed = preload("res://scripts/event_feed.gd")
const C = preload("res://scripts/catalog.gd")
const MapArtwork = preload("res://scripts/minimap_art.gd")
const MapCanvas = preload("res://scripts/minimap_canvas.gd")
const GameMusic = preload("res://scripts/game_music.gd")
const DamageOverlay = preload("res://scripts/damage_overlay.gd")
const GameSounds = preload("res://scripts/game_sounds.gd")
const SaveSlots = preload("res://scripts/save_slots.gd")
const SettingsMenu = preload("res://scripts/settings_menu.gd")
const PlayerSettings = preload("res://scripts/player_settings.gd")
const PerformanceMonitor = preload("res://scripts/PerformanceMonitor.gd")
const Counters = preload("res://scripts/performance_counters.gd")
const SleepSimulation = preload("res://scripts/sleep_simulation.gd")
const REST_BUDGET_USEC: int = 4_000
const SLEEP_BUDGET_USEC: int = 8_000
var slot_chooser: Control
var minimap_artwork := MapArtwork.new()
var location_architecture := preload("res://scripts/location_architecture.gd").new()
const ENVIRONMENT_RECT = Rect2(402,161,1016,572)
const LOCAL_MAP_FRAME = Rect2(20,88,358,358)
const LOCAL_MAP_ORIGIN = Vector2(40,108)
const LOCAL_MAP_TILE_SIZE = 106
const CLASSIC_MAP_FRAME = Rect2(20,100,484,474)
const CLASSIC_MAP_INSET = Vector2(10,10)
const CLASSIC_MAP_TILE_SIZE = 150
const CLASSIC_MAP_PITCH = 154
const INTERIOR_ZOOM = 1.1
const HUMAN_IDLE_FRAMES = [0,5,7,5]
const NPC_EXIT_SPEED = 260.0
const INVENTORY_PAGE_SIZE = 10
const CLASSIC_UNARMED = -1
const CLASSIC_BITE = -2
const CLASSIC_BARRICADES = -2
const CLASSIC_ZOMBIE = -3
var inventory_page: int = 0
var foot_bounds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/tables/actor_frame_bounds.json"))
const INK = Color("101b18")
const PANEL = Color("1c2b25")
const CREAM = Color("ece4ca")
const MUTED = Color("a8b6a5")
const GOLD = Color("d8b76b")
const RED = Color("df8d77")
const GREEN = Color("a9c69a")
const CLASSIC_BACKGROUND = Color("223322")
const CLASSIC_PANEL = Color("556655")
const CLASSIC_INSET = Color("667766")
const CLASSIC_BORDER = Color("465645")
const CLASSIC_INK = Color("edf2e7")
const CLASSIC_MUTED = Color("dce6d7")
const CLASSIC_PAPER = Color("f0f0e9")
const CLASSIC_ACCENT = Color("eed68e")
const CLASSIC_CONTROL_INK = Color("9c2d34")
const MAP_SURVIVOR_CHIP = Color("263a2d")
const MAP_ZOMBIE_CHIP = Color("4c272c")
const MAP_SURVIVOR_TEXT = Color("f2f8eb")
const MAP_ZOMBIE_TEXT = Color("ffe7df")
const CLASSIC_BLOCK_RUINED = Color("585858")
const CLASSIC_BLOCK_INTACT = Color("dedede")
const CLASSIC_BLOCK_POWERED = Color("fff0a8")

var sim: Sim
var threaded_sleep_enabled: bool = OS.get_processor_count() > 1
var threaded_rest_enabled: bool = OS.get_processor_count() > 1
var rest_snapshots_enabled: bool = true
var _recovery_view: Sim
var _sleep_sim := SleepSimulation.new()
var _sleep_progress: Dictionary = {}
var _main_counters: Counters
var _recovery_handoff_usec: int
var simulation_backlog: float = 0.0
var save_path: String = Sim.SAVE_PATH
var last_save_slot: String = ""
var quicksave_notice: Label
var quicksave_notice_remaining := 0.0
var page: Control
var overlay: Control
var selected_actor: int = -1
var selected_item: int = -1
var classic_selected_item: int = -1
var classic_attack_target: int = -1
var classic_attack_weapon: int = CLASSIC_UNARMED
var classic_item_target_id: int = -1
var classic_action_targets: Dictionary = {}
var classic_drafts: Dictionary = {}
var classic_report: String = ""
var classic_look_direction: String = "north"
var classic_drop_uid: int = -1
var classic_mall_store: String = ""
var paused: bool = false
var modal: String = ""
var dna_report: Dictionary = {}
var profile_actor_id: int = -1
var resting: bool:
 get: return _sleep_sim.is_started() or sim.resting
var rest_target: int:
 get: return int(_sleep_progress.target) if _sleep_sim.is_started() else sim.rest_target
var feed := Feed.new()
var log_view: RichTextLabel
var log_filter: String = "All"
var history_filter: String = "All"
var refresh_timer: float = 0.0
var action_controls: Array[Dictionary] = []
var classic_action_controls: Array[Dictionary] = []
var timing_label: Label
var clock_label: Label
var condition_label: Label
var health_label: Label
var energy_label: Label
var energy_bar: Panel
var notice_label: Label
var pause_button: Button
var rest_button: Button
var sleep_button: Button
var pause_banner: Panel
var local_map: MapCanvas
var minimap_caption: Label
var location_subtitle: Label
var location_description_label: RichTextLabel
var location_description_plain: String = ""
var dashboard_layout: Array = []
var dashboard_inventory: Array = []
var dashboard_inventory_controls: Array = []
var dashboard_actions: Array = []
var dashboard_people: Array = []
var inventory_nodes: Array[Node] = []
var action_nodes: Array[Node] = []
var perception_nodes: Array[Node] = []
var sleep_panels: Array[Node] = []
var hidden_during_sleep: Array[CanvasItem] = []
var dashboard_sleeping: bool
var notice: String = "Welcome to Dulston. Explore, find supplies, and keep your neighbours alive."
var textures: Dictionary = {}
var actor_buttons: Array[Dictionary] = []
var departing_actors: Array[Dictionary] = []
var actor_visuals: Dictionary = {}
var actor_tooltip: PanelContainer
var actor_tooltip_label: Label
var retained_hover_button: Button
var animation_time: float = 0.0
var damage_overlay: Control
var game_sounds: Node
var scene_transition: Dictionary = {}
var context_open: bool = false
var mall_store: String = "drugstore"
var message_command: String = "say"
var message_target: int = -1
var message_data: Dictionary = {}
var actions_bottom: float = 971.0
var player_portrait: TextureRect
var lurch_rng := RandomNumberGenerator.new()
var lurch_segments: Array = [{"until":0.55,"frame":0}]
var default_ui_theme: Theme
var classic_ui_theme: Theme
@onready var game_music := get_node_or_null("GameMusic") as GameMusic

func _ready() -> void:
 lurch_rng.randomize()
 var ui_theme := Theme.new()
 ui_theme.default_font = load("res://assets/fonts/PixelifySans.ttf")
 ui_theme.default_font_size = 19
 var italic := FontVariation.new()
 italic.base_font = ui_theme.default_font
 italic.variation_transform = Transform2D(Vector2.RIGHT,Vector2(-0.22,1),Vector2.ZERO)
 ui_theme.set_font("italics_font","RichTextLabel",italic)
 theme = ui_theme
 default_ui_theme = ui_theme
 classic_ui_theme = _make_classic_ui_theme()
 if sim == null:
  sim = Sim.new()
  var why := sim.start(Sim.DEFAULT_SEED,"Volunteer",{"mode":initial_world_mode})
  if not why.is_empty():
   sim.start()
   notice = why
  else: notice = "Welcome to %s. Find allies and secure a shelter." % sim.world_title
 var effects_layer = CanvasLayer.new()
 effects_layer.layer = 20
 add_child(effects_layer)
 quicksave_notice = label(effects_layer,"",Rect2(28,20,650,42),24,GOLD)
 quicksave_notice.name = "QuicksaveNotice"
 quicksave_notice.visible = false
 damage_overlay = DamageOverlay.new()
 damage_overlay.name = "DamageOverlay"
 effects_layer.add_child(damage_overlay)
 game_sounds = GameSounds.new()
 add_child(game_sounds)
 _connect_simulation_signals()
 var player_settings := get_node_or_null("/root/PlayerSettings") as PlayerSettings
 if player_settings != null and not player_settings.interface_style_changed.is_connected(_on_interface_style_changed):
  player_settings.interface_style_changed.connect(_on_interface_style_changed)
 _reset_session_view()
 if start_tutorial: modal = "tutorial"
 refresh()
 if OS.is_debug_build():
  var performance_monitor: PerformanceMonitor = PerformanceMonitor.new()
  performance_monitor.interactive_sim = sim
  performance_monitor.interactive_progress = recovery_progress
  performance_monitor.interactive_access = _join_sleep_thread
  add_child(performance_monitor)

func _exit_tree() -> void:
 _join_sleep_thread(false)

func _connect_simulation_signals() -> void:
 # These handlers touch scene nodes and are connected only on main ownership.
 sim.player_damaged.connect(damage_overlay.add_damage)
 sim.sound_requested.connect(game_sounds.play_effect)
 sim.rest_finished.connect(_clear_simulation_backlog)

func _frame_counters() -> Counters:
 return _main_counters if _sleep_sim.is_started() else sim.performance_counters

func _process(delta: float) -> void:
 if quicksave_notice_remaining > 0.0:
  quicksave_notice_remaining -= delta
  if quicksave_notice_remaining <= 0.0: quicksave_notice.visible = false
 var counters := _frame_counters()
 var started: int = Time.get_ticks_usec() if counters != null else 0
 var elapsed: float = delta
 if _sleep_sim.is_started() and ((not _sleep_progress.sleeping and not rest_snapshots_enabled) or not _sleep_sim.is_alive()):
  _join_sleep_thread()
  _recovery_handoff_usec = _sleep_sim.paused_at_usec if resting else 0
  elapsed = 0.0
  if not resting:
   if counters != null: counters.gameplay_usec += Time.get_ticks_usec()-started
   return
 _animate_scene(delta)
 if not (paused or context_open or not modal.is_empty() or is_instance_valid(slot_chooser)):
  _advance_session(delta, elapsed)
 else:
  _recovery_handoff_usec = 0
 if counters != null:
  counters.gameplay_usec += Time.get_ticks_usec()-started

func _animate_scene(delta: float) -> void:
 if _sleep_sim.is_started():
  if not _sleep_progress.sleeping and rest_snapshots_enabled and _recovery_view != null:
   var owner := sim
   sim = _recovery_view
   _animate_world(delta)
   sim = owner
   return
  animation_time += delta
  if is_instance_valid(player_portrait):
   player_portrait.texture.region = portrait_region(_sleep_progress, _sleep_progress.max_hp)
  return
 _animate_world(delta)

func _animate_world(delta: float) -> void:
 _update_actor_tooltip()
 animation_time += delta
 _animate_scene_transition()
 if is_instance_valid(overlay) and modal == "map":
  for marker in overlay.find_children("GPS*","Panel",true,false):
   marker.visible = fmod(animation_time,1.0) < 0.5
 if not sim.sleeping:
  for entry in actor_buttons:
   if is_instance_valid(entry.node):
    position_actor_sprite(entry)
 for entry in departing_actors.duplicate():
  var target = entry.target
  if not is_instance_valid(target):
   departing_actors.erase(entry)
   continue
  var elapsed = animation_time-float(entry.since)
  var progress = elapsed/float(entry.duration)
  if progress >= 1.0:
   target.queue_free()
   departing_actors.erase(entry)
  elif entry.body:
   target.visible = int(progress*6)%2 == 0
  else:
   target.visible = true
   target.position = entry.from.lerp(entry.to,clampf(progress,0.0,1.0))
   animate_departing_actor(entry,elapsed)
 if is_instance_valid(player_portrait):
  player_portrait.texture.region = portrait_region(sim.player())

func _advance_session(delta: float, elapsed_seconds: float = -1.0) -> void:
 var clock_elapsed: float = delta if elapsed_seconds < 0.0 else elapsed_seconds
 if _sleep_sim.is_started():
  if _sleep_progress.sleeping or rest_snapshots_enabled:
   _update_threaded_sleep(delta)
   return
  _join_sleep_thread()
  _recovery_handoff_usec = _sleep_sim.paused_at_usec if resting else 0
  clock_elapsed = 0.0
 var was_resting := resting
 var was_down: bool = sim.player().down
 simulation_backlog += clock_elapsed
 var elapsed := minf(simulation_backlog,0.25)
 simulation_backlog -= elapsed
 var threaded: bool = threaded_sleep_enabled if sim.sleeping else threaded_rest_enabled
 if sim.resting and threaded:
  if not sim.sleeping: _update_session_view(delta, was_resting, was_down)
  if _start_sleep_thread(elapsed): return
 var budget_usec: int = _recovery_budget_usec() if was_resting else 0
 if budget_usec > 0:
  var deferred: float = sim.elapse_budgeted(elapsed,budget_usec)
  if resting: simulation_backlog += deferred
 else:
  sim.elapse(elapsed)
 _update_session_view(delta, was_resting, was_down)

func _update_session_view(delta: float, was_resting: bool, was_down: bool) -> void:
 var recovery_ended: bool = was_resting and not resting
 if recovery_ended: notice = sim.last_rest_notice
 var feed_changed := feed.ingest(sim.messages)
 if feed.update(delta): feed_changed = true
 if feed_changed: _update_log()
 refresh_timer += delta
 if recovery_ended or was_down != sim.player().down:
  refresh_timer = 0.0
  _refresh_dashboard()
 elif refresh_timer >= 0.25 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
  refresh_timer = 0.0
  var counters := sim.performance_counters
  var started: int = Time.get_ticks_usec() if counters != null else 0
  _refresh_dashboard()
  if counters != null:
   counters.periodic_refreshes += 1
   counters.periodic_refresh_usec += Time.get_ticks_usec()-started
 _update_action_controls()
 if is_instance_valid(timing_label): timing_label.text = _timing_text()

func recovery_progress() -> Dictionary:
 if _sleep_sim.is_started(): return _sleep_progress
 return SleepSimulation.progress(sim)

func _start_sleep_thread(elapsed: float) -> bool:
 _sleep_sim.rest_snapshots_enabled = rest_snapshots_enabled
 if not sim.sleeping and rest_snapshots_enabled and _recovery_view == null:
  _create_recovery_view()
 _sleep_progress = SleepSimulation.progress(sim)
 _main_counters = sim.performance_counters
 if _main_counters != null: sim.performance_counters = Counters.new()
 sim.player_damaged.disconnect(damage_overlay.add_damage)
 sim.sound_requested.disconnect(game_sounds.play_effect)
 sim.rest_finished.disconnect(_clear_simulation_backlog)
 sim.player_damaged.connect(_sleep_sim.record_damage)
 sim.sound_requested.connect(_sleep_sim.record_sound)
 if _recovery_handoff_usec > 0:
  elapsed += (Time.get_ticks_usec() - _recovery_handoff_usec) / 1_000_000.0
  _recovery_handoff_usec = 0
 if _sleep_sim.start(sim, elapsed + simulation_backlog) != OK:
  _restore_simulation_signals()
  threaded_sleep_enabled = false
  threaded_rest_enabled = false
  return false
 _clear_simulation_backlog()
 return true

func _restore_simulation_signals() -> void:
 sim.player_damaged.disconnect(_sleep_sim.record_damage)
 sim.sound_requested.disconnect(_sleep_sim.record_sound)
 sim.performance_counters = _main_counters
 _main_counters = null
 _sleep_progress = {}
 if is_instance_valid(local_map): local_map.sim = sim
 _recovery_view = null
 _connect_simulation_signals()

func _receive_sleep_update(update_ui: bool = true) -> void:
 var update := _sleep_sim.take_update(_main_counters)
 if update.is_empty() or not update_ui: return
 _sleep_progress = update
 feed.ingest(update.messages)
 for effect in update.effects:
  if effect is String: game_sounds.play_effect(effect)
  else: damage_overlay.add_damage(effect[0],effect[1])
 if update.has("view") and _recovery_view != null: _apply_recovery_view(update.view)

func _create_recovery_view() -> void:
 _recovery_view = Sim.new()
 for property: String in ["width", "height", "world_mode", "world_title", "world_seed", "world_config",
  "complex_bounds", "geography_source", "rest_target", "minute", "clock_step", "clock_fraction"]:
  _recovery_view.set(property, sim.get(property))
 _recovery_view.visited_neighbourhoods = sim.visited_neighbourhoods.duplicate()
 _recovery_view.blocks = sim.blocks.duplicate(true)
 _recovery_view.actors = sim.actors.duplicate(true)
 _recovery_view.messages = []
 _recovery_view.resting = true
 _recovery_view.reindex_spatial()
 if is_instance_valid(local_map): local_map.sim = _recovery_view

func _apply_recovery_view(view: Dictionary) -> void:
 for id: int in view.blocks: _recovery_view.blocks[id] = view.blocks[id]
 for id: int in view.actors: _recovery_view.actors[id] = view.actors[id]
 for property: String in ["minute", "clock_step", "clock_fraction", "resting", "rest_target"]:
  _recovery_view.set(property, view[property])
 _recovery_view.last_rest_notice = view.notice
 _recovery_view.reindex_spatial()
 var p: Dictionary = _recovery_view.player()
 if _dashboard_layout(p, _recovery_view.current_block(p)) != dashboard_layout:
  # A changed player form/location needs a structural rebuild under ownership.
  _join_sleep_thread()
  _refresh_dashboard()
  return
 var owner := sim
 sim = _recovery_view
 _refresh_dashboard()
 sim = owner

func _join_sleep_thread(update_ui: bool = true) -> void:
 if not _sleep_sim.is_started(): return
 var remaining := _sleep_sim.join()
 _receive_sleep_update(update_ui)
 _restore_simulation_signals()
 if sim.resting:
  simulation_backlog = remaining
 else:
  _clear_simulation_backlog()
  refresh_timer = 0.0
  notice = sim.last_rest_notice
  if update_ui: _show_recovery_state()

func _update_threaded_sleep(delta: float) -> void:
 if not _sleep_sim.is_alive():
  _join_sleep_thread()
  return
 _receive_sleep_update()
 if not _sleep_sim.is_started(): return
 var feed_changed: bool = feed.update(delta)
 if not _sleep_progress.sleeping and (feed_changed or _recovery_view != null):
  var owner := sim
  if _recovery_view != null: sim = _recovery_view
  _update_log()
  sim = owner
 refresh_timer += delta
 if refresh_timer >= 0.25 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
  var started: int = Time.get_ticks_usec() if _main_counters != null else 0
  refresh_timer = 0.0
  clock_label.text = _sleep_progress.time_text
  _update_vitals(_sleep_progress, _sleep_progress.max_hp, _sleep_progress.sleeping)
  _update_classic_sleep_progress(_sleep_progress)
  if _main_counters != null:
   _main_counters.periodic_refreshes += 1
   _main_counters.periodic_refresh_usec += Time.get_ticks_usec()-started
 timing_label.text = _sleep_timing_text(_sleep_progress.ap) if _sleep_progress.sleeping else "REST  ·  %d / %d AP" % [_sleep_progress.ap, _sleep_progress.target]

func _update_action_controls() -> void:
 if sim.sleeping: return
 var p: Dictionary = sim.player()
 var classic: bool = _uses_classic_interface()
 var controls: Array[Dictionary] = classic_action_controls if classic else action_controls
 for entry in controls:
  if is_instance_valid(entry.node): _update_action_control(p,entry)
 if classic:
  var timing := page.get_node_or_null("ClassicInterface/ClassicTiming") as Label
  if timing != null: timing.text = _classic_timing_text()

func _update_action_control(p: Dictionary, entry: Dictionary) -> void:
 var why := sim.action_feedback(p,entry.command,entry.target,entry.data)
 entry.node.disabled = paused or resting or not why.is_empty()
 entry.node.tooltip_text = why if not why.is_empty() else entry.tip

func _recovery_budget_usec() -> int:
 return SLEEP_BUDGET_USEC if sim.sleeping else REST_BUDGET_USEC

func _clear_simulation_backlog() -> void:
 simulation_backlog = 0.0
 _recovery_handoff_usec = 0

func _unhandled_key_input(event: InputEvent) -> void:
 if not event is InputEventKey or not event.pressed or event.echo: return
 if event.keycode == KEY_F11:
  get_node("/root/PlayerSettings").toggle_fullscreen()
  get_viewport().set_input_as_handled()
  return
 if context_open or is_instance_valid(slot_chooser): return
 if event.keycode == KEY_F5:
  _quicksave()
  get_viewport().set_input_as_handled()
  return
 if event.keycode == KEY_ESCAPE:
  if not modal.is_empty(): modal = ""
  elif resting:
   _cancel_recovery()
   get_viewport().set_input_as_handled()
   return
  else: modal = "settings"
  get_viewport().set_input_as_handled()
  refresh()
  return
 if event.keycode == KEY_SPACE and modal.is_empty():
  paused = not paused
  get_viewport().set_input_as_handled()
  refresh()
  return
 if paused or resting or not modal.is_empty(): return
 var moves = {KEY_W:Vector2i(0,-1), KEY_UP:Vector2i(0,-1), KEY_S:Vector2i(0,1), KEY_DOWN:Vector2i(0,1), KEY_A:Vector2i(-1,0), KEY_LEFT:Vector2i(-1,0), KEY_D:Vector2i(1,0), KEY_RIGHT:Vector2i(1,0), KEY_Q:Vector2i(-1,-1), KEY_E:Vector2i(1,-1), KEY_Z:Vector2i(-1,1), KEY_C:Vector2i(1,1)}
 if moves.has(event.keycode):
  var direction = moves[event.keycode]
  dispatch("move", -1, {"dx":direction.x, "dy":direction.y})
 elif event.keycode == KEY_R: begin_rest(10)
 elif event.keycode == KEY_M: open_city_map()

func tex(path: String) -> Texture2D:
 if not textures.has(path):
  textures[path] = load("res://assets/"+path) if ResourceLoader.exists("res://assets/"+path) else null
 return textures[path]

func rect(parent: Node, bounds: Rect2, color: Color, border: Color = Color.TRANSPARENT) -> Panel:
 var panel = Panel.new()
 panel.position = bounds.position
 panel.size = bounds.size
 var style = StyleBoxFlat.new()
 style.bg_color = color
 style.border_color = border
 style.set_border_width_all(1)
 panel.add_theme_stylebox_override("panel", style)
 panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
 parent.add_child(panel)
 return panel

func label(parent: Node, text: String, bounds: Rect2, font_size: int = 20, color: Color = CREAM) -> Label:
 var node = Label.new()
 node.position = bounds.position
 node.size = bounds.size
 node.text = text
 node.add_theme_font_size_override("font_size", font_size)
 node.add_theme_color_override("font_color", color)
 node.mouse_filter = Control.MOUSE_FILTER_IGNORE
 node.clip_text = true
 parent.add_child(node)
 return node

func map_name_label(parent: Node, text: String, bounds: Rect2, max_font_size: int) -> Label:
 var node = label(parent,"",bounds,max_font_size)
 node.name = "MapName"
 node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 var font = node.get_theme_font("font")
 for font_size in range(max_font_size,0,-1):
  var lines: Array[String] = []
  var line = ""
  var fits = true
  for word in text.split(" ",false):
   if font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > bounds.size.x:
    fits = false
    break
   var candidate = word if line.is_empty() else line + " " + word
   if font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > bounds.size.x:
    lines.append(line)
    line = word
   else: line = candidate
  if not line.is_empty(): lines.append(line)
  if fits and lines.size()*font.get_height(font_size) <= bounds.size.y:
   node.add_theme_font_size_override("font_size",font_size)
   node.text = "\n".join(lines)
   break
 return node

func picture(parent: Node, texture: Texture2D, bounds: Rect2) -> TextureRect:
 var node = TextureRect.new()
 node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 node.stretch_mode = TextureRect.STRETCH_SCALE
 node.texture = texture
 node.position = bounds.position
 node.size = bounds.size
 node.mouse_filter = Control.MOUSE_FILTER_IGNORE
 parent.add_child(node)
 return node

func button(parent: Node, text: String, bounds: Rect2, callback: Callable, accent: bool = false, hover_key: String = "") -> Button:
 var key = hover_key if not hover_key.is_empty() else "%s/%s/%s" % [bounds.position,bounds.size,text]
 var node: Button
 if is_instance_valid(retained_hover_button) and retained_hover_button.get_parent() == parent and retained_hover_button.get_meta("hover_key","") == key:
  node = retained_hover_button
  retained_hover_button = null
  for connection in node.pressed.get_connections(): node.pressed.disconnect(connection.callable)
  for connection in node.gui_input.get_connections(): node.gui_input.disconnect(connection.callable)
  for child in node.get_children():
   node.remove_child(child)
   child.queue_free()
  parent.move_child(node,parent.get_child_count()-1)
 else:
  node = Button.new()
  parent.add_child(node)
 node.set_meta("hover_key",key)
 node.text = text
 node.position = bounds.position
 node.size = bounds.size
 node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
 node.focus_mode = Control.FOCUS_NONE
 var style = StyleBoxFlat.new()
 style.bg_color = Color("3b4c38") if accent else Color("283a30")
 style.border_color = GOLD if accent else Color("51614b")
 style.set_border_width_all(1)
 node.add_theme_stylebox_override("normal", style)
 var hover = style.duplicate()
 hover.bg_color = Color("4b5c3d")
 hover.border_color = GOLD
 node.add_theme_stylebox_override("hover", hover)
 var pressed = style.duplicate()
 pressed.bg_color = INK
 node.add_theme_stylebox_override("pressed", pressed)
 var disabled = style.duplicate()
 disabled.bg_color = Color("202922")
 disabled.border_color = Color("354038")
 node.add_theme_stylebox_override("disabled", disabled)
 node.add_theme_color_override("font_color", CREAM)
 node.add_theme_color_override("font_disabled_color", Color("778074"))
 node.add_theme_font_size_override("font_size", 18)
 node.pressed.connect(callback)
 return node

func refresh() -> void:
 _join_sleep_thread()
 var p: Dictionary = sim.player()
 var b: Dictionary = sim.current_block(p)
 var classic: bool = _uses_classic_interface()
 if not classic: classic_action_controls.clear()
 var page_theme := classic_ui_theme if classic else default_ui_theme
 if sim.sleeping and not sleep_panels.is_empty() and page.theme == page_theme and _dashboard_layout(p,b) == dashboard_layout:
  _refresh_dashboard()
  _update_dashboard_overlays()
  return
 if sim.player().down or sim.sleeping or not modal.is_empty(): _clear_scene_transition()
 if not is_instance_valid(page):
  page = Control.new()
  page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
  add_child(page)
  move_child(page,0)
 page.theme = page_theme
 var hovered = get_viewport().gui_get_hovered_control()
 var hover_parent = hovered.get_parent() if is_instance_valid(hovered) else null
 var on_dashboard = hover_parent == page or (is_instance_valid(hover_parent) and hover_parent.name == "CityMinimap" and hover_parent.get_parent() == page)
 retained_hover_button = hovered if hovered is Button and on_dashboard and modal.is_empty() and not sim.player().down and not sim.sleeping else null
 for child in page.get_children():
  if child.name == "ClassicInterface" and classic: continue
  # Hover and tooltip timing belong to the actor controls across refreshes.
  if child.name == "SceneActors" and not p.down and not sim.sleeping:
   child.visible = not classic
   continue
  if child == retained_hover_button: continue
  if is_instance_valid(retained_hover_button) and child == retained_hover_button.get_parent(): continue
  page.remove_child(child)
  child.queue_free()
 sleep_panels.clear()
 hidden_during_sleep.clear()
 dashboard_sleeping = sim.sleeping
 pause_banner = null
 actor_buttons.clear()
 action_controls.clear()
 if p.down: selected_actor = -1
 if selected_actor >= sim.actors.size() or (selected_actor >= 0 and not sim.nearby(p, sim.actors[selected_actor])): selected_actor = -1
 if sim.item_by_uid(p, selected_item).is_empty(): selected_item = -1
 dashboard_layout = _dashboard_layout(p,b)
 dashboard_inventory = p.inventory.duplicate(true) if not p.down and not sim.sleeping else []
 dashboard_actions = _action_options(selected_actor)
 dashboard_people.clear()
 _header()
 perception_nodes = _build_dashboard_section(_local_map)
 _status()
 _rest_controls()
 inventory_nodes = _build_dashboard_section(_inventory)
 dashboard_inventory_controls = _inventory_controls(p)
 perception_nodes.append_array(_build_dashboard_section(_location.bind(b)))
 _update_people(p,true)
 action_nodes = _build_dashboard_section(_actions.bind(dashboard_actions))
 perception_nodes.append_array(_build_dashboard_section(_log))
 if is_instance_valid(retained_hover_button):
  retained_hover_button.get_parent().remove_child(retained_hover_button)
  retained_hover_button.queue_free()
  retained_hover_button = null
 rect(page, Rect2(20, 1044, 1880, 28), INK)
 notice_label = label(page,_notice_text(p),Rect2(28,1045,1860,26),18,GOLD)
 _update_dashboard_overlays()
 if is_instance_valid(log_view): log_view.visible = modal.is_empty() and not p.down and not sim.sleeping
 _update_actor_tooltip()
 _render_classic_interface()

func _dashboard_layout(p: Dictionary, b: Dictionary) -> Array:
 return [p.x,p.y,p.inside,p.human,p.down,p.job,p.get("sex",""),sim.display_name(p),b.type,b.name,
  sim.has_skill(p,"necro_employment"),sim.has_skill(p,"shopping")]

func _update_dashboard_overlays() -> void:
 if is_instance_valid(pause_banner):
  pause_banner.visible = paused
 elif paused:
  pause_banner = rect(page,Rect2(400,85,1020,52),Color("2c3526"),GOLD)
  label(pause_banner,"PAUSED  /  Press Space or Resume to continue",Rect2(20,5,980,40),25,GOLD)
 if is_instance_valid(overlay) and overlay.get_parent() == page:
  page.remove_child(overlay)
  overlay.queue_free()
 overlay = null
 if not modal.is_empty(): _modal()

func _on_interface_style_changed() -> void:
 _clear_scene_transition()
 refresh()

func _uses_classic_interface() -> bool:
 var settings := get_node_or_null("/root/PlayerSettings") as PlayerSettings
 return settings != null and settings.interface_style() == "urban_dead"

func _make_classic_ui_theme() -> Theme:
 var classic_font := SystemFont.new()
 classic_font.font_names = PackedStringArray(["Trebuchet MS", "Verdana"])
 var classic_theme := Theme.new()
 classic_theme.default_font = classic_font
 classic_theme.default_font_size = 19
 var italic := FontVariation.new()
 italic.base_font = classic_font
 italic.variation_transform = Transform2D(Vector2.RIGHT,Vector2(-0.22,1),Vector2.ZERO)
 classic_theme.set_font("italics_font","RichTextLabel",italic)
 return classic_theme

func _render_classic_interface() -> void:
 if not _uses_classic_interface(): return
 if is_instance_valid(log_view): log_view.hide()
 if is_instance_valid(actor_tooltip): actor_tooltip.hide()
 var previous := page.get_node_or_null("ClassicInterface") as Control
 if previous != null: previous.visible = modal.is_empty()
 for child in page.get_children():
  if child != previous and child != overlay and child is CanvasItem: child.hide()
 var p: Dictionary = sim.player()
 var b: Dictionary = sim.current_block(p)
 if classic_selected_item >= 0 and sim.item_by_uid(p,classic_selected_item).is_empty():
  classic_selected_item = -1
  classic_item_target_id = -1
 var inventory_signature: Array = p.inventory.map(func(item: Dictionary): return [item.uid,item.kind,item.ammo])
 var people_signature: Array = []
 for map_dy in range(-1,2):
  for map_dx in range(-1,2):
   var map_x: int = p.x+map_dx
   var map_y: int = p.y+map_dy
   if map_x not in range(sim.width) or map_y not in range(sim.height): continue
   var map_block: Dictionary = sim.block_at(map_x,map_y)
   var occupants: Array = sim.occupants(map_block).filter(func(actor: Dictionary): return actor.id != 0)
   people_signature.append([map_block.id,map_block.type,map_block.name,map_block.ruin,map_block.revive_point,sim.powered(map_block),occupants.map(func(actor: Dictionary):
    return [actor.id,actor.human,actor.down,actor.inside,actor.first,actor.last,actor.tagged_until > sim.minute,sim.hostile_survivor(actor)])])
 var current_actions: Array = _action_options(-1).filter(func(option: Array):
  return option[0] not in ["attack","bite","break","heal","revive","dump","give","request","feed","drag","reload","view_map","extract","phone","lookout"])
 var targeted_actions: Dictionary = _classic_targeted_actions(p)
 if p.down or sim.sleeping: classic_report = ""
 var view_state: Array = [sim.sleeping,paused,resting,p.down,p.human,p.x,p.y,p.inside]
 var signature: Array = [view_state,p.human_skills.duplicate(),p.zombie_skills.duplicate(),p.equipped,
  p.grasped_by,classic_selected_item,classic_attack_target,classic_attack_weapon,classic_item_target_id,
  classic_action_targets.duplicate(),classic_report,b.type,b.barricade,inventory_signature,people_signature,current_actions,targeted_actions]
 if previous != null:
  var previous_signature: Array = previous.get_meta("classic_signature")
  if previous_signature == signature or (previous_signature[0] == view_state and _classic_dropdown_open(previous)):
   _update_classic_interface(previous)
   return
 var scroll_positions := {}
 var activity_offset: float = -1
 if previous != null:
  for scroll_name in ["ClassicActionsScroll","ClassicInventoryScroll"]:
   var scroll := previous.get_node_or_null(scroll_name) as ScrollContainer
   if scroll != null: scroll_positions[scroll_name] = scroll.scroll_vertical
  var previous_events := previous.get_node_or_null("ClassicEvents") as RichTextLabel
  if previous_events != null:
   var bar := previous_events.get_v_scroll_bar()
   if bar.value < bar.max_value-bar.page-3: activity_offset = bar.value
  page.remove_child(previous)
  previous.queue_free()
 classic_action_controls.clear()

 var layer := Control.new()
 layer.name = "ClassicInterface"
 layer.set_meta("classic_signature",signature)
 layer.z_index = 1500
 layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 layer.mouse_filter = Control.MOUSE_FILTER_STOP
 layer.visible = modal.is_empty()
 page.add_child(layer)
 var left_x := CLASSIC_MAP_FRAME.position.x
 var left_width := CLASSIC_MAP_FRAME.size.x
 var right_x := 530.0
 var right_width := 1368.0
 var in_dark: bool = p.down or sim.sleeping
 var report_height := 158.0 if not classic_report.is_empty() else 0.0
 var inventory_offset := 104.0 if report_height > 0 else 0.0
 var activity_y := 317.0+report_height
 var activity_height := 97.0 if report_height > 0 else 123.0
 var actions_y := activity_y+activity_height+38.0
 var use_y := 815.0+inventory_offset
 var drop_y := 894.0+inventory_offset
 rect(layer,Rect2(0,0,1920,1080),CLASSIC_BACKGROUND)
 label(layer,"MALTON  /  FIELD REPORT",Rect2(left_x+4,6,590,36),28,CLASSIC_INK)
 var clock := label(layer,"%s  ·  %s" % [sim.time_text(),sim.world_title],Rect2(left_x+8,41,left_width-16,24),15,CLASSIC_MUTED)
 clock.name = "ClassicClock"
 _classic_minimap(layer,p,in_dark)
 rect(layer,Rect2(left_x,584,left_width,78),CLASSIC_INSET,CLASSIC_BORDER)
 var status := label(layer,_classic_status_text(sim.display_name(p),p.hp,sim.max_hp(p),p.xp,p.ap),Rect2(left_x+8,591,left_width-16,47),17,CLASSIC_INK)
 status.name = "ClassicStatus"
 status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 var timing := label(layer,_classic_timing_text(),Rect2(left_x+8,640,left_width-16,18),13,CLASSIC_MUTED)
 timing.name = "ClassicTiming"
 var menu_actions: Array = [
  ["Buy Skills",func(): open_modal("skills")],
  ["Settings",func(): open_modal("settings")],
  [_rest_button_text().replace(" +10 AP [R]", ""),_classic_rest],
  ["Wake" if sim.sleeping else "Sleep",_classic_sleep],
  ["Map",open_city_map],
  ["Save",_save],
  ["Help",func(): open_modal("help")],
  ["Resume" if paused else "Pause",_classic_pause],
  ["Load",_load]
 ]
 for i in range(menu_actions.size()):
  var col: int = i%4
  var row: int = i/4
  var action: Array = menu_actions[i]
  var control := _classic_button(layer,action[0],Rect2(left_x+col*122,670+row*46,118,38),action[1])
  control.name = "ClassicMenu_%d" % i
  control.disabled = sim.sleeping and i not in [1,3,7,8] or paused and i not in [1,4,5,6,7,8]
 var quit_button := _classic_button(layer,"Quit",Rect2(left_x+122,762,240,38),func(): open_modal("quit"))
 quit_button.name = "ClassicQuit"
 var action_notice := label(layer,_notice_text(p),Rect2(left_x,815,left_width,220),16,CLASSIC_MUTED)
 action_notice.name = "ClassicNotice"
 action_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

 rect(layer,Rect2(right_x,76,right_width,877+inventory_offset),CLASSIC_PANEL,CLASSIC_BORDER)
 rect(layer,Rect2(right_x+18,86,right_width-30,218+report_height),CLASSIC_INSET,CLASSIC_BORDER)
 var location := RichTextLabel.new()
 location.name = "ClassicLocationText"
 location.position = Vector2(right_x+28,95)
 location.size = Vector2(right_width-54,108 if report_height > 0 else 199)
 location.bbcode_enabled = true
 location.add_theme_color_override("default_color",CLASSIC_INK)
 location.add_theme_constant_override("line_separation",4)
 location.add_theme_font_size_override("normal_font_size",18)
 location.text = _classic_location_bbcode(p)
 location.meta_clicked.connect(_on_classic_location_meta)
 layer.add_child(location)
 if report_height > 0: _classic_inline_report(layer,Vector2(right_x+28,203))

 rect(layer,Rect2(right_x+8,activity_y,right_width-8,activity_height),Color("516251"),CLASSIC_BORDER)
 label(layer,"RECENT ACTIVITY",Rect2(right_x+18,activity_y+2,260,22),15,CLASSIC_MUTED)
 var history := _classic_button(layer,"History",Rect2(right_x+right_width-110,activity_y+2,98,24),func(): open_modal("history"))
 history.name = "ClassicHistory"
 history.disabled = in_dark
 var filters := OptionButton.new()
 filters.name = "ClassicActivityFilter"
 filters.accessibility_name = "Activity filter"
 filters.position = Vector2(right_x+right_width-298,activity_y+2)
 filters.size = Vector2(178,24)
 for filter: String in ["All","You","Allies","Hostiles"]:
  filters.add_item("All activity" if filter == "All" else filter)
  filters.set_item_metadata(filters.item_count-1,filter)
  if filter == log_filter: filters.select(filters.item_count-1)
 filters.disabled = in_dark
 _classic_style_dropdown(filters)
 layer.add_child(filters)
 var events := RichTextLabel.new()
 events.name = "ClassicEvents"
 events.position = Vector2(right_x+18,activity_y+31)
 events.size = Vector2(right_width-32,activity_height-36)
 events.bbcode_enabled = true
 events.scroll_active = true
 events.scroll_following = true
 events.add_theme_color_override("default_color",CLASSIC_INK)
 events.add_theme_font_size_override("normal_font_size",16)
 events.meta_clicked.connect(_on_feed_meta)
 layer.add_child(events)
 _update_classic_events(events)
 if activity_offset >= 0 and not in_dark:
  events.scroll_following = false
  events.get_v_scroll_bar().set_deferred("value",activity_offset)
 filters.item_selected.connect(func(index: int):
  log_filter = str(filters.get_item_metadata(index))
  _update_classic_events(events))

 label(layer,"POSSIBLE ACTIONS",Rect2(right_x+8,actions_y-28,280,24),16,CLASSIC_INK)
 var actions_scroll := ScrollContainer.new()
 actions_scroll.name = "ClassicActionsScroll"
 actions_scroll.position = Vector2(right_x+8,actions_y)
 actions_scroll.size = Vector2(right_width-20,630+inventory_offset-actions_y)
 actions_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
 actions_scroll.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
 layer.add_child(actions_scroll)
 var actions_flow := HFlowContainer.new()
 actions_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 actions_flow.custom_minimum_size.x = right_width-52
 actions_flow.add_theme_constant_override("h_separation",8)
 actions_flow.add_theme_constant_override("v_separation",7)
 actions_scroll.add_child(actions_flow)
 for option: Array in current_actions:
  var command: String = option[0]
  if command in ["say","broadcast"]:
   _classic_add_message_action(actions_flow,option)
   continue
  if command == "search" and _can_choose_mall_store(p):
   var stores := _mall_store_dropdown(classic_mall_store)
   stores.name = "ClassicMallStore"
   stores.custom_minimum_size = Vector2(194,34)
   stores.disabled = paused or resting
   stores.item_selected.connect(func(index: int): classic_mall_store = str(stores.get_item_metadata(index)))
   _classic_style_dropdown(stores)
   actions_flow.add_child(stores)
  var caption: String = str(option[1])
  if command in ["enter","leave"]: caption += " "+str(b.name)
  elif command == "search": caption = "Search area"
  elif command == "stand": caption += " (%d AP)" % option[4]
  var action_button := _classic_button(actions_flow,caption,Rect2(Vector2.ZERO,Vector2(184,36)),
   _perform_control_action.bind(command,option[2],option[3]))
  action_button.name = "ClassicAction_"+command
  _track_classic_action(action_button,command,option[2],option[3])
 if not in_dark:
  var stack_command: String = "dump" if p.human else "feed"
  var stack_data := {"classic_stack":true}
  if sim.action_feedback(p,stack_command,-1,stack_data,true).is_empty():
   var stack_button := _classic_button(actions_flow,"Dump a body outside" if p.human else "Feed on a corpse",
    Rect2(Vector2.ZERO,Vector2(174,34)),dispatch.bind(stack_command,-1,stack_data))
   stack_button.name = "ClassicAction_DumpBody" if p.human else "ClassicAction_feed"
   _track_classic_action(stack_button,stack_command,-1,stack_data)
 for command: String in targeted_actions:
  _classic_add_targeted_action(actions_flow,command,targeted_actions[command])
 if not in_dark:
  _classic_add_attack_controls(actions_flow,p,right_width-52)
 if actions_flow.get_child_count() == 0 and not in_dark:
  label(actions_flow,"No actions here. Try a nearby block.",Rect2(0,0,340,30),16,CLASSIC_MUTED)

 label(layer,"Inventory (click to use)",Rect2(right_x+8,644+inventory_offset,520,26),17,CLASSIC_INK)
 var load := label(layer,"",Rect2(right_x+8,860+inventory_offset,360,26),16,CLASSIC_MUTED)
 load.name = "ClassicEncumbrance"
 if not in_dark: load.text = "You are %d%% encumbered." % sim.encumbrance(p)
 var inventory_scroll := ScrollContainer.new()
 inventory_scroll.name = "ClassicInventoryScroll"
 inventory_scroll.position = Vector2(right_x+8,675+inventory_offset)
 inventory_scroll.size = Vector2(right_width-20,128)
 inventory_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
 inventory_scroll.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
 layer.add_child(inventory_scroll)
 var inventory_flow := HFlowContainer.new()
 inventory_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 inventory_flow.custom_minimum_size.x = right_width-52
 inventory_flow.add_theme_constant_override("h_separation",8)
 inventory_flow.add_theme_constant_override("v_separation",7)
 inventory_scroll.add_child(inventory_flow)
 for item: Dictionary in [] if in_dark else p.inventory:
  var item_name: String = C.ITEMS[item.kind].name
  if C.ITEMS[item.kind].has("capacity"): item_name += " · %d/%d" % [item.ammo,C.ITEMS[item.kind].capacity]
  if item.uid == p.equipped: item_name += " · Equipped"
  var direct: bool = p.human and item.kind in ["syringe","dna_extractor"]
  var item_command: String = _inventory_use_command(item)
  var item_data := {"uid":item.uid,"classic_stack":true}
  var callback: Callable = dispatch.bind(item_command,-1,item_data) if direct else _classic_select_item.bind(int(item.uid))
  var item_button := _classic_button(inventory_flow,item_name,Rect2(Vector2.ZERO,Vector2(200,34)),callback)
  item_button.name = "ClassicItem_%d" % int(item.uid)
  item_button.disabled = p.down or sim.sleeping or paused or resting
  item_button.tooltip_text = "Select %s" % C.ITEMS[item.kind].name
  if direct: _track_classic_action(item_button,item_command,-1,item_data)
  if item.uid == classic_selected_item: item_button.add_theme_stylebox_override("normal",_classic_button_style(CLASSIC_ACCENT))
 var selected_def: Dictionary = {}
 var selected: Dictionary = {} if in_dark else sim.item_by_uid(p,classic_selected_item)
 if not selected.is_empty(): selected_def = C.ITEMS[selected.kind]
 var selected_action: String = _inventory_use_command(selected)
 var needs_person_target: bool = selected_action in ["heal","phone"]
 var use_caption: String = "Use selected item" if selected.is_empty() else "Use "+str(selected_def.name)
 if selected_action == "flare": use_caption = "Fire signal flare"
 var use_button := _classic_button(layer,use_caption,Rect2(right_x+8,use_y,230,34),_classic_use_selected_item)
 use_button.name = "ClassicUseItem"
 use_button.disabled = selected_action.is_empty() or p.down or sim.sleeping or paused or resting
 if needs_person_target:
  var item_targets := OptionButton.new()
  item_targets.name = "ClassicItemTargetSelect"
  item_targets.position = Vector2(right_x+250,use_y)
  item_targets.size = Vector2(350,34)
  _classic_fill_item_targets(item_targets,selected_action)
  _classic_style_dropdown(item_targets)
  item_targets.item_selected.connect(func(index: int):
   classic_item_target_id = int(item_targets.get_item_metadata(index))
   _classic_refresh_selection(item_targets))
  use_button.disabled = use_button.disabled or item_targets.selected <= 0
  layer.add_child(item_targets)
 if selected_action == "lookout" and p.inside:
  var directions := _classic_direction_dropdown()
  directions.position = Vector2(right_x+250,use_y)
  directions.size = Vector2(205,34)
  layer.add_child(directions)
 if not use_button.disabled:
  var use_data := _classic_inventory_data(p,selected,selected_action)
  if selected_action == "reload" and int(use_data.uid) < 0:
   use_button.disabled = true
   use_button.tooltip_text = "No matching firearm needs ammunition."
  else: _track_classic_action(use_button,selected_action,classic_item_target_id if needs_person_target else -1,use_data)
 if selected_def.has("damage") and (p.human or selected.kind in C.ZOMBIE_MELEE_ITEMS):
  var data := {"uid":selected.uid}
  var equip_caption: String = "Unequip" if selected.uid == p.equipped else "Equip"
  var equip := _classic_button(layer,equip_caption,Rect2(right_x+250,use_y,136,34),dispatch.bind("equip",-1,data))
  equip.name = "ClassicEquip"
  _track_classic_action(equip,"equip",-1,data)

 var drop_select := OptionButton.new()
 drop_select.name = "ClassicDropSelect"
 drop_select.position = Vector2(right_x+8,drop_y)
 drop_select.size = Vector2(550,36)
 drop_select.add_item("Select an item to drop")
 for item: Dictionary in [] if in_dark else p.inventory:
  var caption: String = C.ITEMS[item.kind].name
  if C.ITEMS[item.kind].has("capacity"): caption += " · %d" % item.ammo
  drop_select.add_item(caption)
  var index := drop_select.item_count-1
  drop_select.set_item_metadata(index,item.uid)
  if item.uid == classic_drop_uid: drop_select.select(index)
 drop_select.disabled = p.down or sim.sleeping or paused or resting or p.inventory.is_empty()
 _classic_style_dropdown(drop_select)
 layer.add_child(drop_select)
 var drop_button := _classic_button(layer,"Drop (0 AP)",Rect2(right_x+576,drop_y,178,36),func():
  if drop_select.selected <= 0: return
  dispatch("drop",-1,{"uid":int(drop_select.get_selected_metadata())}))
 drop_button.name = "ClassicDropButton"
 drop_button.disabled = drop_select.disabled or drop_select.selected <= 0
 drop_select.item_selected.connect(func(index: int):
  classic_drop_uid = int(drop_select.get_item_metadata(index)) if index > 0 else -1
  drop_button.disabled = index <= 0)

 actions_scroll.set_deferred("scroll_vertical",scroll_positions.get("ClassicActionsScroll",0))
 inventory_scroll.set_deferred("scroll_vertical",scroll_positions.get("ClassicInventoryScroll",0))

func _classic_dropdown_open(layer: Control) -> bool:
 var focus := layer.get_viewport().gui_get_focus_owner()
 return (focus is LineEdit and layer.is_ancestor_of(focus)) or layer.find_children("*","OptionButton",true,false).any(func(choice: OptionButton): return choice.get_popup().visible)

func _classic_refresh_selection(choice: OptionButton) -> void:
 if choice.get_popup().visible: refresh.call_deferred()
 else: refresh()

func _update_classic_interface(layer: Control) -> void:
 var p: Dictionary = sim.player()
 var clock := layer.get_node_or_null("ClassicClock") as Label
 var status := layer.get_node_or_null("ClassicStatus") as Label
 var location := layer.get_node_or_null("ClassicLocationText") as RichTextLabel
 var action_notice := layer.get_node_or_null("ClassicNotice") as Label
 var load := layer.get_node_or_null("ClassicEncumbrance") as Label
 var events := layer.get_node_or_null("ClassicEvents") as RichTextLabel
 if clock != null: clock.text = "%s   ·   %s" % [sim.time_text(),sim.world_title]
 if status != null: status.text = _classic_status_text(sim.display_name(p),p.hp,sim.max_hp(p),p.xp,p.ap)
 if location != null:
  var description := _classic_location_bbcode(p)
  if location.text != description: location.text = description
 if action_notice != null: action_notice.text = _notice_text(p)
 if load != null and not p.down and not sim.sleeping: load.text = "You are %d%% encumbered." % sim.encumbrance(p)
 if events != null: _update_classic_events(events)

func _update_classic_sleep_progress(progress: Dictionary) -> void:
 var layer := page.get_node_or_null("ClassicInterface") as Control
 if layer == null: return
 var status := layer.get_node_or_null("ClassicStatus") as Label
 var clock := layer.get_node_or_null("ClassicClock") as Label
 var timing := layer.get_node_or_null("ClassicTiming") as Label
 if status != null:
  status.text = _classic_status_text(progress.display_name,progress.hp,progress.max_hp,progress.xp,progress.ap)
 if clock != null: clock.text = "%s   ·   %s" % [str(progress.time_text),progress.world_title]
 if timing != null: timing.text = _sleep_timing_text(progress.ap)

func _classic_status_text(player_name: String, hp: int, max_hp: int, xp: int, ap: int) -> String:
 return "You are %s. You have %d/%d HP, %d XP and %d AP remaining." % [player_name,hp,max_hp,xp,ap]

func _classic_timing_text() -> String:
 var timing: String = _timing_text()
 return "" if timing == "READY" else timing

func _classic_location_bbcode(p: Dictionary) -> String:
 if sim.sleeping: return "You are sleeping. Your Action Points are recovering; you will wake at 50 AP."
 var text: String = sim.location_description(p).replace("[","[lb]")
 if p.down: return text
 var names_start: int = text.find(" Also here ")
 var names_end: int = text.find("\n\n",names_start) if names_start >= 0 else -1
 if names_end < 0: names_end = text.length()
 var tagged := PackedStringArray()
 for actor: Dictionary in ordered_people():
  if actor.id == p.id or actor.down: continue
  var name: String = sim.display_name(actor).replace("[","[lb]")
  var hostile: bool = sim.hostile_survivor(actor)
  var color: String = "#ff9e90" if hostile else "#f0bb96"
  var link: String = "[url=profile:%d][color=%s]%s[/color][/url]" % [actor.id,color,name]
  if hostile: link += " (hostile)"
  if not actor.human:
   if actor.tagged_until > sim.minute: tagged.append(link)
   continue
  if names_start < 0: continue
  var index := text.find(name,names_start)
  if index < 0 or index >= names_end: continue
  text = text.substr(0,index)+link+text.substr(index+name.length())
  names_start = index+link.length()
  names_end += link.length()-name.length()
 if not tagged.is_empty(): text += "\n\nDNA-tagged: "+", ".join(tagged)+"."
 return text

func _classic_minimap(layer: Control, p: Dictionary, in_dark: bool) -> void:
 var frame := rect(layer,CLASSIC_MAP_FRAME,CLASSIC_INSET,CLASSIC_BORDER)
 frame.name = "ClassicMapFrame"
 var suburb: String = "Neighbourhood" if in_dark else sim.suburb_name(p)
 if not in_dark and not sim.item_kind(p,"gps_unit").is_empty():
  suburb += "  [%02d, %02d]" % [p.x,p.y]
 label(layer,suburb.to_upper(),Rect2(24,74,CLASSIC_MAP_FRAME.size.x-8,24),16,CLASSIC_INK)
 var tile_size := Vector2(CLASSIC_MAP_TILE_SIZE,CLASSIC_MAP_TILE_SIZE)
 if in_dark:
  var dim := 2*CLASSIC_MAP_PITCH+CLASSIC_MAP_TILE_SIZE
  rect(frame,Rect2(CLASSIC_MAP_INSET,Vector2(dim,dim)),CLASSIC_BACKGROUND,CLASSIC_BORDER)
  return
 for dy in range(-1,2):
  for dx in range(-1,2):
   var x: int = p.x+dx
   var y: int = p.y+dy
   var at := Rect2(CLASSIC_MAP_INSET+Vector2(dx+1,dy+1)*CLASSIC_MAP_PITCH,tile_size)
   if x not in range(sim.width) or y not in range(sim.height):
    rect(frame,at,CLASSIC_INSET,CLASSIC_BORDER)
    continue
   var block: Dictionary = sim.block_at(x,y)
   var here: bool = dx == 0 and dy == 0
   var movement := {"dx":dx,"dy":dy}
   var kind: String = sim.visible_type(block,p)
   var fill: Color = _classic_block_color(kind)
   var tile := rect(frame,at,fill,CLASSIC_BORDER)
   tile.name = "ClassicBlock_%d_%d" % [dx,dy]
   if kind in ["street","wasteland"]:
    var street_art := picture(tile,tex("blocks/streets.png"),Rect2(Vector2.ONE,tile_size-Vector2(2,2)))
    street_art.name = "StreetArtwork"
    street_art.modulate = Color("a5b0a0")
   var nameplate_color: Color = CLASSIC_BLOCK_POWERED if sim.powered(block) else (
    CLASSIC_BLOCK_RUINED if int(block.ruin) >= 3 else CLASSIC_BLOCK_INTACT)
   var nameplate := _classic_button(tile,"",Rect2(6,52,tile_size.x-12,46),dispatch.bind("move",-1,movement),nameplate_color)
   nameplate.name = "ClassicTile_%d_%d" % [dx,dy]
   nameplate.accessibility_name = str(block.name)
   nameplate.tooltip_text = "Current location" if here else sim.action_feedback(p,"move",-1,movement,true)
   nameplate.disabled = here or paused or resting or not nameplate.tooltip_text.is_empty()
   if not nameplate.disabled: nameplate.tooltip_text = "Move to "+str(block.name)
   var normal := _classic_button_style(nameplate_color)
   normal.border_color = nameplate_color.lightened(0.22)
   normal.shadow_color = Color("171914")
   normal.shadow_size = 2
   normal.shadow_offset = Vector2(0,2)
   var hover := normal.duplicate() as StyleBoxFlat
   hover.bg_color = nameplate_color.lightened(0.12)
   var pressed := normal.duplicate() as StyleBoxFlat
   pressed.bg_color = nameplate_color.darkened(0.09)
   pressed.shadow_offset = Vector2.ZERO
   nameplate.add_theme_stylebox_override("normal",normal)
   nameplate.add_theme_stylebox_override("disabled",normal)
   nameplate.add_theme_stylebox_override("hover",hover)
   nameplate.add_theme_stylebox_override("pressed",pressed)
   var name := map_name_label(nameplate,str(block.name),Rect2(4,1,nameplate.size.x-8,nameplate.size.y-2),15)
   name.add_theme_color_override("font_color",CLASSIC_INK if nameplate_color == CLASSIC_BLOCK_RUINED else CLASSIC_CONTROL_INK)
   _classic_minimap_population(tile,nameplate,block,p,here and p.inside)
   if here:
    var outline := rect(tile,Rect2(Vector2.ZERO,tile_size),Color.TRANSPARENT,CLASSIC_ACCENT)
    (outline.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(2)

func _classic_minimap_population(tile: Control, nameplate: Button, block: Dictionary, p: Dictionary, inside: bool) -> void:
 var visible: Array = sim.occupants(block,inside)
 var names := PackedStringArray()
 for actor: Dictionary in visible:
  if actor.id != p.id and actor.human and not actor.down: names.append(sim.display_name(actor))
 var sensed: Array = sim.occupants(block) if not p.human and sim.has_skill(p,"scent_death") else visible
 var zombie_count: int = sensed.filter(func(actor: Dictionary): return actor.id != p.id and not actor.human and not actor.down).size()
 for i in range(mini(2,names.size())):
  var caption := "%d more survivors" % (names.size()-1) if i == 1 and names.size() > 2 else names[i]
  _minimap_population_chip(tile,caption,Rect2(5,5+i*21,tile.size.x-10,19),MAP_SURVIVOR_CHIP,MAP_SURVIVOR_TEXT,14)
 if not names.is_empty(): nameplate.tooltip_text += "\n"+", ".join(names)
 if zombie_count > 0:
  var zombie_text: String = "%d zombie%s" % [zombie_count,"" if zombie_count == 1 else "s"]
  _minimap_population_chip(tile,zombie_text,Rect2(5,tile.size.y-24,tile.size.x-10,19),MAP_ZOMBIE_CHIP,MAP_ZOMBIE_TEXT,14)
  nameplate.tooltip_text += "\n"+zombie_text
 if block.revive_point: nameplate.tooltip_text += "\nRevive point"

func _on_classic_location_meta(meta: Variant) -> void:
 var value: String = str(meta)
 if not value.begins_with("profile:") or not value.trim_prefix("profile:").is_valid_int(): return
 _open_actor_profile(int(value.trim_prefix("profile:")))

func _open_actor_profile(actor_id: int) -> void:
 if not modal.is_empty() or sim.sleeping or sim.player().down: return
 if actor_id < 0 or actor_id >= sim.actors.size(): return
 var actor: Dictionary = sim.actors[actor_id]
 if actor.down or not sim.nearby(sim.player(),actor): return
 if not actor.human and int(actor.tagged_until) <= sim.minute: return
 profile_actor_id = actor_id
 open_modal("actor_skills")

func _update_classic_events(target: RichTextLabel) -> void:
 var content: String = ""
 if not sim.player().down and not sim.sleeping:
  content = feed.format_rows(feed.rows,log_filter)
  if content.is_empty(): content = "No recent activity."
 if target.text == content: return
 var bar := target.get_v_scroll_bar()
 target.scroll_following = target.text.is_empty() or bar.value >= bar.max_value-bar.page-3
 var old_scroll := bar.value
 target.text = content
 if target.scroll_following: _scroll_classic_activity.call_deferred(target)
 else: bar.set_deferred("value",old_scroll)

func _scroll_classic_activity(target: RichTextLabel) -> void:
 if not is_instance_valid(target) or not target.scroll_following: return
 var bar := target.get_v_scroll_bar()
 bar.value = bar.max_value

func _classic_button_style(fill: Color) -> StyleBoxFlat:
 var style := StyleBoxFlat.new()
 style.bg_color = fill
 style.border_color = Color("84917d")
 style.set_border_width_all(2)
 style.content_margin_left = 9
 style.content_margin_right = 9
 style.content_margin_top = 3
 style.content_margin_bottom = 3
 return style

func _classic_button(parent: Node, text: String, bounds: Rect2, callback: Callable, fill: Color = CLASSIC_PAPER) -> Button:
 var node := Button.new()
 node.text = text
 node.position = bounds.position
 node.size = bounds.size
 node.custom_minimum_size = bounds.size
 node.focus_mode = Control.FOCUS_NONE
 node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
 node.add_theme_font_size_override("font_size",15)
 node.add_theme_color_override("font_color",CLASSIC_CONTROL_INK)
 node.add_theme_color_override("font_hover_color",CLASSIC_CONTROL_INK.darkened(0.22))
 node.add_theme_color_override("font_pressed_color",CLASSIC_CONTROL_INK.darkened(0.22))
 node.add_theme_color_override("font_disabled_color",Color("5e5748"))
 var normal := _classic_button_style(fill)
 var hover := normal.duplicate()
 hover.bg_color = fill.lightened(0.12)
 hover.border_color = CLASSIC_ACCENT
 var pressed := normal.duplicate()
 pressed.bg_color = fill.darkened(0.16)
 node.add_theme_stylebox_override("normal",normal)
 node.add_theme_stylebox_override("hover",hover)
 node.add_theme_stylebox_override("pressed",pressed)
 var disabled := normal.duplicate()
 disabled.bg_color = fill.lerp(CLASSIC_BORDER,0.32)
 node.add_theme_stylebox_override("disabled",disabled)
 node.pressed.connect(callback)
 parent.add_child(node)
 return node

func _classic_style_dropdown(node: OptionButton) -> void:
 node.add_theme_font_size_override("font_size",15)
 node.add_theme_color_override("font_color",CLASSIC_CONTROL_INK)
 node.add_theme_color_override("font_hover_color",CLASSIC_CONTROL_INK.darkened(0.22))
 node.add_theme_color_override("font_disabled_color",Color("5e5748"))
 var normal := _classic_button_style(CLASSIC_PAPER)
 normal.content_margin_top = 4
 normal.content_margin_bottom = 4
 var hover := normal.duplicate()
 hover.bg_color = CLASSIC_PAPER.lightened(0.12)
 var pressed := normal.duplicate()
 pressed.bg_color = CLASSIC_PAPER.darkened(0.12)
 node.add_theme_stylebox_override("normal",normal)
 node.add_theme_stylebox_override("hover",hover)
 node.add_theme_stylebox_override("pressed",pressed)
 node.add_theme_stylebox_override("disabled",normal)
 var popup := node.get_popup()
 popup.add_theme_font_size_override("font_size",15)
 popup.add_theme_color_override("font_color",CLASSIC_INK)
 popup.add_theme_color_override("font_hover_color",CLASSIC_INK)
 popup.add_theme_stylebox_override("panel",_classic_button_style(CLASSIC_INSET))

func _track_classic_action(node: Button, command: String, target: int, data: Dictionary) -> void:
 var p: Dictionary = sim.player()
 var entry := {"node":node,"command":command,"target":target,"data":data,
  "tip":"%d AP" % sim.cost(p,command,sim.player_action_target(command,target,data),data)}
 classic_action_controls.append(entry)
 _update_action_control(p,entry)

func _classic_block_color(kind: String) -> Color:
 var palettes := {
  "street":Color("526451"),"wasteland":Color("52564f"),"park":Color("4c684c"),"cemetery":Color("4c5e4a"),
  "carpark":Color("777b73"),"monument":Color("777c63"),"church":Color("737564"),"cathedral":Color("777564"),
  "hospital":Color("b3afa0"),"infirmary":Color("b3afa0"),"police_department":Color("7b8b8d"),"fire_station":Color("9b7059"),
  "school":Color("aa936c"),"library":Color("9e885f"),"museum":Color("9a8463"),"bank":Color("8c806b"),
  "mall":Color("7a8069"),"factory":Color("70766f"),"warehouse":Color("77756b"),"auto_repair":Color("86765d"),
  "railway_station":Color("747a77"),"tower":Color("757c83"),"office":Color("82877d"),"hotel":Color("8d786c"),
  "nightclub":Color("67675e"),"pub":Color("88765e"),"cinema":Color("716b62"),"necrotech_lab":Color("63796a"),
  "power_station":Color("6e7770"),"stadium":Color("68765e"),"mansion":Color("87786c"),"junkyard":Color("625f56"),
  "armoury":Color("806f59"),"barracks":Color("77806c"),"gatehouse":Color("71766a"),"storehouse":Color("79766b"),
  "vehicle_depot":Color("6d7777"),"aquarium":Color("4f7779"),"bear_pit":Color("77705e"),"elephant_house":Color("847862"),
  "giraffe_house":Color("9a895c"),"lion_enclosure":Color("8e7659"),"reptile_house":Color("617565"),
  "exercise_yard":Color("557052"),"training_ground":Color("617456"),"zoo_ground":Color("547253")
 }
 return palettes.get(kind,Color("73796d"))

func _classic_add_attack_controls(parent: Control, p: Dictionary, width: float) -> void:
 var targets: Array = []
 if sim.action_feedback(p,"break",-1,{"unarmed":true},true).is_empty():
  targets.append(["the barricades",CLASSIC_BARRICADES])
 for actor: Dictionary in ordered_people():
  if actor.human and sim.action_feedback(p,"attack",int(actor.id),{"unarmed":true},true).is_empty():
   targets.append([sim.display_name(actor),int(actor.id)])
 if p.human and sim.action_feedback(p,"attack",-1,{"unarmed":true,"classic_stack":true},true).is_empty():
  targets.append(["a zombie",CLASSIC_ZOMBIE])
 if targets.is_empty(): return

 var row := HBoxContainer.new()
 row.name = "ClassicAttackControls"
 row.custom_minimum_size = Vector2(width-24,38)
 row.add_theme_constant_override("separation",6)
 parent.add_child(row)
 var target_select := OptionButton.new()
 target_select.name = "ClassicAttackTarget"
 target_select.custom_minimum_size = Vector2(260,36)
 target_select.add_item("Choose a target")
 target_select.set_item_metadata(0,-1)
 var target_id: int = -1
 for target: Array in targets:
  target_select.add_item(target[0])
  var index := target_select.item_count-1
  target_select.set_item_metadata(index,target[1])
  if target[1] == classic_attack_target:
   target_id = classic_attack_target
   target_select.select(index)
 target_select.disabled = paused or resting
 _classic_style_dropdown(target_select)
 target_select.item_selected.connect(func(index: int):
  classic_attack_target = int(target_select.get_item_metadata(index))
  _classic_refresh_selection(target_select))
 row.add_child(target_select)
 var with_label := Label.new()
 with_label.text = "with"
 with_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 with_label.add_theme_color_override("font_color",Color("e1e7da"))
 row.add_child(with_label)
 var weapon_select := OptionButton.new()
 weapon_select.name = "ClassicAttackWeapon"
 weapon_select.custom_minimum_size = Vector2(430,36)
 var breaking: bool = target_id == CLASSIC_BARRICADES
 weapon_select.add_item(_classic_attack_option_label("Punch" if p.human else "Claws",p,target_id,CLASSIC_UNARMED))
 weapon_select.set_item_metadata(0,CLASSIC_UNARMED)
 if not p.human and not breaking:
  var can_bite: bool = sim.has_skill(p,"neck_lurch")
  var bite_caption: String = _classic_attack_option_label("Bite",p,target_id,CLASSIC_BITE) if can_bite else "bite (requires Neck Lurch)"
  weapon_select.add_item(bite_caption)
  weapon_select.set_item_metadata(1,CLASSIC_BITE)
  weapon_select.set_item_disabled(1,not can_bite)
 for item: Dictionary in p.inventory:
  var definition: Dictionary = C.ITEMS[item.kind]
  if not definition.has("damage"): continue
  if not p.human and item.kind not in C.ZOMBIE_MELEE_ITEMS: continue
  var weapon_data := {"uid":int(item.uid)}
  if breaking and int(sim.barricade_attack_stats(p,weapon_data).hit) <= 0: continue
  var weapon_caption: String = str(definition.name)
  if definition.has("capacity"): weapon_caption += " · %d/%d rounds" % [item.ammo,definition.capacity]
  weapon_select.add_item(_classic_attack_option_label(weapon_caption,p,target_id,int(item.uid)))
  weapon_select.set_item_metadata(weapon_select.item_count-1,int(item.uid))
 for index in range(weapon_select.item_count):
  if not weapon_select.is_item_disabled(index) and int(weapon_select.get_item_metadata(index)) == classic_attack_weapon:
   weapon_select.select(index)
   break
 weapon_select.disabled = paused or resting
 _classic_style_dropdown(weapon_select)
 weapon_select.item_selected.connect(func(index: int):
  classic_attack_weapon = int(weapon_select.get_item_metadata(index))
  _classic_refresh_selection(weapon_select))
 row.add_child(weapon_select)
 var weapon_id: int = int(weapon_select.get_selected_metadata())
 var action := _classic_attack_action(target_id,weapon_id)
 var attack_button := _classic_button(row,"Attack",Rect2(Vector2.ZERO,Vector2(82,36)),dispatch.bind(action[0],action[1],action[2]))
 attack_button.name = "ClassicAttackButton"
 row.move_child(attack_button,0)
 if target_id == -1:
  attack_button.disabled = true
  attack_button.tooltip_text = "Choose a target"
 else: _track_classic_action(attack_button,action[0],action[1],action[2])

func _classic_attack_action(target_id: int, weapon_id: int) -> Array:
 if weapon_id == CLASSIC_BITE: return ["bite",target_id,{}]
 var data: Dictionary = {"unarmed":true} if weapon_id == CLASSIC_UNARMED else {"uid":weapon_id}
 if target_id == CLASSIC_ZOMBIE:
  data["classic_stack"] = true
  return ["attack",-1,data]
 return ["break",-1,data] if target_id == CLASSIC_BARRICADES else ["attack",target_id,data]

func _classic_attack_option_label(caption: String, p: Dictionary, target_id: int, weapon_id: int) -> String:
 var action := _classic_attack_action(target_id,weapon_id)
 var resolved_target: int = sim.player_action_target(action[0],action[1],action[2])
 var target: Dictionary = sim.actors[resolved_target] if resolved_target >= 0 else {}
 var stats: Dictionary = sim.attack_stats(p,target,action[0],sim.item_by_uid(p,weapon_id))
 var chance: float = float(stats.hit)
 if action[0] == "break":
  var barricade: Dictionary = sim.barricade_attack_stats(p,action[2])
  chance = barricade.hit*barricade.structural
  return "%s (%s%% to damage)" % [caption.to_lower(),str(chance)]
 return "%s (%s%%, %d dam)" % [caption.to_lower(),str(chance),stats.damage]

func _classic_fill_item_targets(select: OptionButton, command: String) -> void:
 select.add_item("Select a person")
 select.set_item_metadata(0,-1)
 if command == "heal":
  select.add_item("yourself")
  select.set_item_metadata(select.item_count-1,0)
 var p: Dictionary = sim.player()
 var candidates: Array = ordered_people() if command == "heal" else sim.actors
 for actor: Dictionary in candidates:
  if actor.id == p.id or actor.down or not actor.human: continue
  if command == "phone" and not sim.action_feedback(p,"phone",actor.id,{},true).is_empty(): continue
  select.add_item(sim.display_name(actor))
  select.set_item_metadata(select.item_count-1,actor.id)
 if command == "heal" and sim.player_action_target("heal",-1,{"classic_stack":true}) >= 0:
  select.add_item("a zombie")
  select.set_item_metadata(select.item_count-1,CLASSIC_ZOMBIE)
 for index in range(1,select.item_count):
  if int(select.get_item_metadata(index)) == classic_item_target_id:
   select.select(index)
   break

func _classic_targeted_actions(p: Dictionary) -> Dictionary:
 if p.down or sim.sleeping: return {}
 var commands: Array = [["request","Ask supplies"],["give","Give selected item"]] if p.human else [["drag","Drag prey"],["gesture","Gesture to person"]]
 var result := {}
 var people: Array = ordered_people()
 for option: Array in commands:
  var options: Array = []
  var data: Dictionary = {"uid":classic_selected_item} if option[0] == "give" else {}
  for actor: Dictionary in people:
   if actor.id == p.id or not actor.human: continue
   if actor.down and option[0] != "drag": continue
   if sim.action_feedback(p,option[0],actor.id,data,true).is_empty():
    options.append([actor.id,"a body" if actor.down else sim.display_name(actor)])
  if not options.is_empty(): result[option[0]] = [option[1],data,options]
 return result

func _classic_add_targeted_action(parent: Control, command: String, option: Array) -> void:
 var row := HBoxContainer.new()
 row.add_theme_constant_override("separation",4)
 parent.add_child(row)
 var targets := OptionButton.new()
 targets.name = "ClassicTarget_"+command
 targets.custom_minimum_size = Vector2(195,34)
 targets.add_item("Select a person")
 targets.set_item_metadata(0,-1)
 for candidate: Array in option[2]:
  targets.add_item(candidate[1])
  var index := targets.item_count-1
  targets.set_item_metadata(index,candidate[0])
  if candidate[0] == classic_action_targets.get(command,-1): targets.select(index)
 targets.disabled = paused or resting
 targets.item_selected.connect(func(index: int):
  classic_action_targets[command] = int(targets.get_item_metadata(index))
  _classic_refresh_selection(targets))
 _classic_style_dropdown(targets)
 var target: int = int(targets.get_selected_metadata())
 var node := _classic_button(row,option[0],Rect2(Vector2.ZERO,Vector2(100,34)),
  _perform_control_action.bind(command,target,option[1]))
 node.name = "ClassicAction_TargetGesture" if command == "gesture" else "ClassicAction_"+command
 if target >= 0: _track_classic_action(node,command,target,option[1])
 else: node.disabled = true
 row.add_child(targets)

func _classic_add_message_action(parent: Control, option: Array) -> void:
 var command: String = option[0]
 var row := HBoxContainer.new()
 row.add_theme_constant_override("separation",4)
 parent.add_child(row)
 var input := LineEdit.new()
 input.name = "ClassicText_"+command
 input.accessibility_name = str(option[1])
 input.placeholder_text = "Message"
 input.custom_minimum_size = Vector2(230,34)
 input.max_length = C.FIELD_MESSAGE_LIMIT if command == "broadcast" else 255
 input.text = classic_drafts.get(command,"")
 input.editable = not paused and not resting
 input.add_theme_font_size_override("font_size",15)
 input.add_theme_color_override("font_color",Color("573729"))
 input.add_theme_color_override("font_placeholder_color",Color("6e6557"))
 input.add_theme_color_override("caret_color",Color("362217"))
 input.add_theme_stylebox_override("normal",_classic_button_style(CLASSIC_PAPER))
 input.add_theme_stylebox_override("read_only",_classic_button_style(CLASSIC_PAPER.darkened(0.15)))
 input.text_changed.connect(func(value: String): classic_drafts[command] = value)
 row.add_child(input)
 var send := func():
  input.release_focus()
  var data: Dictionary = option[3].duplicate()
  data["text"] = input.text
  dispatch(command,option[2],data)
 var node := _classic_button(row,option[1],Rect2(Vector2.ZERO,Vector2(82,34)),send)
 node.name = "ClassicAction_"+command
 _track_classic_action(node,command,option[2],option[3])
 input.text_submitted.connect(func(_value: String):
  if not node.disabled: send.call())

func _classic_direction_dropdown() -> OptionButton:
 var directions := OptionButton.new()
 directions.name = "ClassicLookDirection"
 for direction: String in C.COMPASS_DIRECTIONS:
  directions.add_item(direction.capitalize())
  var index := directions.item_count-1
  directions.set_item_metadata(index,direction)
  if direction == classic_look_direction: directions.select(index)
 directions.disabled = paused or resting
 directions.item_selected.connect(func(index: int): classic_look_direction = str(directions.get_item_metadata(index)))
 _classic_style_dropdown(directions)
 return directions

func _perform_control_action(command: String, target: int, data: Dictionary) -> void:
 if command in ["tag","say","gesture","broadcast","phone","tune","tune_transmitter"]:
  message_command = command
  message_target = target
  message_data = data.duplicate()
  open_modal("message")
 elif command == "jump" and sim.player().human: open_modal("jump")
 else: dispatch(command,target,data)

func _classic_rest() -> void:
 if resting: _cancel_recovery()
 else: begin_rest(10)

func _classic_sleep() -> void:
 if recovery_progress().sleeping: _cancel_recovery()
 else: begin_sleep()

func _classic_pause() -> void:
 paused = not paused
 refresh()

func _classic_select_item(uid: int) -> void:
 var p: Dictionary = sim.player()
 if sim.item_by_uid(p,classic_selected_item).get("kind") != sim.item_by_uid(p,uid).get("kind"):
  classic_item_target_id = -1
 classic_selected_item = uid
 refresh()

func _inventory_use_command(item: Dictionary) -> String:
 if item.is_empty(): return ""
 match item.kind:
  "first_aid_kit": return "heal"
  "toolbox": return "repair"
  "portable_generator": return "generator"
  "fuel_can": return "fuel"
  "syringe": return "revive"
  "pistol_clip","shotgun_shell": return "reload"
  "flare_gun": return "flare"
 return str(C.ITEMS[item.kind].get("action",""))

func _inventory_use_data(p: Dictionary, item: Dictionary, command: String, preferred_weapon: int) -> Dictionary:
 if command != "reload": return {"uid":item.uid}
 var weapon: Dictionary = sim.reload_weapon_for_ammo(p,item,preferred_weapon)
 return {"uid":weapon.get("uid",-1),"ammo_uid":item.uid}

func _classic_inventory_data(p: Dictionary, item: Dictionary, command: String) -> Dictionary:
 var data := _inventory_use_data(p,item,command,classic_attack_weapon)
 if command == "heal" and classic_item_target_id == CLASSIC_ZOMBIE: data["classic_stack"] = true
 if command == "lookout" and p.inside: data["direction"] = classic_look_direction
 return data

func _classic_use_selected_item() -> void:
 var p: Dictionary = sim.player()
 var item: Dictionary = sim.item_by_uid(p,classic_selected_item)
 var command: String = _inventory_use_command(item)
 if command.is_empty(): return
 var data := _classic_inventory_data(p,item,command)
 if command == "reload" and int(data.uid) < 0:
  notice = "No matching firearm needs ammunition."
  refresh()
  return
 var target: int = classic_item_target_id if command in ["heal","phone"] else -1
 _perform_control_action(command,target,data)

func _set_sleep_visibility(sleeping: bool) -> void:
 dashboard_sleeping = sleeping
 if sleeping:
  _clear_scene_transition()
  for section in [perception_nodes,inventory_nodes,action_nodes]:
   for node: CanvasItem in section:
    if node.visible:
     node.hide()
     hidden_during_sleep.append(node)
  var actors := page.get_node_or_null("SceneActors") as Control
  if actors != null and actors.visible:
   actors.hide()
   hidden_during_sleep.append(actors)
  sleep_panels = _build_dashboard_section(_sleep_blackout)
 else:
  for node in sleep_panels:
   page.remove_child(node)
   node.queue_free()
  sleep_panels.clear()
  for node in hidden_during_sleep:
   node.show()
  hidden_during_sleep.clear()
 if is_instance_valid(log_view):
  log_view.visible = not sleeping and modal.is_empty()
  _update_log()

func _sleep_blackout() -> void:
 rect(page,Rect2(20,88,358,414),Color.BLACK).name = "DarkMinimap"
 rect(page,Rect2(20,720,358,184),Color.BLACK)
 _dark_location()
 rect(page,Rect2(1440,88,460,946),Color.BLACK).name = "DarkDialogue"

func _inventory_controls(p: Dictionary) -> Array:
 if p.down or sim.sleeping: return []
 var can_give: bool = selected_item >= 0 and selected_actor >= 0 and sim.action_feedback(p,"give",selected_actor,{"uid":selected_item},true).is_empty()
 return [p.equipped,inventory_page,selected_item,selected_actor,can_give]

func _build_dashboard_section(build: Callable) -> Array[Node]:
 var first: int = page.get_child_count()
 var hovered: Button = retained_hover_button
 build.call()
 # The button builder moves a reused hover target into the appended section.
 if is_instance_valid(hovered) and hovered.get_parent() == page and retained_hover_button == null:
  first -= 1
 var nodes: Array[Node] = []
 for index in range(first,page.get_child_count()):
  nodes.append(page.get_child(index))
 return nodes

func _replace_dashboard_section(previous: Array[Node], build: Callable) -> Array[Node]:
 var first: int = previous[0].get_index() if not previous.is_empty() else page.get_child_count()
 var hovered := get_viewport().gui_get_hovered_control() as Button
 if hovered != null and previous.has(hovered) and not sim.player().down:
  retained_hover_button = hovered
 for index in range(action_controls.size()-1,-1,-1):
  if previous.has(action_controls[index].node): action_controls.remove_at(index)
 for node in previous:
  if node == retained_hover_button: continue
  page.remove_child(node)
  node.queue_free()
 var nodes := _build_dashboard_section(build)
 if is_instance_valid(retained_hover_button):
  page.remove_child(retained_hover_button)
  retained_hover_button.queue_free()
  retained_hover_button = null
 for index in range(nodes.size()):
  page.move_child(nodes[index],first+index)
 return nodes

func _refresh_dashboard() -> void:
 var p: Dictionary = sim.player()
 var b: Dictionary = sim.current_block(p)
 if _dashboard_layout(p,b) != dashboard_layout or (dashboard_sleeping and not sim.sleeping and sleep_panels.is_empty()):
  refresh()
  return
 if dashboard_sleeping != sim.sleeping:
  _set_sleep_visibility(sim.sleeping)
 if not sim.sleeping:
  if selected_actor >= 0 and (selected_actor >= sim.actors.size() or not sim.nearby(p,sim.actors[selected_actor])):
   selected_actor = -1
  if selected_item >= 0 and sim.item_by_uid(p,selected_item).is_empty(): selected_item = -1
  if not p.down and (p.inventory != dashboard_inventory or _inventory_controls(p) != dashboard_inventory_controls):
   inventory_nodes = _replace_dashboard_section(inventory_nodes,_inventory)
   dashboard_inventory = p.inventory.duplicate(true)
   dashboard_inventory_controls = _inventory_controls(p)
  var options: Array = _action_options(selected_actor)
  if options != dashboard_actions:
   action_nodes = _replace_dashboard_section(action_nodes,_actions.bind(options))
   dashboard_actions = options
 clock_label.text = sim.time_text()
 _update_vitals(p, sim.max_hp(p), sim.sleeping)
 notice_label.text = _notice_text(p)
 pause_button.text = "Resume" if paused else "Pause"
 rest_button.text = _rest_button_text()
 rest_button.disabled = paused
 sleep_button.disabled = resting or paused
 timing_label.text = _timing_text()
 if not p.down and not sim.sleeping:
  _update_local_map(p)
  location_subtitle.text = _location_subtitle(b,p)
  var description: String = sim.location_description(p)
  if description != location_description_plain:
   _set_location_description(description)
  _update_people(p)
 _update_actor_tooltip()
 _render_classic_interface()

func _header() -> void:
 rect(page, Rect2(0, 0, 1920, 74), Color("111d18"))
 label(page, "MALTON", Rect2(22, 5, 210, 44), 39, CREAM)
 label(page, sim.world_title.to_upper()+"  /  SURVIVAL", Rect2(24, 47, 400, 22), 15, GOLD)
 clock_label = label(page, sim.time_text(), Rect2(270, 15, 270, 30), 24, GOLD)
 pause_button = button(page, "Resume" if paused else "Pause", Rect2(726, 15, 95, 40), func(): paused = not paused; refresh())
 button(page, "Map [M]", Rect2(831, 15, 105, 40), open_city_map)
 button(page, "Skills", Rect2(946, 15, 90, 40), func(): open_modal("skills"))
 button(page, "Save", Rect2(1046, 15, 80, 40), _save)
 button(page, "Load", Rect2(1136, 15, 80, 40), _load)
 button(page, "Help", Rect2(1226, 15, 80, 40), func(): open_modal("help"))
 button(page, "Quit", Rect2(1316, 15, 104, 40), func(): open_modal("quit"))
 var settings_button = button(page,"Settings [Esc]",Rect2(1440,15,190,40),func(): open_modal("settings"))
 settings_button.name = "SettingsButton"

func _local_map() -> void:
 var p = sim.player()
 local_map = null
 minimap_caption = null
 if p.down or sim.sleeping:
  var darkness = rect(page, Rect2(20,88,358,414), Color.BLACK)
  darkness.name = "DarkMinimap"
  return
 picture(page, tex("panels/viewport_frame.png"),LOCAL_MAP_FRAME)
 var city: Control
 if is_instance_valid(retained_hover_button) and retained_hover_button.get_parent().name == "CityMinimap":
  city = retained_hover_button.get_parent()
  # Recentring changes tile positions and hover keys. Remove the old target
  # before building its replacement so their MapTile names cannot collide.
  if city.footprint != Rect2i(p.x-1,p.y-1,3,3): retained_hover_button = null
  for child in city.get_children():
   if child == retained_hover_button: continue
   city.remove_child(child)
   child.queue_free()
  city.tiles.clear()
  city.footprint = Rect2i(p.x-1,p.y-1,3,3)
  city.build()
  page.move_child(city,page.get_child_count()-1)
 else: city = map_region(page,Rect2i(p.x-1,p.y-1,3,3),LOCAL_MAP_ORIGIN,LOCAL_MAP_TILE_SIZE)
 city.name = "CityMinimap"
 local_map = city as MapCanvas
 for dy in range(-1, 2):
  for dx in range(-1, 2):
   var bounds = Rect2((dx+1)*LOCAL_MAP_TILE_SIZE,(dy+1)*LOCAL_MAP_TILE_SIZE,LOCAL_MAP_TILE_SIZE,LOCAL_MAP_TILE_SIZE)
   if p.x+dx not in range(sim.width) or p.y+dy not in range(sim.height):
    rect(city, bounds, INK)
    continue
   var b = sim.block_at(p.x+dx, p.y+dy)
   var tile = button(city, "", bounds, func(): dispatch("move", -1, {"dx":dx,"dy":dy}), dx == 0 and dy == 0,"map/%s/%s" % [b.id,bounds.position])
   tile.name = "MapTile_%d" % b.id
   tile.flat = true
   tile.z_index = 1000
   if dx == 0 and dy == 0:
    var outline = rect(tile,Rect2(0,0,106,106),Color.TRANSPARENT,GOLD)
    outline.get_theme_stylebox("panel").set_border_width_all(1)
   necrotech_mark(tile,b,Vector2(42,27),19)
   _update_minimap_tile(tile,b,p,p.inside and dx == 0 and dy == 0)
 minimap_caption = label(page,"",Rect2(24,451,350,28),24,GOLD)
 minimap_caption.name = "MinimapCaption"
 _update_minimap_caption(p)
 label(page, "Click to move • Arrows / WASD • QEZC", Rect2(24,480,355,22), 15, MUTED)

func _update_local_map(p: Dictionary) -> void:
 local_map.refresh_art()
 var view := local_map.footprint.intersection(Rect2i(0,0,sim.width,sim.height))
 for y in range(view.position.y,view.end.y):
  for x in range(view.position.x,view.end.x):
   var b: Dictionary = sim.block_at(x,y)
   var tile := local_map.get_node("MapTile_%d" % b.id) as Button
   _update_minimap_tile(tile,b,p,p.inside and x == p.x and y == p.y)
 _update_minimap_caption(p)

func _update_minimap_caption(p: Dictionary) -> void:
 var caption = sim.suburb_name(p).to_upper()
 if not sim.item_kind(p,"gps_unit").is_empty():
  caption += "  ·  [%02d, %02d]" % [p.x,p.y]
 if minimap_caption.text == caption: return
 var caption_font = 24
 while caption_font > 14 and theme.default_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,caption_font).x > 350: caption_font -= 1
 minimap_caption.add_theme_font_size_override("font_size",caption_font)
 minimap_caption.text = caption

func _update_minimap_tile(tile: Button, b: Dictionary, p: Dictionary, inside: bool) -> void:
 tile.disabled = paused or resting or (b.x == p.x and b.y == p.y)
 var tooltip: String = map_site_tooltip(b, false) + "\nMove: %d AP" % sim.cost(p,"move")
 if b.type == "gatehouse" and not b.fort.is_empty(): tooltip += "\nOnly fort entrance: enter the gatehouse to access the grounds."
 var visible = sim.occupants(b,inside)
 var names: Array[String] = []
 var captions: Array[String] = []
 var colours: Array[Color] = []
 for person in visible:
  if person.id == p.id or not person.human or person.down: continue
  var name = sim.display_name(person)
  var condition = sim.survivor_condition(p,person)
  var hp = sim.sees_survivor_hp(p,person)
  var infected = sim.has_skill(p,"scent_blood") and person.infected
  var prefix = "" if condition.is_empty() else "* "
  if hp: prefix += "%d HP · " % person.hp
  captions.append(prefix+name)
  if not condition.is_empty(): name += " · "+condition
  if hp: name += " · %d HP" % person.hp
  if infected: name += " · Infected"
  names.append(name)
  colours.append(Color("b7ef9e") if infected else MAP_SURVIVOR_TEXT)
 var sensed = sim.occupants(b) if not p.human and sim.has_skill(p,"scent_death") else visible
 var zombies = sensed.filter(func(person): return person.id != p.id and not person.down and not person.human).size()
 var rows: Array[String] = []
 rows.assign(captions.slice(0,3))
 if names.size() > 3: rows.append("…")
 if zombies > 0: rows.append("%d zombie%s" % [zombies,"" if zombies == 1 else "s"])
 var population := tile.get_node_or_null("Population") as Control
 var view := [rows,colours,zombies > 0]
 if population != null and population.get_meta("view") != view:
  tile.remove_child(population)
  population.queue_free()
  population = null
 if population == null and not rows.is_empty():
  population = Control.new()
  population.name = "Population"
  population.mouse_filter = Control.MOUSE_FILTER_IGNORE
  population.set_meta("view",view)
  tile.add_child(population)
  _draw_minimap_population(population,rows,colours,zombies > 0)
 if not names.is_empty(): tooltip += "\n" + ", ".join(names)
 if zombies > 0: tooltip += "\n" + rows.back()
 if b.revive_point: tooltip += "\nRevive point"
 var tracked = sim.scent_trail_target(p)
 var marker := tile.get_node_or_null("ScentTrail") as Panel
 if not tracked.is_empty() and tracked.x == b.x and tracked.y == b.y:
  if marker == null:
   marker = rect(tile,Rect2(74,4,29,17),INK)
   marker.name = "ScentTrail"
   label(marker,"Trail",Rect2(3,0,25,17),11,GOLD)
  tooltip += "\n" + sim.scent_trail_text(p)
 elif marker != null:
  tile.remove_child(marker)
  marker.queue_free()
 tile.tooltip_text = tooltip

func _draw_minimap_population(population: Control, rows: Array[String], colours: Array[Color], has_zombies: bool) -> void:
 var stride := 14 if rows.size() > 4 else 16
 var y := LOCAL_MAP_TILE_SIZE-3-rows.size()*stride
 for i in range(rows.size()):
  var undead_row := has_zombies and i == rows.size()-1
  var fill := MAP_ZOMBIE_CHIP if undead_row else MAP_SURVIVOR_CHIP
  var ink := MAP_ZOMBIE_TEXT if undead_row else (colours[i] if i < mini(3,colours.size()) else MAP_SURVIVOR_TEXT)
  _minimap_population_chip(population,rows[i],Rect2(3,y,100,stride-1),fill,ink,13)
  y += stride

func _minimap_population_chip(parent: Control, caption: String, bounds: Rect2, fill: Color, ink: Color, font_size: int) -> void:
 var chip := rect(parent,bounds,fill)
 var name := label(chip,caption,Rect2(4,0,bounds.size.x-8,bounds.size.y),font_size,ink)
 name.add_theme_font_override("font",classic_ui_theme.default_font)
 name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _status() -> void:
 var p = sim.player()
 rect(page, Rect2(20, 511, 358, 139), PANEL, Color("4e5847"))
 var atlas = AtlasTexture.new()
 atlas.atlas = portrait_texture(p)
 atlas.region = portrait_region(p)
 player_portrait = picture(page, atlas, Rect2(24,518,98,98))
 label(page, sim.display_name(p), Rect2(124,521,245,28), 24)
 condition_label = label(page,_condition_text(p,sim.sleeping),Rect2(124,550,245,24),16,GREEN if p.human else RED)
 health_label = label(page,"%d / %d HP · %d XP" % [p.hp,sim.max_hp(p),p.xp],Rect2(124,578,245,28),18)
 health_label.name = "PlayerHealth"
 rect(page, Rect2(31,638,334,6), INK)
 energy_bar = rect(page, Rect2(31,638,334*clampf(float(p.ap)/C.AP_CAP,0.0,1.0),6), GOLD)
 energy_label = label(page,"%02d / 50 AP" % p.ap,Rect2(124,608,111,26),16,GOLD)
 energy_label.name = "PlayerEnergy"
 label(page, "+1 AP / 30 min", Rect2(238,609,133,24), 14, MUTED)

func _update_vitals(p: Dictionary, max_hp: int, sleeping: bool) -> void:
 condition_label.text = _condition_text(p, sleeping)
 health_label.text = "%d / %d HP · %d XP" % [p.hp,max_hp,p.xp]
 energy_label.text = "%02d / 50 AP" % p.ap
 energy_bar.size.x = 334.0*clampf(float(p.ap)/C.AP_CAP,0.0,1.0)

func _condition_text(p: Dictionary, sleeping: bool) -> String:
 return ("SURVIVOR" if p.human else "UNDEAD") + (" / ASLEEP" if sleeping else (" / DOWN" if p.down else " / STANDING"))

func _notice_text(p: Dictionary) -> String:
 if sim.sleeping: return "You are asleep. Wake to return to the city."
 return sim.location_description(p) if p.down else notice

func _rest_button_text() -> String:
 if sim.sleeping: return "Wake"
 return "Cancel rest" if resting else "Rest +10 AP [R]"

func _rest_controls() -> void:
 rest_button = button(page,_rest_button_text(),Rect2(24,658,171,30),func():
  if resting: _cancel_recovery()
  else: begin_rest(10),true)
 rest_button.name = "RestButton"
 rest_button.add_theme_font_size_override("font_size",16)
 rest_button.disabled = paused
 sleep_button = button(page,"Sleep",Rect2(203,658,171,30),begin_sleep)
 sleep_button.name = "SleepButton"
 sleep_button.tooltip_text = "Sleep until 50 AP. Choose Wake or press Esc to wake early."
 sleep_button.add_theme_font_size_override("font_size",16)
 sleep_button.disabled = resting or paused
 timing_label = label(page,_timing_text(),Rect2(24,691,350,22),14,GOLD)

func _inventory() -> void:
 var p = sim.player()
 if p.down or sim.sleeping:
  rect(page,Rect2(20,720,358,184),Color.BLACK)
  return
 rect(page,Rect2(20,720,358,184),PANEL,Color("4e5847"))
 var load_percent = sim.encumbrance(p)
 var title = label(page,"INVENTORY  %d%%" % load_percent,Rect2(32,725,332,24),18,RED if load_percent >= 100 else GOLD)
 title.tooltip_text = "Collection stops at 100 items or 100% encumbrance. Use or drop items to make room. A final find below 100% may exceed the weight limit."
 var pages = maxi(1,ceili(float(p.inventory.size())/INVENTORY_PAGE_SIZE))
 inventory_page = clampi(inventory_page,0,pages-1)
 for slot_index in range(INVENTORY_PAGE_SIZE):
  var bounds = Rect2(32+(slot_index%5)*67,753+(slot_index/5)*47,61,44)
  var i = inventory_page*INVENTORY_PAGE_SIZE+slot_index
  if i >= p.inventory.size():
   rect(page,bounds,INK,Color("35483a"))
   continue
  var item = p.inventory[i]
  var slot = button(page,"",bounds,func(): selected_item = item.uid; refresh(),item.uid == selected_item,"inventory/%d/%s" % [item.uid,bounds.position])
  slot.name = "InventoryItem_%d" % item.uid
  slot.tooltip_text = "%s · %d%% encumbrance" % [C.ITEMS[item.kind].name,C.ITEMS[item.kind].encumbrance]
  if item.kind == "radio": slot.tooltip_text += " · %.2f MHz" % float(item.frequency)
  if item.kind == "spray_can": slot.tooltip_text += " · %d sprays left" % sim.paint_remaining(p,item)
  slot.gui_input.connect(func(event):
   if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT: _item_menu(item))
  picture(slot,tex("items/"+item.kind+".png"),Rect2(11,1,39,39))
  if item.uid == p.equipped: label(slot,"E",Rect2(3,23,20,20),16,GOLD)
  if C.ITEMS[item.kind].has("capacity"): label(slot,str(item.ammo),Rect2(40,24,20,18),14,CREAM)
 var previous = button(page,"<",Rect2(32,849,38,23),func(): inventory_page -= 1; selected_item = -1; refresh())
 previous.name = "InventoryPrevious"
 previous.disabled = inventory_page == 0
 var next = button(page,">",Rect2(322,849,38,23),func(): inventory_page += 1; selected_item = -1; refresh())
 next.name = "InventoryNext"
 next.disabled = inventory_page >= pages-1
 label(page,"%d / %d · %d items" % [inventory_page+1,pages,p.inventory.size()],Rect2(77,849,239,23),16,MUTED)
 _action_button("equip","Equip",Rect2(32,879,100,24),-1,{"uid":selected_item})
 _action_button("give","Give",Rect2(141,879,100,24),selected_actor,{"uid":selected_item})
 _action_button("drop","Drop",Rect2(250,879,110,24),-1,{"uid":selected_item})

func _location(b: Dictionary) -> void:
 var p = sim.player()
 if p.down or sim.sleeping:
  _dark_location()
  return
 label(page, b.name.to_upper(), Rect2(400,84,1010,38), 31, CREAM)
 location_subtitle = label(page,_location_subtitle(b,p),Rect2(402,124,690 if b.type == "mall" and sim.has_skill(p,"shopping") else 1005,26),19,MUTED)
 rect(page,Rect2(400,159,1020,576),INK,GOLD)
 var art = picture(page,location_architecture.setting_for(sim,b,p.inside),ENVIRONMENT_RECT)
 art.name = "EnvironmentArt"
 art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 art.clip_contents = true
 var artwork = picture(art,art.texture,Rect2(Vector2.ZERO,ENVIRONMENT_RECT.size))
 artwork.name = "Artwork"
 artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
 artwork.pivot_offset = ENVIRONMENT_RECT.size/2.0
 artwork.scale = Vector2.ONE*(INTERIOR_ZOOM if p.inside and sim.is_building(b) else 1.0)
 art.texture = null
 if not p.inside: necrotech_mark(page,b,Vector2(895,365),28)
 rect(page,Rect2(400,745,1020,190),PANEL,Color("4e5847"))
 location_description_label = RichTextLabel.new()
 location_description_label.position = Vector2(416,753)
 location_description_label.size = Vector2(987,174)
 location_description_label.bbcode_enabled = true
 location_description_label.scroll_active = false
 location_description_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
 location_description_label.name = "LocationDescription"
 location_description_label.add_theme_color_override("default_color",CREAM)
 location_description_label.add_theme_constant_override("line_separation",3)
 page.add_child(location_description_label)
 _set_location_description(sim.location_description(p))

func _dark_location() -> void:
 rect(page,Rect2(400,84,1020,851),Color.BLACK).name = "DarkEnvironment"
 label(page,"ASLEEP" if sim.sleeping else "EVERYTHING IS DARK",Rect2(420,250,980,40),27,MUTED)
 var text: String = "The city fades away. You will awaken at 50 AP." if sim.sleeping else sim.location_description(sim.player())
 var description := label(page,text,Rect2(420,303,980,62),20,MUTED)
 # Keep the retained awake description addressable while the blackout is shown.
 description.name = "SleepDescription" if is_instance_valid(location_description_label) and location_description_label.get_parent() == page else "LocationDescription"
 description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _location_subtitle(b: Dictionary, p: Dictionary) -> String:
 var subtitle = "%s / %s" % ["INSIDE" if p.inside else "OUTSIDE", C.pretty(sim.visible_type(b,p))]
 if sim.is_building(b):
  subtitle += " · %s · %s" % [sim.barricade_description(b).capitalize(), "Lights on" if sim.powered(b) else "Unpowered"]
  if b.ruin >= 3 or p.inside or sim.entrance_is_open(b):
   subtitle += " · " + ("Ruined" if b.ruin >= 3 else ("Ransacked" if b.ruin > 0 else "Intact"))
 return subtitle

func _set_location_description(text: String) -> void:
 var font_size: int = description_font_size(text)
 location_description_plain = text
 location_description_label.add_theme_font_size_override("normal_font_size",font_size)
 var formatted = text.replace("[", "[lb]")
 var p = sim.player()
 if not p.human and sim.has_skill(p,"scent_blood"):
  for other in sim.occupants(sim.current_block(p),p.inside):
   if other.human and not other.down and other.infected:
    var health = "%s [lb]%d/%d HP]" % [sim.display_name(other),other.hp,sim.max_hp(other)]
    formatted = formatted.replace(health,"[color=#75d16d]" + health + "[/color]")
 location_description_label.text = formatted

func description_height(text: String, font_size: int) -> float:
 var measured = theme.default_font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,987,font_size,-1,TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
 var lines = ceili(measured.y/theme.default_font.get_height(font_size))
 return measured.y+maxi(0,lines-1)*3+6.0

func description_font_size(text: String) -> int:
 var font_size = 20
 while font_size > 1 and description_height(text,font_size) > 174: font_size -= 1
 return font_size

func _update_people(p: Dictionary, force: bool = false) -> void:
 if p.down or sim.sleeping: return
 var people = ordered_people().filter(func(a): return a.id != 0)
 var view: Array = [selected_actor]
 for actor: Dictionary in people:
  var sees_hp: bool = sim.sees_survivor_hp(p,actor)
  view.append([actor.id,actor.human,actor.down,actor.job,actor.get("sex",""),
   _actor_tooltip_text(actor,p),_actor_infected(actor,p),sees_hp,
   actor.hp if sees_hp else 0,sim.max_hp(actor) if sees_hp else 0,_active_speech(actor)])
 if not force and view == dashboard_people: return
 dashboard_people = view
 actor_buttons.clear()
 _people(p,people)

func _actor_infected(a: Dictionary, p: Dictionary) -> bool:
 return a.human and not a.down and a.infected and sim.has_skill(p,"scent_blood")

func _actor_tooltip_text(a: Dictionary, p: Dictionary) -> String:
 var tooltip: String = "Dead body"
 if not a.down:
  tooltip = "%s · %s" % [sim.display_name(a),a.job if a.human else "Zombie"]
  if a.human: tooltip += " · " + sim.trust_description(a,p)
 var condition: String = sim.survivor_condition(p,a)
 if not condition.is_empty(): tooltip += " · "+condition.capitalize()
 if sim.sees_survivor_hp(p,a): tooltip += " · %d/%d HP" % [a.hp,sim.max_hp(a)]
 if _actor_infected(a,p): tooltip += " · Infected"
 if not a.down and (a.human or a.tagged_until > sim.minute): tooltip += "\nRight-click for profile"
 return tooltip

func _active_speech(a: Dictionary) -> String:
 return a.speech if not a.down and a.speech_until > sim.now() else ""

func _people(p: Dictionary, people: Array) -> void:
 var humans = people.filter(func(a): return not a.down and a.human)
 var zombies = people.filter(func(a): return not a.down and not a.human)
 var bodies = people.filter(func(a): return a.down)
 var lanes = maxi(1,ceili(float(people.size())/14.0))
 var columns = maxi(1,ceili(float(humans.size())/lanes)+ceili(float(zombies.size())/lanes))
 var spacing = minf(92.0,950.0/columns)
 var size = 132.0 if lanes == 1 else 112.0
 var entries: Array = []
 for group in [humans,zombies]:
  var cols = maxi(1,ceili(float(group.size())/lanes))
  for i in range(group.size()):
   var row = i/cols
   var col = i%cols
   var offset = 12.0 if col%2 == 1 else 0.0
   var x = 416+col*spacing+row*spacing*0.18 if appears_human(group[i]) else 1404-(col+1)*spacing-row*spacing*0.18
   var floor_y = ENVIRONMENT_RECT.end.y-2-row*43-offset
   entries.append({"actor":group[i],"x":x,"floor":floor_y,"size":size})
 for i in range(bodies.size()):
  var body_cols = mini(5,bodies.size())
  var row = i/body_cols
  var col = i%body_cols
  var x = 910.0-(body_cols*spacing)/2.0+col*spacing
  entries.append({"actor":bodies[i],"x":x,"floor":ENVIRONMENT_RECT.end.y-2-row*43,"size":size})
 entries.sort_custom(func(a,b): return a.floor < b.floor)
 var actors_layer = page.get_node_or_null("SceneActors")
 var location_key = "%d/%d/%s" % [p.x,p.y,p.inside]
 var same_location = actors_layer != null and actors_layer.get_meta("location","") == location_key
 if actors_layer == null:
  actors_layer = Control.new()
  actors_layer.name = "SceneActors"
  actors_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
  actors_layer.position = ENVIRONMENT_RECT.position
  actors_layer.size = ENVIRONMENT_RECT.size
  actors_layer.clip_contents = true
  page.add_child(actors_layer)
 else: page.move_child(actors_layer,-1)
 actors_layer.set_meta("location",location_key)
 var visible_ids = {}
 for a in people: visible_ids["Actor_%d" % a.id] = true
 for child in actors_layer.get_children():
  if same_location and (visible_ids.has(str(child.name)) or child.has_meta("departing")): continue
  if same_location and child.has_meta("was_down"):
   var body: bool = child.get_meta("was_down")
   var from: Vector2 = child.position
   var right: bool = not bool(child.get_meta("was_human",false))
   var destination = Vector2(ENVIRONMENT_RECT.size.x+child.size.y if right else -child.size.y*1.5,from.y)
   child.name = "Departing_%s" % child.get_instance_id()
   child.set_meta("departing",true)
   child.mouse_filter = Control.MOUSE_FILTER_IGNORE
   var departure: Dictionary = child.get_meta("actor_visual").duplicate()
   departure.merge({"from":from,"to":destination,"since":animation_time,"body":body,
    "human":bool(child.get_meta("was_human",false)),
    "duration":0.4 if body else maxf(0.01,absf(destination.x-from.x)/NPC_EXIT_SPEED)})
   if not body:
    child.visible = true
    animate_departing_actor(departure,0.0)
   departing_actors.append(departure)
   continue
  actors_layer.remove_child(child)
  child.queue_free()
 var speaking: Array = []
 for entry in entries:
  var a = entry.actor
  var bounds = Rect2(Vector2(entry.x,entry.floor-entry.size)-ENVIRONMENT_RECT.position,Vector2(spacing-2,entry.size-2))
  var target_name = "Actor_%d" % a.id
  var target = actors_layer.get_node_or_null(target_name)
  if target == null:
   var id: int = a.id
   target = button(actors_layer,"",bounds,func(): selected_actor = id; refresh())
   target.gui_input.connect(func(event: InputEvent):
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
     _open_actor_profile(id))
   target.name = target_name
   var clear = StyleBoxFlat.new()
   clear.bg_color = Color.TRANSPARENT
   clear.set_border_width_all(1)
   target.add_theme_stylebox_override("normal",clear)
   var hover = clear.duplicate()
   hover.bg_color = Color(1,1,1,0.06)
   hover.border_color = GOLD
   target.add_theme_stylebox_override("hover",hover)
   if same_location:
    var start_x = ENVIRONMENT_RECT.size.x+size if not a.human else -size*1.5
    target.set_meta("arrival",{"since":animation_time,"from":Vector2(start_x,bounds.position.y),"body":a.down})
  if target.has_meta("was_down") and not target.get_meta("was_down") and a.down:
   target.set_meta("body_transition",{"since":animation_time,"from":target.position,"sheet":target.get_meta("living_sheet")})
   target.remove_meta("arrival")
   target.remove_meta("rise_transition")
  elif target.has_meta("was_down") and target.get_meta("was_down") and not a.down:
   target.set_meta("rise_transition",{"since":animation_time,"from":target.position,"human":a.human})
   target.remove_meta("arrival")
  target.set_meta("was_down",a.down)
  target.set_meta("was_human",a.human)
  if not a.down: target.remove_meta("body_transition")
  target.position = bounds.position
  target.size = bounds.size
  actors_layer.move_child(target,-1)
  target.get_theme_stylebox("normal").border_color = GOLD if selected_actor == a.id else Color.TRANSPARENT
  var human_appearance = appears_human(a)
  var scent_health = sim.sees_survivor_hp(p,a)
  target.set_meta("actor_infected",_actor_infected(a,p))
  target.set_meta("actor_tooltip",_actor_tooltip_text(a,p))
  for child in target.get_children():
   target.remove_child(child)
   child.queue_free()
  var sheet = C.occupation_sheet(a.job,human_appearance and not a.down,a.get("sex",""))
  if not a.down: target.set_meta("living_sheet",sheet)
  var atlas = AtlasTexture.new()
  atlas.atlas = tex("sprite_sheets/"+sheet+"_sprite_sheet.png")
  atlas.region = actor_region(a,atlas.atlas)
  var shadow = Polygon2D.new()
  var vertices = PackedVector2Array()
  for point in range(16):
   var angle = TAU*point/16
   vertices.append(Vector2(spacing/2+cos(angle)*15,entry.size-12+sin(angle)*3))
  shadow.polygon = vertices
  shadow.color = Color(0,0,0,0.25)
  target.add_child(shadow)
  var sprite = picture(target,atlas,Rect2((spacing-entry.size)/2,0,entry.size,entry.size))
  sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
  if a.down: sprite.modulate = Color(0.55,0.55,0.55)
  var visual = {"node":sprite,"target":target,"destination":bounds.position,"id":a.id,"offset":a.id%8,"sheet":sheet,"size":entry.size,"ground":entry.size-12}
  target.set_meta("actor_visual",visual)
  position_actor_sprite(visual)
  actor_buttons.append(visual)
  if scent_health:
   var bar_width = minf(34.0,spacing*0.48)
   rect(target,Rect2((spacing-bar_width)/2,entry.size-11,bar_width,8),Color("290d0d"))
   rect(target,Rect2((spacing-bar_width)/2,entry.size-11,bar_width*clampf(float(a.hp)/sim.max_hp(a),0,1),8),Color("c63f37"))
  if not _active_speech(a).is_empty(): speaking.append({"actor":a,"bounds":bounds})
 for entry in speaking: _speech_bubble(actors_layer,entry.actor,entry.bounds)

func _update_actor_tooltip() -> void:
 var hovered = get_viewport().gui_get_hovered_control()
 var show_tooltip = modal.is_empty() and not context_open and not sim.player().down and not sim.sleeping
 if not show_tooltip or not is_instance_valid(hovered) or not hovered.is_inside_tree() or not hovered.has_meta("actor_tooltip"):
  if is_instance_valid(actor_tooltip): actor_tooltip.hide()
  return
 if not is_instance_valid(actor_tooltip):
  actor_tooltip = PanelContainer.new()
  actor_tooltip.name = "ActorTooltip"
  actor_tooltip.z_index = 1900
  actor_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
  var style = StyleBoxFlat.new()
  style.bg_color = INK
  style.border_color = GOLD
  style.set_border_width_all(1)
  style.set_content_margin_all(7)
  actor_tooltip.add_theme_stylebox_override("panel",style)
  actor_tooltip_label = Label.new()
  actor_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
  actor_tooltip_label.add_theme_color_override("font_color",CREAM)
  actor_tooltip_label.add_theme_font_size_override("font_size",16)
  actor_tooltip.add_child(actor_tooltip_label)
  add_child(actor_tooltip)
 var text: String = hovered.get_meta("actor_tooltip")
 if actor_tooltip_label.text != text:
  actor_tooltip_label.text = text
  actor_tooltip.reset_size()
 actor_tooltip_label.add_theme_color_override("font_color",Color("b7ef9e") if hovered.get_meta("actor_infected",false) else CREAM)
 var at = get_local_mouse_position() + Vector2(14,18)
 var limit = get_viewport_rect().size - actor_tooltip.size
 actor_tooltip.position = at.clamp(Vector2.ZERO,limit.max(Vector2.ZERO))
 actor_tooltip.show()

func _can_choose_mall_store(p: Dictionary) -> bool:
 return p.human and not p.down and p.inside and sim.current_block(p).type == "mall" and sim.has_skill(p,"shopping")

func _mall_store_dropdown(current: String) -> OptionButton:
 var stores := OptionButton.new()
 stores.accessibility_name = "Mall store"
 var choices: Array = C.MALL_STORES.keys()
 choices.push_front("")
 for store: String in choices:
  stores.add_item("General mall search" if store.is_empty() else C.pretty(store))
  var index := stores.item_count-1
  stores.set_item_metadata(index,store)
  if store == current: stores.select(index)
 return stores

func _actions(options: Array) -> void:
 var p: Dictionary = sim.player()
 if sim.sleeping:
  actions_bottom = 940
  return
 if _can_choose_mall_store(p):
  var stores := _mall_store_dropdown(mall_store)
  stores.name = "ModernMallStore"
  stores.position = Vector2(1110,125)
  stores.size = Vector2(300,28)
  stores.item_selected.connect(func(index): mall_store = str(stores.get_item_metadata(index)))
  page.add_child(stores)
 var slot = 0
 for option in options:
  var span = 2 if option[0] in ["jump","manufacture","scan"] else 1
  if slot%10+span > 10: slot += 10-slot%10
  _action_button(option[0],option[1],Rect2(400+(slot%10)*102,944+(slot/10)*31,span*102-4,28),option[2],option[3])
  slot += span
 actions_bottom = 944+ceili(float(slot)/10)*31

func _action_options(actor_id: int) -> Array:
 if sim.sleeping: return []
 var p: Dictionary = sim.player()
 var options: Array = []
 if p.down:
  options = [["stand","Stand up",-1]]
 elif p.human:
  options = [["leave" if p.inside else "enter", "Leave" if p.inside else "Enter", -1], ["search","Search",-1], ["attack","Attack",actor_id], ["heal","Heal self",0], ["heal","Heal ally",actor_id], ["revive","Revive",actor_id], ["barricade","Barricade" if sim.has_skill(p,"construction") else "Use pipe",-1], ["repair","Repair building" if sim.current_block(p).ruin >= 3 else "Repair the room",-1], ["repair_generator","Fix generator",-1], ["dump","Dump body",actor_id], ["close","Close doors",-1], ["request","Ask supplies",actor_id], ["reload","Reload",-1], ["break","Break cades",-1], ["generator","Install gen.",-1], ["fuel","Fuel gen.",-1], ["scan","Access NecroNet",-1], ["manufacture","Manufacture syringe",-1]]
 else:
  options = [["leave" if p.inside else "enter", "Leave" if p.inside else "Enter", -1], ["attack","Claws",actor_id,{"unarmed":true}], ["bite","Bite",actor_id], ["close","Close doors",-1], ["break","Break cades",-1], ["ruin" if sim.current_block(p).get("ransack_hits",0) >= 5 else "ransack", "Ruin building" if sim.current_block(p).get("ransack_hits",0) >= 5 else "Ransack",-1], ["destroy_generator","Smash gen.",-1]]
  var weapon = sim.item_by_uid(p,p.equipped)
  if not weapon.is_empty() and weapon.kind in C.ZOMBIE_MELEE_ITEMS: options.append(["attack","Swing weapon",actor_id])
 if not p.down:
  if p.inside and sim.current_block(p).type in C.TALL_BUILDINGS: options.append(["jump","Jump from a window",-1])
  options.append_array([["say","Speak",-1],["scout","Scout shelter",-1],["extract","DNA sample",actor_id],["tag","Spray tag",-1],["install_radio","Set up radio",-1],["repair_radio","Fix radio",-1],["broadcast","Broadcast",-1],["phone","Phone",actor_id],["tune","Tune receiver",-1],["tune_transmitter","Tune transmitter",-1],["lookout","Binoculars",-1],["view_map","Open map",-1],["locate","GPS",-1],["feed","Feed",actor_id],["drag","Drag prey",actor_id],["groan","Groan",-1],["bellow","Bellow",-1],["gesture","Gesture",actor_id],["smell","Scent death",-1],["destroy_radio","Smash radio",-1],["smash_decorations","Smash decor",-1],["flare","Signal flare",-1]])
 var available: Array = []
 for option in options:
  var command: String = option[0]
  var target: int = option[2]
  var data: Dictionary = option[3] if option.size() > 3 else {}
  if command == "broadcast": data = {"frequency":sim.suggested_transmit_frequency(p)}
  if sim.action_feedback(p,command,target,data,true).is_empty():
   available.append([command,option[1],target,data,sim.cost(p,command,target,data)])
 return available

func _timing_text() -> String:
 if sim.sleeping: return _sleep_timing_text(sim.player().ap)
 if sim.player().down and sim.time_speed() > 1: return "DOWN · Recovering to stand"
 if resting: return "REST  ·  %d / %d AP" % [sim.player().ap,rest_target]
 var remaining = sim.player().busy_until-sim.now()
 if remaining > 0: return "Recovering: %.2fs  ·  %s" % [remaining,C.pretty(sim.player().last_action)]
 return "READY"

func _sleep_timing_text(ap: int) -> String:
 return "SLEEP  ·  %d / 50 AP" % ap

func _action_button(command: String, text: String, bounds: Rect2, target: int = -1, data: Dictionary = {}) -> void:
 if command == "broadcast" and not data.has("frequency"): data = {"frequency":sim.suggested_transmit_frequency(sim.player())}
 if not sim.action_feedback(sim.player(),command,target,data,true).is_empty(): return
 var ap_cost = sim.cost(sim.player(),command,target,data)
 var caption = text + (" · %d" % ap_cost if ap_cost > 0 else "")
 var node = button(page,caption,bounds,_perform_control_action.bind(command,target,data),false,"action/%s/%s/%s/%s" % [command,target,data,bounds.position])
 node.add_theme_font_size_override("font_size", 14)
 var caption_size = 14
 while caption_size > 11 and theme.default_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,caption_size).x > bounds.size.x-10: caption_size -= 1
 node.add_theme_font_size_override("font_size",caption_size)
 node.clip_text = true
 node.size = bounds.size
 var why = sim.action_feedback(sim.player(),command,target,data)
 node.disabled = not why.is_empty() or paused or resting
 var tip = "%d AP" % ap_cost
 node.tooltip_text = why if not why.is_empty() else tip
 action_controls.append({"node":node,"command":command,"target":target,"data":data,"tip":tip})

func _log() -> void:
 if sim.player().down or sim.sleeping:
  var darkness = rect(page,Rect2(1440,88,460,946),Color.BLACK)
  darkness.name = "DarkDialogue"
  if is_instance_valid(log_view): log_view.text = ""
  return
 rect(page,Rect2(1440,88,460,946),PANEL,Color("4e5847"))
 label(page,"DIALOGUE & ACTIVITY",Rect2(1452,96,285,26),19,GOLD)
 button(page,"History",Rect2(1794,96,94,26),func(): open_modal("history"))
 for i in range(4):
  var choice = ["All","You","Allies","Hostiles"][i]
  button(page,choice,Rect2(1452+i*110,132,104,28),func(): log_filter = choice; _update_log(); refresh(),log_filter == choice)
 if not is_instance_valid(log_view):
  log_view = RichTextLabel.new()
  log_view.name = "DialogueFeed"
  log_view.add_theme_color_override("default_color",CREAM)
  log_view.bbcode_enabled = true
  log_view.scroll_following = true
  log_view.meta_clicked.connect(_on_feed_meta)
  add_child(log_view)
 log_view.position = Vector2(1454,172)
 log_view.size = Vector2(432,848)
 log_view.add_theme_font_size_override("normal_font_size",18)
 _update_log()

func _update_log() -> void:
 if not is_instance_valid(log_view): return
 var hidden: bool = _sleep_progress.down or _sleep_progress.sleeping if _sleep_sim.is_started() else sim.player().down or sim.sleeping
 if hidden:
  log_view.text = ""
  log_view.visible = false
  return
 var bar = log_view.get_v_scroll_bar()
 var was_at_end = bar.value >= bar.max_value-bar.page-3
 var old_scroll = bar.value
 var content = feed.format_rows(feed.rows,log_filter)
 if log_view.text == content: return
 log_view.scroll_following = was_at_end
 log_view.text = content
 if not was_at_end: bar.set_deferred("value",old_scroll)

func _on_feed_meta(meta: Variant) -> void:
 var value: String = str(meta)
 if not value.begins_with("dna:") or not value.trim_prefix("dna:").is_valid_int(): return
 _join_sleep_thread()
 if sim.player().down or sim.sleeping: return
 var event_id: int = int(value.trim_prefix("dna:"))
 for event: Dictionary in sim.messages:
  if int(event.id) != event_id or event.actor != 0 or event.action != "extract": continue
  if not event.get("dna_report") is Dictionary: return
  dna_report = event.dna_report.duplicate(true)
  dna_report.minute = int(event.minute)
  open_modal("dna")
  return

func _scene_snapshot() -> Control:
 var snapshot = Control.new()
 snapshot.size = ENVIRONMENT_RECT.size
 snapshot.mouse_filter = Control.MOUSE_FILTER_IGNORE
 rect(snapshot,Rect2(Vector2.ZERO,ENVIRONMENT_RECT.size),INK).mouse_filter = Control.MOUSE_FILTER_IGNORE
 for name in ["EnvironmentArt","SceneActors"]:
  var source = page.get_node_or_null(name)
  if source == null: continue
  var copy: Control = source.duplicate(0)
  copy.position = Vector2.ZERO
  _ignore_snapshot_input(copy)
  snapshot.add_child(copy)
 return snapshot

func _ignore_snapshot_input(node: Node) -> void:
 if node is Control: node.mouse_filter = Control.MOUSE_FILTER_IGNORE
 for child in node.get_children(): _ignore_snapshot_input(child)

func _start_scene_transition(previous: Control, command: String, direction: Vector2) -> void:
 _clear_scene_transition()
 var next = _scene_snapshot()
 var mask = Control.new()
 mask.name = "LocationTransition"
 mask.position = ENVIRONMENT_RECT.position
 mask.size = ENVIRONMENT_RECT.size
 mask.clip_contents = true
 mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(mask)
 rect(mask,Rect2(Vector2.ZERO,ENVIRONMENT_RECT.size),Color.BLACK).mouse_filter = Control.MOUSE_FILTER_IGNORE
 mask.add_child(previous)
 mask.add_child(next)
 scene_transition = {"mask":mask,"previous":previous,"next":next,"command":command,"direction":direction,"since":animation_time,"duration":0.26 if command == "move" else 0.38}
 _animate_scene_transition()

func _animate_scene_transition() -> void:
 if scene_transition.is_empty(): return
 var progress = clampf((animation_time-float(scene_transition.since))/float(scene_transition.duration),0.0,1.0)
 if progress >= 1.0:
  _clear_scene_transition()
  return
 var previous: Control = scene_transition.previous
 var next: Control = scene_transition.next
 if scene_transition.command == "move":
  next.position = scene_transition.direction*ENVIRONMENT_RECT.size*(1.0-progress)
 else:
  previous.modulate.a = 1.0-clampf(progress*2.0,0.0,1.0)
  next.modulate.a = clampf(progress*2.0-1.0,0.0,1.0)
  var from_zoom = 1.0 if scene_transition.command == "enter" else INTERIOR_ZOOM
  var to_zoom = INTERIOR_ZOOM if scene_transition.command == "enter" else 1.0
  var zoom = lerpf(from_zoom,to_zoom,progress)
  for snapshot in [previous,next]:
   var artwork = snapshot.get_node_or_null("EnvironmentArt/Artwork")
   if artwork != null: artwork.scale = Vector2.ONE*zoom

func _clear_scene_transition() -> void:
 if not scene_transition.is_empty() and is_instance_valid(scene_transition.get("mask")):
  scene_transition.mask.queue_free()
 scene_transition.clear()

func dispatch(command: String, target: int = -1, data: Dictionary = {}) -> void:
 if paused or resting or not modal.is_empty(): return
 if command == "lookout" and sim.player().inside and not data.has("direction"):
  var why = sim.action_feedback(sim.player(),command)
  if why.is_empty(): open_modal("binocular_compass")
  else:
   notice = why
   refresh()
  return
 var classic: bool = _uses_classic_interface()
 if command == "search" and not data.has("store"):
  data = {"store":classic_mall_store if classic else mall_store}
 var previous_scene: Control
 if not classic and command in ["move","enter","leave"] and sim.action_feedback(sim.player(),command,target,data).is_empty():
  previous_scene = _scene_snapshot()
 var result = sim.act(command,target,data)
 if result.ok and classic:
  classic_report = command if command in ["smell","scan"] else ""
  if command in ["say","broadcast"]:
   var input := page.find_child("ClassicText_"+command,true,false) as LineEdit
   if input != null: input.clear()
   classic_drafts.erase(command)
 if result.ok and command == "view_map":
  open_city_map()
  return
 notice = result.message if not result.ok else (sim.messages.back().text if not sim.messages.is_empty() else "")
 feed.ingest(sim.messages)
 if result.ok and command == "smell" and not classic: modal = "scent_death"
 elif result.ok and command == "scan" and not classic: modal = "necronet"
 elif result.ok and command == "lookout": modal = "binocular_survey"
 elif result.ok and command == "locate": modal = "intelligence"
 refresh()
 if is_instance_valid(previous_scene):
  if result.ok and not sim.player().down:
   _start_scene_transition(previous_scene,command,Vector2(data.get("dx",0),data.get("dy",0)))
  else: previous_scene.queue_free()

func begin_sleep() -> void:
 if paused or _sleep_sim.is_started() or not modal.is_empty(): return
 var rejection = sim.begin_sleep()
 if rejection.is_empty(): _clear_simulation_backlog()
 notice = rejection if not rejection.is_empty() else sim.last_rest_notice
 _show_recovery_state()

func begin_rest(amount: int) -> void:
 if paused or _sleep_sim.is_started() or not modal.is_empty(): return
 var rejection = sim.begin_rest(amount)
 if rejection.is_empty(): _clear_simulation_backlog()
 notice = rejection if not rejection.is_empty() else sim.last_rest_notice
 _show_recovery_state()

func _cancel_recovery() -> void:
 _join_sleep_thread()
 if not sim.resting: return
 sim.stop_rest("You wake up." if sim.sleeping else "Rest cancelled.")
 notice = sim.last_rest_notice
 _show_recovery_state()

func _show_recovery_state() -> void:
 feed.ingest(sim.messages)
 _refresh_dashboard()
 _update_action_controls()
 _update_log()

func _save() -> void:
 _show_slots(true)

func _load() -> void:
 _show_slots(false)

func _quicksave() -> void:
 var message := "Quicksave requires a save slot"
 if not last_save_slot.is_empty():
  _join_sleep_thread()
  message = "Game saved" if sim.save_to(last_save_slot) == OK else "Could not save."
 quicksave_notice.text = message
 quicksave_notice.visible = true
 quicksave_notice_remaining = 3.0

func _show_slots(saving: bool) -> void:
 if is_instance_valid(slot_chooser): return
 _join_sleep_thread()
 slot_chooser = SaveSlots.new()
 slot_chooser.base_path = save_path
 slot_chooser.saving = saving
 slot_chooser.closed.connect(_close_slots)
 slot_chooser.selected.connect(func(path): _select_slot(path,saving))
 slot_chooser.z_index = 2000
 add_child(slot_chooser)

func _close_slots() -> void:
 slot_chooser.queue_free()
 slot_chooser = null

func _select_slot(path: String, saving: bool) -> void:
 _close_slots()
 if saving:
  if resting: sim.stop_rest()
  var error := sim.save_to(path)
  if error == OK: last_save_slot = path
  notice = "Game saved." if error == OK else "Could not save."
  refresh()
  return
 var result := sim.load_from(path)
 notice = "Loaded your neighbourhood." if result.is_empty() else result
 if result.is_empty():
  last_save_slot = path
  _reset_session_view()
 refresh()

func _reset_session_view() -> void:
 _clear_scene_transition()
 if is_instance_valid(damage_overlay):
  damage_overlay.splashes.clear()
  damage_overlay.queue_redraw()
 _clear_simulation_backlog()
 map_origin = Vector2i(-1,-1)
 city_overview = false
 inventory_page = 0
 actor_visuals.clear()
 selected_actor = -1
 selected_item = -1
 classic_selected_item = -1
 classic_attack_target = -1
 classic_attack_weapon = CLASSIC_UNARMED
 classic_item_target_id = -1
 classic_action_targets.clear()
 classic_drafts.clear()
 classic_report = ""
 classic_look_direction = "north"
 classic_drop_uid = -1
 classic_mall_store = ""
 mall_store = "drugstore"
 feed.reset(sim.messages)
 if game_music: game_music.restart_playlist()

func open_modal(which: String) -> void:
 _join_sleep_thread()
 if resting and which != "settings": sim.stop_rest()
 if which == "help":
  tutorial_step = 0
  tutorial_opening = false
  tutorial_appendix = false
  appendix_side = "human"
  which = "tutorial"
 modal = which
 refresh()

func _tutorial_modal() -> void:
 if tutorial_appendix:
  _skill_appendix()
  return
 var p = sim.player()
 var site = sim.current_block(p)
 var origin: String = {
  "Private":"Your last orders brought you to a military post.",
  "Medic":"You remember treating casualties before everything went dark.",
  "Scout":"You were preparing to reconnoitre the city.",
  "Doctor":"You remember the hospital and the patients you could not save.",
  "NecroTech Lab Assistant":"The lab's research was never meant to escape these walls.",
  "Consumer":"The shops were crowded when the outbreak reached you.",
  "Police Officer":"You were on duty when the calls stopped.",
  "Firefighter":"Your last call ended in darkness.",
  "Corpse":"The last thing you remember is dying. Now you are moving again."
 }.get(p.job, "You wake in a city under quarantine.")
 var pages: Array = []
 if tutorial_opening:
  pages.append(["YOU WAKE", "%s\n\nYou awaken inside %s, in %s. Take a moment to look around. The city is still dangerous; this guide pauses it while you read." % [origin, site.name, sim.suburb_name(p)]])
 else:
  pages.append(["FIELD GUIDE", "Use this guide to review movement, actions, energy and experience. Its advice reflects your current form.\n\nThe city is paused while you read."])
 if p.human:
  pages.append(["LOOK AND MOVE", "The 3×3 map at the upper left shows nearby blocks. Click a neighbouring block or use WASD / arrow keys; Q, E, Z and C move diagonally.\n\nUse Leave to go outside and Enter to shelter inside. Some barricades block entry. The larger Map [M] helps you plan a route."])
  pages.append(["SUPPLIES AND PEOPLE", "Use Search inside buildings to find supplies; searches can fail. Select an item in your inventory to see how to use or equip it.\n\nSelect a nearby person to see available actions. Attack enemies with a weapon; heal injured people with a first aid kit when you can. Actions and their availability depend on your equipment and skills."])
  pages.append(["ENERGY AND EXPERIENCE", "Actions cost AP, shown beside their buttons. AP recovers over time; R starts a rest, and danger can interrupt it. Space pauses the game.\n\nSuccessful attacks and useful actions such as healing can earn XP. Open Skills to see what you can learn and its cost. Your starting occupation gives you equipment and a skill to build on."])
 else:
  pages.append(["LOOK AND MOVE", "The 3×3 map at the upper left shows nearby blocks. Click a neighbouring block or use WASD / arrow keys; Q, E, Z and C move diagonally.\n\nUse Leave and Enter to move between the street and buildings. Barricades can prevent entry: use Break cades when available. Map [M] shows the wider city."])
  pages.append(["THE HUNGER", "Select a nearby living person, then use Claws or Bite when available. Attacks can miss, and dangerous survivors fight back. Ransack an accessible building to damage it.\n\nIf you are down, recover enough AP and use Stand up. Death and revival do not erase your identity, XP or skills."])
  pages.append(["ENERGY AND EXPERIENCE", "Actions cost AP, shown beside their buttons. AP recovers over time; R starts a rest, and danger can interrupt it. Space pauses the game.\n\nSuccessful attacks and breaking barricades can earn XP. Open Skills to spend XP on zombie abilities. Your human and zombie skills share the same XP pool."])
 pages.append(["YOUR FIRST STEPS", "Explore nearby blocks, watch your health and AP, and choose your encounters carefully. The activity feed records what happens around you.\n\nOpen Help at any time for a controls reference. Press Space to pause or resume, and Esc for Settings."])
 var current: Array = pages[tutorial_step]
 label(overlay, "%s  /  %d OF %d" % [current[0], tutorial_step + 1, pages.size()], Rect2(140,170,1100,45), 28, GOLD)
 var body = label(overlay, current[1], Rect2(140,235,1120,400), 25, CREAM)
 body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 button(overlay,"Appendix: Skills",Rect2(530,770,270,48),func(): tutorial_appendix = true; refresh())
 if tutorial_step > 0:
  button(overlay,"Back",Rect2(140,770,160,48),func(): tutorial_step -= 1; refresh())
 button(overlay,("Enter Malton" if tutorial_opening else "Close guide") if tutorial_step == pages.size()-1 else "Next",Rect2(1080,770,220,48),func():
  if tutorial_step == pages.size()-1: modal = ""
  else: tutorial_step += 1
  refresh())

func _skill_appendix() -> void:
 label(overlay, "APPENDIX / SKILLS", Rect2(140,170,850,40), 28, GOLD)
 for side in ["human", "zombie"]:
  var choice: String = side
  button(overlay, "%s skills" % choice.capitalize(), Rect2(140 if choice == "human" else 330,225,175,42), func(): appendix_side = choice; refresh(), appendix_side == choice)
 var entries: Array[String] = []
 for key in C.SKILLS:
  var skill: Dictionary = C.SKILLS[key]
  if skill.side != appendix_side: continue
  var details: String = skill.description
  if not str(skill.requires).is_empty(): details += "\nRequires: " + C.SKILLS[skill.requires].name + "."
  if int(skill.min_level) > 0: details += "\nMinimum level: %d." % int(skill.min_level)
  entries.append("%s\n%s" % [skill.name, details])
 var list := RichTextLabel.new()
 list.name = "SkillAppendix"
 list.position = Vector2(140,285)
 list.size = Vector2(1140,465)
 list.add_theme_font_size_override("normal_font_size", 22)
 list.add_theme_color_override("default_color", CREAM)
 list.text = "\n\n".join(entries)
 overlay.add_child(list)
 button(overlay, "Back to guide", Rect2(140,770,220,48), func(): tutorial_appendix = false; refresh())

func _modal() -> void:
 if modal == "settings":
  var menu := SettingsMenu.new()
  menu.name = "SettingsMenu"
  menu.z_index = 2000
  menu.closed.connect(func(): modal = ""; refresh())
  overlay = menu
  page.add_child(menu)
  return
 overlay = Control.new()
 overlay.z_index = 2000
 overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 overlay.mouse_filter = Control.MOUSE_FILTER_STOP
 page.add_child(overlay)
 overlay.position = Vector2(240,60)
 rect(overlay, Rect2(-240,-60,1920,1080), Color(0.01,0.03,0.02,0.92))
 rect(overlay, Rect2(100,80,1240,800), PANEL, GOLD)
 if modal != "quit":
  label(overlay, {"tutorial":"AWAKENING / FIELD GUIDE" if tutorial_opening else "FIELD GUIDE", "map":sim.world_title.to_upper()+" / FIELD MAP", "skills":"SKILLS / " + ("HUMAN" if sim.player().human else "ZOMBIE"), "history":"EVENT HISTORY / PAUSED", "restart":"NEW GAME / WORLD SETUP", "jump":"LEAVE HUMAN LIFE BEHIND?","message":"COMMUNICATION","intelligence":"FIELD INTELLIGENCE","scent_death":"SCENT DEATH","necronet":"NECRONET SCAN","binocular_compass":"ROOFTOP BINOCULARS","binocular_survey":"BINOCULAR SURVEY","dna":"DNA SAMPLE / SKILL REPORT","actor_skills":"PERSONNEL / SKILL RECORD"}[modal], Rect2(130,99,1050,48), 32, GOLD)
 button(overlay, "Close [Esc]", Rect2(1170,103,140,38), func(): modal = ""; refresh())
 if modal == "tutorial": _tutorial_modal()
 elif modal == "message": _message_modal()
 elif modal == "intelligence":
  var report = RichTextLabel.new()
  report.position = Vector2(140,170)
  report.size = Vector2(1160,670)
  report.text = sim.sense_report
  overlay.add_child(report)
 elif modal == "scent_death": _scent_death_modal()
 elif modal == "necronet": _necronet_modal()
 elif modal == "binocular_compass": _binocular_compass_modal()
 elif modal == "binocular_survey": _binocular_survey_modal()
 elif modal == "map": _map_modal()
 elif modal == "skills": _skills_modal()
 elif modal == "dna": _dna_report_modal()
 elif modal == "actor_skills": _actor_skills_modal()
 elif modal == "history" and sim.player().down:
  rect(overlay,Rect2(130,160,1180,690),Color.BLACK)
  label(overlay,"You cannot observe any activity while down.",Rect2(160,420,1100,50),24,MUTED)
 elif modal == "history":
  for i in range(4):
   var choice = ["All","You","Allies","Hostiles"][i]
   button(overlay,choice,Rect2(140+i*160,164,150,35),func(): history_filter = choice; refresh(),history_filter == choice)
  label(overlay,"Last 1,000 local events • exact order • no routine-event summaries",Rect2(140,210,1150,30),20,MUTED)
  var history = RichTextLabel.new()
  history.position = Vector2(140,255)
  history.size = Vector2(1160,590)
  history.bbcode_enabled = true
  history.meta_clicked.connect(_on_feed_meta)
  history.scroll_following = true
  history.text = feed.format_rows(sim.messages,history_filter)
  overlay.add_child(history)
 elif modal == "quit":
  var question = label(overlay,"EMBRACE COWARDICE?",Rect2(130,205,1180,90),64,GOLD)
  question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  var warning = label(overlay,"Unsaved changes will be lost.",Rect2(130,300,1180,36),24,CREAM)
  warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  button(overlay,"Quit to Menu",Rect2(380,350,300,60),func():
   if get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
    modal = ""
    notice = "Could not return to the main menu."
    refresh())
  button(overlay,"Quit to Desktop",Rect2(750,350,300,60),func(): get_tree().quit())
 elif modal == "restart": _new_game_modal()
 elif modal == "jump":
  label(overlay,"Jumping from the window kills your survivor. You can spend AP to stand as a zombie.",Rect2(140,230,1140,60),24)
  button(overlay,"Jump from a window · 1 AP",Rect2(140,340,350,50),func(): modal = ""; dispatch("jump"),true)

func _binocular_compass_modal() -> void:
 var cost = sim.cost(sim.player(),"lookout")
 label(overlay,"Choose a direction to survey nine blocks for %d AP." % cost,Rect2(145,174,1120,38),23,MUTED)
 for direction in C.COMPASS_DIRECTIONS:
  var bearing: Vector2i = C.COMPASS_DIRECTIONS[direction]
  var at = Vector2(620,407)+Vector2(bearing)*Vector2(178,76)
  var choice = button(overlay,direction.capitalize(),Rect2(at,Vector2(164,62)),func():
   modal = ""
   dispatch("lookout",-1,{"direction":direction}))
  choice.name = "Look_"+direction
 label(overlay,"Roof",Rect2(674,422,80,30),24,GOLD)

func _binocular_survey_modal() -> void:
 var p = sim.player()
 var area: Rect2i = sim.binocular_area
 var outdoor: bool = sim.binocular_direction.is_empty()
 var stride = 79.0 if outdoor else 182.0
 var caption = "Street survey · 7 × 7 blocks" if outdoor else "Roof view · %s · 3 × 3 blocks" % sim.binocular_direction.capitalize()
 label(overlay,caption,Rect2(145,162,1050,30),24,GOLD)
 var grid = map_region(overlay,area,Vector2(145,211),stride,true)
 grid.name = "BinocularGrid"
 for y in range(area.position.y,area.end.y):
  for x in range(area.position.x,area.end.x):
   var at = Vector2(Vector2i(x,y)-area.position)*stride
   var valid = x in range(sim.width) and y in range(sim.height)
   var frame = rect(grid,Rect2(at,Vector2.ONE*stride),Color.TRANSPARENT if valid else INK,GOLD if x == p.x and y == p.y else Color("465045"))
   frame.z_index = 1000
   if not valid: continue
   var b = sim.block_at(x,y)
   var humans = 0
   var zombies = 0
   for person in sim.occupants(b,false):
    if person.id == p.id or person.down: continue
    if person.human: humans += 1
    else: zombies += 1
   frame.mouse_filter = Control.MOUSE_FILTER_PASS
   frame.tooltip_text = map_site_tooltip(b)+"\nSurvivors outside  %d · Zombies outside  %d" % [humans,zombies]
   rect(frame,Rect2(2,stride-32,stride-4,30),Color(0.03,0.06,0.05,0.92))
   var name = label(frame,b.name,Rect2(4,stride-33,stride-8,16),12)
   name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
   label(frame,"%d H · %d Z" % [humans,zombies],Rect2(4,stride-18,stride-8,17),12,RED if zombies > 0 else GREEN)
 label(overlay,"Hover a block for barricades, power, damage and outdoor population.",Rect2(725,211,490,42),17,MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 if not outdoor: return
 label(overlay,"Skyline landmarks",Rect2(725,276,480,32),24,GOLD)
 var landmarks = sim.skyline_landmarks(p)
 if landmarks.is_empty():
  label(overlay,"No landmarks on the nearby skyline.",Rect2(725,316,490,30),18,MUTED)
  return
 var scroll = ScrollContainer.new()
 scroll.position = Vector2(725,316)
 scroll.size = Vector2(510,433)
 scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
 overlay.add_child(scroll)
 var listing = VBoxContainer.new()
 listing.custom_minimum_size.x = 480
 scroll.add_child(listing)
 for i in range(landmarks.size()):
  var landmark = landmarks[i]
  var line = "%s · %d %s %s" % [landmark.site.name,landmark.distance,"block" if landmark.distance == 1 else "blocks",landmark.bearing]
  var entry = label(listing,line,Rect2(0,0,480,30),17,CREAM)
  entry.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _necronet_color(kind: String) -> Color:
 match kind:
  "street": return Color("666b6c")
  "hospital": return Color("f4c1c7")
  "infirmary": return Color("e4a9bc")
  "police_department": return Color("a4ace7")
  "necrotech_lab": return Color("f5e79e")
  "fire_station": return Color("ee8c79")
  "park": return Color("a2c691")
  "zoo_ground": return Color("83ad8b")
  "warehouse": return Color("b69c82")
  "office": return Color("c8ced6")
  "": return INK
 var index = (C.BUILDINGS+C.OUTDOORS).find(kind)
 return Color.from_hsv(fposmod(index*0.618034,1.0),0.22+(index%3)*0.07,0.74+(index%4)*0.06)

func _necronet_modal() -> void:
 label(overlay,sim.scan_report+"   ·   %d minutes ago" % (sim.minute-sim.scan_minute),Rect2(145,160,1120,33),21,MUTED)
 var types := _draw_necronet_grid(overlay,Vector2(145,211),60)
 label(overlay,"Block types",Rect2(725,211,470,31),24,GOLD)
 types.sort()
 for i in range(types.size()):
  var at = Vector2(725+(i%2)*260,251+(i/2)*23)
  rect(overlay,Rect2(at,Vector2(16,16)),_necronet_color(types[i]),INK)
  label(overlay,C.pretty(types[i]),Rect2(at+Vector2(23,-3),Vector2(226,23)),16,CREAM)
 label(overlay,"Gold outline marks the lab used for this scan.",Rect2(145,768,820,29),19,MUTED)

func _draw_necronet_grid(parent: Control, at: Vector2, stride: int) -> Array[String]:
 var grid = Control.new()
 grid.name = "NecroNetGrid"
 grid.position = at
 parent.add_child(grid)
 var types: Array[String] = []
 for i in range(sim.scan_cells.size()):
  var cell = sim.scan_cells[i]
  var edge = GOLD if i == 40 else INK
  var tile = rect(grid,Rect2((i%9)*stride,(i/9)*stride,stride-2,stride-2),_necronet_color(cell.type),edge)
  if i == 40: tile.get_theme_stylebox("panel").set_border_width_all(3 if stride >= 40 else 2)
  if int(cell.site) < 0: continue
  if cell.type not in types: types.append(cell.type)
  var site = sim.blocks[int(cell.site)]
  tile.mouse_filter = Control.MOUSE_FILTER_PASS
  tile.tooltip_text = "%s [%d, %d]\n%s · Tagged zombies  %d" % [site.name,site.x,site.y,C.pretty(cell.type),int(cell.count)]
  if cell.count > 0:
   var count = label(tile,str(int(cell.count)),Rect2(2,2,stride-6,stride-6),maxi(12,stride*2/5),INK)
   count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
   count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 return types

func _scent_death_modal() -> void:
 label(overlay,"You take in the rot and decay in the air around you.",Rect2(145,160,1120,30),21,MUTED)
 _draw_scent_death_grid(overlay,Vector2(145,205),48)
 label(overlay,"Red · Dead bodies",Rect2(725,220,460,36),24,RED)
 label(overlay,"Green · Standing zombies",Rect2(725,270,460,36),24,GREEN)
 label(overlay,"Mixed colours · Both are present",Rect2(725,320,500,36),24,GOLD)
 label(overlay,"Gold marker · Your block",Rect2(725,370,460,36),20,CREAM)
 label(overlay,"Brighter squares indicate higher counts.\nHover a square for the breakdown.",Rect2(725,427,530,70),20,MUTED)

func _draw_scent_death_grid(parent: Control, at: Vector2, stride: int) -> void:
 var grid = Control.new()
 grid.name = "ScentDeathGrid"
 grid.position = at
 parent.add_child(grid)
 for i in range(sim.scent_heatmap.size()):
  var cell = sim.scent_heatmap[i]
  var red = 0.025 + 0.94*(1.0-pow(0.76,cell.bodies))
  var green = 0.025 + 0.94*(1.0-pow(0.76,cell.zombies))
  var color = Color(red,green,0.018) if cell.valid else Color.BLACK
  var edge = GOLD if i == 60 else Color("111713")
  var tile = rect(grid,Rect2((i%11)*stride,(i/11)*stride,stride-1,stride-1),color,edge)
  if not cell.valid: continue
  tile.mouse_filter = Control.MOUSE_FILTER_PASS
  tile.tooltip_text = "%s [%d, %d]\nStanding zombies  %d · Dead bodies  %d\nRevivifying  %d" % [sim.block_at(cell.x,cell.y).name,cell.x,cell.y,cell.zombies,cell.bodies,cell.revivifying]
  if i == 60:
   var dot: int = maxi(3,stride/7)
   rect(tile,Rect2((stride-dot)/2,(stride-dot)/2,dot,dot),GOLD)

func _classic_inline_report(layer: Control, at: Vector2) -> void:
 var report := Control.new()
 report.name = "ClassicReport"
 report.position = at
 layer.add_child(report)
 var close := _classic_button(report,"Close",Rect2(900,0,86,28),func():
  classic_report = ""
  refresh())
 close.name = "ClassicReportClose"
 if classic_report == "scan":
  label(report,"NecroNet · "+sim.scan_report,Rect2(0,0,880,25),17,CLASSIC_INK)
  _draw_necronet_grid(report,Vector2(0,28),26)
  label(report,"Gold outline · Scanning lab",Rect2(254,29,470,28),16,CLASSIC_MUTED)
  label(report,"Numbers show DNA-tagged standing zombies.",Rect2(254,59,600,28),16,CLASSIC_MUTED)
 else:
  label(report,"Scent Death",Rect2(0,0,880,25),17,CLASSIC_INK)
  _draw_scent_death_grid(report,Vector2(0,28),21)
  label(report,"Red · Bodies     Green · Standing zombies",Rect2(254,29,605,28),16,CLASSIC_MUTED)
  label(report,"Gold marker · Your block",Rect2(254,59,435,28),16,CLASSIC_MUTED)

func map_site_tooltip(b: Dictionary, show_entrance: bool = true) -> String:
 var text = "%s\n%s" % [b.name,C.pretty(sim.visible_type(b,sim.player()))]
 if sim.is_building(b):
  if show_entrance: text += "\n" + sim.exterior_building_clues(b)
  else:
   if b.ruin >= 3: text += "\nThe building has been ruined."
   if sim.powered(b): text += "\nLights are on inside."
 return text

func open_city_map() -> void:
 city_overview = true
 map_origin = Vector2i(-1,-1)
 open_modal("map")

func _map_modal() -> void:
 var p = sim.player()
 if p.down:
  rect(overlay,Rect2(130,160,1180,690),Color.BLACK)
  label(overlay,"Everything is dark. Stand up to see your surroundings.",Rect2(160,420,1100,50),24,MUTED)
  return
 var has_gps = not sim.item_kind(p,"gps_unit").is_empty()
 var has_map = not sim.item_kind(p,"map").is_empty()
 var player_neighbourhood = Vector2i(p.x/10*10,p.y/10*10)
 if map_origin.x < 0: city_overview = true
 if city_overview:
  label(overlay,"Click a neighbourhood to zoom in.",Rect2(135,154,470,30),20,MUTED)
 else:
  button(overlay,"City",Rect2(135,154,180,30),func(): city_overview = true; refresh())
  for i in range(4):
   var direction = [Vector2i(-10,0),Vector2i(10,0),Vector2i(0,-10),Vector2i(0,10)][i]
   button(overlay,["W","E","N","S"][i],Rect2(492+i*62,154,54,30),func(): map_origin = Vector2i(clampi(map_origin.x+direction.x,0,(sim.width-1)/10*10),clampi(map_origin.y+direction.y,0,(sim.height-1)/10*10)); refresh())
 if has_gps:
  var find_x = 1030 if city_overview else 325
  var find_button = button(overlay,"Find me",Rect2(find_x,154,150,30),func(): map_origin = player_neighbourhood; city_overview = false; refresh())
  find_button.name = "FindMe"
 var columns = ceili(sim.width/10.0) if city_overview else 10
 var rows = ceili(sim.height/10.0) if city_overview else 10
 var field_map: Control
 if not city_overview:
  field_map = map_region(overlay,Rect2i(map_origin,Vector2i(10,10)),Vector2(135,196),61,not has_map)
 for y in range(rows):
  for x in range(columns):
   var bx = x*10 if city_overview else map_origin.x+x
   var by = y*10 if city_overview else map_origin.y+y
   if bx >= sim.width or by >= sim.height: continue
   var b = sim.block_at(bx,by)
   var cell_width = 116 if city_overview else 61
   var bounds = Rect2(135+x*cell_width,196+y*61,cell_width-3 if city_overview else 61,58 if city_overview else 61)
   if city_overview:
    var at = Vector2i(bx,by)
    var here = has_gps and at == player_neighbourhood
    var tile = button(overlay,"",bounds,func(): map_origin = at; city_overview = false; refresh(),here)
    tile.name = "Neighbourhood_%d_%d" % [bx,by]
    var neighbourhood_name = b.get("suburb",sim.world_title) if has_map or sim.neighbourhood_visited(bx,by) else "Unknown"
    map_name_label(tile,neighbourhood_name,Rect2(3,5,cell_width-9,48),15)
    tile.tooltip_text = "%s [%d–%d, %d–%d]" % [neighbourhood_name,bx,mini(sim.width-1,bx+9),by,mini(sim.height-1,by+9)]
    if here:
     var outline = rect(tile,Rect2(Vector2.ZERO,bounds.size),Color.TRANSPARENT,Color.RED)
     outline.name = "GPSNeighbourhood"
     outline.get_theme_stylebox("panel").set_border_width_all(2)
     outline.visible = fmod(animation_time,1.0) < 0.5
     tile.tooltip_text += "\nYour neighbourhood"
    continue
   var player_square = has_gps and p.x == bx and p.y == by
   if b.known or has_map or player_square:
    var mark = Control.new()
    mark.position = bounds.position-Vector2(135,196)
    mark.size = Vector2.ONE*61
    mark.tooltip_text = map_site_tooltip(b)
    mark.z_index = 1000
    mark.mouse_filter = Control.MOUSE_FILTER_PASS
    field_map.add_child(mark)
    rect(mark,Rect2(2,35,57,24),Color(0.03,0.06,0.05,0.86))
    map_name_label(mark,b.name,Rect2(3,35,55,24),10)
    if player_square:
     var outline = rect(mark,Rect2(0,0,61,61),Color.TRANSPARENT,Color.RED)
     outline.name = "GPSSquare"
     outline.get_theme_stylebox("panel").set_border_width_all(2)
     outline.visible = fmod(animation_time,1.0) < 0.5
    necrotech_mark(mark,b,Vector2(22,9),14)
   else:
    var unknown = rect(field_map,Rect2(bounds.position-Vector2(135,196),bounds.size),INK)
    unknown.z_index = 1000
    label(unknown,"?",Rect2(20,12,35,35),23,MUTED)
 if city_overview: return
 label(overlay,"NECRONET INTELLIGENCE",Rect2(780,176,510,40),26,GOLD)
 var report = label(overlay,sim.scan_report,Rect2(780,230,510,190),24)
 report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 label(overlay,"Scan age: %d minutes" % (sim.minute-sim.scan_minute) if sim.scan_minute >= 0 else "Not connected",Rect2(780,422,250,35),20,MUTED)
 if not sim.scan_cells.is_empty():
  button(overlay,"View scan",Rect2(1050,422,150,32),func(): open_modal("necronet"))
 var suburb = sim.block_at(map_origin.x,map_origin.y).get("suburb",sim.world_title) if has_map or sim.neighbourhood_visited(map_origin.x,map_origin.y) else "Unknown neighbourhood"
 var gps_hint = "\nBlinking red outline: your location" if has_gps else ""
 var info = label(overlay,"%s · %d × %d blocks\n%s\n\nExplore to reveal local blocks. Use City to choose a suburb, or W/E/N/S to browse.\n\nWarm windows: powered · Broken roofs: ruined%s\nNecroTech Employment reveals the NT logo.\n\nThe scan is a snapshot of tagged zombies, not live tracking." % [sim.world_title,sim.width,sim.height,suburb,gps_hint],Rect2(780,487,510,280),22,MUTED)
 info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _skills_modal() -> void:
 var p = sim.player()
 label(overlay,"%d XP · Level %d · Human and zombie skills persist through death and revival." % [p.xp,sim.level(p)],Rect2(140,153,1140,38),22,CREAM)
 var scroll = ScrollContainer.new()
 scroll.name = "FullSkillTrees"
 scroll.position = Vector2(130,205)
 scroll.size = Vector2(1180,645)
 overlay.add_child(scroll)
 var content = Control.new()
 scroll.add_child(content)
 var height = {"human":0,"zombie":0}
 var tracks = {"military":"Military","science":"Scientific","civilian":"Civilian","scent":"Scent","offensive":"Offensive & Attack","utility":"Utility & Brain"}
 var side = "human" if p.human else "zombie"
 var skills: Array = []
 for track in tracks:
  skills.append_array(C.SKILLS.keys().filter(func(key): return C.SKILLS[key].side == side and (C.SKILLS[key].category == track or (track == "military" and C.SKILLS[key].category == "hunter"))))
 var last_track = ""
 for key in skills:
  var def = C.SKILLS[key]
  var owned = key in p.human_skills or key in p.zombie_skills
  var x = 300
  var track = "military" if def.category == "hunter" else def.category
  if track != last_track:
   label(content,tracks[track].to_upper(),Rect2(x,height[def.side],555,32),23,GOLD)
   height[def.side] += 40
   last_track = track
  var y = height[def.side]
  height[def.side] += 102
  var active = sim.has_skill(p,key)
  label(content,def.name+(" / ACTIVE" if active else " / DORMANT") if owned else def.name,Rect2(x,y,555,27),21,GREEN if owned and active else CREAM)
  var details: String = def.description
  if not str(def.requires).is_empty(): details += " Needs "+C.SKILLS[def.requires].name+"."
  var desc = label(content,details,Rect2(x,y+28,405,70),16,MUTED)
  desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
  var buy = button(content,"Learned" if owned else "%d XP" % sim.skill_cost(p,key),Rect2(x+425,y+32,130,40),func():
   var response = sim.learn(key)
   notice = response if not response.is_empty() else "Learned "+def.name
   refresh())
  buy.disabled = not sim.skill_reason(p,key).is_empty()
  buy.tooltip_text = sim.skill_reason(p,key)
 content.custom_minimum_size = Vector2(1160,maxi(height.human,height.zombie))

func _dna_report_modal() -> void:
 var sampled_minute: int = int(dna_report.get("minute", 0))
 label(overlay, str(dna_report.get("name", "Unknown sample")), Rect2(140,160,1140,36),25,CREAM)
 label(overlay,"Sampled D%d %02d:%02d · Recorded skills at extraction" % [sampled_minute/1440+1,(sampled_minute%1440)/60,sampled_minute%60],Rect2(140,205,1140,32),20,MUTED)
 var scroll := ScrollContainer.new()
 scroll.name = "DnaSkillReport"
 scroll.position = Vector2(140,255)
 scroll.size = Vector2(1160,590)
 overlay.add_child(scroll)
 var content := Control.new()
 scroll.add_child(content)
 var y: int = 0
 var sampled: Array = dna_report.get("skills", []) if dna_report.get("skills", []) is Array else []
 for side: String in ["human", "zombie"]:
  label(content,side.to_upper()+" SKILLS",Rect2(0,y,1100,34),24,GOLD)
  y += 42
  var count: int = 0
  for key in sampled:
   if not C.SKILLS.has(key) or C.SKILLS[key].side != side: continue
   var def: Dictionary = C.SKILLS[key]
   label(content,def.name,Rect2(10,y,1090,30),21,CREAM)
   var description := label(content,def.description,Rect2(10,y+32,1090,58),18,MUTED)
   description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
   y += 96
   count += 1
  if count == 0:
   label(content,"None detected.",Rect2(10,y,1090,32),20,MUTED)
   y += 45
  y += 16
 content.custom_minimum_size = Vector2(1130,y)

func _actor_skills_modal() -> void:
 if profile_actor_id < 0 or profile_actor_id >= sim.actors.size():
  label(overlay,"This person is no longer here.",Rect2(145,170,1100,40),23,CREAM)
  return
 var actor: Dictionary = sim.actors[profile_actor_id]
 var name: String = sim.display_name(actor)
 label(overlay,name+"  ·  "+str(actor.job if actor.human else "Zombie"),Rect2(145,156,1120,34),26,CREAM)
 if sim.sees_survivor_hp(sim.player(),actor):
  label(overlay,"Health: %d / %d HP" % [actor.hp,sim.max_hp(actor)],Rect2(145,194,1120,28),18,MUTED)
 var known: Array = []
 if actor.human:
  known.append_array(actor.human_skills)
  known.append_array(actor.zombie_skills)
 else:
  if int(actor.tagged_until) <= sim.minute:
   label(overlay,"A zombie’s skills are visible only while its DNA scan is current.",Rect2(145,238,1120,40),21,MUTED)
   return
  known.assign(actor.tagged_skills)
  label(overlay,"DNA scanned · %d minutes until midnight" % (int(actor.tagged_until)-sim.minute),Rect2(145,228,1120,28),18,MUTED)
 var scroll := ScrollContainer.new()
 scroll.name = "ActorSkillTree"
 scroll.position = Vector2(140,270)
 scroll.size = Vector2(1165,565)
 overlay.add_child(scroll)
 var content := VBoxContainer.new()
 content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 content.add_theme_constant_override("separation",8)
 scroll.add_child(content)
 for side: String in ["human","zombie"]:
  var heading := Label.new()
  heading.text = side.to_upper()+" SKILL TREE"
  heading.add_theme_font_size_override("font_size",23)
  heading.add_theme_color_override("font_color",GOLD)
  content.add_child(heading)
  var keys: Array = C.SKILLS.keys().filter(func(key): return C.SKILLS[key].side == side)
  for key: String in keys:
   if key not in known: continue
   var definition: Dictionary = C.SKILLS[key]
   var row := VBoxContainer.new()
   row.add_theme_constant_override("separation",2)
   var skill_name := Label.new()
   skill_name.text = definition.name+"  ·  "+str(definition.category).capitalize()
   skill_name.add_theme_font_size_override("font_size",19)
   skill_name.add_theme_color_override("font_color",CREAM)
   row.add_child(skill_name)
   var details := Label.new()
   details.text = definition.description + (" Requires: "+str(C.SKILLS[definition.requires].name)+"." if not str(definition.requires).is_empty() else "")
   details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
   details.add_theme_color_override("font_color",MUTED)
   row.add_child(details)
   content.add_child(row)
 if known.is_empty():
  label(overlay,"No known skills.",Rect2(160,300,1080,36),20,MUTED)

func _item_menu(item: Dictionary) -> void:
 if paused or resting or not modal.is_empty(): return
 context_open = true
 var popup = PopupMenu.new()
 add_child(popup)
 var p: Dictionary = sim.player()
 var item_data := {"uid":item.uid}
 var commands: Array = []
 var definition: Dictionary = C.ITEMS[item.kind]
 if definition.has("damage"): commands.append(["equip","Equip / unequip",-1,item_data])
 if definition.has("capacity"): commands.append(["reload","Reload",-1,item_data])
 var use_command: String = _inventory_use_command(item)
 if not use_command.is_empty():
  var caption: String = "Use "+str(definition.name) if definition.has("action") else "Use"
  if use_command == "flare": caption = "Fire signal flare"
  var use_data := _inventory_use_data(p,item,use_command,int(p.equipped))
  commands.append([use_command,caption,0 if use_command == "heal" else selected_actor,use_data])
 commands.append(["give","Give to selected survivor",selected_actor,item_data])
 commands.append(["drop","Drop permanently",-1,item_data])
 for i in range(commands.size()):
  var option = commands[i]
  var why: String = sim.action_feedback(p,option[0],option[2],option[3])
  if option[0] == "reload" and int(option[3].uid) < 0: why = "No matching firearm needs ammunition."
  popup.add_item(option[1],i)
  popup.set_item_disabled(i,not why.is_empty())
  popup.set_item_tooltip(i,why)
 popup.id_pressed.connect(func(index):
  var option = commands[index]
  _perform_control_action(option[0],option[2],option[3]))
 popup.popup_hide.connect(func(): context_open = false; popup.queue_free())
 popup.position = Vector2i(get_viewport().get_mouse_position()*get_viewport().get_stretch_transform().get_scale())
 popup.popup()

func portrait_texture(p: Dictionary) -> Texture2D:
 var key: String = C.occupation_portrait(p.get("job",""),p.get("sex",""))
 var portrait = tex("portraits/"+key+".png")
 return portrait if portrait != null else tex("sprite_sheets/male1_sprite_sheet.png")

func portrait_region(p: Dictionary, max_hp: int = 0) -> Rect2:
 if p.has("job") and tex("portraits/"+C.occupation_portrait(p.job,p.get("sex",""))+".png") != null:
  var texture = portrait_texture(p)
  var cell = Vector2(texture.get_width()/5.0,texture.get_height()/5.0)
  var frame = 15
  if not p.down and p.hp > 0:
   if not p.human: frame = 16+int(animation_time/0.35)%9
   else:
    if max_hp == 0: max_hp = sim.max_hp(p)
    var health_fraction := float(p.hp)/max_hp
    var start = 0 if health_fraction > 0.7 else (5 if health_fraction > 0.3 else 10)
    frame = start+int(animation_time/0.35)%5
  return Rect2(Vector2(frame%5,frame/5)*cell,cell)
 var start = 0 if p.hp > 35 else (6 if p.hp > 15 else 12)
 if not p.human: start = 19
 if p.hp <= 0 or p.down: return Rect2(18*66,0,66,66)
 if not p.human: return Rect2((start+int(animation_time/0.35)%6)*66,0,66,66)
 return Rect2((start+int(animation_time/0.35)%6)*66,0,66,66)

func appears_human(a: Dictionary) -> bool:
 return a.human and not a.down

func ordered_people() -> Array:
 var people = sim.occupants(sim.current_block(sim.player()), sim.player().inside)
 people.sort_custom(func(a,b):
  var left_human = appears_human(a)
  if left_human != appears_human(b): return left_human
  return a.id < b.id)
 return people

func zombie_pose(time: float) -> int:
 # Cosmetic randomness is independent of world RNG and survives UI rebuilds.
 while float(lurch_segments.back().until) <= time:
  var end = float(lurch_segments.back().until)
  var pose = lurch_rng.randi_range(2,8)
  var jerks = lurch_rng.randi_range(1,3)
  for i in range(jerks):
   end += lurch_rng.randf_range(0.06,0.16)
   lurch_segments.append({"until":end,"frame":pose if i%2 == 0 else maxi(0,pose-2)})
  end += lurch_rng.randf_range(0.12,0.45)
  lurch_segments.append({"until":end,"frame":lurch_rng.randi_range(1,3)})
  end += lurch_rng.randf_range(0.4,2.6)
  lurch_segments.append({"until":end,"frame":lurch_rng.randi_range(0,1)})
 var low = 0
 var high = lurch_segments.size()-1
 while low < high:
  var mid = (low+high)/2
  if time < float(lurch_segments[mid].until): high = mid
  else: low = mid+1
 return lurch_segments[low].frame

func _speech_bubble(parent: Node, actor: Dictionary, actor_bounds: Rect2) -> void:
 var width = 204.0
 var font_size = 16
 var text_size = theme.default_font.get_multiline_string_size(actor.speech,HORIZONTAL_ALIGNMENT_LEFT,width-20,font_size)
 var height = text_size.y+20.0
 var x = clampf(actor_bounds.get_center().x-width/2,6,ENVIRONMENT_RECT.size.x-6-width)
 var y = maxf(5,actor_bounds.position.y-height-10)
 var bubble = rect(parent,Rect2(x,y,width,height),Color("ece4ca") if actor.human else Color("26352b"),GOLD if actor.human else GREEN)
 bubble.name = "Speech_%d" % actor.id
 var style: StyleBoxFlat = bubble.get_theme_stylebox("panel")
 style.set_corner_radius_all(5)
 var words = label(bubble,actor.speech,Rect2(10,7,width-20,height-14),font_size,INK if actor.human else CREAM)
 words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 words.add_theme_constant_override("line_spacing",0)
 words.clip_text = true
 var tail_x = clampf(actor_bounds.get_center().x-x-6,8,width-20)
 var tail = Polygon2D.new()
 tail.polygon = PackedVector2Array([Vector2(tail_x,height-1),Vector2(tail_x+12,height-1),Vector2(tail_x+6,height+8)])
 tail.color = style.bg_color
 bubble.add_child(tail)

func actor_frame(a: Dictionary) -> int:
 var sequence = int(a.get("pose_sequence",0))
 var record: Dictionary = actor_visuals.get(a.id,{"sequence":-1,"since":animation_time,"pose":"idle"})
 if record.sequence != sequence:
  record = {"sequence":sequence,"since":animation_time,"pose":a.get("pose","idle") if sim.now()-float(a.get("pose_at",0.0)) <= 2 else "idle"}
  actor_visuals[a.id] = record
 var elapsed = animation_time-float(record.since)
 if a.down:
  return 20
 match record.pose:
  "hurt":
   if elapsed < 0.3: return 21+mini(2,int(elapsed*10))
  "attack":
   if elapsed < 0.7: return 8+mini(6,int(elapsed*10))
 if not a.human:
  return zombie_actor_frame(a.id)
 return HUMAN_IDLE_FRAMES[(int(animation_time*2.4)+a.id)%HUMAN_IDLE_FRAMES.size()]

func zombie_actor_frame(id: int) -> int:
 var stagger = [0,0,1,1,1,2,3,3,4,4,4,5,6,7,7,7]
 return stagger[(int(animation_time*3)+id*3)%stagger.size()]

func animate_departing_actor(entry: Dictionary, elapsed: float) -> void:
 # Human sheets face right; both zombie sheets face left in their native art.
 entry.node.flip_h = (entry.to.x < entry.from.x) != entry.sheet.begins_with("zombie")
 var frame = int(elapsed*7.0)%8 if entry.human else zombie_actor_frame(entry.id)
 set_actor_sprite_frame(entry,entry.sheet,frame)

func actor_region(a: Dictionary, texture: Texture2D) -> Rect2:
 var frame = actor_frame(a)
 if texture.get_width() > texture.get_height()*8:
  var cell = float(texture.get_width())/24.0
  return Rect2(frame*cell,0,cell,texture.get_height())
 var cell = Vector2(texture.get_width()/6.0,texture.get_height()/4.0)
 return Rect2(Vector2(frame%6,frame/6)*cell,cell)

func map_art(b: Dictionary) -> Texture2D:
 return minimap_artwork.texture_for(sim,b)

func map_region(parent: Node, footprint: Rect2i, at: Vector2, cell: float, discovered_only: bool = false) -> Control:
 var city = MapCanvas.new()
 city.sim = sim
 city.artwork = minimap_artwork
 city.footprint = footprint
 city.cell = cell
 city.discovered_only = discovered_only
 city.position = at
 parent.add_child(city)
 city.build()
 return city

func necrotech_mark(parent: Node, b: Dictionary, at: Vector2, size: float = 20) -> void:
 if b.type != "necrotech_lab" or not sim.has_skill(sim.player(),"necro_employment"): return
 var logo = rect(parent,Rect2(at,Vector2(size,size)),Color("172e2b"),Color("9bd6b2"))
 logo.name = "NecroTechLogo_%d" % b.id
 var n = label(logo,"NT",Rect2(0,-1,size,size),int(size*0.58),Color("b8efc8"))
 n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 logo.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _message_modal() -> void:
 var hint = "Enter a message."
 if message_command == "tag": hint = "Spray ‘Revive point’ outdoors to mark a meeting place for revivals."
 if message_command == "broadcast": hint = "Broadcast ‘Defend’ to ask nearby tuned survivors for help."
 if message_command == "tune": hint = "Choose a frequency for this receiver."
 if message_command == "tune_transmitter": hint = "Choose a frequency for the installed transmitter."
 label(overlay,hint,Rect2(140,180,1100,42),24)
 var input = LineEdit.new()
 input.position = Vector2(140,260)
 input.size = Vector2(1140,50)
 input.max_length = C.FIELD_MESSAGE_LIMIT if message_command in ["tag","broadcast"] else 255
 input.placeholder_text = "Write a message"
 if message_command in ["say","gesture","phone"]: input.text = "Keep together. Help the wounded and guard the entrance."
 input.visible = message_command not in ["tune","tune_transmitter"]
 overlay.add_child(input)
 var frequency = SpinBox.new()
 frequency.position = Vector2(140,340)
 frequency.size = Vector2(260,45)
 var receiver = sim.action_item(sim.player(),"radio",message_data)
 var transmitting = message_command in ["broadcast","tune_transmitter"]
 frequency.min_value = (26.0 if sim.has_skill(sim.player(),"radio_operation") else C.PUBLIC_RADIO_FREQUENCY) if transmitting else 25.0
 frequency.max_value = 29.0 if transmitting else 30.0
 frequency.step = 0.01
 frequency.value = sim.suggested_transmit_frequency(sim.player()) if transmitting else float(receiver.get("frequency",C.PUBLIC_RADIO_FREQUENCY))
 frequency.visible = transmitting or message_command == "tune"
 overlay.add_child(frequency)
 var contacts = OptionButton.new()
 contacts.position = Vector2(440,340)
 contacts.size = Vector2(500,45)
 var ids: Array = []
 contacts.visible = message_command == "phone" and (not _uses_classic_interface() or message_target < 0)
 if contacts.visible:
  for a in sim.actors:
   if a.id == 0 or not a.human or sim.item_kind(a,"mobile_phone").is_empty(): continue
   contacts.add_item(sim.display_name(a))
   ids.append(a.id)
   if a.id == message_target: contacts.select(contacts.item_count-1)
 overlay.add_child(contacts)
 button(overlay,"Send / apply",Rect2(140,430,260,48),func():
  var data = message_data.duplicate()
  data.text = input.text
  data.frequency = frequency.value
  var target = ids[contacts.selected] if message_command == "phone" and contacts.item_count > 0 else message_target
  modal = ""
  dispatch(message_command,target,data),true)

func generation_spin(parent: Node, key: String, text: String, at: Vector2, lower: int, upper: int, counts: bool = false) -> void:
 label(parent,text,Rect2(at,Vector2(330 if counts else 240,38)),20)
 var spin = SpinBox.new()
 spin.name = ("Count_" if counts else "Config_")+key
 spin.position = at+Vector2(350 if counts else 250,0)
 spin.size = Vector2(180,38)
 spin.min_value = lower
 spin.max_value = upper
 spin.value = new_world_config.counts.get(key,0) if counts else new_world_config.get(key,0)
 spin.value_changed.connect(func(value):
  if counts: new_world_config.counts[key] = int(value)
  else: new_world_config[key] = int(value))
 parent.add_child(spin)

func _new_game_modal() -> void:
 if new_world_config.is_empty(): new_world_config = sim.World.defaults()
 label(overlay,"Choose a world, occupation, seed and population. A new game replaces the current session.",Rect2(140,157,1140,32),21)
 var mode = OptionButton.new()
 mode.name = "WorldMode"
 mode.position = Vector2(140,204)
 mode.size = Vector2(380,42)
 for name in ["Original Malton · 100 × 100","Random city","Legacy test neighbourhood"]: mode.add_item(name)
 mode.select(["malton","random","sandbox"].find(new_world_mode))
 mode.item_selected.connect(func(index): new_world_mode = ["malton","random","sandbox"][index]; new_game_error = ""; refresh())
 overlay.add_child(mode)
 var occupations = OptionButton.new()
 occupations.name = "NewOccupation"
 occupations.position = Vector2(550,204)
 occupations.size = Vector2(400,42)
 var jobs = ["Private","Medic","Scout","NecroTech Lab Assistant","Doctor","Police Officer","Firefighter","Consumer","Corpse","Volunteer"]
 for job in jobs: occupations.add_item(job)
 occupations.select(jobs.find(new_occupation))
 occupations.item_selected.connect(func(index): new_occupation = jobs[index])
 overlay.add_child(occupations)
 label(overlay,"Seed",Rect2(980,203,80,40),20)
 var seed_input = SpinBox.new()
 seed_input.position = Vector2(1050,204)
 seed_input.size = Vector2(250,42)
 seed_input.max_value = 2147483647
 seed_input.value = new_seed
 seed_input.value_changed.connect(func(value): new_seed = int(value))
 overlay.add_child(seed_input)
 if new_world_mode != "sandbox":
  var choices = ["easy","medium","hard"]
  if new_world_mode == "random": choices.append("custom")
  if new_difficulty not in choices: new_difficulty = "medium"
  var difficulty = OptionButton.new()
  difficulty.name = "Difficulty"
  difficulty.position = Vector2(140,258)
  difficulty.size = Vector2(230,40)
  for choice in choices: difficulty.add_item(choice.capitalize())
  difficulty.select(choices.find(new_difficulty))
  difficulty.item_selected.connect(func(index): new_difficulty = choices[index]; refresh())
  overlay.add_child(difficulty)
  var hint = "Set survivor and zombie counts below." if new_difficulty == "custom" else "Population difficulty · Most zombies start dormant and rise over successive nights."
  label(overlay,hint,Rect2(390,258,910,40),19,MUTED)
 if new_world_mode == "random":
  label(overlay,"Exact ordinary-building counts",Rect2(140,305,600,30),23,GOLD)
  var scroll = ScrollContainer.new()
  scroll.name = "GenerationCounts"
  scroll.position = Vector2(140,345)
  scroll.size = Vector2(620,407)
  overlay.add_child(scroll)
  var content = Control.new()
  content.custom_minimum_size = Vector2(590,20*48)
  scroll.add_child(content)
  var index = 0
  for kind in C.NORMAL_BUILDINGS:
   if kind == "mall": continue
   generation_spin(content,kind,C.pretty(kind),Vector2(0,index*48),0,10000,true)
   index += 1
  var settings = [["width","Width",10,100],["height","Height",10,100],["malls","Malls (Malton plans)",0,100],["forts","3×3 forts",0,20],["zoos","5×4 zoos",0,20],["cathedrals","Cathedrals",0,100],["mansions","Mansions",0,100],["power_stations","Power stations",0,100],["stadiums","Stadiums",0,100],["survivors","Survivors",0,2000],["zombies","Zombies / bodies",0,4000]]
  if new_difficulty != "custom": settings.resize(9)
  var setting_scroll = ScrollContainer.new()
  setting_scroll.name = "GenerationSettings"
  setting_scroll.position = Vector2(800,345)
  setting_scroll.size = Vector2(510,345)
  overlay.add_child(setting_scroll)
  var settings_content = Control.new()
  settings_content.custom_minimum_size = Vector2(470,settings.size()*54)
  setting_scroll.add_child(settings_content)
  for i in range(settings.size()):
   var setting = settings[i]
   generation_spin(settings_content,setting[0],setting[1],Vector2(0,i*54),setting[2],setting[3])
  button(overlay,"Reset ordinary counts for map size",Rect2(800,700,500,40),func():
   new_world_config.counts = sim.World.defaults(int(new_world_config.width),int(new_world_config.height)).counts
   refresh())
 else:
  var text = "All original named squares across 100 Malton suburbs.\nThe imported data preserves the original zoo, forts and mall footprints.\nMove across suburb boundaries without loading another map.\n\nZoo squares cannot be barricaded. Enter forts through the gatehouse. Perimeter map exits lead outside.\nConnected indoor mall squares do not require Free Running." if new_world_mode == "malton" else "The legacy 10×10 neighbourhood, retained for focused playtests and old saves."
  var explanation = label(overlay,text,Rect2(140,330,1130,320),23,MUTED)
  explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 var error_text = label(overlay,new_game_error,Rect2(140,754,1140,48),18,RED)
 error_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 button(overlay,"Start new game",Rect2(140,813,300,42),func():
  var config = new_world_config.duplicate(true)
  config.mode = new_world_mode
  config.difficulty = new_difficulty
  if new_difficulty != "custom" or new_world_mode != "random":
   config.erase("survivors")
   config.erase("zombies")
  var why = sim.start(new_seed,new_occupation,config)
  if not why.is_empty(): new_game_error = why; refresh(); return
  last_save_slot = ""
  _reset_session_view()
  new_game_error = ""
  tutorial_step = 0
  tutorial_opening = true
  tutorial_appendix = false
  modal = "tutorial"
  paused = false
  notice = "New game started."
  refresh(),true)

func position_actor_sprite(entry: Dictionary) -> void:
 var a = sim.actors[entry.id]
 var target: Control = entry.target
 var sheet: String = entry.sheet
 var frame = actor_frame(a)
 entry.node.flip_h = false
 if target.has_meta("rise_transition"):
  var transition: Dictionary = target.get_meta("rise_transition")
  var elapsed: float = animation_time-float(transition.since)
  target.visible = true
  if elapsed < 0.6:
   target.position = transition.from
   frame = 20-mini(5,int(elapsed*10))
  elif elapsed < 1.0:
   target.position = transition.from.lerp(entry.destination,clampf((elapsed-0.6)/0.4,0.0,1.0))
   entry.node.flip_h = transition.human
  else:
   target.position = entry.destination
   target.remove_meta("rise_transition")
 elif target.has_meta("body_transition"):
  var transition: Dictionary = target.get_meta("body_transition")
  var elapsed: float = animation_time-float(transition.since)
  if elapsed < 0.6:
   target.position = transition.from
   target.visible = true
   sheet = transition.sheet
   frame = 15+mini(5,int(elapsed*10))
  elif elapsed < 0.96:
   target.position = transition.from
   target.visible = int((elapsed-0.6)/0.06)%2 == 0
   sheet = transition.sheet
   frame = 20
  elif elapsed < 1.32:
   target.position = entry.destination
   target.visible = int((elapsed-0.96)/0.06)%2 == 1
  else:
   target.position = entry.destination
   target.visible = true
   target.remove_meta("body_transition")
 else:
  target.position = entry.destination
  target.visible = true
  if target.has_meta("arrival"):
   var arrival: Dictionary = target.get_meta("arrival")
   var progress = (animation_time-float(arrival.since))/0.4
   if progress >= 1.0:
    target.remove_meta("arrival")
   elif arrival.body:
    target.visible = int(progress*6)%2 == 1
   else:
    target.position = arrival.from.lerp(entry.destination,clampf(progress,0.0,1.0))
 set_actor_sprite_frame(entry,sheet,frame)
 entry.node.modulate = Color(0.55,0.55,0.55) if a.down and sheet == entry.sheet and (not target.has_meta("body_transition") or elapsed_for_body(target) >= 0.96) else Color.WHITE

func set_actor_sprite_frame(entry: Dictionary, sheet: String, frame: int) -> void:
 var atlas: AtlasTexture = entry.node.texture
 atlas.atlas = tex("sprite_sheets/"+sheet+"_sprite_sheet.png")
 if atlas.atlas.get_width() > atlas.atlas.get_height()*8:
  var cell = float(atlas.atlas.get_width())/24.0
  atlas.region = Rect2(frame*cell,0,cell,atlas.atlas.get_height())
 else:
  var cell = Vector2(atlas.atlas.get_width()/6.0,atlas.atlas.get_height()/4.0)
  atlas.region = Rect2(Vector2(frame%6,frame/6)*cell,cell)
 var frames = foot_bounds.get(sheet,[])
 var bottom = float(frames[frame].bottom) if frames.size() == 24 else 1.0
 entry.node.position.y = entry.ground-entry.size*bottom

func elapsed_for_body(target: Control) -> float:
 return animation_time-float(target.get_meta("body_transition").since)
