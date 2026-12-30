extends Node
# QA (fix pass, gate A): the input-only playthrough driver.
# Dec 30, 2026 (paper conversion G1): two harness hardenings after
# the converted build exposed transition races under heavy rendering
# — await_world() waits out the deferred scene-change window at
# walk_to/talk_to entry (the scene is briefly null between areas),
# and goto_area retries once with a step-off/step-on (area triggers
# fire on tile entry; a battle can leave the player already standing
# on the via tile). No leg or assertion changed.
# Plays the real game end to end with synthetic input ONLY:
# InputEventAction taps (interact / ui_accept / ui_down / game_menu)
# and held movement actions (Input.action_press). It reads game
# state to decide what to press (the same information a player sees:
# menus, positions, badges) but never writes game state, never calls
# start_* functions, and never warps. Party strength comes from the
# save file written by qa_input_boot.gd, as the gate allows.
# Log: res://qa/input_playthrough_log.txt

const TILE := 48
var log: Array[String] = []
var fails := 0
var frames_total := 0
const MAX_FRAMES := 60 * 60 * 40 # 40 real minutes at time_scale 3

func leg(name: String, ok: bool, detail := "") -> void:
	if not ok: fails += 1
	log.append("%s %s %s" % ["PASS" if ok else "FAIL", name, detail])
	print(log[log.size() - 1])
	_flush_log()

func _flush_log() -> void:
	# Incremental: a killed run must still leave its leg results.
	var f := FileAccess.open("res://qa/input_playthrough_log.txt", FileAccess.WRITE)
	for l in log: f.store_line(l)
	f.close()

func note(s: String) -> void:
	log.append("NOTE " + s)
	print("NOTE " + s)
	_flush_log()

func _ready() -> void:
	await get_tree().process_frame
	await run()

func finish() -> void:
	var f := FileAccess.open("res://qa/input_playthrough_log.txt", FileAccess.WRITE)
	for l in log: f.store_line(l)
	f.store_line("INPUT_PLAYTHROUGH %s legs_failed=%d" % ["ALL_PASS" if fails == 0 else "FAILURES", fails])
	f.close()
	print("INPUT_PLAYTHROUGH ", "ALL_PASS" if fails == 0 else "FAILURES", " legs_failed=", fails)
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
		frames_total += 1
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

# ------------------------------------------------------------ buttons
func all_buttons(root: Node) -> Array:
	var out: Array = []
	_collect_buttons(root, out)
	return out

func _collect_buttons(n: Node, out: Array) -> void:
	# is_visible_in_tree, not .visible: a button inside a hidden
	# panel has visible=true itself and polluted the choice lists
	# (the Phoenix dawn choice picked "Throw a Snare Orb" that way).
	if n is Button and (n as Button).is_visible_in_tree(): out.append(n)
	for c in n.get_children(): _collect_buttons(c, out)

func press_button_by_text(root: Node, needle: String, max_tries := 3) -> bool:
	# Pure input: clamp focus to the first button with ui_up, walk
	# down to the target's index in tree order, accept.
	for attempt in max_tries:
		var btns := all_buttons(root)
		var idx := -1
		for i in btns.size():
			if (btns[i] as Button).text.contains(needle): idx = i; break
		if idx < 0:
			await tick(10)
			continue
		for i in 24: await tap("ui_up")
		for i in idx: await tap("ui_down")
		await tap("ui_accept")
		return true
	return false

# ------------------------------------------------------------ dialogue
func services_dialogue_open() -> bool:
	return Services.dlg_active()

func advance_services_dialogue(choice_text := "") -> void:
	# Advance until no services dialogue remains. Battles and panels
	# that follow are the caller's business.
	var guard := 0
	while services_dialogue_open() and guard < 200:
		guard += 1
		await tick(3)
		# Choices show as buttons in the dialogue panel: pick by text
		# if asked, else the first choice.
		var btns := all_buttons(get_tree().current_scene)
		var choice_btns: Array = []
		for b in btns:
			if (b as Button).text != "Continue": choice_btns.append(b)
		if not choice_btns.is_empty():
			var target := 0
			if choice_text != "":
				for i in choice_btns.size():
					if (choice_btns[i] as Button).text.contains(choice_text): target = i; break
			# Services grabs focus on the LAST choice added, not the
			# first — walk from wherever focus actually is.
			var cur := -1
			var owner = get_viewport().gui_get_focus_owner()
			for i in choice_btns.size():
				if choice_btns[i] == owner: cur = i; break
			if cur < 0: cur = 0
			var delta: int = target - cur
			for i in delta: await tap("ui_down")
			for i in -delta: await tap("ui_up")
			await tap("ui_accept")
		else:
			await tap("ui_accept")
		await tick(3)

func advance_world_dialogue() -> void:
	# World dialogues advance on the interact key; choices exist only
	# in Services dialogues.
	var guard := 0
	while scene_kind() == "world" and world().mode == "dialogue" and guard < 300:
		guard += 1
		await tap("interact")
		await tick(3)

# ------------------------------------------------------------ battles
func move_score(member: Dictionary, move_name: String, foe: Dictionary) -> float:
	# Effective power: base power x type-chart multiplier x STAB.
	# Raw-power spam loses walled matchups (Sadie 5 ground the
	# whole party down that way in run 19).
	var mv: Dictionary = GameData.MOVES.get(move_name, {})
	var p := int(mv.get("p", 0))
	if p <= 0: return 0.0
	var mt: String = String(mv.get("t", "Normal"))
	var eff := 1.0
	var row: Array = GameData.CHART.get(mt, [])
	var foe_types: Array = GameData.SPECIES[String(foe["species"])]["types"]
	for ft in foe_types:
		var ti: int = GameData.TYPES.find(String(ft))
		if ti >= 0 and ti < row.size(): eff *= float(row[ti])
	var my_types: Array = GameData.SPECIES[String(member["species"])]["types"]
	var stab := 1.2 if my_types.has(mt) else 1.0
	return p * eff * stab

func best_move_index(b) -> int:
	var m: Dictionary = b.mine()
	var best := 0
	var best_score := -1.0
	for i in m["moves"].size():
		var sc := move_score(m, String(m["moves"][i]), b.foe)
		if sc > best_score: best_score = sc; best = i
	return best

func _is_move_button(b, text: String) -> bool:
	# Move buttons read "Talon  (Sky 50)" — the move NAME is a prefix,
	# never the whole string, so match on prefixes of my move names.
	for mv in b.mine()["moves"]:
		if text.begins_with(String(mv)): return true
	return false

func drive_battle(policy := "fight") -> void:
	# Fight the current battle to its end through the battle UI.
	var guard := 0
	var switch_tries := 0
	while scene_kind() == "battle" and guard < 4000:
		guard += 1
		if services_dialogue_open():
			await advance_services_dialogue()
			continue
		var b = get_tree().current_scene
		if b.over:
			await tick(10)
			continue
		if b.busy:
			await tick(5)
			continue
		# Menu is up and idle: read its buttons.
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
			var idx := 0
			if policy == "snare_burn":
				idx = 3 if GS.orbs <= 0 else 1 # RUN when empty, else SNARE
			for i in idx: await tap("ui_down")
			await tap("ui_accept")
		elif _is_move_button(b, texts[0]):
			var idx := best_move_index(b)
			for i in idx: await tap("ui_down")
			await tap("ui_accept")
		else:
			# Party switch menu (after a faint): send the first
			# healthy bench member, matched by name — the old
			# round-robin could re-pick the fainted lead or the
			# level-5 starter and throw a whole chain fight.
			var idx := -1
			var best_sc := -1.0
			for pi in GS.party.size():
				var m: Dictionary = GS.party[pi]
				if pi == b.active_idx or int(m["hp"]) <= 0: continue
				var sc := 0.0
				for mvn in m["moves"]: sc = maxf(sc, move_score(m, String(mvn), b.foe))
				if sc <= best_sc: continue
				var disp: String = String(GameData.SPECIES[String(m["species"])]["name"])
				for bi in texts.size():
					if String(texts[bi]).begins_with(disp): idx = bi; best_sc = sc; break
			if idx < 0:
				switch_tries += 1
				idx = mini(switch_tries - 1, btns.size() - 1)
			for i in idx: await tap("ui_down")
			await tap("ui_accept")
		await tick(5)
	await tick(10)

func settle(choice_text := "") -> void:
	# After any interaction: clear dialogues and battles. Stops when
	# the world is idle in play mode OR when a menu/panel is open
	# (rest menu, shop, starter panel, tutor...) — the caller owns
	# whatever UI it deliberately opened.
	var guard := 0
	while guard < 600:
		guard += 1
		if services_dialogue_open():
			await advance_services_dialogue(choice_text)
			continue
		if scene_kind() == "battle":
			await drive_battle()
			continue
		if scene_kind() == "world":
			var m: String = world().mode
			if m == "dialogue":
				await advance_world_dialogue()
				continue
			# Grace window: a dialogue that just closed can hand off
			# to a battle a frame later (story chain callbacks). If
			# settle returns in that gap, the battle runs unattended
			# and the party blacks out. Wait, then re-check.
			await tick(12)
			if scene_kind() == "battle" or services_dialogue_open(): continue
			if scene_kind() == "world" and world().mode == "dialogue": continue
			return # play / menu / party / starter / service: caller's
		await tick(5)

# ------------------------------------------------------------ walking
func player_tile() -> Vector2i:
	var w = world()
	return w.tile_at(w.player.position)

func bfs_path(target: Vector2i, avoid_triggers := true) -> Array:
	var w = world()
	var start := player_tile()
	if start == target: return []
	var blocked := {}
	for t in w.area_spec.get("triggers", []):
		var tt := Vector2i(t["tile"])
		if tt != target: blocked[tt] = true
	# Dijkstra with a grass penalty: like a human player, prefer
	# roads and open ground over tall grass (fewer wild battles).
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
			if avoid_triggers and blocked.has(n): continue
			var cost: int = int(dist[cur]) + 1 + (6 if w.grass_tiles.has(n) else 0)
			if dist.has(n) and int(dist[n]) <= cost: continue
			dist[n] = cost
			prev[n] = cur
			if not queue.has(n): queue.append(n)
	return []

func await_world(max_ticks := 60 * 60) -> bool:
	# Scene transitions (travel_to) free the old world a few physics
	# ticks before the new one becomes current; under heavy rendering
	# (llvmpipe + the paper drawers) that window widens enough that a
	# walk_to starting inside it died on a null current_scene and the
	# leg cascaded. Wait the window out, like settle() already does.
	var spent := 0
	while scene_kind() != "world" and spent < max_ticks:
		await tick(5)
		spent += 5
	return scene_kind() == "world"

func walk_to(target: Vector2i, max_frames := 60 * 90) -> bool:
	# Walk tile by tile. Battles interrupt and are fought; area
	# changes end the walk (the caller re-aims in the new area).
	if not await await_world():
		return false
	var start_area: String = world().current_area
	var spent := 0
	var stuck := 0
	var last_tile := Vector2i(-999, -999)
	while spent < max_frames:
		if scene_kind() == "battle":
			await drive_battle()
			continue
		if services_dialogue_open():
			await advance_services_dialogue()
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
		if path.is_empty():
			# Maybe the target is a trigger tile we excluded, or a door.
			path = bfs_path(target, false)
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
			# Blocked by a probe-width obstacle the tile map calls
			# open (a wall edge clipping the +/-10px probes — e.g.
			# stepping north beside the Field Station's east wall
			# only clears when the feet are near the tile's centre).
			# Do what a player does: line up with the tile, retry.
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
			var w2 = world()
			var pp: Vector2 = w2.player.position
			var probe := pp + Vector2(0, -11)
			var hits := ""
			for r in w2.solids:
				if r.has_point(probe) or r.has_point(probe + Vector2(-10, 0)) or r.has_point(probe + Vector2(10, 0)):
					hits += " solid=" + str(r)
			for n in w2.npcs:
				var nt: Vector2 = n["node"].position
				if Rect2(nt.x - 16, nt.y - 30, 32, 32).has_point(probe):
					hits += " npc@" + str(nt)
			note("step blocked %s -> %s pos=%s mode=%s hits:%s" % [str(cur), str(nxt), str(pp), w2.mode, hits])
		# Stuck tracking only makes sense in the world; a battle or
		# scene change mid-step used to fall through to here and die
		# on world().player, aborting the whole walk mid-battle.
		if scene_kind() == "world" and world().current_area == start_area:
			# Stuck = the TILE has not changed. (Pixel distance was
			# useless: the alignment nudges shuffle the player
			# inside the tile forever, resetting the counter.)
			if player_tile() == last_tile:
				stuck += 1
				if stuck > 8:
					# Escape: the player can slip ONTO an NPC's tile
					# from a corner (the NPC rect is smaller than the
					# tile) and then be unable to step off one side.
					# A human just steps off another way; try every
					# direction and keep whichever moves us.
					var home_tile := player_tile()
					var escaped := false
					for esc in ["move_down", "move_left", "move_right", "move_up"]:
						Input.action_press(esc)
						for k in 6: await tick(1)
						Input.action_release(esc)
						if player_tile() != home_tile: escaped = true; break
						# step back toward home if we drifted within it
					stuck = 0
					if not escaped and player_tile() == home_tile:
						return false
			else:
				stuck = 0
			last_tile = player_tile()
	return scene_kind() == "world" and world().current_area == start_area and player_tile() == target

func npc_tile(npc_name: String) -> Vector2i:
	var w = world()
	for n in w.npcs:
		var nm := ""
		if n.has("def"): nm = String(n["def"].get("name", ""))
		if nm == "": nm = String((n["node"] as Node).name)
		if nm == npc_name: return Vector2i(n["tile"])
	return Vector2i(-1, -1)

func center_on_tile() -> void:
	# My step loop releases the direction the frame a tile is
	# entered, leaving the player on the tile's edge — but the game's
	# facing math (position + (0,-8)) reads one tile too far from an
	# edge. Centre the player the way a human player ends up.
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

func face_target(targets: Array) -> bool:
	# Turn to face one of the target tiles using movement input
	# only. The game's facing_tile() reads position + (0,-8), so a
	# player hugging the tile above reads one tile too far
	# (overshoot); when that happens, back off two frames and bump
	# once. A human player does the same dance without thinking.
	var w = world()
	for i in 16:
		if scene_kind() != "world": return false
		var ft: Vector2i = w.facing_tile()
		if targets.has(ft): return true
		var pt := player_tile()
		var t: Vector2i = targets[0]
		var d: Vector2i = t - pt
		var dir := Vector2i.ZERO
		if abs(d.x) >= abs(d.y) and d.x != 0: dir = Vector2i(sign(d.x), 0)
		elif d.y != 0: dir = Vector2i(0, sign(d.y))
		if dir == Vector2i.ZERO: return false
		var act := "move_up" if dir.y < 0 else "move_down" if dir.y > 0 else "move_left" if dir.x < 0 else "move_right"
		var opp := "move_down" if dir.y < 0 else "move_up" if dir.y > 0 else "move_right" if dir.x < 0 else "move_left"
		if ft - pt == 2 * dir:
			await hold(opp, 2)
			await hold(act, 1)
		else:
			await hold(act, 1)
	return targets.has(w.facing_tile())

func talk_to(npc_name: String, choice_text := "") -> bool:
	if not await await_world():
		note("talk_to: no world scene for " + npc_name)
		return false
	var w = world()
	var nt := npc_tile(npc_name)
	if nt.x < 0:
		note("NPC not found: " + npc_name + " in " + w.current_area)
		return false
	# Approach from the south first (final step northward faces the
	# NPC), then the other sides.
	for side in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var approach: Vector2i = nt + side
		if await walk_to(approach):
			if not await face_target([nt]): continue
			await tap("interact")
			await tick(6)
			note("talk %s: interacted, scene=%s mode=%s" % [npc_name, scene_kind(), world().mode if scene_kind() == "world" else "-"])
			await settle(choice_text)
			note("talk %s: settled, scene=%s mode=%s badges=%s" % [npc_name, scene_kind(), world().mode if scene_kind() == "world" else "-", str(GS.badges)])
			return true
	note("Could not approach NPC: " + npc_name)
	return false

func use_door_tile(door: Vector2i) -> bool:
	# Doors are used by FACING them: stand one tile south of the door
	# tile, bump north to face it, interact.
	if not await walk_to(door + Vector2i(0, 1), 60 * 60): return false
	if not await face_target([door, door + Vector2i(0, -1)]): return false
	await tap("interact")
	await tick(6)
	await settle()
	return true

func enter_door(building_id: String) -> bool:
	# Generic-area buildings carry an "interior" id; Home Valley's
	# carry a "kind" whose door talk IS the service (station/rest/store).
	var w = world()
	for b in w._active_buildings():
		if String(b.get("interior", "")) == building_id:
			var r: Rect2i = b["rect"]
			return await use_door_tile(Vector2i(r.position.x + r.size.x / 2, r.position.y + r.size.y))
	note("no building with interior " + building_id + " in " + w.current_area)
	return false

func use_building(building_name: String) -> bool:
	var w = world()
	for b in w._active_buildings():
		if String(b.get("name", "")) == building_name:
			var r: Rect2i = b["rect"]
			return await use_door_tile(Vector2i(r.position.x + r.size.x / 2, r.position.y + r.size.y))
	note("no building named " + building_name + " in " + w.current_area)
	return false

func exit_interior() -> bool:
	# Interior exits are triggers, usually at (10,12).
	if scene_kind() == "world" and world().mode == "service":
		await close_panel()
	var w = world()
	for t in w.area_spec.get("triggers", []):
		if String(t["to"]) != w.current_area:
			return await walk_to(Vector2i(t["tile"]), 60 * 60)
	return false

func rest(restore := "Rest until morning") -> bool:
	# Assumes we are inside a Rest House interior (or at a heal NPC
	# whose dialogue already opened the rest menu).
	var guard := 0
	while guard < 200:
		guard += 1
		if scene_kind() == "world" and world().mode == "menu":
			return await press_button_by_text(world(), restore)
		if services_dialogue_open():
			await advance_services_dialogue()
			continue
		if scene_kind() == "world" and world().mode == "dialogue":
			await advance_world_dialogue()
			continue
		await tick(5)
	return false

func heal_at(npc_name: String, use_rest_menu := true) -> void:
	await talk_to(npc_name)
	if use_rest_menu:
		await rest()
		await settle()

func wait_until_time(min_minute: int, max_frames := 60 * 120) -> bool:
	var spent := 0
	while GS.time_min < min_minute and spent < max_frames:
		if scene_kind() == "battle":
			await drive_battle()
			continue
		await tick(10)
		spent += 10
	return GS.time_min >= min_minute

# ------------------------------------------------------------ the run
func owns(sp: String) -> bool:
	for m in GS.party + GS.box:
		if m["species"] == sp: return true
	return false

func _party_has(sp: String) -> bool:
	for m in GS.party:
		if m["species"] == sp: return true
	return false

func goto_area(area: String, via_tile: Vector2i) -> bool:
	# Two attempts: area triggers fire on tile ENTRY, so if a battle
	# or a scene-change window left the player already standing on
	# the via tile, the first walk ends without an entry event and
	# no transition fires. A human steps off and back on; the retry
	# does exactly that (and also absorbs a transition-window abort
	# of the first walk).
	for attempt in 2:
		var ok := await walk_to(via_tile, 60 * 120)
		await tick(10)
		if scene_kind() == "battle": await drive_battle()
		await settle()
		var now: String = world().current_area if scene_kind() == "world" else scene_kind()
		if now == area:
			return true
		if attempt == 0:
			note("goto_area retry %s, in %s" % [area, now])
			if scene_kind() == "world" and player_tile() == via_tile:
				for nb in [via_tile + Vector2i(0, 1), via_tile + Vector2i(0, -1), via_tile + Vector2i(1, 0), via_tile + Vector2i(-1, 0)]:
					if await walk_to(nb, 60 * 10):
						break
		else:
			note("goto_area wanted %s, in %s" % [area, now])
	return false

func boss_leg(leg_name: String, npc: String, badge: String) -> void:
	var before := GS.badges.size()
	await talk_to(npc)
	if badge != "":
		leg(leg_name, GS.has_badge(badge), "badges %d->%d" % [before, GS.badges.size()])

func close_panel() -> void:
	# Panels close with different verbs per service (the railroad
	# says "Stay", shops say "Leave"). Try each; stop when the
	# world leaves service mode.
	for label in ["Stay", "Leave", "Close", "Back"]:
		if scene_kind() == "world" and world().mode != "service": return
		await press_button_by_text(get_tree().current_scene, label)
		await tick(6)
		await settle()

func ride_to(dest_button: String, expect_area: String) -> bool:
	# Assumes the railroad panel is open (world mode == service).
	if not (scene_kind() == "world" and world().mode == "service"):
		note("ride_to: railroad panel not open")
		return false
	await press_button_by_text(get_tree().current_scene, dest_button)
	await tick(20)
	await settle()
	var ok: bool = scene_kind() == "world" and world().current_area == expect_area
	if not ok and scene_kind() == "world" and world().mode == "service":
		# Destination not offered (station unmarked?): close the
		# panel, or every later walk dies behind it (run 15 trap).
		await close_panel()
	return ok

func run() -> void:
	# ---- title: New Game confirm (item 3), then Continue ----
	var guard := 0
	while scene_kind() != "title" and guard < 200:
		await tick(5); guard += 1
	await tick(15)
	var t = get_tree().current_scene
	await tap("ui_accept") # New Game has focus: confirm panel must appear
	await tick(8)
	leg("title_newgame_confirm_shows", t.confirm_panel.visible)
	await tap("ui_accept") # Cancel has focus: panel closes, save kept
	await tick(8)
	leg("title_newgame_cancel_keeps_save", not t.confirm_panel.visible and FileAccess.file_exists("user://save.json"))
	await tap("ui_down") # focus Continue
	await tap("ui_accept")
	guard = 0
	while scene_kind() != "world" and guard < 300:
		await tick(5); guard += 1
	leg("title_continue_loads_world", scene_kind() == "world" and world().current_area == "home_valley")
	leg("injected_party_loaded", GS.party.size() == 5, "party=%d" % GS.party.size())

	# ---- starter pick through the UI (the Field Station door) ----
	await use_building("Sage's Field Station")
	note("after station door: mode=%s" % (world().mode if scene_kind() == "world" else scene_kind()))
	var picked := false
	if scene_kind() == "world" and world().mode == "starter":
		picked = await press_button_by_text(world(), "Embercalf")
	await settle()
	leg("starter_picked_via_ui", GS.starter_choice == "embercalf" and GS.party.size() == 6,
		"choice=%s party=%d" % [GS.starter_choice, GS.party.size()])
	await tick(10)

	# ---- Felix: first five orbs once (item 13) ----
	var orbs_before := GS.orbs
	await use_building("General Store") # Felix's counter is the store door
	leg("felix_first_five_orbs", GS.orbs == orbs_before + 5 and bool(GS.flag("first_orbs_free", false)),
		"orbs %d->%d" % [orbs_before, GS.orbs])
	await use_building("General Store") # second talk: the shop, not more orbs
	var shop_open: bool = scene_kind() == "world" and world().mode == "service"
	leg("felix_second_talk_opens_shop", shop_open and GS.orbs == orbs_before + 5, "orbs=%d" % GS.orbs)
	if shop_open:
		await press_button_by_text(get_tree().current_scene, "Leave")
		await settle()

	# ---- Home Valley: depot agent marks home station (item 10) ----
	await talk_to("Depot Agent")
	leg("railroad_home_station_marked", bool(GS.flag("station_home_valley", false)))
	if scene_kind() == "world" and world().mode == "service":
		await press_button_by_text(get_tree().current_scene, "Leave")
		await settle()

	# ---- the road out of Home Valley (item 1) ----
	leg("exit_home_valley_on_foot", await goto_area("old_stage_road", Vector2i(19, 1)))
	await goto_area("trading_post", Vector2i(19, 1))

	# ---- Ross (Brand) + gang 1 (items 14, 18 below) ----
	await enter_door("int_tp_rest")
	await heal_at("Rest Keeper Marta")
	await exit_interior()
	await boss_leg("boss1_ross_brand", "Ross Calloway", "brand")
	await enter_door("int_tp_store")
	await talk_to("Storekeeper") # story dialogue first, shop after (item 14)
	var gang1_shopped: bool = scene_kind() == "world" and world().mode == "service"
	leg("gang1_story_then_shop", bool(GS.flag("gang1_done", false)) and gang1_shopped,
		"gang1_done=%s shop=%s" % [str(bool(GS.flag("gang1_done", false))), str(gang1_shopped)])
	if gang1_shopped:
		await press_button_by_text(get_tree().current_scene, "Leave")
		await settle()
	await exit_interior()
	await goto_area("caliche_flats", Vector2i(38, 15))
	await goto_area("saguaro_stand", Vector2i(38, 15))
	await talk_to("The Ancient Saguaro")
	var blooms1 := int(GS.items.get("saguaro_bloom", 0))
	await talk_to("The Ancient Saguaro")
	var blooms2 := int(GS.items.get("saguaro_bloom", 0))
	leg("saguaro_bloom_once", blooms1 == 1 and blooms2 == 1, "blooms=%d->%d" % [blooms1, blooms2])
	await goto_area("caliche_flats", Vector2i(1, 15))
	await goto_area("trading_post", Vector2i(1, 15)) # caliche's WEST edge; (38,15) is the Saguaro road

	# ---- Tobe (Weir); rival 2 fires on entering the Landing ----
	await goto_area("wetland_road", Vector2i(19, 1))
	await goto_area("river_landing", Vector2i(19, 1))
	await enter_door("int_rl_rest")
	await heal_at("Rest Keeper June")
	await exit_interior()
	await boss_leg("boss2_tobe_weir", "Tobe Merritt", "weir")
	# Sadie's second meeting is a talk in the Landing, gated on the
	# Weir badge in her def — so it belongs after Tobe, not on entry.
	await talk_to("Sadie Larkin")
	leg("rival2_met_and_done", bool(GS.flag("rival2_done", false)))

	# ---- the Preserve gate + Ines (Warden) (item 17) ----
	await goto_area("canyon_walls", Vector2i(19, 1))
	await goto_area("preserve", Vector2i(1, 15))
	var passed_early := await walk_to(Vector2i(19, 15), 60 * 30)
	leg("preserve_gate_blocks_unregistered", not passed_early and player_tile().x >= 20,
		"tile=%s" % str(player_tile()))
	await settle()
	await talk_to("Gate Warden")
	var through := await walk_to(Vector2i(19, 15), 60 * 30)
	leg("preserve_gate_passes_registered", through and player_tile().x < 20, "tile=%s" % str(player_tile()))
	await boss_leg("boss3_ines_warden", "Chief Warden Ines Duarte", "warden")
	await goto_area("canyon_walls", Vector2i(38, 15))

	# ---- Cole (Headframe), Pete's story + tutor, Sadie 3 ----
	await goto_area("mining_town", Vector2i(19, 1))
	await enter_door("int_mt_rest")
	await heal_at("Rest Keeper Ada")
	await exit_interior()
	await enter_door("int_mt_assay")
	await talk_to("Prospector Pete")
	leg("gang2_powder_done", bool(GS.flag("gang2_done", false)))
	await talk_to("Prospector Pete") # second talk opens his tutor
	var pete_tutor: bool = scene_kind() == "world" and world().mode == "service"
	leg("pete_tutor_after_story", pete_tutor)
	if pete_tutor:
		await press_button_by_text(get_tree().current_scene, "Leave")
		await settle()
	await exit_interior()
	await boss_leg("boss4_cole_headframe", "Foreman Cole Brandt", "headframe")

	# ---- Sel (Terrace) + Phoenix dawn meeting ----
	await goto_area("mesa_climb", Vector2i(19, 1))
	await goto_area("mesa_settlement", Vector2i(19, 1))
	await enter_door("int_ms_rest")
	await heal_at("Rest Keeper Ines-Maria")
	await exit_interior()
	await boss_leg("boss5_sel_terrace", "Anselmo 'Sel' Quintero", "terrace")
	await talk_to("Map-Maker")
	var mm_tutor: bool = scene_kind() == "world" and world().mode == "service"
	leg("mapmaker_tutor_opens", mm_tutor)
	if mm_tutor:
		await press_button_by_text(get_tree().current_scene, "Leave")
		await settle()
	await enter_door("int_ms_rest")
	await talk_to("Rest Keeper Ines-Maria")
	await rest("Rest until morning")
	await settle()
	await exit_interior()
	await goto_area("mesa_top", Vector2i(38, 15))
	await talk_to("Dawn Phoenix", "Watch it rise")
	leg("phoenix_dawn_kept_up", bool(GS.flag("phoenix_kept_up", false)) and not bool(GS.flag("phoenix_orb_thrown", false)))
	await goto_area("mesa_settlement", Vector2i(1, 15))

	# ---- Alba (Vesper) ----
	await goto_area("vesper_flats", Vector2i(1, 15))
	await talk_to("Traveller") # gang 3: the scouts who watched the hotel
	leg("gang3_scaffold_done", bool(GS.flag("gang3_done", false)))
	await talk_to("Sadie Larkin") # rival 3, unlocked by the gang-3 beat
	leg("rival3_done", bool(GS.flag("rival3_done", false)))
	await enter_door("int_vesper_hotel")
	await heal_at("Alba Reyes (hotel desk)")
	await exit_interior()
	await boss_leg("boss6_alba_vesper", "Alba Reyes", "vesper")

	# ---- Bea (Windmill) ----
	await enter_door("int_vesper_hotel")
	await heal_at("Alba Reyes (hotel desk)")
	await exit_interior()
	await goto_area("storm_plains", Vector2i(1, 15))
	await boss_leg("boss7_bea_windmill", "Beatrice 'Bea' Hollander", "windmill")

	# ---- Frankie (Rodeo); gang 4 fires on the rail line ----
	await goto_area("rail_line", Vector2i(1, 15))
	# The train chain is three fights with no rest between; a player
	# tops up at Fair Junction first (the isolated test passed at
	# full HP, the run-through party did not).
	await goto_area("railroad_town", Vector2i(1, 15))
	await enter_door("int_rt_rest")
	await heal_at("Rest Keeper Bea-Lou")
	await exit_interior()
	await goto_area("rail_line", Vector2i(38, 15))
	await talk_to("Dutch Doyle") # gang 4: the stopped train chain
	leg("gang4_train_done", bool(GS.flag("gang4_done", false)))
	await goto_area("railroad_town", Vector2i(1, 15))
	await enter_door("int_rt_rest")
	await heal_at("Rest Keeper Bea-Lou")
	await exit_interior()
	await enter_door("int_rt_depot")
	await talk_to("Depot Agent") # mark Fair Junction for later rides
	if scene_kind() == "world" and world().mode == "service":
		await close_panel()
	await exit_interior()
	await goto_area("county_fair", Vector2i(38, 22))
	await boss_leg("boss8_frankie_rodeo", "Frankie Delacroix", "rodeo")
	leg("eight_badges", GS.badges.size() == 8, "badges=%d" % GS.badges.size())
	await goto_area("railroad_town", Vector2i(1, 15))

	# ---- gang 5: the hotel, exactly once (item 2b) ----
	await goto_area("rail_line", Vector2i(38, 15))
	await goto_area("storm_plains", Vector2i(38, 15))
	await goto_area("vesper_flats", Vector2i(38, 15))
	await enter_door("int_vesper_hotel")
	await talk_to("Alba Reyes (hotel desk)") # heal desk: the gang story fires instead of rest
	leg("gang5_hotel_done", bool(GS.flag("gang5_done", false)))
	await talk_to("Alba Reyes (hotel desk)") # second heal: just the rest menu now
	var rest_again: bool = scene_kind() == "world" and world().mode == "menu"
	leg("gang5_heal_does_not_rearm", rest_again and not services_dialogue_open())
	if rest_again:
		await rest("Rest until morning")
		await settle()
	await exit_interior()

	# ---- gang 6: Silas in the Deep Dark (item 7) ----
	await goto_area("mesa_settlement", Vector2i(38, 15))
	await goto_area("mesa_climb", Vector2i(19, 28))
	await goto_area("mining_town", Vector2i(19, 28))
	await enter_door("int_mt_rest")
	await heal_at("Rest Keeper Ada")
	await exit_interior()
	await enter_door("echo_cave_upper")
	await goto_area("echo_cave_deep", Vector2i(17, 1))
	await talk_to("Silas Marlowe") # the cave trigger is a talk (item 7)
	leg("gang6_silas_done", bool(GS.flag("gang_resolved", false)) and bool(GS.flag("gang6_done", false)),
		"resolved=%s" % str(bool(GS.flag("gang_resolved", false))))
	await goto_area("echo_cave_upper", Vector2i(17, 22))
	await exit_interior() # cave mouth exit, back to Echo Gulch

	# ---- High Noon: order enforced, elites, Eli (item 6) ----
	await goto_area("canyon_walls", Vector2i(19, 28))
	await goto_area("river_landing", Vector2i(19, 28))
	await enter_door("int_rl_depot")
	await talk_to("Depot Agent")
	leg("railroad_ride_to_fair_junction", await ride_to("Fair Junction", "railroad_town"))
	await goto_area("high_noon", Vector2i(19, 1))
	await enter_door("int_hn_camp")
	await heal_at("Camp Keeper")
	await exit_interior()
	await talk_to("Sadie Larkin")
	leg("rival5_done", bool(GS.flag("rival5_done", false)))
	await enter_door("int_hn_camp")
	await heal_at("Camp Keeper")
	await exit_interior()
	await talk_to("Odessa Vale") # refuses: Gideon first
	leg("elite_order_enforced", not bool(GS.flag("elite_odessa_done", false)) and scene_kind() == "world")
	await boss_leg("elite1_gideon", "Gideon Marsh", "")
	leg("elite1_flag", bool(GS.flag("elite_gideon_done", false)))
	await enter_door("int_hn_camp")
	await heal_at("Camp Keeper")
	await exit_interior()
	await boss_leg("elite2_odessa", "Odessa Vale", "")
	leg("elite2_flag", bool(GS.flag("elite_odessa_done", false)))
	await enter_door("int_hn_camp")
	await heal_at("Camp Keeper")
	await exit_interior()
	await boss_leg("elite3_aurelio", "Captain Aurelio Paz", "")
	leg("elite3_flag", bool(GS.flag("elite_aurelio_done", false)))
	await enter_door("int_hn_camp")
	await heal_at("Camp Keeper")
	await exit_interior()
	await boss_leg("elite4_hattie", "Hattie Lindqvist", "")
	leg("elite4_flag", bool(GS.flag("elite_hattie_done", false)))
	await enter_door("int_hn_camp")
	await heal_at("Camp Keeper")
	await exit_interior()
	await talk_to("Eli Ward, Champion")
	leg("champion_beaten", bool(GS.flag("champion_done", false)))
	leg("litter_first_granted_second_waits", owns("puddlehound") and not owns("bramblekit"),
		"puddle=%s bramble=%s" % [str(owns("puddlehound")), str(owns("bramblekit"))])

	# ---- Phoenix joins (item 8) ----
	await goto_area("railroad_town", Vector2i(19, 28))
	await enter_door("int_rt_depot")
	await talk_to("Depot Agent")
	leg("railroad_ride_to_merritt", await ride_to("Merritt Landing", "river_landing"))
	await goto_area("canyon_walls", Vector2i(19, 1))
	await goto_area("mining_town", Vector2i(19, 1))
	await goto_area("mesa_climb", Vector2i(19, 1))
	await goto_area("mesa_settlement", Vector2i(19, 1))
	await enter_door("int_ms_rest")
	await talk_to("Rest Keeper Ines-Maria")
	await rest("Rest until morning")
	await settle()
	await exit_interior()
	await goto_area("mesa_top", Vector2i(38, 15))
	await talk_to("Dawn Phoenix")
	leg("phoenix_joined", bool(GS.flag("phoenix_joined", false)) and owns("dawnphoenix"))

	# ---- the Crossing + kind waking (Phoenix IN the party) ----
	if not _party_has("dawnphoenix"):
		await goto_area("mesa_settlement", Vector2i(1, 15))
		await goto_area("vesper_flats", Vector2i(1, 15))
		await goto_area("storm_plains", Vector2i(1, 15))
		await goto_area("rail_line", Vector2i(1, 15))
		await goto_area("railroad_town", Vector2i(1, 15))
		await enter_door("int_rt_depot")
		await talk_to("Depot Agent")
		leg("railroad_ride_home", await ride_to("Home Valley", "int_hv_depot") or (scene_kind() == "world" and world().current_area == "home_valley"))
		if scene_kind() == "world" and world().current_area == "int_hv_depot":
			await exit_interior()
		await talk_to("Amos Callahan") # ranch gate: travel action
	await tick(10)
	if scene_kind() == "world" and world().current_area == "critter_ranch":
		await talk_to("Amos Callahan") # the ranch counter
		if scene_kind() == "world" and world().mode == "service":
			# The pens are one menu: "Leave X at the ranch" /
			# "Take X back out". The posse is full, so board the
			# level-5 starter first, then take the Phoenix out.
			await press_button_by_text(get_tree().current_scene, "Leave Embercalf")
			await settle()
			await press_button_by_text(get_tree().current_scene, "Take Dawn Phoenix")
			await settle()
			await press_button_by_text(get_tree().current_scene, "Back to the road")
			await settle()
	leg("phoenix_moved_to_party", _party_has("dawnphoenix"))
	await goto_area("home_valley", Vector2i(14, 20))
	await talk_to("Depot Agent")
	leg("railroad_ride_to_fair_again", await ride_to("Fair Junction", "railroad_town"))
	await goto_area("high_noon", Vector2i(19, 1))
	await goto_area("living_mountain", Vector2i(19, 1))
	await talk_to("The Crossing")
	leg("crossing_done", bool(GS.flag("crossing_done", false)))
	await talk_to("The Far Side")
	leg("mountain_kind_waking", bool(GS.flag("mountain_awake_kindly", false)))

	# ---- the River guest: burn every orb in the Deep Dark ----
	await goto_area("high_noon", Vector2i(19, 28))
	await goto_area("railroad_town", Vector2i(19, 28))
	await goto_area("rail_line", Vector2i(38, 15))
	await goto_area("storm_plains", Vector2i(38, 15))
	await goto_area("vesper_flats", Vector2i(38, 15))
	await goto_area("mesa_settlement", Vector2i(38, 15))
	await goto_area("mesa_climb", Vector2i(19, 28))
	await goto_area("mining_town", Vector2i(19, 28))
	await enter_door("echo_cave_upper")
	await goto_area("echo_cave_deep", Vector2i(17, 1))
	await walk_to(Vector2i(26, 17), 60 * 60) # inside a cave zone chamber
	var burn_guard := 0
	while GS.orbs > 0 and burn_guard < 60:
		burn_guard += 1
		await hold("move_right", 9)
		await hold("move_left", 9)
		if scene_kind() == "battle":
			await drive_battle("snare_burn")
		await settle()
	leg("orbs_burned_to_zero", GS.orbs == 0, "orbs=%d after %d wander cycles" % [GS.orbs, burn_guard])
	await talk_to("The Underground River")
	leg("river_guest_joined", bool(GS.flag("river_guest_joined", false)) and _party_has("undergroundriver"))
	await goto_area("echo_cave_upper", Vector2i(17, 22))
	await exit_interior()

	# ---- the Eclipse Coyote (item 9) ----
	await goto_area("mesa_climb", Vector2i(19, 1))
	await goto_area("mesa_settlement", Vector2i(19, 1))
	await goto_area("vesper_flats", Vector2i(1, 15))
	await enter_door("int_vesper_hotel")
	var cycles := 0
	while int(GS.day) % 7 != 6 and cycles < 16:
		cycles += 1
		if scene_kind() == "world" and world().current_area != "int_vesper_hotel":
			await enter_door("int_vesper_hotel")
		await talk_to("Alba Reyes (hotel desk)")
		await rest("Rest until morning")
		await settle()
		if int(GS.day) % 7 == 6: break
		if scene_kind() == "world" and world().current_area != "int_vesper_hotel":
			await enter_door("int_vesper_hotel")
		await talk_to("Alba Reyes (hotel desk)")
		await rest("Rest until evening")
		await settle()
		if scene_kind() == "world" and world().current_area != "int_vesper_hotel":
			await enter_door("int_vesper_hotel")
		await talk_to("Alba Reyes (hotel desk)")
		await rest("Rest until morning")
		await settle()
	leg("coyote_seventh_day_reached", int(GS.day) % 7 == 6, "day=%d cycles=%d" % [int(GS.day), cycles])
	if GS.time_min < 1080:
		await talk_to("Alba Reyes (hotel desk)")
		await rest("Rest until evening")
		await settle()
	await exit_interior()
	await wait_until_time(1140, 60 * 900)
	await talk_to("The Dry Spring")
	leg("coyote_night_guest", bool(GS.flag("coyote_night_active", false)) and _party_has("eclipsecoyote"),
		"day=%d time=%d" % [int(GS.day), int(GS.time_min)])

	# ---- save-then-title (item 22) and done ----
	await tap("game_menu")
	await tick(8)
	if scene_kind() == "world" and world().mode == "menu":
		await press_button_by_text(world(), "TITLE")
	await tick(20)
	leg("title_after_save", scene_kind() == "title" and FileAccess.file_exists("user://save.json"))
	finish()
