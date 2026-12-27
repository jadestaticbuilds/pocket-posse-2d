extends Node2D
## Pocket Posse Stage 1 — turn-based wild battle. FIGHT / SNARE n / RUN.

var rng := RandomNumberGenerator.new()
var foe: Dictionary
var active_idx := 0
var busy := false
var over := false
var foe_sprite: AnimatedSprite2D
var my_sprite: AnimatedSprite2D
var msg_label: Label
var menu_box: VBoxContainer
var foe_info: Label
var my_info: Label
var foe_bar: ProgressBar
var my_bar: ProgressBar
var foe_dust := 0
var foe_poison_turns := 0
var my_dust := 0
var my_poison_turns := 0
var foe_sleep := 0 # Drowse turns REMAINING for the foe (rolled 1-3 at application)
var my_sleep := 0 # Drowse turns REMAINING for my active critter
var foe_flinch := false # a landed flinch consumes the side's next action (item 26)
var my_flinch := false
var orbs_thrown := 0 # for first-orb method modifiers (casting/tapping)
var result := "" # win, caught, fled, lost
# S1: trainer-team state + stat stages (atk/def/spd/eva, from move riders)
var enemy_team: Array = []
var enemy_idx := 0
var my_stages := {"atk":0,"def":0,"spd":0,"eva":0}
var foe_stages := {"atk":0,"def":0,"spd":0,"eva":0}
var _foe_faint_busy := false

func mine() -> Dictionary: return GS.party[active_idx]

func _wet_context() -> bool:
	return GS.weather == "storm" or GS.battle_context in ["water", "casting"]

func is_trainer_battle() -> bool: return GS.battle_kind != "wild"

static func stage_mult(stage: int) -> float:
	return clampf(1.0 + 0.25 * float(stage), 0.4, 2.5)

func _ready() -> void:
	rng.seed = GS.battle_seed if GS.qa_mode else int(Time.get_unix_time_from_system())
	if is_trainer_battle() and GS.battle_trainer.has("team"):
		enemy_team = GS.battle_trainer["team"].duplicate(true)
		enemy_idx = 0
	foe = GS.battle_enemy.duplicate(true)
	active_idx = GS.first_alive_index()
	foe_dust = int(foe.get("dust_turns",0)); my_dust = int(mine().get("dust_turns",0))
	# Status counters are PER MEMBER (review item 28): load the active
	# critters' own counters, never a battle-wide shared count.
	foe_poison_turns = int(foe.get("poison_turns",0)); my_poison_turns = int(mine().get("poison_turns",0))
	foe_sleep = int(foe.get("sleep_turns",0)); my_sleep = int(mine().get("sleep_turns",0))
	if _wet_context():
		# Dustblind clears instantly in rain or near open water (item 27).
		foe_dust = 0; my_dust = 0
		foe["dust_turns"] = 0; mine()["dust_turns"] = 0
	_build_scene()
	if is_trainer_battle():
		var tname: String = GS.battle_trainer.get("name","A trainer")
		show_msg("%s wants to fight!" % tname)
	else:
		show_msg("A wild %s appeared!" % GameData.SPECIES[foe["species"]]["name"])
	show_main_menu()
	if GS.qa_playthrough and GS.qa_stage == 2:
		run_qa_battle()
	elif "--qa-shot" in OS.get_cmdline_user_args():
		await get_tree().create_timer(0.8).timeout
		DirAccess.make_dir_recursive_absolute("res://qa/stage1")
		var img := get_viewport().get_texture().get_image()
		img.save_png("res://qa/stage1/battle.png")
		print("QA_SHOT battle")
		get_tree().quit()

func _build_scene() -> void:
	# backdrop: warm sky + ground band
	var bg := Polygon2D.new()
	bg.polygon = PackedVector2Array([Vector2(0,0),Vector2(1280,0),Vector2(1280,470),Vector2(0,470)])
	bg.color = Color(0.92,0.76,0.52); bg.z_index=-10; add_child(bg)
	var gnd := Polygon2D.new()
	gnd.polygon = PackedVector2Array([Vector2(0,470),Vector2(1280,470),Vector2(1280,720),Vector2(0,720)])
	gnd.color = Color(0.72,0.58,0.36); gnd.z_index=-9; add_child(gnd)
	# platforms
	for p in [Vector2(900,388), Vector2(330,548)]:
		var pts := PackedVector2Array()
		for i in 24:
			var a := TAU*i/24.0
			pts.append(p + Vector2(cos(a)*190, sin(a)*38))
		var poly := Polygon2D.new(); poly.polygon = pts; poly.color = Color(0.6,0.5,0.3); poly.z_index=-5; add_child(poly)
	foe_sprite = GS.make_baked_sprite(foe["species"], 300.0)
	foe_sprite.position = Vector2(900, 400)
	foe_sprite.play("down_idle")
	add_child(foe_sprite)
	my_sprite = GS.make_baked_sprite(mine()["species"], 300.0)
	my_sprite.position = Vector2(330, 560)
	my_sprite.play("up_idle")
	add_child(my_sprite)
	var layer := CanvasLayer.new(); layer.layer = 20; add_child(layer)
	foe_info = _info_label(Vector2(40,36)); layer.add_child(foe_info)
	foe_bar = _bar(Vector2(40,96), 300); layer.add_child(foe_bar)
	my_info = _info_label(Vector2(840,452)); layer.add_child(my_info)
	my_bar = _bar(Vector2(840,512), 300); layer.add_child(my_bar)
	# message box
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color=Color(0.98,0.94,0.85,0.97); sb.border_color=Color(0.35,0.22,0.1)
	sb.set_border_width_all(3); sb.set_corner_radius_all(6)
	sb.content_margin_left=14; sb.content_margin_right=14; sb.content_margin_top=10; sb.content_margin_bottom=10
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left=40; panel.offset_right=-40; panel.offset_top=-168; panel.offset_bottom=-24
	layer.add_child(panel)
	var hb := HBoxContainer.new(); panel.add_child(hb)
	msg_label = Label.new(); msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_label.add_theme_font_size_override("font_size",22)
	msg_label.add_theme_color_override("font_color", Color(0.16,0.1,0.04))
	msg_label.custom_minimum_size = Vector2(700,120)
	hb.add_child(msg_label)
	menu_box = VBoxContainer.new(); hb.add_child(menu_box)
	_refresh_info()

func _info_label(pos:Vector2) -> Label:
	var l := Label.new(); l.position = pos
	l.add_theme_font_size_override("font_size",22)
	l.add_theme_color_override("font_color", Color(0.16,0.1,0.04))
	l.add_theme_color_override("font_shadow_color", Color(1,0.95,0.85,0.7))
	l.add_theme_constant_override("shadow_offset_x",1); l.add_theme_constant_override("shadow_offset_y",1)
	return l
func _bar(pos:Vector2, w:float) -> ProgressBar:
	var b := ProgressBar.new(); b.position=pos; b.custom_minimum_size=Vector2(w,20)
	b.min_value=0; b.show_percentage=false
	var bg := StyleBoxFlat.new(); bg.bg_color=Color(0.25,0.2,0.14); bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new(); fill.bg_color=Color(0.25,0.75,0.3); fill.set_corner_radius_all(4)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fill)
	return b

func _refresh_info() -> void:
	var fm := GameData.maxhp(foe["species"], int(foe["level"]))
	foe_info.text = "%s   Lv%d%s" % [GameData.SPECIES[foe["species"]]["name"], int(foe["level"]), ("  ["+foe["status"]+"]") if foe["status"]!="" else ""]
	foe_bar.max_value = fm; foe_bar.value = int(foe["hp"])
	var mm := GameData.maxhp(mine()["species"], int(mine()["level"]))
	my_info.text = "%s   Lv%d%s\nHP %d / %d" % [GameData.SPECIES[mine()["species"]]["name"], int(mine()["level"]), ("  ["+mine()["status"]+"]") if mine()["status"]!="" else "", int(mine()["hp"]), mm]
	my_bar.max_value = mm; my_bar.value = int(mine()["hp"])

func show_msg(t:String) -> void:
	msg_label.text = t
var _menu_fresh := true # next add_btn is a new menu's first button
func clear_menu() -> void:
	_menu_fresh = true
	for c in menu_box.get_children(): c.queue_free()
func add_btn(text:String, fn:Callable) -> void:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(210,44)
	b.add_theme_font_size_override("font_size",20)
	b.pressed.connect(fn); menu_box.add_child(b)
	if _menu_fresh: # keyboard-only play: arrows + Z/Enter drive the menus
		_menu_fresh = false
		b.call_deferred("grab_focus")

func show_main_menu() -> void:
	if over: return
	clear_menu()
	add_btn("FIGHT", show_moves)
	add_btn("SNARE  (%d)" % GS.orbs, try_snare)
	add_btn("PARTY", show_party_switch)
	add_btn("RUN", try_run)

func show_moves() -> void:
	clear_menu()
	for mv in mine()["moves"]:
		var d: Dictionary = GameData.MOVES[mv]
		add_btn("%s  (%s %s)" % [mv, d["t"], str(int(d["p"])) if int(d["p"])>0 else "—"], _choose_move.bind(mv))
	add_btn("Back", show_main_menu)

func show_party_switch() -> void:
	clear_menu()
	for i in GS.party.size():
		if i != active_idx and int(GS.party[i]["hp"]) > 0:
			add_btn(GameData.SPECIES[GS.party[i]["species"]]["name"] + " Lv%d" % int(GS.party[i]["level"]), _switch_to.bind(i))
	add_btn("Back", show_main_menu)

func _switch_to(i:int) -> void:
	if busy: return
	busy = true; clear_menu()
	# Counters live in the member dicts and are written back on every
	# change, so the outgoing critter keeps its own dust/poison/sleep
	# counts and the incoming one brings ITS counts, not the last
	# critter's (review items 27/28). The old code also never set busy
	# or cleared the menu here, allowing overlapping turns.
	_store_my_counters()
	active_idx = i
	_load_my_counters()
	remove_child(my_sprite)
	my_sprite = GS.make_baked_sprite(mine()["species"], 300.0)
	my_sprite.position = Vector2(330,560); my_sprite.play("up_idle"); add_child(my_sprite)
	_refresh_info()
	show_msg("Go, %s!" % GameData.SPECIES[mine()["species"]]["name"])
	await enemy_turn_only() # ends by re-showing the main menu when not over
	busy = false

func _store_my_counters() -> void:
	if GS.party.is_empty(): return
	var m := mine()
	m["dust_turns"] = my_dust
	m["poison_turns"] = my_poison_turns
	m["sleep_turns"] = my_sleep

func _load_my_counters() -> void:
	var m := mine()
	my_dust = int(m.get("dust_turns",0))
	my_poison_turns = int(m.get("poison_turns",0))
	my_sleep = int(m.get("sleep_turns",0))
	my_flinch = false

func move_priority(mv: String) -> int:
	var d: Dictionary = GameData.MOVES[mv]
	if not d.has("priority"): return 0
	if d.has("priority_ch") and rng.randf() * 100.0 >= float(d["priority_ch"]): return 0
	return int(d["priority"])

func _choose_move(mv:String) -> void:
	if busy or over: return
	busy = true; clear_menu()
	var my_spd := int(float(GameData.stat(mine()["species"],"spd",int(mine()["level"]))) * stage_mult(int(my_stages["spd"])))
	var foe_spd := int(float(GameData.stat(foe["species"],"spd",int(foe["level"]))) * stage_mult(int(foe_stages["spd"])))
	var foe_mv := pick_enemy_move()
	var my_pri := move_priority(mv)
	var foe_pri := move_priority(foe_mv)
	var mine_first := my_pri > foe_pri or (my_pri == foe_pri and my_spd >= foe_spd)
	# A critter sent in mid-turn as a replacement does NOT act this
	# turn: the move was chosen for the critter that fainted. (The old
	# code let the fresh replacement immediately fire the fainted
	# critter's move, on both sides.)
	var my_idx_before := active_idx
	var foe_idx_before := enemy_idx
	if mine_first:
		await do_move(mine(), foe, mv, true)
		if not over and enemy_idx == foe_idx_before and int(foe["hp"]) > 0:
			await do_move(foe, mine(), foe_mv, false)
	else:
		await do_move(foe, mine(), foe_mv, false)
		if not over and active_idx == my_idx_before and int(mine()["hp"]) > 0:
			await do_move(mine(), foe, mv, true)
	await end_of_turn()
	busy = false
	if not over: show_main_menu()

func pick_enemy_move() -> String:
	var moves: Array = foe["moves"]
	var damaging: Array = []
	for m in moves:
		if int(GameData.MOVES[m]["p"]) > 0: damaging.append(m)
	var pool := damaging if (damaging.size()>0 and rng.randf()<0.8) else moves
	return pool[rng.randi_range(0, pool.size()-1)]

func do_move(att:Dictionary, def:Dictionary, mv:String, att_is_mine:bool) -> void:
	var d: Dictionary = GameData.MOVES[mv]
	var aname: String = GameData.SPECIES[att["species"]]["name"]
	var dname: String = GameData.SPECIES[def["species"]]["name"]
	# flinch: a landed flinch consumes this action entirely (item 26 —
	# it used to print a line and do nothing).
	if att_is_mine and my_flinch:
		my_flinch = false
		show_msg("%s flinched and couldn't move!" % aname); await wait(0.7); return
	if not att_is_mine and foe_flinch:
		foe_flinch = false
		show_msg("%s flinched and couldn't move!" % aname); await wait(0.7); return
	# status blocks
	if att["status"] == "Drowse":
		# Drowse costs exactly the rolled 1-3 turns (item 24): the
		# counter was rolled at application; each attempt serves one
		# turn, and the critter wakes when the counter runs out. The old
		# per-attempt 75% roll could wake it with ZERO turns lost.
		var remaining := my_sleep if att_is_mine else foe_sleep
		if remaining > 0:
			remaining -= 1
			if att_is_mine: my_sleep = remaining; mine()["sleep_turns"] = remaining
			else: foe_sleep = remaining; foe["sleep_turns"] = remaining
			show_msg("%s is fast asleep." % aname); await wait(0.7)
			if remaining == 0:
				att["status"] = ""
				show_msg("%s woke up!" % aname); await wait(0.4)
			return
		att["status"] = "" # counter spent but status lingered: wake now
	if att["status"] == "Spooked" and rng.randf() < 0.3:
		show_msg("%s is spooked and flinched!" % aname); await wait(0.7); return
	# stat-raise riders (Temper, Updraft, Second Self) target the USER:
	# a self-buff never rolls accuracy (review item 25).
	if d.has("raise"):
		show_msg("%s used %s!" % [aname, mv])
		await wait(0.55)
		var stages: Dictionary = my_stages if att_is_mine else foe_stages
		for k in d["raise"]:
			stages[k] = clampi(int(stages[k]) + int(d["raise"][k]), -4, 4)
		show_msg("%s sharpened itself. (%s)" % [aname, mv])
		await wait(0.6)
		return
	# accuracy (Dustblind x2/3; defender evasion stage from Updraft/Second Self)
	var acc := float(d.get("acc",100))
	var dust := my_dust if att_is_mine else foe_dust
	if dust > 0: acc *= 2.0/3.0
	var def_eva := int(foe_stages["eva"]) if att_is_mine else int(my_stages["eva"])
	if def_eva > 0: acc /= (1.0 + 0.15 * float(def_eva))
	show_msg("%s used %s!" % [aname, mv])
	await wait(0.55)
	if rng.randf()*100.0 > acc:
		show_msg("But it missed!"); await wait(0.6); return
	var power := int(d.get("scavenge_power", int(d["p"])))
	var total_dealt := 0
	if power > 0:
		var mult := GameData.type_mult(d["t"], GameData.SPECIES[def["species"]]["types"])
		if mult == 0.0:
			show_msg("It doesn't affect %s..." % dname); await wait(0.6); return
		var hits := int(d.get("hits", 1))
		for hit_i in hits:
			if int(def["hp"]) <= 0: break
			if hit_i > 0:
				show_msg("%s used %s — again!" % [aname, mv]); await wait(0.4)
			var atk := GameData.stat(att["species"],"atk",int(att["level"]))
			if att["status"] == "Burn": atk = int(atk*0.6)
			var a_stages: Dictionary = my_stages if att_is_mine else foe_stages
			var d_stages: Dictionary = foe_stages if att_is_mine else my_stages
			atk = int(float(atk) * stage_mult(int(a_stages["atk"])))
			var defv := int(float(GameData.stat(def["species"],"def",int(def["level"]))) * stage_mult(int(d_stages["def"])))
			var dmg := int(((2.0*int(att["level"])/5.0 + 2.0) * power * atk / maxi(1, defv)) / 50.0) + 2
			var stab := 1.5 if GameData.SPECIES[att["species"]]["types"].has(d["t"]) else 1.0
			var crit_chance := 0.18 if d.get("crit",false) else 0.06
			var crit: bool = (rng.randf() < crit_chance) and att["status"] != "Spooked"
			dmg = int(dmg * stab * mult * rng.randf_range(0.85,1.0) * (1.5 if crit else 1.0))
			dmg = maxi(1, dmg)
			def["hp"] = maxi(0, int(def["hp"]) - dmg)
			total_dealt += dmg
			_refresh_info()
			var extra := ""
			if crit: extra += " A critical hit!"
			if mult >= 2.0: extra += " It's super effective!"
			elif mult <= 0.5 and mult > 0.0: extra += " It's not very effective..."
			show_msg("%s took %d damage.%s" % [dname, dmg, extra])
			await wait(0.7)
		if def["status"] == "Drowse" and int(def["hp"]) > 0:
			def["status"] = ""
			def["sleep_turns"] = 0
			if att_is_mine: foe_sleep = 0
			else: my_sleep = 0
			show_msg("%s woke up!" % dname); await wait(0.5)
		if att["status"] == "Spooked" and int(def["hp"]) > 0:
			att["status"] = ""
			show_msg("%s found its nerve again." % aname); await wait(0.4)
		# recoil rider (Headbutt, Dive Bomb, Furnace Charge)
		if d.has("recoil") and total_dealt > 0 and int(att["hp"]) > 0:
			var rec := maxi(1, int(float(total_dealt) * float(d["recoil"])))
			att["hp"] = maxi(0, int(att["hp"]) - rec)
			_refresh_info()
			show_msg("%s is hurt by the recoil!" % aname); await wait(0.5)
		# Scavenge: feeding on a KO restores HP
		if d.has("scavenge_heal") and int(def["hp"]) <= 0 and int(att["hp"]) > 0:
			var heal := maxi(1, int(float(GameData.maxhp(att["species"], int(att["level"]))) * float(d["scavenge_heal"])))
			att["hp"] = mini(GameData.maxhp(att["species"], int(att["level"])), int(att["hp"]) + heal)
			_refresh_info()
			show_msg("%s fed and recovered %d HP." % [aname, heal]); await wait(0.5)
	# defense-drop rider (Screech)
	if int(d.get("def_down", 0)) > 0 and int(def["hp"]) > 0:
		var d_stages2: Dictionary = foe_stages if att_is_mine else my_stages
		d_stages2["def"] = clampi(int(d_stages2["def"]) - int(d["def_down"]), -4, 4)
		show_msg("%s's defense dropped!" % dname); await wait(0.4)
	# status effect roll
	var eff: String = d.get("eff","")
	var ch := int(d.get("ch",0))
	if eff != "" and ch > 0 and int(def["hp"]) > 0 and rng.randf()*100.0 < ch:
		apply_status(def, eff, not att_is_mine)
	if int(d.get("flinch",0)) > 0 and int(def["hp"]) > 0 and rng.randf()*100.0 < int(d["flinch"]):
		# A real flinch now: the defender's next action is consumed
		# (checked at the top of do_move). It used to be a text-only
		# no-op (review item 26).
		if att_is_mine: foe_flinch = true
		else: my_flinch = true
		show_msg("%s flinched!" % dname); await wait(0.4)
	await handle_faints()

func apply_status(def:Dictionary, eff:String, def_is_foe:bool) -> void:
	var types: Array = GameData.SPECIES[def["species"]]["types"]
	# Cryptpossum species exception (TYPES_AND_MOVES.md): never Poisoned.
	if eff == "Poison" and bool(GameData.SPECIES[def["species"]].get("no_poison", false)):
		show_msg("%s shrugs off poison entirely. The possum is immune, and proud of it." % GameData.SPECIES[def["species"]]["name"])
		return
	if GameData.status_immune(eff, types):
		show_msg("It doesn't affect %s..." % GameData.SPECIES[def["species"]]["name"])
		return
	if eff == "Dustblind":
		if _wet_context():
			# Clears instantly in rain or near open water (item 27).
			show_msg("The dust washes straight out of %s's eyes." % GameData.SPECIES[def["species"]]["name"])
			return
		if def_is_foe: foe_dust = 3
		else: my_dust = 3
		def["dust_turns"] = 3 # the count lives on the member (item 27)
		show_msg("%s got dust in its eyes!" % GameData.SPECIES[def["species"]]["name"])
		return
	if def["status"] != "": return
	def["status"] = eff
	if eff == "Poison":
		# A fresh poisoning starts THAT critter's ramp at zero (item 28).
		if def_is_foe: foe_poison_turns = 0
		else: my_poison_turns = 0
		def["poison_turns"] = 0
	if eff == "Drowse":
		# Roll the spec's 1-3 lost turns once, at application (item 24).
		var turns := rng.randi_range(1, 3)
		if def_is_foe: foe_sleep = turns
		else: my_sleep = turns
		def["sleep_turns"] = turns
	show_msg("%s was %s!" % [GameData.SPECIES[def["species"]]["name"], {"Burn":"burned","Poison":"poisoned","Drowse":"drowsed off","Spooked":"spooked"}[eff]])
	await wait(0.5)

func end_of_turn() -> void:
	for side in [true, false]:
		var m: Dictionary = mine() if side else foe
		if int(m["hp"]) <= 0: continue
		if m["status"] in ["Burn","Poison"]:
			var turns := my_poison_turns if side else foe_poison_turns
			var frac := 8.0
			if m["status"] == "Poison":
				frac = maxf(4.0, 8.0 - turns) # growing: divisor shrinks
				if side: my_poison_turns += 1
				else: foe_poison_turns += 1
				m["poison_turns"] = my_poison_turns if side else foe_poison_turns
			var dot := maxi(1, int(GameData.maxhp(m["species"], int(m["level"])) / int(frac)))
			m["hp"] = maxi(0, int(m["hp"]) - dot)
			_refresh_info()
			show_msg("%s is hurt by its %s!" % [GameData.SPECIES[m["species"]]["name"], m["status"].to_lower()])
			await wait(0.6)
		# Dust ticks down per member; the remaining count stays on the
		# member dict so it survives switches (items 27/28).
		if side and my_dust > 0: my_dust -= 1; mine()["dust_turns"] = my_dust
		if not side and foe_dust > 0: foe_dust -= 1; foe["dust_turns"] = foe_dust
	await handle_faints()

func check_faints() -> void:
	# Legacy sync entry (kept for any external callers): routes to the
	# async handler without awaiting.
	handle_faints()

func _switch_in_next() -> void:
	_store_my_counters()
	active_idx = GS.first_alive_index()
	my_stages = {"atk":0,"def":0,"spd":0,"eva":0}
	_load_my_counters() # the replacement brings its OWN counters (item 28)
	remove_child(my_sprite)
	my_sprite = GS.make_baked_sprite(mine()["species"], 300.0)
	my_sprite.position = Vector2(330,560); my_sprite.play("up_idle"); add_child(my_sprite)
	_refresh_info()
	show_msg("Go, %s!" % GameData.SPECIES[mine()["species"]]["name"])

func handle_faints() -> void:
	if over: return
	var foe_down := int(foe["hp"]) <= 0
	var my_down := int(mine()["hp"]) <= 0
	if foe_down and my_down:
		# Double KO (e.g. recoil after the killing blow — review item
		# 23). The old order declared a win off the foe's faint while
		# my critter was also down. Rule: the side with reserves fights
		# on; if the foe fell and I have reserves, the win stands; if
		# my LAST critter fell too, it is a loss, not a win.
		if GS.party_alive():
			if _foe_faint_busy: return
			_foe_faint_busy = true
			await _handle_foe_faint()
			_foe_faint_busy = false
			if over: return # foe's last fell: win, with reserves standing
			_switch_in_next() # foe sent a replacement; so do I
		else:
			lose_battle()
		return
	if foe_down:
		if _foe_faint_busy: return
		_foe_faint_busy = true
		await _handle_foe_faint()
		_foe_faint_busy = false
		if over: return
	if int(mine()["hp"]) <= 0:
		if GS.party_alive():
			_switch_in_next()
		else:
			lose_battle()

func _handle_foe_faint() -> void:
	foe_sprite.visible = false
	if enemy_idx + 1 < enemy_team.size():
		# Mid-team faint: award XP for this foe, then send the next one.
		show_msg("%s fainted!" % GameData.SPECIES[foe["species"]]["name"])
		await gain_xp_core()
		if over: return
		enemy_idx += 1
		var nxt: Dictionary = enemy_team[enemy_idx]
		foe = GS.new_member(nxt["species"], int(nxt["level"]))
		foe_dust = 0; foe_poison_turns = 0; foe_sleep = 0; foe_flinch = false
		foe_stages = {"atk":0,"def":0,"spd":0,"eva":0}
		remove_child(foe_sprite)
		foe_sprite = GS.make_baked_sprite(foe["species"], 300.0)
		foe_sprite.position = Vector2(900, 400); foe_sprite.play("down_idle"); add_child(foe_sprite)
		_refresh_info()
		show_msg("%s sent out %s!" % [GS.battle_trainer.get("name","The trainer"), GameData.SPECIES[foe["species"]]["name"]])
		await wait(0.7)
	else:
		await win_battle()

func win_battle() -> void:
	if over: return
	over = true; result = "win"
	foe_sprite.visible = false
	if is_trainer_battle():
		await gain_xp_core()
		show_msg("%s was defeated!" % GS.battle_trainer.get("name","The trainer"))
		await wait(0.8)
		var reward := int(GS.battle_trainer.get("reward", 0))
		if reward > 0:
			GS.money += reward
			show_msg("You won %d coin for the win." % reward)
			await wait(0.7)
		for line in GS.battle_trainer.get("win", []):
			show_msg(line); await wait(0.7)
		for line in Story.on_battle_won(GS):
			show_msg(line); await wait(0.7)
		# pending_story is armed only by the gang-6 beat and may be
		# consumed only by the Silas (gang) win — never by an unrelated
		# trainer/boss/rival win (review items 4/7).
		if GS.pending_story != "" and GS.battle_kind == "gang":
			var pid := GS.pending_story
			GS.pending_story = ""
			var beat: Dictionary = Story.begin(GS, pid)
			for line in beat.get("lines", []):
				show_msg(line); await wait(0.7)
		GS.save_game()
		exit_battle()
	else:
		show_msg("Wild %s fainted!" % GameData.SPECIES[foe["species"]]["name"])
		await gain_xp_core()
		exit_battle()

func gain_xp() -> void:
	# Legacy wrapper (wild path used it as the finisher).
	await gain_xp_core()

func gain_xp_core() -> void:
	var m := mine()
	var was_down := int(m["hp"]) <= 0
	var gain := int(foe["level"]) * 9 + 12
	m["xp"] = int(m["xp"]) + gain
	show_msg("%s gained %d XP!" % [GameData.SPECIES[m["species"]]["name"], gain])
	await wait(0.8)
	while int(m["xp"]) >= GameData.xp_next(int(m["level"])) and int(m["level"]) < 100:
		m["xp"] = int(m["xp"]) - GameData.xp_next(int(m["level"]))
		var oldmax := GameData.maxhp(m["species"], int(m["level"]))
		m["level"] = int(m["level"]) + 1
		# Level-up HP gain must not REVIVE a fainted critter (item 23):
		# a critter down at 0 stays at 0 however much it levels.
		if was_down: m["hp"] = 0
		else: m["hp"] = int(m["hp"]) + (GameData.maxhp(m["species"], int(m["level"])) - oldmax)
		show_msg("%s grew to level %d!" % [GameData.SPECIES[m["species"]]["name"], int(m["level"])])
		await wait(0.8)
		# move learning
		for e in GameData.LEARNSETS.get(m["species"], []):
			if int(e[0]) == int(m["level"]) and not m["moves"].has(e[1]):
				if m["moves"].size() < 4:
					m["moves"].append(e[1])
					show_msg("%s learned %s!" % [GameData.SPECIES[m["species"]]["name"], e[1]])
				else:
					var old: String = m["moves"].pop_front()
					m["moves"].append(e[1])
					show_msg("%s learned %s, forgetting %s." % [GameData.SPECIES[m["species"]]["name"], e[1], old])
				await wait(0.7)
		# evolution check (never for a critter that is down — item 23)
		var evo: Dictionary = GameData.SPECIES[m["species"]].get("evo", {})
		if not was_down and not evo.is_empty() and int(m["level"]) >= int(evo["lvl"]):
			var oldname: String = GameData.SPECIES[m["species"]]["name"]
			var oldmax2 := GameData.maxhp(m["species"], int(m["level"]))
			m["species"] = evo["to"]
			m["hp"] = int(m["hp"]) + (GameData.maxhp(m["species"], int(m["level"])) - oldmax2)
			show_msg("What? %s is evolving... %s became %s!" % [oldname, oldname, GameData.SPECIES[m["species"]]["name"]])
			await wait(0.9)
			var em: String = GameData.EVO_MOVE.get(m["species"], "")
			if em != "" and not m["moves"].has(em):
				if m["moves"].size() < 4: m["moves"].append(em)
				else: m["moves"].pop_front(); m["moves"].append(em)
				show_msg("%s learned %s!" % [GameData.SPECIES[m["species"]]["name"], em])
				await wait(0.7)
			remove_child(my_sprite)
			my_sprite = GS.make_baked_sprite(mine()["species"], 300.0)
			my_sprite.position = Vector2(330,560); my_sprite.play("up_idle"); add_child(my_sprite)
	_refresh_info()
	await wait(0.6)

func lose_battle() -> void:
	over = true; result = "lost"
	show_msg("Your whole posse is down...")
	await wait(1.0)
	# clear non-persistent statuses, heal at Rest House
	for m in GS.party:
		if m["status"] in ["Drowse","Spooked"]: m["status"] = ""
		m["dust_turns"] = 0
	GS.heal_all()
	# Respawn one tile WEST of Nettie's tile (31,33): the old point was
	# Nettie's exact standing tile, and her NPC solid blocked 3 of 4
	# directions (QA spawn walk-test, qa/fullgame/spawn_walk_log.txt).
	GS.player_pos = Vector2(30*48+24, 33*48+40)
	GS.area = "town"
	GS.faint_message = true
	GS.pending_battle_return = false
	GS.flags.erase("battle_chain")
	GS.flags.erase("on_chain_done")
	GS.pending_story = ""
	GS.battle_kind = "wild"
	GS.battle_trainer = {}
	if GS.qa_systems:
		GS.qa_log.append("BATTLE_LOST")
		return
	get_tree().change_scene_to_file("res://game/world.tscn")

func try_snare() -> void:
	if busy or over: return
	if is_trainer_battle():
		# No catching in trainer/boss/rival/gang battles.
		show_msg("That critter walks with someone. You do not snare another person's posse.")
		return
	var pcheck: Dictionary = Services.preserve_check(GS, foe["species"])
	if not pcheck["allowed"]:
		show_msg(pcheck["msg"])
		return
	if GS.orbs <= 0:
		show_msg("No Snare Orbs left!"); return
	busy = true; clear_menu()
	GS.orbs -= 1
	orbs_thrown += 1
	show_msg("You threw a Snare Orb...")
	await wait(0.8)
	var chance := snare_chance(foe, foe_dust, GS.battle_context, orbs_thrown, GS.weather)
	if GS.qa_mode: chance = 1.0 # deterministic catch for the scripted playthrough
	if rng.randf() < chance:
		over = true; result = "caught"
		show_msg("Got it! %s was caught!" % GameData.SPECIES[foe["species"]]["name"])
		foe_sprite.visible = false
		await wait(0.9)
		# no XP on catch (genre standard, noted in report)
		var caught := GS.new_member(foe["species"], int(foe["level"]))
		caught["hp"] = int(foe["hp"])
		caught["status"] = foe["status"] if foe["status"] in ["Burn","Poison"] else ""
		caught["moves"] = foe["moves"].duplicate()
		Services.preserve_note_catch(GS)
		if GS.party.size() < 6:
			GS.party.append(caught)
			show_msg("%s joined your posse!" % GameData.SPECIES[foe["species"]]["name"])
		else:
			GS.box.append(caught)
			GS.ranch_count = GS.box.size()
			show_msg("Your posse is full. %s was sent to the Critter Ranch." % GameData.SPECIES[foe["species"]]["name"])
		GS.save_game()
		await wait(0.9)
		exit_battle()
	else:
		show_msg("Oh no! %s broke free!" % GameData.SPECIES[foe["species"]]["name"])
		await wait(0.7)
		await enemy_turn_only()
		busy = false
		if not over: show_main_menu()

static func snare_chance(foe: Dictionary, dust: int, context: String, orb_number: int, weather: String) -> float:
	# ENCOUNTERS.md catch guidance, as numbers. The design's one hard
	# rule: DROWSE IS THE BIGGEST BONUS IN THE SYSTEM, bigger than low
	# health. So the health term is a bounded swing (at most +0.40 of
	# scale, reached only at 0 HP and a 255 base rate) and Drowse adds
	# a flat +0.45 on top — larger than the health swing at EVERY base
	# rate (review item 29; the old formula's swing reached 1.3 at
	# high rates and swamped the +0.35 Drowse bonus).
	var catch_rate := float(GameData.SPECIES[foe["species"]].get("catch", 45))
	var maxhp := float(GameData.maxhp(foe["species"], int(foe["level"])))
	var frac := clampf(float(foe["hp"]) / maxf(1.0, maxhp), 0.0, 1.0)
	var chance := (catch_rate / 255.0) * (0.50 + 0.40 * (1.0 - frac))
	if foe["status"] == "Drowse": chance += 0.45
	elif foe["status"] == "Spooked": chance += 0.18
	elif foe["status"] in ["Burn","Poison"]: chance += 0.06
	if dust > 0: chance += 0.08
	# Method modifiers (ENCOUNTERS.md): a casting hook commits the
	# critter (first orb, small bonus); a tapped critter is startled
	# (first orb, small penalty); storm wind makes every throw harder.
	if orb_number == 1 and context == "casting": chance += 0.05
	if orb_number == 1 and context == "tap": chance -= 0.05
	if weather == "storm": chance *= 0.85
	return clampf(chance, 0.03, 0.95)

func enemy_turn_only() -> void:
	await do_move(foe, mine(), pick_enemy_move(), false)
	await end_of_turn()
	_refresh_info()
	if not over: show_main_menu()

func try_run() -> void:
	if busy or over: return
	if is_trainer_battle():
		show_msg("You cannot run from this fight.")
		return
	busy = true; clear_menu()
	var my_spd := GameData.stat(mine()["species"],"spd",int(mine()["level"]))
	var foe_spd := GameData.stat(foe["species"],"spd",int(foe["level"]))
	var chance := 0.5 + float(my_spd - foe_spd) * 0.02
	if GS.qa_mode: chance = 0.0 # playthrough fights/catches, never flees
	if rng.randf() < clampf(chance, 0.1, 0.95):
		over = true; result = "fled"
		show_msg("Got away safely!")
		await wait(0.7)
		exit_battle()
	else:
		show_msg("Couldn't get away!")
		await wait(0.6)
		await enemy_turn_only()
		busy = false

func exit_battle() -> void:
	# persist the active critter's counters; clear non-persistent
	# statuses on my party (Burn/Poison persist between battles)
	_store_my_counters()
	for m in GS.party:
		if m["status"] in ["Drowse","Spooked"]: m["status"] = ""
		m["dust_turns"] = 0
		m["sleep_turns"] = 0
	GS.pending_battle_return = false
	# Gang battle chains (stopped train, hotel): on a win, the next
	# fight in the chain starts immediately; on completion the chain's
	# closing beat plays as dialogue lines. The chain is scoped to
	# GANG battles only — a stale chain flag must never let a wild or
	# trainer win pop a gang fight (review item 4).
	if result == "win" and GS.battle_kind == "gang" and GS.flags.has("battle_chain"):
		var chain: Array = GS.flags["battle_chain"]
		if chain.size() > 0:
			var next_id: String = chain.pop_front()
			GS.flags["battle_chain"] = chain
			GS.battle_kind = "wild"
			GS.battle_trainer = {}
			GS.start_gang_battle(next_id)
			return
		GS.flags.erase("battle_chain")
		var done_id: String = String(GS.flags.get("on_chain_done", ""))
		if done_id != "":
			GS.flags.erase("on_chain_done")
			GS.battle_kind = "wild"
			GS.battle_trainer = {}
			var beat: Dictionary = Story.gang4_after(GS) if done_id == "gang4_after" else Story.gang5_after(GS)
			if GS.qa_systems:
				GS.qa_log.append("CHAIN_DONE " + done_id)
				GS.qa_log.append("BATTLE_EXIT result=win chain_done")
			else:
				# The closing beat plays, and THEN the player returns to
				# the world. The old code showed the dialogue and
				# returned without ever changing scene — a soft-lock in
				# the finished battle (review item 2a).
				Services.show_dialogue(GS, beat.get("who",""), beat.get("lines",[]), [], func():
					GS.save_game()
					get_tree().change_scene_to_file("res://game/world.tscn"))
			return
	GS.battle_kind = "wild"
	GS.battle_trainer = {}
	if GS.qa_playthrough and GS.qa_stage == 2:
		GS.qa_stage = 3
		GS.qa_log.append("BATTLE result=%s party=%d orbs=%d lead_hp=%d" % [result, GS.party.size(), GS.orbs, int(GS.party[0]["hp"])])
	if GS.qa_systems:
		GS.qa_log.append("BATTLE_EXIT result=%s" % result)
		return
	get_tree().change_scene_to_file("res://game/world.tscn")

func wait(s:float) -> void:
	await get_tree().create_timer(s).timeout

func run_qa_battle() -> void:
	await get_tree().create_timer(1.0).timeout
	DirAccess.make_dir_recursive_absolute("res://qa/stage1")
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://qa/stage1/battle.png")
	print("QA_SHOT battle")
	# fight two turns, then snare
	for i in 2:
		if over: break
		_choose_move(mine()["moves"][0])
		while busy: await get_tree().create_timer(0.2).timeout
	if not over:
		try_snare()
		while busy and not over: await get_tree().create_timer(0.2).timeout
	if not over:
		# fallback: keep fighting to a conclusion
		for i in 12:
			if over: break
			_choose_move(mine()["moves"][0])
			while busy: await get_tree().create_timer(0.2).timeout
