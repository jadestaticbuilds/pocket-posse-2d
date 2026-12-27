extends Node
# QA (map feature, Dec 27, 2026): input-only driver for the MAP.
# Synthetic input only (InputEventAction taps + held movement). It
# reads state to assert, never writes it. Legs:
#  1. Pause menu carries MAP in the right slot (PARTY, MAP, SAVE,
#     TITLE, CLOSE); selecting it opens the map over Home Valley.
#  2. Esc closes back to the world.
#  3. M opens the map directly; while it is open the clock, the day,
#     the player position and the save FILE are all untouched; M
#     closes it again.
#  4. The world resumes: the player walks after closing.
# Log: res://qa/map_input_log.txt (scripted evidence only).

var log: Array[String] = []
var fails := 0
var completed := false

func leg(name: String, ok: bool, detail := "") -> void:
	if not ok: fails += 1
	log.append("%s %s %s" % ["PASS" if ok else "FAIL", name, detail])
	print(log[log.size() - 1])
	_flush()

func _flush() -> void:
	var f := FileAccess.open("res://qa/map_input_log.txt", FileAccess.WRITE)
	for l in log: f.store_line(l)
	f.close()

func _ready() -> void:
	await get_tree().process_frame
	await run()
	if not completed:
		# A script error mid-run must never read as a pass.
		leg("driver_completed_all_legs", false, "run() aborted early")
	var f := FileAccess.open("res://qa/map_input_log.txt", FileAccess.WRITE)
	for l in log: f.store_line(l)
	f.store_line("MAP_INPUT %s legs_failed=%d" % ["ALL_PASS" if fails == 0 else "FAILURES", fails])
	f.close()
	print("MAP_INPUT ", "ALL_PASS" if fails == 0 else "FAILURES", " legs_failed=", fails)
	get_tree().quit()

func tick(n: int = 1) -> void:
	for i in n:
		await get_tree().physics_frame

func tap(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action; ev.pressed = true
	Input.parse_input_event(ev)
	await tick(3)
	var ev2 := InputEventAction.new()
	ev2.action = action; ev2.pressed = false
	Input.parse_input_event(ev2)
	await tick(3)

func scene_kind() -> String:
	var cs = get_tree().current_scene
	if cs == null: return "none"
	var p: String = cs.scene_file_path
	if p.ends_with("world.tscn"): return "world"
	if p.ends_with("title.tscn"): return "title"
	return "other"

func world():
	return get_tree().current_scene

func wait_scene(kind: String, budget := 900) -> bool:
	var spent := 0
	while scene_kind() != kind and spent < budget:
		await tick(1)
		spent += 1
	return scene_kind() == kind

func save_text() -> String:
	var f := FileAccess.open("user://save.json", FileAccess.READ)
	if not f: return "<none>"
	var t := f.get_as_text()
	f.close()
	return t

func run() -> void:
	# ---- boot: title -> Continue -> world ----
	if not await wait_scene("title"):
		leg("boot_title", false, "scene=%s" % scene_kind())
		return
	await tick(10)
	await tap("ui_down") # New Game -> Continue
	var owner = get_viewport().gui_get_focus_owner()
	leg("continue_focused", owner != null and (owner as Button) and (owner as Button).text == "Continue",
		"focus=%s" % (owner.text if owner else "none"))
	await tap("ui_accept")
	if not await wait_scene("world"):
		leg("enter_world", false, "scene=%s" % scene_kind())
		return
	await tick(10)
	var w = world()
	leg("enter_world", w.mode == "play" and w.current_area == "home_valley",
		"mode=%s area=%s" % [w.mode, w.current_area])

	# ---- leg 1: pause menu -> MAP ----
	await tap("game_menu")
	await tick(5)
	leg("pause_opens", w.mode == "menu" and w.menu_panel.visible, "mode=%s" % w.mode)
	var texts: Array = []
	for c in w.menu_panel.get_child(0).get_children():
		if c is Button: texts.append(c.text)
	leg("menu_order", texts == ["PARTY", "MAP", "SAVE", "TITLE", "CLOSE"], "buttons=%s" % [texts])
	await tap("ui_down") # PARTY -> MAP
	owner = get_viewport().gui_get_focus_owner()
	leg("map_entry_focused", owner != null and (owner as Button) and (owner as Button).text == "MAP",
		"focus=%s" % (owner.text if owner else "none"))
	await tap("ui_accept")
	await tick(5)
	leg("map_opens_from_menu", w.mode == "map" and w.map_panel.visible, "mode=%s" % w.mode)
	leg("map_names_current_area", w.map_panel.current_box == "home_valley"
		and w.map_panel.current_full_name == "Home Valley",
		"box=%s name=%s" % [w.map_panel.current_box, w.map_panel.current_full_name])
	leg("map_dot_in_valley", w.map_panel.player_rel.x >= 0.0
		and absf(w.map_panel.player_rel.y - (41.5 / 44.0)) < 0.03,
		"rel=%s" % w.map_panel.player_rel)

	# ---- leg 2: Esc closes to the world ----
	await tap("game_menu")
	await tick(5)
	leg("esc_closes_map", w.mode == "play" and not w.map_panel.visible, "mode=%s" % w.mode)

	# ---- leg 3: M opens; state untouched while open ----
	var pos_before: Vector2 = w.player.position
	var tmin_before: int = GS.time_min
	var day_before: int = GS.day
	var save_before := save_text()
	await tap("map_open")
	await tick(5)
	leg("m_opens_map", w.mode == "map" and w.map_panel.visible, "mode=%s" % w.mode)
	await tick(150) # ~2.5 real seconds: an unfrozen clock would tick 2 minutes
	leg("clock_frozen_on_map", GS.time_min == tmin_before and GS.day == day_before,
		"time %d->%d day %d->%d" % [tmin_before, GS.time_min, day_before, GS.day])
	leg("player_unmoved_on_map", w.player.position == pos_before,
		"pos %s->%s" % [pos_before, w.player.position])
	await tap("map_open")
	await tick(5)
	leg("m_closes_map", w.mode == "play" and not w.map_panel.visible, "mode=%s" % w.mode)
	leg("save_file_untouched", save_text() == save_before)

	# ---- leg 4: the world resumes ----
	Input.action_press("move_down")
	await tick(25)
	Input.action_release("move_down")
	await tick(2)
	leg("world_resumes_walking", w.player.position.y > pos_before.y + 10.0,
		"y %.1f->%.1f" % [pos_before.y, w.player.position.y])
	completed = true
