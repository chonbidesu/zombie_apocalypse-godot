extends SceneTree

const Sim = preload("res://scripts/simulation.gd")
const C = preload("res://scripts/catalog.gd")
var checks = 0
var failures = 0

func check(value: bool, message: String) -> void:
 checks += 1
 if not value:
  failures += 1
  push_error("FAIL: "+message)

func ready(s,a) -> void:
 a.ap = 50
 a.busy_until = s.now()

func _initialize() -> void:
 human_balance_rules()
 item_weapon_rules()
 call_hearing_rules()
 scent_rules()
 communication_rules()
 var s = Sim.new()
 s.start(4321)
 for a in s.actors:
  if a.id > 0:
   a.x = 0
   a.y = 0
   a.down = true
   a.next_think = 999999.0
 var p = s.player()
 var t = s.actors[1]
 var z = s.actors[2]
 for a in [t,z]:
  a.x = p.x
  a.y = p.y
  a.inside = p.inside
  a.down = false
  a.dormant = false
  a.hp = 50
 s.reindex()
 check(C.SKILLS.size() == 46,"Catalogue includes all table skills and Death Lurch")
 check(C.SKILLS.values().filter(func(d): return d.side == "human").size() == 23,"All human skills present")
 p.human_skills.clear()
 p.zombie_skills.clear()
 p.xp = 100000
 check(not s.skill_reason(p,"advanced_pistol").is_empty(),"Advanced training cannot bypass prerequisites")
 check(not s.skill_reason(p,"headshot").is_empty(),"Headshot cannot bypass level ten")
 for skill in ["advanced_pistol","advanced_shotgun","necronet","rend_flesh","bellow","infectious_bite"]:
  var parent = {"advanced_pistol":"pistol_training","advanced_shotgun":"shotgun_training","necronet":"necro_employment","rend_flesh":"vigour_mortis","bellow":"memories","infectious_bite":"digestion"}[skill]
  check(not s.skill_reason(p,skill).is_empty(),"Root skill is required for "+skill)
  if skill in ["advanced_pistol","advanced_shotgun"]:
   p.human_skills = ["firearms"]
   check(not s.learn(skill).is_empty(),"Basic Firearms Training cannot skip "+C.SKILLS[parent].name)
  p.human_skills = [parent] if C.SKILLS[parent].side == "human" else []
  p.zombie_skills = [parent] if C.SKILLS[parent].side == "zombie" else []
  check(s.skill_reason(p,skill).is_empty(),"The prerequisite skill unlocks "+skill)
  p.human_skills.clear()
  p.zombie_skills.clear()
 for pass_number in range(4):
  for key in C.SKILLS:
   if s.skill_reason(p,key).is_empty(): s.learn(key)
 for key in C.SKILLS:
  check(key in p.human_skills or key in p.zombie_skills,"Skill can be learned with its prerequisites: "+key)
 p.job = "Private"
 check(s.skill_cost(p,"firearms") == 75 and s.skill_cost(p,"first_aid") == 150 and s.skill_cost(p,"construction") == 100 and s.skill_cost(p,"vigour_mortis") == 100,"Military occupation prices all categories correctly")
 p.job = "Doctor"
 check(s.skill_cost(p,"first_aid") == 75 and s.skill_cost(p,"firearms") == 150,"Science occupation prices reverse military prices")
 check(s.max_hp(p) == 60,"Body Building raises maximum human HP")
 p.human = false
 t.human = true
 z.human = false
 p.zombie_skills.clear()
 var hand = s.attack_stats(p,t,"attack")
 var bite = s.attack_stats(p,t,"bite")
 check(hand.hit == 25 and hand.damage == 2 and bite.hit == 0 and not s.reason(p,"bite",t.id,{},true).is_empty(),"Bite is locked until Neck Lurch is learned")
 check(s.cost(p,"move") == 2 and s.cost(p,"stand") == 10,"Untrained zombies move for two AP and stand for ten")
 p.zombie_skills = ["death_lurch"]
 check(s.cost(p,"move") == 1 and s.cost(p,"stand") == 10,"Death Lurch discounts movement and leaves standing at ten AP")
 p.zombie_skills = ["lurching_gait","ankle_grab"]
 check(s.cost(p,"move") == 1 and s.cost(p,"stand") == 1,"Lurching Gait and Ankle Grab specialize in movement and standing")
 p.zombie_skills = ["vigour_mortis","neck_lurch","death_grip","tangling_grasp"]
 bite = s.attack_stats(p,t,"bite")
 check(bite.hit == 30 and bite.damage == 4,"Neck Lurch unlocks a four-damage bite at thirty percent")
 p.zombie_skills.append("rend_flesh")
 check(s.attack_stats(p,t,"attack").hit == 50 and s.attack_stats(p,t,"attack").damage == 2,"Fully trained claws reach fifty percent")
 check(s.attack_stats(p,t,"bite").hit == 40 and s.attack_stats(p,t,"bite").damage == 5,"Rend Flesh improves bite accuracy and damage")
 var defense = s.attack_stats(t,p,"attack").hit
 s.claim_grasp(p,t)
 check(s.attack_stats(p,t,"attack").hit == 50 and s.attack_stats(t,p,"attack").hit == defense-10,"Tangling Grasp penalizes the victim without raising claw accuracy")
 s.claim_grasp(z,t)
 check(p.grasp_target == -1 and z.grasp_target == t.id and t.grasped_by == z.id,"A target has exactly one grasp owner")
 s.clear_grasp(t)
 check(z.grasp_target == -1 and t.grasped_by == -1,"Victim movement/death can release its holder")
 p.inventory.clear()
 s.give_item(p,"shotgun")
 p.equipped = p.inventory[0].uid
 check(s.attack_stats(p,t,"attack",p.inventory[0]).damage == 2 and not s.reason(p,"equip",-1,{"uid":p.equipped}).is_empty(),"Zombies cannot equip firearms or gain their damage")
 for kind in C.ZOMBIE_MELEE_ITEMS:
  s.give_item(p,kind)
  var tool = p.inventory.back()
  ready(s,p)
  check(s.act("equip",-1,{"uid":tool.uid}).ok,"Zombie can equip "+kind)
  var stats = s.attack_stats(p,t,"attack",tool)
  check(stats.hit == C.ITEMS[kind].hit and stats.damage == 2,"Zombie tool ignores human and zombie combat bonuses: "+kind)
  s.claim_grasp(p,t)
  check(s.attack_stats(p,t,"attack",tool).hit == C.ITEMS[kind].hit,"Grasp does not improve tool accuracy")
  s.clear_grasp(p)
  t.hp = 10000
  var tool_hits = 0
  var tool_damage_correct = true
  for attempt in range(400):
   var hp = t.hp
   s.execute(p,"attack",t.id)
   if t.hp < hp:
    tool_hits += 1
    tool_damage_correct = tool_damage_correct and hp-t.hp == 2
  check(tool_hits > 5 and tool_damage_correct and p.grasp_target == -1,"Zombie tool hits deal two damage and never grasp: "+kind)
  check(s.attack_stats(p,t,"bite",tool).hit == 40 and s.attack_stats(p,t,"bite",tool).damage == 5,"Equipped tools do not alter bites")
  t.hp = 10000
  s.execute(p,"attack",t.id,{"unarmed":true})
  check(p.grasp_target == t.id or t.hp == 10000,"Claws can still grasp while a tool is equipped")
  s.clear_grasp(p)
 p.equipped = -1
 var released = 0
 var misses = 0
 for attempt in range(500):
  s.claim_grasp(p,t)
  t.hp = 10000
  var hp = t.hp
  s.execute(p,"attack",t.id)
  if t.hp == hp:
   misses += 1
   if p.grasp_target == -1: released += 1
 check(misses > 100 and float(released)/misses > 0.38 and float(released)/misses < 0.62,"Seeded combat loses grasp on approximately half of misses")
 s.clear_grasp(p)
 p.zombie_skills.append("digestion")
 p.hp = 10
 t.hp = 10000
 for attempt in range(100):
  s.execute(p,"bite",t.id)
  if t.hp < 10000: break
 check(t.hp < 10000 and not t.infected and p.hp > 10,"Digestion heals a successful bite while infection requires Infectious Bite")
 p.zombie_skills.append("infectious_bite")
 for attempt in range(100):
  s.execute(p,"bite",t.id)
  if t.infected: break
 check(t.infected and p.hp > 10,"A successful infected bite infects prey and heals through Digestion")
 t.human_skills.append("scout_safehouse")
 ready(s,t)
 var pre_infection = t.hp
 check(s.reason(t,"scout").is_empty(),"Infected survivor can spend AP on scouting")
 s.execute(t,"scout")
 check(t.hp == pre_infection-30,"Infection takes one HP per AP on a multi-AP action")
 t.scout_site = -1
 t.hp = 1
 t.infected = false
 s.die(t)
 p.hp = 10
 ready(s,p)
 check(s.reason(p,"feed",t.id).is_empty(),"Digestion permits feeding on an untainted corpse")
 s.execute(p,"feed",t.id)
 check(p.hp == 14 and t.fed == 1,"Corpse feeding restores four HP and records depletion")
 t.human = true
 check(not s.reason(p,"feed",t.id).is_empty(),"Revivifying bodies cannot be eaten")
 p.human = true
 p.infected = true
 p.hp = 20
 t.down = false
 t.human = true
 t.hp = 20
 t.infected = true
 p.inventory.clear()
 s.give_item(p,"first_aid_kit")
 var b = s.current_block(p)
 b.type = "hospital"
 b.ruin = 0
 b.generator = true
 b.generator_hp = 6
 b.fuel_until = s.minute+1440
 s.execute(p,"heal",t.id)
 check(t.hp == 35 and not t.infected,"First Aid and powered Surgery heal fifteen and cure infection")
 p.infected = false
 p.inventory.clear()
 s.give_item(p,"pistol")
 var pistol = p.inventory[0]
 p.equipped = pistol.uid
 t.human = false
 t.zombie_skills = ["brain_rot","flesh_rot"]
 t.inventory.clear()
 s.give_item(t,"flak_jacket")
 check(s.attack_stats(p,t,"attack",pistol).hit == 65,"Full handgun tree reaches sixty-five percent")
 t.hp = 50
 for attempt in range(30):
  pistol.ammo = 6
  s.execute(p,"attack",t.id)
  if t.hp < 50: break
 check(t.hp == 46,"Flak and Flesh Rot reduce firearm damage without stacking")
 check(s.max_hp(t) == 60,"Flesh Rot raises zombie HP")
 p.scout_site = -1
 ready(s,p)
 check(s.reason(p,"scout").is_empty() and s.cost(p,"scout") == 30,"Safehouse scouting is a thirty-AP skill action")
 s.execute(p,"scout")
 for i in range(5):
  check(s.cost(p,"wait") == 0,"Scouting discounts one of five daily actions")
  s.execute(p,"wait")
 check(s.cost(p,"wait") == 1,"Scouting stops discounting after five actions")
 p.scout_site = -1
 p.inventory.clear()
 s.give_item(p,"dna_extractor")
 var other_side: bool = z.inside
 z.inside = not p.inside
 t.zombie_skills.clear()
 ready(s,p)
 var xp = p.xp
 p.human_skills.erase("necro_employment")
 check(not s.act("extract",t.id).ok,"DNA extraction requires NecroTech Employment")
 p.human_skills.append("necro_employment")
 t.zombie_skills.append("brain_rot")
 var blocked_sample = s.act("extract",t.id)
 check(not blocked_sample.ok and blocked_sample.message == s.BRAIN_ROT_EXTRACTION_BLOCKED and p.xp == xp,"Brain Rot blocks DNA extraction when no other zombie can be sampled")
 t.zombie_skills.clear()
 check(s.act("extract",t.id).ok and t.tagged_until > s.minute and p.xp == xp+4,"DNA extraction marks a zombie and awards four XP")
 check(not s.reason(p,"extract",t.id).is_empty(),"Current DNA tag prevents repeated XP farming")
 z.inside = other_side
 p.inventory.clear()
 s.give_item(p,"radio_transmitter")
 ready(s,p)
 p.human_skills.erase("radio_operation")
 b.generator = false
 check(not s.reason(p,"install_radio").is_empty(),"Installing a transmitter requires power")
 b.generator = true
 b.fuel_until = s.minute+1440
 check(s.reason(p,"install_radio").is_empty(),"Any survivor can install a transmitter in a powered interior")
 s.execute(p,"install_radio")
 check(b.radio and b.radio_hp == 6 and s.item_kind(p,"radio_transmitter").is_empty(),"Installation consumes transmitter and records condition")
 p.human_skills.erase("radio_operation")
 ready(s,p)
 check(s.reason(p,"broadcast",-1,{"frequency":29.0}).is_empty() and not s.reason(p,"broadcast",-1,{"frequency":28.0}).is_empty(),"Untrained survivors can transmit only on the public band")
 check(not s.reason(p,"tune_transmitter",-1,{"frequency":25.92}).is_empty(),"Reserved military channels cannot be used by ordinary transmitters")
 p.human_skills.append("radio_operation")
 check(s.act("tune_transmitter",-1,{"frequency":27.0}).ok and is_equal_approx(b.frequency,27.0),"Radio Operation unlocks the restricted band")
 ready(s,p)
 b.radio_hp = 2
 check(not s.reason(p,"repair_radio").is_empty(),"Transmitter repair requires a toolbox")
 s.give_item(p,"toolbox")
 check(s.reason(p,"repair_radio").is_empty(),"Construction and toolbox allow transmitter repair")
 s.execute(p,"repair_radio")
 check(b.radio_hp == 6,"Repair restores transmitter condition")
 s.give_item(p,"mobile_phone")
 s.give_item(t,"mobile_phone")
 t.human = true
 var mast = s.blocks[54]
 mast.generator = true
 mast.ruin = 0
 mast.generator_hp = 6
 mast.fuel_until = s.minute+1440
 ready(s,p)
 check(s.reason(p,"phone",t.id).is_empty(),"Phones work with two handsets and a powered local mast")
 mast.fuel_until = 0
 check(not s.reason(p,"phone",t.id).is_empty(),"Phone service fails when mast loses power")
 s.give_item(p,"spray_can")
 ready(s,p)
 s.execute(p,"tag",-1,{"text":"Safe shelter"})
 check(b.graffiti_inside == "Safe shelter","Spray-painted messages persist on the interior wall")
 s.give_item(p,"painting")
 var painting = s.item_kind(p,"painting")
 s.execute(p,"decorate",-1,{"uid":painting.uid})
 check("painting" in b.decorations and s.item_kind(p,"painting").is_empty(),"Decorations move from inventory to interior")
 p.human = false
 s.execute(p,"smash_decorations")
 check(b.decorations.is_empty(),"Zombies can destroy installed decorations")
 b.type = "mall"
 b.generator = true
 b.fuel_until = s.minute+1440
 p.human = true
 p.human_skills.erase("bargain_hunting")
 var shopping = s.item_search_chance(b,"first_aid_kit",p,"drugstore")
 p.human_skills.append("bargain_hunting")
 check(is_equal_approx(s.item_search_chance(b,"first_aid_kit",p,"drugstore"),shopping*2.0),"Bargain Hunting improves targeted mall searches")
 check(s.item_search_chance(b,"shotgun",p,"drugstore") == 0,"Shopping chooses appropriate store inventory")
 b.ruin = 3
 check(s.powered(b) and s.item_search_chance(b,"first_aid_kit",p,"drugstore") > 0 and is_equal_approx(s.search_chance(b,p,"drugstore"),0.1),"Powered ruins retain lights but lose mall search bonuses")
 b.ruin = 0
 p.human = false
 p.zombie_skills.append("scent_death")
 s.execute(p,"smell")
 check(s.sense_report.begins_with("SCENT DEATH"),"Scent Death produces local intelligence")
 p.zombie_skills.append_array(["feeding_drag","feeding_groan","bellow","death_rattle","flailing_gesture","lurching_gait","ankle_grab"])
 t.human = true
 t.down = false
 t.hp = 12
 b.barricade = 0
 b.doors = false
 ready(s,p)
 check(s.reason(p,"drag",t.id).is_empty(),"Feeding Drag permits dying prey through an open entrance")
 t.down = true
 check(s.reason(p,"drag",t.id).is_empty(),"Feeding Drag also permits unconscious survivors")
 t.down = false
 p.zombie_skills.erase("memories")
 check(not s.act("close").ok and not b.doors,"Untrained zombies cannot secure doors")
 p.zombie_skills.append("memories")
 check(s.act("close").ok and b.doors,"Memories of Life lets zombies secure doors")
 ready(s,p)
 b.doors = true
 check(not s.reason(p,"drag",t.id).is_empty(),"Closed doors prevent dragging prey")
 b.doors = false
 s.execute(p,"drag",t.id)
 check(not p.inside and not t.inside,"Feeding Drag moves both actors into the street")
 z.x = p.x+1
 z.y = p.y
 z.down = false
 z.human = false
 s.reindex()
 s.execute(p,"groan")
 check(z.memory == b.id and z.memory_until > s.minute,"Feeding Groan attracts nearby zombies to prey")
 check(s.cost(p,"bellow") == 1,"Bellow falls back to an ordinary groan without twenty-five prey")
 s.execute(p,"say",-1,{"text":"Hello survivors"})
 check(not p.speech.to_lower().contains("survivors") and p.speech_until > s.now(),"Death Rattle converts speech to a groaned vocabulary")
 check(s.cost(p,"move") == 1 and s.cost(p,"stand") == 1,"Lurching Gait and Ankle Grab reduce AP costs")
 p.headshot = 5
 check(s.cost(p,"stand") == 6,"Headshot penalty adds to Ankle Grab")
 s.claim_grasp(p,t)
 s.die(t)
 check(p.grasp_target == -1 and t.grasped_by == -1,"Death releases both ends of a grasp")
 for kind in C.BUILDINGS:
  check(ResourceLoader.exists("res://assets/blocks/"+kind+".png") and ResourceLoader.exists("res://assets/settings/"+kind+"_inside.png") and ResourceLoader.exists("res://assets/settings/"+kind+"_outside.png"),"Building has map and both scene assets: "+kind)
 for kind in C.OUTDOORS:
  check(ResourceLoader.exists("res://assets/blocks/"+("streets" if kind == "street" else kind)+".png") and ResourceLoader.exists("res://assets/settings/"+kind+"_outside.png"),"Outdoor site has map and environment art: "+kind)
 check(not s.fort_move_reason(p,s.blocks[3],s.blocks[2]).is_empty() and s.fort_move_reason(p,s.blocks[13],s.blocks[12]).is_empty(),"Fort walls channel entry through gatehouse")
 check(s.blocks[7].complex == s.blocks[8].complex and not s.blocks[7].complex.is_empty(),"Large building squares share a complex identity")
 var save_path = "user://content-expansion-test.json"
 var state = [p.grasp_target,p.trail_from,b.graffiti,b.graffiti_inside,b.decorations.duplicate(),b.radio,b.radio_hp]
 s.save_to(save_path)
 var restored = Sim.new()
 restored.load_from(save_path)
 var rp = restored.player()
 var rb = restored.current_block(rp)
 check(state == [rp.grasp_target,rp.trail_from,rb.graffiti,rb.graffiti_inside,rb.decorations,rb.radio,rb.radio_hp],"Extended combat, scent and building state survives save/load")
 for occupation in ["Private","Medic","Scout","NecroTech Lab Assistant","Doctor","Police Officer","Firefighter","Consumer","Corpse"]:
  var new_game = Sim.new()
  new_game.start(42,occupation)
  check(new_game.player().job == occupation and new_game.player().human == (occupation != "Corpse"),"New-game occupation and form: "+occupation)
 print("CONTENT CHECKS: ",checks," FAILURES: ",failures)
 quit(0 if failures == 0 else 1)

func communication_rules() -> void:
 var s = Sim.new()
 s.start(23)
 var p = s.player()
 var b = s.current_block(p)
 s.give_item(p,"spray_can")
 var spare: Dictionary = p.inventory.back()
 s.give_item(p,"spray_can")
 var can: Dictionary = p.inventory.back()
 p.inside = false
 ready(s,p)
 check(not s.act("tag",-1,{"text":"   ","uid":can.uid}).ok and p.ap == 50,"Blank tags preserve paint and AP")
 check(s.act("tag",-1,{"text":"Revive point","uid":can.uid}).ok and s.revive_sites.has(b.id),"Exterior tag registers a revive point")
 check(s.paint_remaining(p,can) == 1 and s.paint_remaining(p,spare) == 2,"A selected spray can wears independently")
 p.inside = true
 ready(s,p)
 check(s.act("tag",-1,{"text":"X".repeat(51),"uid":can.uid}).ok and b.graffiti_inside.length() == 50,"Interior tags have a fifty-character limit")
 check(s.item_by_uid(p,can.uid).is_empty() and s.revive_sites.has(b.id),"An exhausted can is consumed and the exterior marker survives an interior tag")
 check(not s.location_description(p).contains("Revive point"),"Survivors read the graffiti on their current side only")
 p.inside = false
 check(s.location_description(p).contains("Revive point"),"The exterior tag is readable from the street")
 p.human_skills.append("tagging")
 ready(s,p)
 check(s.act("tag",-1,{"text":"Entrance clear","uid":spare.uid}).ok and s.paint_remaining(p,spare) == 2 and not s.revive_sites.has(b.id),"Tagging extends a fresh can and painting over a marker clears it")

 s.give_item(p,"radio")
 var first: Dictionary = p.inventory.back()
 s.give_item(p,"radio")
 var second: Dictionary = p.inventory.back()
 ready(s,p)
 check(s.act("tune",-1,{"frequency":26.0,"uid":first.uid}).ok and p.ap == 49,"A survivor can tune a handheld receiver to the restricted band for one AP")
 ready(s,p)
 check(s.act("tune",-1,{"frequency":29.0,"uid":second.uid}).ok and s.radio_receives(p,26.0) and s.radio_receives(p,29.0),"Two handheld receivers listen on independent channels")
 p.inside = true
 b.generator = true
 b.fuel_until = s.minute+1440
 s.give_item(p,"radio_transmitter")
 ready(s,p)
 check(s.act("install_radio").ok and is_equal_approx(b.frequency,C.PUBLIC_RADIO_FREQUENCY),"An installed transmitter starts on the public channel")
 ready(s,p)
 check(not s.act("broadcast",-1,{"text":" ","frequency":29.0}).ok and p.ap == 50,"A blank broadcast costs no AP")
 check(s.act("broadcast",-1,{"text":"Defend","frequency":29.0}).ok and s.heard_defense_call(p).get("site",-1) == b.id,"Public broadcast delivers an offline defense call")
 check(s.act("broadcast",-1,{"text":"Second message"}).ok == false,"Radio actions observe recovery")
 ready(s,p)
 check(s.act("broadcast",-1,{"text":"Y".repeat(51)}).ok and str(s.messages.back().text).ends_with("Y".repeat(50)) and not str(s.messages.back().text).ends_with("Y".repeat(51)),"Radio broadcasts have a fifty-character limit")
 p.channel = 26.5
 first.erase("frequency")
 var path = "user://communication-test.json"
 check(s.save_to(path) == OK,"Communication state saves")
 var loaded = Sim.new()
 check(loaded.load_from(path).is_empty(),"Communication state loads")
 var listener = loaded.player()
 check(loaded.radio_receives(listener,26.5) and is_equal_approx(loaded.item_by_uid(listener,second.uid).frequency,29.0),"Legacy receiver frequency migrates alongside a new receiver's channel")
 check(loaded.current_block(listener).graffiti == "Entrance clear" and loaded.current_block(listener).graffiti_inside.length() == 50 and loaded.paint_remaining(listener,loaded.item_by_uid(listener,spare.uid)) == 2,"Both walls and a partially used can survive loading")

func scent_rules() -> void:
 var s = Sim.new()
 s.start(4321,"Volunteer",{"mode":"malton"})
 var p = s.player()
 var survivor = s.actors[1]
 for other in s.actors:
  other.x = 0; other.y = 0; other.down = true
 p.x = 20; p.y = 20; p.down = false; p.human = false; p.inside = false; p.hp = 40
 p.zombie_skills = ["scent_fear","scent_blood","scent_death","scent_trail"]
 survivor.x = p.x; survivor.y = p.y; survivor.down = false; survivor.human = true; survivor.inside = false; survivor.hp = 12
 survivor.infected = true
 survivor.human_skills = ["necro_employment","lab_experience"]
 survivor.inventory.clear()
 s.reindex()
 var description = s.location_description(p)
 check(description.contains("[12/50 HP] (dying, infected)"),"Zombie room text combines Scent Fear and Scent Blood")
 survivor.hp = 24
 check(s.survivor_condition(p,survivor) == "wounded","Scent Fear shows wounded below twenty-five HP")
 survivor.hp = 25
 check(s.survivor_condition(p,survivor).is_empty(),"Scent Fear leaves healthy survivors unmarked")
 for command in ["attack","extract","heal","revive"]:
  s.clear_scent_trail(p)
  p.zombie_skills.erase("brain_rot")
  p.hp = 40
  ready(s,survivor)
  if command == "extract": s.give_item(survivor,"dna_extractor")
  if command == "heal": s.give_item(survivor,"first_aid_kit")
  if command == "revive":
   s.give_item(survivor,"syringe")
   p.zombie_skills.append("brain_rot")
  var success = s._try(survivor,command,p.id,{"unarmed":true})
  check(success == (command != "revive") and p.trail_from == survivor.id,"Scent Trail activates on "+command)
 p.zombie_skills.erase("brain_rot")
 for step in range(9):
  ready(s,survivor)
  s._try(survivor,"move",-1,{"dx":1,"dy":1})
 check(s.location_description(p).contains("9 blocks southeast"),"Scent Trail automatically reports the live relative position")
 var save_path = "user://scent-trail-test.json"
 check(s.save_to(save_path) == OK,"Active scent trail saves")
 var loaded = Sim.new()
 check(loaded.load_from(save_path).is_empty() and loaded.scent_trail_text(loaded.player()).contains("9 blocks southeast"),"Active scent trail reappears on load")
 ready(s,survivor)
 s._try(survivor,"move",-1,{"dx":1,"dy":1})
 check(p.trail_from == -1 and s.location_description(p).contains("(Scent lost)"),"Scent breaks at exactly ten blocks")
 ready(s,survivor)
 s._try(survivor,"move",-1,{"dx":-1,"dy":-1})
 check(s.scent_trail_target(p).is_empty(),"Returning to range does not reacquire a broken trail")
 survivor.x = p.x; survivor.y = p.y
 s.reindex()
 s.start_scent_trail(p,survivor)
 ready(s,survivor)
 check(s._try(survivor,"revive",p.id) and p.trail_from == -1 and not p.trail_lost,"Successful revival clears Scent Trail")
 p.down = false; p.hp = 40; p.human = false
 s.start_scent_trail(p,survivor)
 s.die(p)
 check(p.trail_from == -1,"Death clears the zombie's trail")
 p.down = false; p.hp = 40; p.human = false
 s.start_scent_trail(p,survivor)
 survivor.hp = 1
 var xp = p.xp
 for attempt in range(100):
  ready(s,p)
  s.act("attack",survivor.id,{"unarmed":true})
  if survivor.down: break
 check(survivor.down and p.trail_from == -1 and p.xp == xp+21,"Survivor death clears tracking and Scent Fear awards ten additional XP")
 var body = s.actors[2]
 body.x = p.x; body.y = p.y; body.human = true; body.inside = false
 var zombie = s.actors[3]
 zombie.x = p.x; zombie.y = p.y; zombie.human = false; zombie.down = false
 s.reindex()
 ready(s,p)
 check(s.act("smell").ok and p.ap == 49 and s.scent_heatmap.size() == 121,"Scent Death costs one AP for an eleven-square map")
 check(s.scent_heatmap[60].bodies == 2 and s.scent_heatmap[60].zombies == 1 and s.scent_heatmap[60].revivifying == 1,"Heat map separates corpses, zombies and revivification")
 p.human = true
 ready(s,p)
 check(not s.act("smell").ok and s.location_description(p).contains("There are 2 dead bodies here. One of them smells strange."),"Living Scent Death users identify corpses without the tactical map")

func call_hearing_rules() -> void:
 var s = Sim.new()
 # Build the full hearing range up front so spatial, level and suburb
 # indexes all describe the same map, including the eleventh block.
 s.start(912,"Private",{"mode":"random","width":22,"height":10,"counts":{},
  "malls":0,"forts":0,"zoos":0,"survivors":4,"zombies":0})
 for actor in s.actors:
  actor.down = true
 var p = s.player()
 var caller = s.actors[1]
 var zombie = s.actors[2]
 var responder = s.actors[3]
 var civilian = s.actors[4]
 caller.x = 0; caller.y = 0; caller.human = false; caller.down = false; caller.inside = false
 caller.zombie_skills = ["feeding_groan","bellow"]
 p.x = 6; p.y = 0; p.down = false; p.inside = false
 zombie.x = 6; zombie.y = 1; zombie.human = false; zombie.down = false; zombie.wants_revive = false
 responder.x = 6; responder.y = 2; responder.human = true; responder.down = false; responder.job = "Police Officer"
 civilian.x = 7; civilian.y = 0; civilian.human = true; civilian.down = false; civilian.job = "Consumer"
 s.reindex()
 s.messages.clear()
 s.execute(caller,"groan")
 check(p.get("heard_call","") == "groan" and zombie.memory == s.current_block(caller).id and responder.get("heard_call","") == "groan","Groans reach players, zombies and human NPCs six blocks away")
 check(civilian.get("heard_call","") == "" and s.messages.any(func(e): return e.action == "groan"),"Groans appear in the player's feed but do not reach seven blocks")
 check(not s.npc_planner._respond_to_call(s,civilian,s.current_block(civilian),0,0),"Civilian occupations do not investigate calls")
 check(s.npc_planner._respond_to_call(s,responder,s.current_block(responder),0,0),"Police investigate a call when able")
 p.x = 9; p.y = 0
 civilian.x = 9; civilian.y = 1
 s.reindex()
 s.messages.clear()
 s.execute(caller,"bellow")
 check(p.heard_call == "bellow" and civilian.heard_call == "bellow" and s.messages.any(func(e): return e.action == "bellow"),"Bellows reach both player and civilian beyond groan range")
 for job in ["Firefighter","Private","Medic","Scout","Guard"]:
  responder.job = job
  responder.x = 6; responder.y = 2; responder.inside = false; responder.ap = 50; responder.busy_until = s.now()
  responder.supply_goal = -1; responder.route.clear(); responder.route_goal = -1
  s.reindex()
  check(s.npc_planner._respond_to_call(s,responder,s.current_block(responder),0,0),job+" can investigate calls")
 caller.x = 0; caller.y = 0
 p.x = 10; p.y = 0; p.human = false
 zombie.x = 10; zombie.y = 1; zombie.memory = -1
 civilian.x = 11; civilian.y = 0; civilian.heard_call = ""
 s.reindex()
 s.messages.clear()
 s.execute(caller,"bellow")
 check(p.heard_call == "bellow" and zombie.memory == 0 and civilian.heard_call == "" and s.messages.any(func(e): return e.action == "bellow"),"Bellow reaches zombie players and NPCs at ten blocks, but not eleven")
 p.x = 11
 s.reindex()
 s.messages.clear()
 s.execute(caller,"bellow")
 check(not s.messages.any(func(e): return e.action == "bellow"),"Bellow stays out of the player feed beyond ten blocks")

func item_weapon_rules() -> void:
 var s = Sim.new()
 s.start(1201)
 var p = s.player()
 var t = s.actors[1]
 p.human = true
 p.inside = false
 p.human_skills = ["hand_to_hand"]
 p.inventory.clear()
 t.human = false
 t.down = false
 t.hp = 1000
 s.give_item(p,"fuel_can")
 var can = p.inventory.back()
 p.equipped = can.uid
 check(s.attack_stats(p,t,"attack",can).damage == 1 and s.attack_stats(p,t,"attack",can).hit == 25,"Fuel cans are usable melee weapons")
 for attempt in range(100):
  if s.item_by_uid(p,can.uid).is_empty(): break
  s.execute(p,"attack",t.id)
 check(t.get("fuel_soaked",false) and s.item_by_uid(p,can.uid).is_empty(),"A successful fuel can attack soaks its target and consumes the can")
 check(s.attack_stats(p,t,"attack",{"kind":"flare_gun"}).damage == 30,"Flares deal double damage to soaked targets")
 s.give_item(p,"toolbox")
 check(s.attack_stats(p,t,"attack",p.inventory.back()).damage == 2,"Toolboxes can be used as weapons")
 s.give_item(p,"flare_gun")
 p.inside = true
 check(not s.reason(p,"flare",-1,{},true).is_empty(),"Signal flares cannot be fired indoors")
 p.inside = false
 check(s.reason(p,"flare",-1,{},true).is_empty(),"Signal flares can be fired outdoors")

func human_balance_rules() -> void:
 var s = Sim.new()
 s.start(907)
 var p = s.player()
 var t = s.actors[1]
 p.human_skills = []
 p.inside = false
 check(s.attack_stats(p,t,"attack").hit == 10 and s.attack_stats(p,t,"attack").damage == 1,"Untrained human fists hit at ten percent for one damage")
 p.human_skills = ["hand_to_hand"]
 check(s.attack_stats(p,t,"attack").hit == 25,"Hand-to-hand raises fists to twenty-five percent")
 var flare = {"kind":"flare_gun"}
 p.human_skills = []
 check(s.attack_stats(p,t,"attack",flare).hit == 2.5,"Untrained flare accuracy preserves fractional two and a half percent")
 p.human_skills = ["firearms","pistol_training","advanced_pistol","shotgun_training","advanced_shotgun"]
 var stats = s.attack_stats(p,t,"attack",flare)
 check(stats.hit == 15 and stats.damage == 15 and stats.ranged and C.ITEMS.flare_gun.single_use,"Basic firearms caps flare accuracy at fifteen percent without changing damage or single-use status")
 for kind in ["pistol","shotgun"]:
  var firearm = {"kind":kind}
  check(s.attack_stats(p,t,"attack",firearm).hit == 65,"Fully trained firearm reaches 65 percent: "+kind)
  var trained = p.human_skills
  p.human_skills = ["firearms"]
  check(s.attack_stats(p,t,"attack",firearm).hit-C.ITEMS[kind].hit == 15,"Basic firearm training adds fifteen points: "+kind)
  p.human_skills = trained
 p.human_skills = ["hand_to_hand","knife_combat","axe_proficiency"]
 check(s.attack_stats(p,t,"attack",{"kind":"knife"}).hit == 50 and s.attack_stats(p,t,"attack",{"kind":"fire_axe"}).hit == 40,"Specialized melee reaches the requested knife and axe totals")
 p.inside = true
 s.current_block(p).type = "cinema"
 s.current_block(p).generator = false
 p.human_skills = []
 check(s.attack_stats(p,t,"attack",flare).hit == 1.25,"Darkness retains fractional flare accuracy rather than truncating it")
 p.inside = false
 var successes = 0
 s.rng.seed = 4422
 for attempt in range(40000):
  if s.roll_attack_hit(2.5): successes += 1
 check(float(successes)/40000 > 0.023 and float(successes)/40000 < 0.027,"Seeded fractional hit rolls land near two and a half percent rather than two or three")
 p.human_skills = []
 stats = s.attack_stats(p,t,"attack",{"kind":"hockey_stick"})
 check(stats.hit == 10 and stats.damage == 3,"Hockey sticks deal three damage with ten percent base accuracy")
 p.human_skills = ["hand_to_hand"]
 check(s.attack_stats(p,t,"attack",{"kind":"hockey_stick"}).hit == 25,"Trained hockey sticks retain twenty-five percent accuracy")
 check(s.melee_break_chance({"kind":"pool_cue"}) == 0.2,"Pool cue break chance remains twenty percent per successful hit")
 # Verify real flare attacks use the fractional roll and still consume the weapon.
 p.human_skills = []
 p.inventory.clear()
 t.human = false
 t.hp = 100000
 t.down = false
 var probe = RandomNumberGenerator.new()
 var flare_transactions = true
 for attempt in range(250):
  s.give_item(p,"flare_gun")
  p.equipped = p.inventory.back().uid
  var uid = p.equipped
  var hp = t.hp
  probe.state = s.rng.state
  var expected_hit = probe.randf()*100.0 < 2.5
  s.execute(p,"attack",t.id)
  flare_transactions = flare_transactions and (t.hp < hp) == expected_hit and s.item_by_uid(p,uid).is_empty() and p.equipped == -1
 check(flare_transactions,"Actual flare attacks use the fractional chance and consume the single-use gun even on misses")
 var firefighter_game = Sim.new()
 firefighter_game.start(907,"Firefighter")
 var firefighter = firefighter_game.player()
 var axe = firefighter_game.item_by_uid(firefighter,firefighter.equipped)
 check(axe.kind == "fire_axe" and firefighter_game.has_skill(firefighter,"axe_proficiency") and not firefighter_game.has_skill(firefighter,"hand_to_hand") and firefighter_game.attack_stats(firefighter,firefighter_game.actors[1],"attack",axe).hit == 40,"New firefighters start with Axe Proficiency alone for forty percent axe accuracy")
 firefighter.xp = 1000
 check(firefighter_game.learn("hand_to_hand").is_empty() and firefighter_game.attack_stats(firefighter,firefighter_game.actors[1],"attack",axe).hit == 40,"Firefighters can learn hand-to-hand later to reach forty percent axe accuracy")
