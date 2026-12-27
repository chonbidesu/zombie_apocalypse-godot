extends RefCounted

const C = preload("res://scripts/catalog.gd")
const CORPSE_FEED_BLOCKED = "You cannot feed on that body."
const CORPSE_DRAG_BLOCKED = "You cannot drag that body."
const BOOK_LORE = [
 "The last tram left Dulston with its destination board blank. The driver promised to fill it in once they knew where they were going.",
 "The hospital's night porter kept the keys on a string. After the power failed, the nurses found their way by listening for the jingle.",
 "A library ledger records seventy-three overdue books on evacuation day. Someone has renewed every one of them in pencil.",
 "The zoo keeper's notes say the parrots learned the evacuation siren before anyone knew what it meant.",
 "An old city guide recommends the view from the tower. In the margin, someone has written that the lights across the river went out one by one."
]
const POETRY_LORE = [
 "We count the windows left alight, and keep our names against the night.",
 "Rain fills the ticket booth. The trains are late again. No one complains.",
 "A kettle sings in an empty ward. For one small moment, someone is home.",
 "The city keeps its old addresses, even where the houses fell.",
 "I left a lamp beside the door. The moths came back before you did."
]
const COMMANDS = ["feed","drag","groan","bellow","gesture","say","smell","scout","extract","tag","install_radio","repair_radio","destroy_radio","broadcast","phone","tune","tune_transmitter","lookout","locate","read","drink","eat","inspect","decorate","smash_decorations","wear","flare"]

static func max_hp(a: Dictionary) -> int:
 return 60 if "body_building" in a.human_skills or (not a.human and "flesh_rot" in a.zombie_skills) else 50

static func command_reason(s,a: Dictionary, command: String, target: int, data: Dictionary) -> String:
 var b = s.current_block(a)
 var human_commands = ["scout","extract","tag","install_radio","repair_radio","broadcast","phone","tune","tune_transmitter","lookout","locate","read","drink","eat","inspect","decorate","wear","flare"]
 if not a.human and command in human_commands: return "This requires living hands."
 var skill = {"feed":"digestion","drag":"feeding_drag","groan":"feeding_groan","bellow":"bellow","gesture":"flailing_gesture","smell":"scent_death","scout":"scout_safehouse","extract":"necro_employment"}.get(command,"")
 if not skill.is_empty() and not s.has_skill(a,skill): return "Requires "+C.SKILLS[skill].name+"."
 if command in ["feed","drag","groan","bellow","gesture","destroy_radio","smash_decorations","smell"] and a.human: return "This is an undead ability."
 if command == "gesture" and (target >= s.actors.size() or (target >= 0 and not s.nearby(a,s.actors[target]))): return "Select a nearby character."
 if command in ["feed","drag","extract"]:
  if target < 0 or target >= s.actors.size() or not s.nearby(a,s.actors[target]): return "Select a nearby character."
  var t = s.actors[target]
  if command == "feed":
   if not t.down: return "Choose a dead body."
   if a.hp >= max_hp(a): return "You are already at full health."
   if t.human: return CORPSE_FEED_BLOCKED
   if t.get("fed",0) >= 10: return "The body has been picked clean."
  if command == "drag":
   if not a.inside or (not t.down and (not t.human or t.hp > 12)): return "Choose a dying or unconscious survivor inside."
   if b.barricade > 0 or s.doors_closed(b): return "Dragging needs an open, unbarricaded entrance."
   if t.down and not t.human: return CORPSE_DRAG_BLOCKED
  if command == "extract":
   if t.human or t.down: return "Choose a standing zombie."
   if s.action_item(a,"dna_extractor",data).is_empty(): return "You need a DNA extractor."
   if t.tagged_until > s.minute: return s.DNA_SCAN_DAILY_BLOCKED
   if s.has_skill(t,"brain_rot"): return s.BRAIN_ROT_EXTRACTION_BLOCKED
 if command in ["install_radio","repair_radio","destroy_radio","decorate","smash_decorations","scout"] and (not a.inside or not s.is_building(b)): return "You must be inside."
 if command == "scout" and b.ruin >= 3: return "Repair this shelter before scouting it."
 if command in ["groan","bellow"] and s.occupants(b,a.inside).filter(func(t): return t.human and not t.down).is_empty(): return "You need living prey nearby to call a feeding horde."
 if command == "say" and not a.human and not s.has_skill(a,"death_rattle"): return "Death Rattle is needed for zombie speech."
 if command in ["say","tag","broadcast","phone"] and data.has("text") and str(data.text).strip_edges().is_empty(): return "Enter a message first."
 if command == "tag" and s.action_item(a,"spray_can",data).is_empty(): return "You need a spray can."
 if command == "install_radio":
  if b.radio: return "A transmitter is already installed."
  if b.ruin > 0: return "Repair the building first."
  if not s.powered(b): return "A transmitter needs a powered building."
  if s.action_item(a,"radio_transmitter",data).is_empty(): return "You need a radio transmitter."
 if command == "repair_radio":
  if not b.radio or b.radio_hp >= 6: return "The transmitter needs no repairs."
  if s.item_kind(a,"toolbox").is_empty(): return "You need a toolbox."
  if not s.has_skill(a,"construction"): return "Construction is required to repair transmitters."
 if command == "destroy_radio" and not b.radio: return "No transmitter is installed."
 if command == "smash_decorations" and b.decorations.is_empty(): return "There are no decorations here."
 if command in ["broadcast","tune_transmitter"]:
  if not a.inside or not b.radio or b.radio_hp <= 0 or not s.powered(b): return "You need a powered radio transmitter."
  var frequency = float(data.get("frequency",b.frequency if command == "broadcast" else s.suggested_transmit_frequency(a)))
  if not s.can_transmit(a,frequency): return "Use 28.01–29.00 MHz, or learn Radio Operation for 26.00–28.00 MHz."
 if command == "phone":
  if s.item_kind(a,"mobile_phone").is_empty(): return "You need a mobile phone."
  if not s.phone_coverage(a): return "Your suburb phone mast has no power."
  if target < 0 or target >= s.actors.size(): return "Select a contact."
  if not s.actors[target].human or s.actors[target].down: return "That contact cannot answer. Stand them up first."
  if s.item_kind(s.actors[target],"mobile_phone").is_empty(): return "That contact has no phone."
  if not s.phone_coverage(s.actors[target]): return "Your contact has no phone coverage."
 if command == "tune":
  if s.action_item(a,"radio",data).is_empty(): return "You need a radio receiver."
  var frequency = float(data.get("frequency",C.PUBLIC_RADIO_FREQUENCY))
  if not is_finite(frequency) or frequency < 25.0 or frequency > 30.0: return "Choose a frequency from 25.00 to 30.00 MHz."
 if command == "lookout":
  if s.item_kind(a,"binoculars").is_empty(): return "You need binoculars."
  if a.inside:
   if b.type not in C.TALL_BUILDINGS: return "Use binoculars indoors from a tall building."
   if not C.COMPASS_DIRECTIONS.has(data.get("direction","")): return s.BINOCULAR_DIRECTION_REQUIRED
  elif b.type not in ["street","monument"]: return "Use binoculars outdoors from a street, square or monument."
 if command == "locate" and s.item_kind(a,"gps_unit").is_empty(): return "You need a GPS unit."
 if command in ["read","drink","eat","inspect","decorate","wear"]:
  var item = s.item_by_uid(a,int(data.get("uid",-1)))
  if item.is_empty() or C.ITEMS[item.kind].get("action","") != command: return "Select an appropriate carried item."
  if command in ["drink","eat"] and a.hp >= max_hp(a): return "You are already at full health."
  if command == "decorate" and b.decorations.size() >= 13: return "There is no room for another decoration."
 if command == "flare":
  if s.action_item(a,"flare_gun",data).is_empty(): return "You need a flare gun."
  if a.inside: return "Fire signal flares outdoors."
 return ""

static func perform(s,a: Dictionary, command: String, target: int, data: Dictionary, narrate: bool = true) -> String:
 var b = s.current_block(a)
 var text_limit = C.FIELD_MESSAGE_LIMIT if command in ["tag","broadcast"] else 255
 var text = str(data.get("text","Keep together. Help the wounded and guard the entrance.")).strip_edges().left(text_limit)
 match command:
  "feed":
   s.actors[target].fed += 1
   a.hp = mini(max_hp(a),a.hp+4)
   return "%s strength." % s.action_phrase(a,"feed on a corpse and regain","feeds on a corpse and regains") if narrate else ""
  "drag":
   a.inside = false
   s.actors[target].inside = false
   s.population_registry.refresh(a)
   s.population_registry.refresh(s.actors[target])
   s.secure_zombie_exit(a,b)
   s.clear_grasp(a)
   s.clear_grasp(s.actors[target])
   return "%s %s into the street!" % [s.action_phrase(a,"drag","drags"),s.display_name(s.actors[target])] if narrate else ""
  "groan","bellow","flare":
   var radius = 10 if command == "bellow" else 6
   var listeners: Array[int] = []
   if command == "flare":
    s.consume(a,s.action_item(a,"flare_gun",data))
    radius = 14
   for y in range(maxi(0,a.y-radius),mini(s.height,a.y+radius+1)):
    for x in range(maxi(0,a.x-radius),mini(s.width,a.x+radius+1)):
     for id in s.spatial.get(y*s.width+x,[]):
      var other: Dictionary = s.actors[id]
      if other.down or other.id == a.id: continue
      if command != "flare":
       other.heard_call = command
       other.heard_call_site = b.id
       other.heard_call_until = s.minute+90
       if s.simulation_levels != null and other.human and s.npc_planner.call_responder(other):
        s.retain_call_listener(other,other.heard_call_until)
      if other.human or other.wants_revive: continue
      other.memory = b.id
      other.memory_until = s.minute+90
      other.npc_signal = "groan"
      if s.simulation_levels != null and command != "flare" and id > 0: listeners.append(id)
      if s.simulation_levels != null: s.retain_call_listener(other,other.memory_until)
      s.wake_npc(other)
   if not listeners.is_empty(): s.world_events.heard(s,command,b.id,listeners)
   return "%s %s over the neighbourhood, calling attention to %s." % [s.action_phrase(a,"send","sends"),"a red flare" if command == "flare" else ("a thunderous bellow" if command == "bellow" else "a feeding groan"),b.name] if narrate else ""
  "gesture":
   if target >= 0:
    var prey = s._visible_human(a)
    if not prey.is_empty() and prey.id == target:
     for other in s.occupants(b,a.inside):
      if other.id == a.id or other.human or other.down or other.wants_revive or other.memory_until >= s.minute: continue
      other.memory = s.current_block(prey).id
      other.memory_until = s.minute+45
      other.npc_signal = "gesture"
      if s.simulation_levels != null: s.retain_call_listener(other,other.memory_until)
      s.wake_npc(other)
   return "%s towards %s." % [s.action_phrase(a,"gesture","gestures"),s.display_name(s.actors[target]) if target >= 0 else str(data.get("direction","the street"))] if narrate else ""
  "say":
   if not a.human:
    var zamgrh = ""
    for letter in text.to_lower(): zamgrh += letter if letter in "abghmnrz .!?" else "h"
    text = zamgrh
   if a.id > 0: s.speak(a,text)
   else: _set_speech(a,text,s.now())
   return "%s: %s" % [s.action_phrase(a,"say","says"),text] if narrate else ""
  "smell":
   if a.id == 0:
    s.scent_heatmap = s.scent_death_snapshot(a)
    s.sense_report = "SCENT DEATH"
   else: s.npc_planner.record_scent(s,a)
   return "%s the scents of death around the neighbourhood." % s.action_phrase(a,"read","reads") if narrate else ""
  "scout":
   a.scout_site = b.id
   a.scout_day = s.minute/1440
   a.scout_used = 0
   return "%s this shelter's routes. Five actions each day will cost one less AP." % s.action_phrase(a,"memorise","memorises") if narrate else ""
  "extract":
   var t = s.actors[target]
   t.tagged_until = (s.minute / 1440 + 1) * 1440
   t.tagged_step = s.clock_step
   t.tagged_skills = t.human_skills.duplicate()
   t.tagged_skills.append_array(t.zombie_skills)
   a.xp += 4
   if a.id == 0: return "You identify %s with a DNA sample (+4 XP). It can be scanned again after midnight or after dying and standing up again." % s.display_name(t)
   return "%s %s with a DNA sample (+4 XP). Skills: %s. It can be scanned again after midnight or after dying and standing up again." % [s.action_phrase(a,"identify","identifies"),s.display_name(t),s.dna_profile(t)] if narrate else ""
  "tag":
   var previous = b.graffiti if not a.inside else b.graffiti_inside
   s.set_graffiti(b,text,not a.inside)
   var can = s.action_item(a,"spray_can",data)
   var trained = s.has_skill(a,"tagging")
   can.sprays_left = s.paint_remaining(a,can)-1
   if can.sprays_left == 0: s.consume(a,can)
   if not a.inside and trained and previous != text: a.xp += C.TAG_XP.get(b.type,0)
   return "%s a message: %s" % [s.action_phrase(a,"spray","sprays"),text] if narrate else ""
  "install_radio":
   b.radio = true
   b.radio_hp = 6
   b.frequency = C.PUBLIC_RADIO_FREQUENCY
   s.consume(a,s.action_item(a,"radio_transmitter",data))
   return "%s a radio transmitter." % s.action_phrase(a,"install","installs") if narrate else ""
  "repair_radio":
   b.radio_hp = 6
   a.xp += 1
   return "%s the radio transmitter." % s.action_phrase(a,"repair","repairs") if narrate else ""
  "destroy_radio":
   b.radio_hp = maxi(0,b.radio_hp-1)
   if b.radio_hp == 0:
    b.radio = false
    a.xp += 5
   return "%s the radio transmitter's casing." % s.action_phrase(a,"smash","smashes") if narrate else ""
  "tune_transmitter":
   b.frequency = snappedf(float(data.get("frequency",s.suggested_transmit_frequency(a))),0.01)
   return "%s the transmitter to %.2f MHz." % [s.action_phrase(a,"tune","tunes"),b.frequency] if narrate else ""
  "broadcast":
   b.frequency = snappedf(float(data.get("frequency",b.frequency)),0.01)
   if bool(data.get("defense_call",false)) or text.to_lower() == "defend": s.record_defense_call(b)
   return "[Radio %.2f MHz] %s: %s" % [b.frequency,s.display_name(a),text] if narrate else ""
  "phone": return "[Phone to %s] %s: %s" % [s.display_name(s.actors[target]),s.display_name(a),text] if narrate else ""
  "tune":
   var receiver = s.action_item(a,"radio",data)
   receiver.frequency = snappedf(float(data.get("frequency",C.PUBLIC_RADIO_FREQUENCY)),0.01)
   return "%s the receiver to %.2f MHz." % [s.action_phrase(a,"tune","tunes"),receiver.frequency] if narrate else ""
  "lookout":
   if a.id == 0: s.survey_binoculars(a,str(data.get("direction","")))
   if a.inside:
    return "%s %s from the roof." % [s.action_phrase(a,"look","looks"),data.direction] if narrate else ""
   return "%s the surrounding streets and skyline." % s.action_phrase(a,"survey","surveys") if narrate else ""
  "locate":
   for site in s.blocks:
    if maxi(absi(site.x-a.x),absi(site.y-a.y)) > 1: continue
    site.known = true
   s.sense_report = "Position [%d,%d]\n" % [a.x,a.y]
   return "%s position on the map." % s.action_phrase(a,"check your","checks their") if narrate else ""
  "read":
   var item = s.item_by_uid(a,int(data.uid))
   var prose = item.kind == "book"
   var xp = 0
   if prose and s.rng.randf() < 0.1:
    xp = 2 if C.occupation_category(a.job) == "science" else 1
   var passages = BOOK_LORE if prose else POETRY_LORE
   var passage_index: int = s.rng.randi_range(0,passages.size()-1)
   var passage: String = passages[passage_index] if narrate else ""
   a.xp += xp
   s.consume(a,item)
   if not narrate: return ""
   var message = "%s %s. “%s”" % [s.action_phrase(a,"read","reads"),"a book" if prose else "a poetry book",passage]
   if xp > 0: message += " (+%d XP)" % xp
   return message
  "drink","eat":
   var item = s.item_by_uid(a,int(data.uid))
   a.hp = mini(max_hp(a),a.hp+1)
   if command == "drink": s.consume(a,item)
   return "%s one HP." % s.action_phrase(a,"take a small comfort and recover","takes a small comfort and recovers") if narrate else ""
  "inspect": return "%s %s." % [s.action_phrase(a,"inspect","inspects"),C.ITEMS[s.item_by_uid(a,int(data.uid)).kind].name] if narrate else ""
  "wear":
   a.outfit = "A change of scavenged civilian clothing."
   s.consume(a,s.item_by_uid(a,int(data.uid)))
   return "%s into scavenged clothes." % s.action_phrase(a,"change","changes") if narrate else ""
  "decorate":
   var item = s.item_by_uid(a,int(data.uid))
   b.decorations.append(item.kind)
   s.consume(a,item)
   return "%s %s." % [s.action_phrase(a,"set up","sets up"),C.ITEMS[item.kind].name] if narrate else ""
  "smash_decorations":
   b.decorations.pop_back()
   a.xp += 1
   return "%s one of the decorations." % s.action_phrase(a,"smash","smashes") if narrate else ""
 return ""

static func _set_speech(a: Dictionary, text: String, now: float) -> void:
 a.speech = text
 a.speech_until = now+6.0
