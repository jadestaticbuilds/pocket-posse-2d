extends Node2D
## S1 scripted QA (headless): trainer battle + money, boss battle +
## badge, shop purchase, tutor, trade, railroad, preserve rules,
## legendary/post-game cores, save extension + Stage 1 save migration.
## Run: godot --headless --path . res://game/qa_systems.tscn
## Log: res://qa/systems_log.txt (scripted evidence only).

var lines: Array[String] = []
var failures := 0

func check(name: String, ok: bool, detail: String = "") -> void:
	if not ok: failures += 1
	lines.append("%s: %s %s" % [name, "PASS" if ok else "FAIL", detail])
	print(lines[-1])

func _ready() -> void:
	GS.qa_systems = true
	GS.qa_mode = true
	await run_all()
	DirAccess.make_dir_recursive_absolute("res://qa")
	var f := FileAccess.open("res://qa/systems_log.txt", FileAccess.WRITE)
	for l in lines: f.store_line(l)
	f.store_line("QA_SYSTEMS %s failures=%d" % ["ALL_PASS" if failures == 0 else "FAILURES_PRESENT", failures])
	f.close()
	print("QA_SYSTEMS_DONE failures=%d" % failures)
	get_tree().quit()

func reset_state() -> void:
	GS.party.clear(); GS.box.clear(); GS.badges.clear(); GS.flags.clear()
	GS.money = 0; GS.orbs = 0; GS.ranch_count = 0
	GS.items = {"tonic": 0, "saguaro_bloom": 0}
	GS.battle_kind = "wild"; GS.battle_trainer = {}; GS.pending_story = ""
	GS.area = "town"; GS.time_min = 600; GS.weather = ""

func best_move(m: Dictionary, foe_sp: String) -> String:
	var best := String(m["moves"][0])
	var best_score := -1.0
	for mv in m["moves"]:
		var d: Dictionary = GameData.MOVES[mv]
		var p := int(d.get("scavenge_power", int(d["p"])))
		if p <= 0: continue
		var score := float(p) * GameData.type_mult(d["t"], GameData.SPECIES[foe_sp]["types"])
		if score > best_score: best_score = score; best = mv
	return best

func run_battle() -> void:
	# Instances the real battle scene and auto-fights with best moves.
	var scene: PackedScene = load("res://game/battle.tscn")
	var b = scene.instantiate()
	add_child(b)
	var guard := 0
	while not b.over and guard < 1800:
		if not b.busy:
			b._choose_move(best_move(b.mine(), b.foe["species"]))
		await get_tree().create_timer(0.05).timeout
		guard += 1
	lines.append("battle_debug over=%s result=%s enemy_idx=%d foe_hp=%d lead_hp=%d" % [str(b.over), b.result, b.enemy_idx, int(b.foe["hp"]), int(b.mine()["hp"])])
	# exit_battle is deferred through message waits; wait for the log
	var w := 0
	while w < 50:
		var found := false
		for l in GS.qa_log:
			if String(l).begins_with("BATTLE_EXIT") or String(l) == "BATTLE_LOST": found = true
		if found: break
		await get_tree().create_timer(0.2).timeout
		w += 1
	remove_child(b)
	b.queue_free()
	await get_tree().process_frame

func run_all() -> void:
	# --- Sadie counter-pick (pure) ---
	check("sadie_counter_ember", Trainers.sadie_team(1, "embercalf")["team"][0]["species"] == "puddlehound")
	check("sadie_counter_water", Trainers.sadie_team(1, "puddlehound")["team"][0]["species"] == "bramblekit")
	check("sadie_counter_grass", Trainers.sadie_team(1, "bramblekit")["team"][0]["species"] == "embercalf")
	check("sadie5_final_stage", Trainers.sadie_team(5, "embercalf")["team"][0]["species"] == "floodhound")
	# --- Trainer data sanity ---
	var ross := Trainers.get_trainer("ross")
	check("ross_team", ross["team"].size() == 4 and ross["team"][3]["species"] == "embercalf" and int(ross["team"][3]["level"]) == 14)
	check("eli_ace", Trainers.get_trainer("eli")["team"][5]["species"] == "elderhart")
	check("silas_ace", Trainers.get_trainer("silas")["team"][4]["species"] == "mareshade")

	# --- Trainer battle: fought and won, money paid ---
	reset_state()
	GS.party.append(GS.new_member("emberbull", 30))
	GS.starter_choice = "embercalf"
	var money_before := GS.money
	GS.start_trainer_battle("route1_hand")
	check("trainer_begin", GS.battle_kind == "trainer" and GS.battle_trainer.get("id","") == "route1_hand")
	GS.qa_log.clear()
	await run_battle()
	check("trainer_win_money", GS.money > money_before, "money=%d" % GS.money)
	check("trainer_flag", bool(GS.flag("beat_route1_hand_done", false)) == false, "route trainers set no beat flag (expected)")

	# --- Boss battle: Ross at band levels, badge awarded ---
	reset_state()
	for sp in ["emberbull","floodhound","thornlynx"]:
		GS.party.append(GS.new_member(sp, 22))
	GS.starter_choice = "embercalf"
	money_before = GS.money
	GS.start_boss_battle("ross")
	GS.qa_log.clear()
	await run_battle()
	check("boss_win", GS.money > money_before, "money=%d" % GS.money)
	check("boss_badge_brand", GS.has_badge("brand"), "badges=%s" % str(GS.badges))

	# --- Cryptpossum no_poison + snare block in trainer battle (battle scene, wild setup) ---
	reset_state()
	GS.party.append(GS.new_member("emberbull", 30))
	GS.battle_kind = "wild"
	GS.battle_enemy = GS.new_member("cryptpossum", 20)
	var scene: PackedScene = load("res://game/battle.tscn")
	var b = scene.instantiate()
	add_child(b)
	await get_tree().create_timer(0.3).timeout
	b.apply_status(b.foe, "Poison", true)
	check("cryptpossum_no_poison", b.foe["status"] != "Poison", "status=%s" % b.foe["status"])
	b.apply_status(b.foe, "Burn", true)
	check("cryptpossum_can_burn", b.foe["status"] == "Burn")
	# trainer snare block
	GS.battle_kind = "boss"
	GS.battle_trainer = Trainers.get_trainer("ross")
	GS.orbs = 3
	b.try_snare()
	check("snare_blocked_trainer", GS.orbs == 3 and not b.over)
	remove_child(b); b.queue_free()
	await get_tree().process_frame
	GS.battle_kind = "wild"; GS.battle_trainer = {}

	# --- Shop: first 5 free once, then paid purchase ---
	reset_state()
	GS.party.append(GS.new_member("embercalf", 5))
	check("shop_free_first", Services.shop_first_visit(GS) and GS.orbs == 5 and bool(GS.flag("first_orbs_free", false)))
	check("shop_free_once", not Services.shop_first_visit(GS) and GS.orbs == 5)
	GS.money = 500
	var r := Services.buy(GS, "orb", 1)
	check("shop_buy_orb", r["ok"] and GS.orbs == 6 and GS.money == 300, "money=%d orbs=%d" % [GS.money, GS.orbs])
	r = Services.buy(GS, "tonic", 1)
	check("shop_buy_tonic", r["ok"] and int(GS.items["tonic"]) == 1 and GS.money == 0)
	r = Services.buy(GS, "orb", 1)
	check("shop_no_money", not r["ok"] and GS.orbs == 6)
	# tonic use
	GS.party[0]["hp"] = 10
	r = Services.use_item(GS, "tonic", 0)
	check("tonic_heals", r["ok"] and int(GS.party[0]["hp"]) == 70, "hp=%d" % int(GS.party[0]["hp"]))

	# --- Tutor ---
	reset_state()
	GS.party.append(GS.new_member("rattlecoil", 20))
	GS.money = 1000
	r = Services.teach(GS, "pete", GS.party[0], "Bitterwell")
	check("tutor_teach", r["ok"] and GS.party[0]["moves"].has("Bitterwell") and GS.money == 650, r["msg"])
	r = Services.teach(GS, "pete", GS.party[0], "Bitterwell")
	check("tutor_once_only", not r["ok"])
	var pup := GS.new_member("ranchpup", 10)
	r = Services.teach(GS, "blacksmith", pup, "Shod Kick")
	check("tutor_hooves_gate", not r["ok"], r["msg"])
	var calf := GS.new_member("embercalf", 10)
	r = Services.teach(GS, "blacksmith", calf, "Shod Kick")
	check("tutor_hooves_ok", r["ok"], r["msg"])

	# --- Trade ---
	reset_state()
	GS.party.append(GS.new_member("pebbotter", 18))
	r = Services.execute_trade(GS, "pearl_river")
	check("trade_swap", r["ok"] and GS.party.size() == 1 and GS.party[0]["species"] == "dartnymph" and int(GS.party[0]["level"]) == 18, r["msg"])
	r = Services.execute_trade(GS, "pearl_river")
	check("trade_no_give", not r["ok"])

	# --- Railroad ---
	reset_state()
	GS.area = "home_valley"
	Services.mark_current_station(GS)
	check("rail_home_reached", bool(GS.flag("station_home_valley", false)))
	r = Services.travel(GS, "fair_junction")
	check("rail_unreached_blocked", not r["ok"])
	Services.station_reached(GS, "fair_junction")
	r = Services.travel(GS, "fair_junction")
	check("rail_travel", r["ok"] and GS.area == "railroad_town" and String(GS.flag("rail_arrival","")) == "fair_junction", r["msg"])

	# --- Preserve rules ---
	reset_state()
	GS.area = "preserve"
	check("preserve_counted_refused", not Services.preserve_check(GS, "mesaram")["allowed"])
	check("preserve_common_allowed", Services.preserve_check(GS, "cactowl")["allowed"])
	Services.preserve_note_catch(GS)
	Services.preserve_note_catch(GS)
	check("preserve_limit_two", not Services.preserve_check(GS, "cactowl")["allowed"])
	GS.area = "town"
	Services.preserve_maybe_reset(GS)
	GS.area = "preserve"
	check("preserve_reset_on_exit", Services.preserve_check(GS, "cactowl")["allowed"])

	# --- Story beats + legendary terms (cores) ---
	reset_state()
	GS.party.append(GS.new_member("embercalf", 5))
	GS.starter_choice = "embercalf"
	var beat := Story.begin(GS, "gang1_orb_theft")
	check("gang1_flag", bool(GS.flag("gang1_done", false)) and beat["lines"].size() >= 2)
	beat = Story.begin(GS, "saguaro_first")
	check("saguaro_bloom", bool(GS.flag("met_saguaro", false)) and int(GS.items.get("saguaro_bloom",0)) == 1)
	beat = Story.begin(GS, "phoenix_dawn")
	check("phoenix_meeting", bool(GS.flag("met_phoenix", false)) and beat["choices"].size() == 2)
	var res := Story.on_choice(GS, "phoenix_watch")
	check("phoenix_respected", bool(GS.flag("phoenix_respected", false)) and not bool(GS.flag("phoenix_orb_thrown", false)))
	# river guest requires zero orbs + champion
	GS.orbs = 2
	GS.set_flag("champion_done")
	beat = Story.begin(GS, "river_guest")
	check("river_blocked_by_orbs", not bool(GS.flag("river_guest_joined", false)))
	GS.orbs = 0
	beat = Story.begin(GS, "river_guest")
	var guest_ok := false
	for m in GS.party:
		if m["species"] == "undergroundriver" and bool(m.get("guest", false)): guest_ok = true
	check("river_guest_joins", guest_ok)
	# phoenix join post-game
	beat = Story.begin(GS, "phoenix_join")
	var phx := false
	for m in GS.party + GS.box:
		if m["species"] == "dawnphoenix": phx = true
	check("phoenix_joins", phx)
	# mountain crossing + credits state
	beat = Story.begin(GS, "mountain_crossing")
	check("crossing_complete", bool(GS.flag("game_complete", false)) and bool(GS.party[0].get("crossing", false)))
	# second litter: at champion both unchosen offered across the two gates
	reset_state()
	GS.party.append(GS.new_member("emberbull", 40))
	GS.starter_choice = "embercalf"
	GS.set_flag("champion_done")
	var first := Story.second_litter(GS, true)
	check("litter_first", first != "", "got=%s" % first)
	var second := Story.check_second_litter(GS)
	check("litter_second_final_starter", second != "" and first != second, "got=%s" % second)
	# coyote night conditions: 7th night (day 6), night minutes, vesper, mooncoyote, post-game
	reset_state()
	GS.party.append(GS.new_member("mooncoyote", 45))
	GS.set_flag("champion_done")
	GS.area = "vesper"
	GS.time_min = 6 * 1440 + 1200
	check("coyote_conditions", Story.coyote_conditions(GS)["ok"])
	beat = Story.begin(GS, "coyote_night")
	check("coyote_joins_night", bool(GS.flag("coyote_night_active", false)))
	Services.advance_time(GS, 600) # 1200+600 = next day 06:00 -> dawn leaves
	check("coyote_leaves_dawn", not bool(GS.flag("coyote_night_active", false)))

	# --- Gang chain setup (gang4) ---
	reset_state()
	beat = Story.begin(GS, "gang4_train")
	var chain: Array = GS.flags.get("battle_chain", [])
	check("gang4_chain", chain == ["dutch_crew2","dutch_train"] and String(GS.flags.get("on_chain_done","")) == "gang4_after")

	# --- Save extension: values survive reload ---
	reset_state()
	GS.party.append(GS.new_member("embercalf", 12))
	GS.box.append(GS.new_member("dustbunny", 4))
	GS.ranch_count = 1
	GS.starter_choice = "embercalf"
	GS.money = 777; GS.orbs = 9
	GS.badges = ["brand","weir"]
	GS.set_flag("gang2_done")
	GS.time_min = 1234; GS.weather = "storm"
	GS.items["tonic"] = 3
	GS.area = "town"; GS.player_pos = Vector2(500, 600)
	GS.save_game()
	GS.party.clear(); GS.box.clear(); GS.badges.clear(); GS.flags.clear()
	GS.money = 0; GS.time_min = 0; GS.weather = ""
	var ok := GS.load_game()
	check("save_reload", ok and GS.money == 777 and GS.badges == ["brand","weir"] and GS.box.size() == 1 and bool(GS.flag("gang2_done", false)) and GS.time_min == 1234 and GS.weather == "storm" and int(GS.items.get("tonic",0)) == 3,
		"money=%d badges=%s box=%d time=%d" % [GS.money, str(GS.badges), GS.box.size(), GS.time_min])

	# --- Stage 1-format save migration ---
	var s1 := {"party":[{"species":"embercalf","level":5,"xp":0,"hp":70,"status":"","dust_turns":0,"poison_turns":0,"moves":["Bop","Hoof Stomp"]}],
		"orbs":5,"starter":"embercalf","ranch":0,"area":"town","pos":[984,1968],"facing":"up"}
	var sf := FileAccess.open("user://save.json", FileAccess.WRITE)
	sf.store_string(JSON.stringify(s1)); sf.close()
	GS.party.clear()
	ok = GS.load_game()
	check("stage1_save_migrates", ok and GS.party.size() == 1 and GS.money == 0 and GS.badges.is_empty() and GS.box.is_empty() and GS.time_min == 600,
		"party=%d money=%d" % [GS.party.size(), GS.money])
	GS.delete_save()
