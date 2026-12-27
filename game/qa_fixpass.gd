extends Node
# QA (fix pass, Dec 26, 2026): regression tests for the review fixes.
# Run: godot --headless --path . res://game/qa_fixpass.tscn
# Writes res://qa/fixpass_log.txt. Scripted evidence only.

var log: Array[String] = []
var fails := 0

func check(name: String, ok: bool, detail := "") -> void:
	if not ok: fails += 1
	log.append("%s %s %s" % ["PASS" if ok else "FAIL", name, detail])
	var pf := FileAccess.open("res://qa/fixpass_progress.txt", FileAccess.WRITE)
	for l in log: pf.store_line(l)
	pf.close()

func _ready() -> void:
	await run()
	var f := FileAccess.open("res://qa/fixpass_log.txt", FileAccess.WRITE)
	for l in log: f.store_line(l)
	f.store_line("QA_FIXPASS %s failures=%d" % ["ALL_PASS" if fails == 0 else "FAILURES", fails])
	f.close()
	print("\n".join(log))
	print("QA_FIXPASS ", "ALL_PASS" if fails == 0 else "FAILURES", " failures=", fails)
	get_tree().quit()

func fresh_state() -> void:
	GS.party.clear(); GS.box.clear(); GS.badges.clear(); GS.flags.clear()
	GS.starter_choice = ""; GS.money = 100; GS.orbs = 0
	GS.area = "home_valley"; GS.player_pos = Vector2(984, 1968)
	GS.time_min = 600; GS.day = 0; GS.tapped_tiles.clear()
	GS.battle_context = ""; GS.pending_story = ""; GS.last_load_error = ""

func run() -> void:
	# ---------- item 30: save hardening ----------
	fresh_state()
	GS.party.append(GS.new_member("embercalf", 5))
	GS.money = 111
	GS.save_game()
	GS.money = 222
	GS.save_game() # second save creates the .bak of the first
	check("save_files_exist", FileAccess.file_exists("user://save.json") and FileAccess.file_exists("user://save.json.bak"))
	var wf := FileAccess.open("user://save.json", FileAccess.WRITE)
	wf.store_string("{corrupted"); wf.close()
	GS.last_load_error = ""
	var loaded := GS.load_game()
	check("save_corrupt_falls_back_to_backup", loaded and GS.money == 111 and GS.last_load_error != "", "money=%d err=%s" % [GS.money, GS.last_load_error])
	wf = FileAccess.open("user://save.json.bak", FileAccess.WRITE)
	wf.store_string("{also broken"); wf.close()
	GS.last_load_error = ""
	loaded = GS.load_game()
	check("save_both_corrupt_reports", not loaded and GS.last_load_error != "", "err=%s" % GS.last_load_error)
	# invalid member rejected
	fresh_state()
	GS.party.append({"species": "nosuchspecies", "level": 5, "hp": 10})
	GS.save_game()
	# remove the .bak so the invalid main save is the only candidate
	DirAccess.remove_absolute("user://save.json.bak")
	GS.last_load_error = ""
	loaded = GS.load_game()
	check("save_invalid_species_rejected", not loaded and GS.last_load_error != "")

	# ---------- item 4: mid-chain state stripped on load ----------
	fresh_state()
	GS.party.append(GS.new_member("embercalf", 5))
	GS.set_flag("battle_chain", ["gang4b"])
	GS.set_flag("on_chain_done", "gang4_after")
	GS.pending_story = "gang6_resolution"
	GS.save_game()
	GS.load_game()
	check("midchain_stripped_on_load", not GS.flags.has("battle_chain") and not GS.flags.has("on_chain_done") and GS.pending_story == "",
		"chain=%s pending=%s" % [str(GS.flags.has("battle_chain")), GS.pending_story])

	# ---------- item 3: New Game confirmation ----------
	fresh_state()
	GS.party.append(GS.new_member("embercalf", 5))
	GS.save_game()
	GS.has_save = true
	var title = load("res://game/title.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame
	await get_tree().process_frame
	title._on_new_game_pressed()
	await get_tree().process_frame
	check("newgame_confirm_appears", title.confirm_panel.visible)
	title._cancel_new_game()
	await get_tree().process_frame
	check("newgame_cancel_keeps_save", not title.confirm_panel.visible and FileAccess.file_exists("user://save.json"))
	title.queue_free()
	await get_tree().process_frame

	# ---------- item 5: RNG shared, never reseeded per world entry ----------
	GS.rng.seed = 424242
	var seq_a: Array = []
	for i in 3: seq_a.append(GS.rng.randi())
	var w1 = load("res://game/world.tscn").instantiate()
	add_child(w1)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var seq_b: Array = []
	for i in 3: seq_b.append(GS.rng.randi())
	w1.queue_free()
	await get_tree().process_frame
	var expect := RandomNumberGenerator.new()
	expect.seed = 424242
	var seq_all: Array = []
	for i in 6: seq_all.append(expect.randi())
	check("rng_advances_and_never_resets", seq_a + seq_b == seq_all, "a=%s b=%s" % [str(seq_a), str(seq_b)])

	# ---------- item 20: service overlays hold the world ----------
	fresh_state()
	GS.starter_choice = "embercalf"
	GS.party.append(GS.new_member("embercalf", 5))
	GS.area = "home_valley"
	var w3 = load("res://game/world.tscn").instantiate()
	add_child(w3)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check("world_starts_in_play_mode", w3.mode == "play", "mode=%s" % w3.mode)
	Services.open_shop(GS, "home_valley")
	await get_tree().process_frame
	check("shop_open_sets_service_mode", w3.mode == "service", "mode=%s" % w3.mode)
	Services.close_ui(GS)
	await get_tree().process_frame
	check("shop_close_restores_play", w3.mode == "play", "mode=%s" % w3.mode)
	w3.queue_free()
	await get_tree().process_frame

	# ---------- item 17: Preserve count resets on leaving ----------
	GS.set_flag("preserve_visit", true)
	GS.set_flag("preserve_catches", 2)
	GS.area = "home_valley"
	var w4 = load("res://game/world.tscn").instantiate()
	add_child(w4)
	await get_tree().physics_frame
	check("preserve_count_resets_after_leaving", int(GS.flag("preserve_catches", 0)) == 0, "catches=%s" % str(GS.flag("preserve_catches", -1)))
	w4.queue_free()
	await get_tree().process_frame
	GS.set_flag("preserve_catches", 2)
	GS.area = "preserve"
	var w5 = load("res://game/world.tscn").instantiate()
	add_child(w5)
	await get_tree().physics_frame
	check("preserve_count_kept_while_inside", int(GS.flag("preserve_catches", 0)) == 2)
	w5.queue_free()
	await get_tree().process_frame

	# ---------- item 13: Felix grant is flag-gated ----------
	fresh_state()
	GS.starter_choice = "embercalf"
	GS.orbs = 0
	Services.shop_first_visit(GS)
	var after_first := GS.orbs
	GS.orbs = 0
	Services.shop_first_visit(GS)
	check("free_orbs_once_only", after_first == 5 and GS.orbs == 0, "first=%d second=%d" % [after_first, GS.orbs])

	# ---------- item 10: railroad marks the depot's town ----------
	fresh_state()
	GS.area = "int_tp_depot"
	Services.mark_current_station(GS)
	check("railroad_marks_town_from_depot", bool(GS.flag("station_caliche_crossing", false)), "area=%s" % GS.area)
	GS.area = "int_vf_hotel"
	Services.mark_current_station(GS)
	check("railroad_non_depot_marks_nothing", not bool(GS.flag("station_vesper_flats", false)))

	# ---------- item 11: tutor ids resolve ----------
	var tutor_ok := true
	for id in ["mapmaker", "blacksmith", "pete", "alba", "sage", "wellkeeper"]:
		if not GameData.TUTORS.has(id) or not GameData.TUTOR_COSTS.has(id): tutor_ok = false
	for aid in Areas.all():
		var spec: Dictionary = Areas.all()[aid]
		for n in spec.get("npcs", []):
			var a: Dictionary = n.get("action", {})
			if String(a.get("type", "")) == "tutor" and not GameData.TUTORS.has(String(a.get("id", ""))): tutor_ok = false
	check("tutor_ids_all_resolve", tutor_ok)

	# ---------- item 6: elite/champion gating data ----------
	var hn: Dictionary = Areas.all()["high_noon"]
	var acts := {}
	for n in hn["npcs"]:
		var a: Dictionary = n.get("action", {})
		if a.has("id"): acts[String(a["id"])] = a
	check("elite_order_chain",
		String(acts["odessa"].get("req_flag", "")) == "elite_gideon_done"
		and String(acts["aurelio"].get("req_flag", "")) == "elite_odessa_done"
		and String(acts["hattie"].get("req_flag", "")) == "elite_aurelio_done"
		and String(acts["eli"].get("req_flag", "")) == "elite_hattie_done"
		and String(acts["eli"].get("done_flag", "")) == "champion_done"
		and String(acts["gideon"].get("done_flag", "")) == "elite_gideon_done")

	# ---------- item 6: second litter gating ----------
	fresh_state()
	GS.starter_choice = "embercalf"
	GS.party.append(GS.new_member("embercalf", 5))
	GS.set_flag("champion_done", true)
	GS.battle_kind = "boss"
	GS.battle_trainer = {"id": "eli", "name": "Eli Ward"}
	Story.on_battle_won(GS)
	var owns := func(sp: String) -> bool:
		for m in GS.party + GS.box: if m["species"] == sp: return true
		return false
	check("litter_first_at_champion", owns.call("puddlehound") and not owns.call("bramblekit"),
		"puddle=%s bramble=%s" % [str(owns.call("puddlehound")), str(owns.call("bramblekit"))])
	Story.on_battle_won(GS)
	check("litter_repeat_eli_grants_nothing", not owns.call("bramblekit"))
	GS.party.append(GS.new_member("emberbull", 40))
	Story.check_second_litter(GS)
	check("litter_second_at_starter_final", owns.call("bramblekit"))

	# ---------- item 9: Coyote conditions satisfiable ----------
	fresh_state()
	GS.set_flag("champion_done", true)
	GS.area = "vesper_flats"
	GS.party.append(GS.new_member("mooncoyote", 30))
	GS.day = 6; GS.time_min = 1200
	check("coyote_day6_night_ok", bool(Story.coyote_conditions(GS)["ok"]))
	GS.day = 5
	check("coyote_day5_no", not bool(Story.coyote_conditions(GS)["ok"]))
	GS.day = 13; GS.time_min = 600
	check("coyote_day13_daytime_no", not bool(Story.coyote_conditions(GS)["ok"]))
	GS.time_min = 100 # 1:40am still night
	check("coyote_day13_late_night_ok", bool(Story.coyote_conditions(GS)["ok"]))

	# ---------- item 1: static traversability graph ----------
	var edges := {}
	var add_edge := func(a: String, b: String) -> void:
		if not edges.has(a): edges[a] = []
		(edges[a] as Array).append(b)
	add_edge.call("home_valley", "old_stage_road") # the wired Route 1 exit
	for aid in Areas.all():
		var spec: Dictionary = Areas.all()[aid]
		for t in spec.get("triggers", []):
			add_edge.call(aid, String(t["to"]))
		for b in spec.get("buildings", []):
			var interior_id := String(b.get("interior", ""))
			if interior_id != "":
				add_edge.call(aid, interior_id)
				add_edge.call(interior_id, aid)
	add_edge.call("home_valley", "critter_ranch")
	var seen := {"home_valley": true}
	var queue: Array = ["home_valley"]
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		for nxt in edges.get(cur, []):
			if not seen.has(nxt):
				seen[nxt] = true
				queue.append(nxt)
	var missing: Array = []
	for aid in Areas.all():
		if not seen.has(aid): missing.append(aid)
	check("all_areas_reachable_from_home_valley", missing.is_empty(),
		"missing=%s" % str(missing))

	# ---------- battle tests (items 24, 26, 29) ----------
	fresh_state()
	GS.qa_mode = true
	GS.starter_choice = "embercalf"
	GS.party.append(GS.new_member("tempestroc", 40))
	GS.party[0]["moves"] = ["Bop"]
	GS.battle_enemy = GS.new_member("dustbunny", 5)
	GS.battle_kind = "wild"
	GS.battle_trainer = {}
	var b = load("res://game/battle.tscn").instantiate()
	add_child(b)
	var intro_guard := 0
	while intro_guard < 600 and (b.busy or b.menu_box.get_child_count() == 0):
		await get_tree().process_frame
		intro_guard += 1
	# Drowse: exactly the rolled turns are lost (item 24). Asserted on
	# state, not the message label: the wake line overwrites the
	# asleep line on the final served turn.
	var foe_mv: String = b.foe["moves"][0]
	var my_hp0 := int(b.mine()["hp"])
	b.foe["status"] = "Drowse"; b.foe["sleep_turns"] = 1; b.foe_sleep = 1
	await b.do_move(b.foe, b.mine(), foe_mv, false)
	check("drowse_one_turn_exactly", b.foe["status"] == "" and int(b.mine()["hp"]) == my_hp0,
		"status=%s my_hp=%d (foe acted 0 times, awake after 1)" % [b.foe["status"], int(b.mine()["hp"])])
	b.foe["status"] = "Drowse"; b.foe["sleep_turns"] = 3; b.foe_sleep = 3
	var still_drowsed: Array = []
	for i in 3:
		await b.do_move(b.foe, b.mine(), foe_mv, false)
		still_drowsed.append(b.foe["status"] == "Drowse")
	check("drowse_three_turns_exactly", still_drowsed == [true, true, false] and int(b.mine()["hp"]) == my_hp0,
		"after each turn drowsed=%s my_hp=%d" % [str(still_drowsed), int(b.mine()["hp"])])
	# Flinch consumes the action (item 26)
	var foe_hp_before := int(b.foe["hp"])
	var my_mv: String = b.mine()["moves"][0]
	for mvname in b.mine()["moves"]:
		if int(GameData.MOVES[mvname].get("p", 0)) > 0: my_mv = mvname; break
	b.my_flinch = true
	await b.do_move(b.mine(), b.foe, my_mv, true)
	check("flinch_consumes_action", int(b.foe["hp"]) == foe_hp_before and b.msg_label.text.contains("flinched"), "msg=%s" % b.msg_label.text)
	# Catch formula: Drowse beats the low-HP swing at both rate ends (item 29)
	var Battle = load("res://game/battle.gd")
	var mk := func(sp: String, hp_frac: float, status: String) -> Dictionary:
		var m := GS.new_member(sp, 10)
		m["hp"] = int(round(GameData.maxhp(sp, 10) * hp_frac))
		m["status"] = status
		return m
	var full: float = Battle.snare_chance(mk.call("dustbunny", 1.0, ""), 0, "", 2, "fair")
	var low: float = Battle.snare_chance(mk.call("dustbunny", 0.02, ""), 0, "", 2, "fair")
	var drow: float = Battle.snare_chance(mk.call("dustbunny", 1.0, "Drowse"), 0, "", 2, "fair")
	check("snare_drowse_beats_hp_swing_high_rate", (drow - full) > (low - full) and (low - full) <= 0.41,
		"full=%.3f low=%.3f drowse=%.3f" % [full, low, drow])
	var full45: float = Battle.snare_chance(mk.call("embercalf", 1.0, ""), 0, "", 2, "fair")
	var drow45: float = Battle.snare_chance(mk.call("embercalf", 1.0, "Drowse"), 0, "", 2, "fair")
	check("snare_drowse_flat_bonus_low_rate", absf((drow45 - full45) - 0.45) < 0.001, "bonus=%.3f" % (drow45 - full45))
	var cast1: float = Battle.snare_chance(mk.call("dustbunny", 1.0, ""), 0, "casting", 1, "fair")
	var tap1: float = Battle.snare_chance(mk.call("dustbunny", 1.0, ""), 0, "tap", 1, "fair")
	check("snare_method_modifiers", absf((cast1 - full) - 0.05) < 0.001 and absf((tap1 - full) + 0.05) < 0.001,
		"cast=%.3f tap=%.3f" % [cast1, tap1])
	b.queue_free()
	GS.qa_mode = false
	await get_tree().process_frame

	# ---------- item 33: dialogue choices never duplicate ----------
	fresh_state()
	var picked: Array = []
	Services.show_dialogue(GS, "Tester", ["Pick one."], [
		{"text": "Alpha", "id": "a"}, {"text": "Beta", "id": "b"}], func(id): picked.append(id))
	await get_tree().process_frame
	await get_tree().process_frame
	var svc_root: Node = self # service panels attach to the current scene
	var count_choices := func() -> int:
		var n := 0
		var stack: Array = [svc_root]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is Button and (cur.text == "Alpha" or cur.text == "Beta"): n += 1
			for c in cur.get_children(): stack.append(c)
		return n
	# hammer the Continue button: find it and press repeatedly
	var cont: Button = null
	var stack2: Array = [svc_root]
	while not stack2.is_empty():
		var cur2: Node = stack2.pop_back()
		if cur2 is Button and cur2.text == "Continue": cont = cur2
		for c in cur2.get_children(): stack2.append(c)
	check("dialogue_continue_found", cont != null)
	if cont:
		cont.pressed.emit()
		await get_tree().process_frame
		cont.pressed.emit()
		await get_tree().process_frame
		if is_instance_valid(cont): cont.pressed.emit()
		await get_tree().process_frame
	check("dialogue_choices_not_duplicated", count_choices.call() == 2, "choices=%d" % count_choices.call())
	Services.close_ui(GS)
