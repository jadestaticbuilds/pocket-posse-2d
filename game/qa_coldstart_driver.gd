extends Node
# QA: TRUE COLD-START gate driver (input only).
# Plays a brand-new game the way a first-time player does, with
# synthetic input only (InputEventAction taps + held movement
# actions). It reads game state to decide what to press and to
# assert outcomes, but never writes game state, never calls
# start_* functions, and never warps: every step is walked.
#
# The Sage interactions deliberately HUG the target — walk into
# the Field Station door / into Sage herself until movement stops,
# then press interact, exactly what a player does. (Gate A's driver
# stood a full tile back from doors and read the real
# facing_tile() to perform a back-off dance; that masked the
# facing overshoot this gate exists to catch. On the pre-fix code
# both hug legs FAIL deterministically at real speed: the hugged
# door reads facing tile (18,38) instead of the door tiles, and
# Sage hugged from the east reads (17,34), one tile past her —
# the interact falls through to the placeholder dialogue.)
# Log: res://qa/coldstart_log.txt

const TILE := 48
var log: Array[String] = []
var fails := 0

func leg(name: String, ok: bool, detail := "") -> void:
	if not ok: fails += 1
	log.append("%s %s %s" % ["PASS" if ok else "FAIL", name, detail])
	print(log[log.size() - 1])
	_flush_log()

func note(s: String) -> void:
	log.append("NOTE " + s)
	print("NOTE " + s)
	_flush_log()

func _flush_log() -> void:
	var f := FileAccess.open("res://qa/coldstart_log.txt", FileAccess.WRITE)
	for l in log: f.store_line(l)
	f.close()

func _ready() -> void:
	await get_tree().process_frame
	await run()

func finish() -> void:
	var f := FileAccess.open("res://qa/coldstart_log.txt", FileAccess.WRITE)
	for l in log: f.store_line(l)
	f.store_line("COLDSTART %s legs_failed=%d" % ["ALL_PASS" if fails == 0 else "FAILURES", fails])
	f.close()
	print("COLDSTART ", "ALL_PASS" if fails == 0 else "FAILURES", " legs_failed=", fails)
	get_tree().quit()

# ------------------------------------------------------------ input
func tap(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action; ev.pressed = true
	Input.parse_input_event(ev)
	await tick(2)
	var ev2 := InputEventAction.new()
	ev2.action = action; ev2.pressed = false
	Input.parse_input_event(ev2)
	await tick(2)

func tick(n: int = 1) -> void:
	for i in n:
		await get_tree().physics_frame

func hold(dir_action: String, frames: int) -> void:
	Input.action_press(dir_action)
	await tick(frames)
	Input.action_release(dir_action)
	await tick(1)

func scene_kind() -> String:
	var cs = get_tree().current_scene
	if cs == null: return "none"
	var p: String = cs.scene_file_path
	if p.ends_with("world.tscn"): return "world"
	if p.ends_with("battle.tscn"): return "battle"
	if p.ends_with("title.tscn"): return "title"
	return "other"

func world():
	return get_tree().current_scene

func player_tile() -> Vector2i:
	var w = world()
	return w.tile_at(w.player.position)

# Walk in a direction until the player stops moving (hugging an
# NPC / wall / door), the mode changes, or the budget runs out.
func hug(dir_action: String, max_frames := 240) -> void:
	Input.action_press(dir_action)
	var still := 0
	var last := Vector2.INF
	var spent := 0
	while spent < max_frames:
		await tick(1)
		spent += 1
		if scene_kind() != "world": break
		var w = world()
		if w.mode != "play": break
		var p: Vector2 = w.player.position
		if p.distance_to(last) < 0.05:
			still += 1
			if still >= 8: break
		else:
			still = 0
		last = p
	Input.action_release(dir_action)
	await tick(2)

func center_on_tile() -> void:
	# Centre the player on their current tile (the lane a player
	# naturally walks in), so a hug runs straight at the target.
	var w = world()
	for i in 8:
		var t := player_tile()
		var c := Vector2(t.x * TILE + 24, t.y * TILE + 24)
		var p: Vector2 = w.player.position
		if absf(c.x - p.x) < 13 and absf(c.y - p.y) < 13: return
		if absf(c.x - p.x) >= absf(c.y - p.y):
			await hold("move_right" if c.x > p.x else "move_left", 1)
		else:
			await hold("move_down" if c.y > p.y else "move_up", 1)

# Interact and advance any dialogue that opens; returns true when
# the starter panel is up afterwards.
func interact_for_starter() -> bool:
	await tap("interact")
	await tick(6)
	var first_line := ""
	if scene_kind() == "world" and world().mode == "dialogue":
		first_line = world().dialogue_label.text
	note("interact: mode=%s first_line=%s" % [world().mode if scene_kind() == "world" else scene_kind(), first_line])
	await advance_world_dialogue()
	await tick(6)
	if scene_kind() == "world" and world().mode == "starter":
		# Evidence shot of the cold-start starter pick (only lands
		# under a real renderer, e.g. xvfb-run; the headless dummy
		# renderer has no viewport texture to capture).
		await get_tree().process_frame
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		if img != null:
			DirAccess.make_dir_recursive_absolute("res://qa")
			img.save_png("res://qa/coldstart_starter_pick.png")
	return scene_kind() == "world" and world().mode == "starter"

func advance_world_dialogue() -> void:
	var guard := 0
	while scene_kind() == "world" and world().mode == "dialogue" and guard < 300:
		guard += 1
		await tap("interact")
		await tick(3)

# ------------------------------------------------------------ battles
func run_from_battle() -> void:
	# Escape through the battle UI: main menu -> RUN (index 3).
	# If a turn lands us in the move menu, throw the first move and
	# try RUN again next turn. Loop until the world returns.
	var guard := 0
	while scene_kind() == "battle" and guard < 3000:
		guard += 1
		var b = get_tree().current_scene
		if b.over or b.busy:
			await tick(5)
			continue
		var btns: Array = []
		for c in b.menu_box.get_children():
			if c is Button: btns.append(c)
		if btns.is_empty():
			await tick(5)
			continue
		var texts: Array = []
		for c in btns: texts.append((c as Button).text)
		await tick(4) # let the deferred focus grab land
		if texts[0].begins_with("FIGHT"):
			for i in 3: await tap("ui_down")
			await tap("ui_accept")
		else:
			await tap("ui_accept") # move menu / party menu: first entry
		await tick(5)
	await tick(10)

# ------------------------------------------------------------ walking
func bfs_path(target: Vector2i) -> Array:
	var w = world()
	var start := player_tile()
	if start == target: return []
	var prev := {start: start}
	var dist := {start: 0}
	var queue: Array = [start]
	while not queue.is_empty():
		var bi := 0
		for i in queue.size():
			if int(dist[queue[i]]) < int(dist[queue[bi]]): bi = i
		var cur: Vector2i = queue[bi]
		queue.remove_at(bi)
		if cur == target:
			var path: Array = []
			var c: Vector2i = cur
			while c != start:
				path.push_front(c)
				c = prev[c]
			return path
		for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var n: Vector2i = cur + d
			if n.x < 0 or n.y < 0 or n.x >= w.cur_cols or n.y >= w.cur_rows: continue
			var pos := Vector2(n.x * TILE + 24, n.y * TILE + 24)
			if w.is_solid_at(pos): continue
			var cost: int = int(dist[cur]) + 1 + (6 if w.grass_tiles.has(n) else 0)
			if dist.has(n) and int(dist[n]) <= cost: continue
			dist[n] = cost
			prev[n] = cur
			if not queue.has(n): queue.append(n)
	return []

func walk_to(target: Vector2i, max_frames := 60 * 120) -> bool:
	# Walk tile by tile to the target. Battles interrupt and are
	# fled; an area change ends the walk (callers re-aim).
	var start_area: String = world().current_area if scene_kind() == "world" else ""
	var spent := 0
	while spent < max_frames:
		if scene_kind() == "battle":
			await run_from_battle()
			continue
		if scene_kind() != "world": return false
		var w = world()
		if w.current_area != start_area: return false
		if w.mode == "dialogue":
			await advance_world_dialogue()
			continue
		if w.mode != "play":
			await tick(5)
			spent += 5
			continue
		var cur := player_tile()
		if cur == target: return true
		var path := bfs_path(target)
		if path.is_empty(): return false
		var nxt: Vector2i = path[0]
		var d := nxt - cur
		var act := "move_down" if d.y > 0 else "move_up" if d.y < 0 else "move_right" if d.x > 0 else "move_left"
		var stepped := false
		for attempt in 3:
			Input.action_press(act)
			var step_guard := 0
			while step_guard < 40:
				await tick(1)
				spent += 1
				step_guard += 1
				if scene_kind() != "world": break
				if player_tile() == nxt: break
				if world().current_area != start_area: break
			Input.action_release(act)
			if scene_kind() != "world" or world().current_area != start_area or player_tile() == nxt:
				stepped = true
				break
			# Probe-width obstacle: line up with the tile centre and
			# retry, the way the Gate A driver does.
			var center := Vector2(nxt.x * TILE + 24, nxt.y * TILE + 24)
			var wp = world().player.position
			if d.y != 0:
				var dx: float = center.x - wp.x
				if absf(dx) > 6.0:
					await hold("move_right" if dx > 0 else "move_left", clampi(int(absf(dx) / 10.0) + 2, 2, 14))
			else:
				var dy: float = center.y - wp.y
				if absf(dy) > 6.0:
					await hold("move_down" if dy > 0 else "move_up", clampi(int(absf(dy) / 10.0) + 2, 2, 14))
		if not stepped and scene_kind() == "world" and world().current_area == start_area:
			return false
	return scene_kind() == "world" and world().current_area == start_area and player_tile() == target

# ------------------------------------------------------------ the run
func run() -> void:
	# ---- title: a true cold start (boot deleted the save) ----
	var guard := 0
	while scene_kind() != "title" and guard < 300:
		await tick(5); guard += 1
	leg("cold_title_screen", scene_kind() == "title")
	leg("cold_no_save_written", not FileAccess.file_exists("user://save.json"))
	await tick(10)
	await tap("ui_accept") # New Game carries focus; no save, no confirm
	guard = 0
	while scene_kind() != "world" and guard < 300:
		await tick(5); guard += 1
	leg("cold_new_game_world", scene_kind() == "world" and world().current_area == "home_valley",
		"scene=%s area=%s" % [scene_kind(), world().current_area if scene_kind() == "world" else "-"])
	leg("cold_empty_party", GS.party.is_empty() and GS.starter_choice == "" and GS.orbs == 0,
		"party=%d starter=%s orbs=%d" % [GS.party.size(), GS.starter_choice, GS.orbs])

	var offered := false
	# ---- Sage, attempt 0: the Field Station DOOR's LEFT HALF,
	# wall-hugged at feet x ~ 855 (tile 17). The station's drawn
	# door spans x 847-881, straddling the tile 17/18 boundary,
	# while tile matching only ever names tile column 18 — a
	# player hugging the wall in front of the door's left half is
	# looking straight at the door yet reads tile 17 and gets the
	# placeholder line. Doors must match on their drawn rect (the
	# NPC-style probe test), not on the tile alone. Runs first;
	# the older approaches below stay as fallbacks.
	await walk_to(Vector2i(17, 41))
	await center_on_tile()
	var x_guard := 0
	while world().player.position.x < 850.0 and x_guard < 40:
		await hold("move_right", 1)
		x_guard += 1
	await hug("move_up")
	note("door left-half hug: pos=%s player_tile=%s facing_tile=%s" % [str(world().player.position), str(player_tile()), str(world().facing_tile())])
	offered = await interact_for_starter()
	leg("station_door_left_half_hug_offers_starter", offered,
		"pos=%s mode=%s" % [str(world().player.position), world().mode if scene_kind() == "world" else scene_kind()])

	# ---- Sage, attempt 1: the Field Station DOOR from a FULL
	# TILE SHORT — feet parked deep in tile (18,41), one whole
	# tile south of the door threshold tile (18,40), facing the
	# door. The 26px near probe reads the player's own tile from
	# here; only try_interact's far tier can reach the door. This
	# is the Dec 27 live-check failure shape: two fresh-profile
	# testers stopped a step early, pressed talk, and got the
	# placeholder line from the door, from Sage, and from Felix.
	if not offered:
		await walk_to(Vector2i(18, 41))
		await center_on_tile()
		var deep_guard := 0
		while world().player.position.y < 2000.0 and deep_guard < 60:
			await hold("move_down", 1)
			deep_guard += 1
		await hold("move_up", 1) # face the door; one step only
		note("door full-tile-short: pos=%s player_tile=%s facing_tile=%s" % [str(world().player.position), str(player_tile()), str(world().facing_tile())])
		await tap("interact")
		await tick(6)
		var door_line := ""
		if scene_kind() == "world" and world().mode == "dialogue":
			door_line = world().dialogue_label.text
		note("door full-tile-short interact: mode=%s first_line=%s" % [world().mode if scene_kind() == "world" else scene_kind(), door_line])
		await advance_world_dialogue()
		await tick(6)
		offered = scene_kind() == "world" and world().mode == "starter"
		leg("station_door_full_tile_short_offers_starter", offered and door_line.begins_with("Well now"),
			"mode=%s" % (world().mode if scene_kind() == "world" else scene_kind()))

	# ---- Sage, attempt 2: the Field Station DOOR, hugged from
	# the south — walk straight into the door and press interact,
	# exactly what a player does ----
	if not offered:
		await walk_to(Vector2i(18, 41))
		await center_on_tile()
		await hug("move_up")
		note("door hug: pos=%s player_tile=%s facing_tile=%s" % [str(world().player.position), str(player_tile()), str(world().facing_tile())])
		offered = await interact_for_starter()
		leg("station_door_hug_offers_starter", offered,
			"mode=%s" % (world().mode if scene_kind() == "world" else scene_kind()))

	# ---- Sage, attempt 3: Sage herself, hugged from the east ----
	if not offered:
		await walk_to(Vector2i(20, 34))
		await center_on_tile()
		await hug("move_left")
		note("sage east hug: pos=%s player_tile=%s facing_tile=%s" % [str(world().player.position), str(player_tile()), str(world().facing_tile())])
		offered = await interact_for_starter()
		leg("sage_east_hug_offers_starter", offered,
			"mode=%s" % (world().mode if scene_kind() == "world" else scene_kind()))

	# ---- pick Embercalf (first card carries focus) ----
	if offered:
		await tap("ui_accept")
		await tick(6)
		await advance_world_dialogue()
		await tick(6)
	leg("starter_picked_embercalf", GS.starter_choice == "embercalf" and GS.party.size() == 1,
		"choice=%s party=%d" % [GS.starter_choice, GS.party.size()])

	# ---- Felix: first five orbs. The first approach stops a
	# FULL TILE SHORT from the west: feet parked at the west
	# edge of tile (26,31), beside Felix (27,31) but outside the
	# 26px near probe's reach and outside his grown solid rect.
	# Only the far tier can reach him from here. If that fails,
	# fall back to the classic hug so the later legs still run.
	await walk_to(Vector2i(26, 31))
	await center_on_tile()
	var edge_guard := 0
	while world().player.position.x > 1258.0 and edge_guard < 60:
		await hold("move_left", 1)
		edge_guard += 1
	await hold("move_right", 1) # face Felix again; one step only
	note("felix full-tile-short: pos=%s player_tile=%s facing_tile=%s" % [str(world().player.position), str(player_tile()), str(world().facing_tile())])
	await tap("interact")
	await tick(6)
	var felix_line := ""
	if scene_kind() == "world" and world().mode == "dialogue":
		felix_line = world().dialogue_label.text
	note("felix full-tile-short interact: mode=%s first_line=%s" % [world().mode if scene_kind() == "world" else scene_kind(), felix_line])
	await advance_world_dialogue()
	await tick(6)
	leg("felix_full_tile_short_first_orbs", GS.orbs == 5 and felix_line != "" and not felix_line.begins_with("Nothing much here"),
		"orbs=%d line=%s" % [GS.orbs, felix_line])
	if GS.orbs != 5:
		await walk_to(Vector2i(25, 31))
		await center_on_tile()
		await hug("move_right")
		await tap("interact")
		await tick(6)
		await advance_world_dialogue()
		await tick(6)
		leg("felix_first_orbs", GS.orbs == 5, "orbs=%d" % GS.orbs)

	# ---- north, past Old Cobb's gate, out of Home Valley ----
	var exited := false
	var spent := 0
	while not exited and spent < 60 * 180:
		if scene_kind() == "none":
			# Mid scene-change (battle/area transition): wait it
			# out instead of reading it as a failure.
			await tick(5)
			spent += 5
			continue
		if scene_kind() == "battle":
			await run_from_battle()
			continue
		if scene_kind() != "world": break
		if world().current_area == "old_stage_road":
			exited = true
			break
		var before: String = world().current_area
		await walk_to(Vector2i(19, 1), 60 * 30)
		spent += 60 * 30
		if scene_kind() == "world" and world().current_area != before:
			exited = world().current_area == "old_stage_road"
	leg("exit_home_valley_on_foot", exited,
		"area=%s" % (world().current_area if scene_kind() == "world" else scene_kind()))
	finish()
