extends Node2D
## QA: spawn/respawn/arrival walk-test. For EVERY spawn point, place
## the player at the EXACT coordinates in the real world scene and
## drive all 4 directions for 30 physics frames (~0.5s) each.
## PASS: displaces in every direction, or blocked in at most 1
## direction. FAIL: blocked in >=2 directions (walled in).
## Log: res://qa/fullgame/spawn_walk_log.txt

const TILE := 48
const WorldScene: PackedScene = preload("res://game/qa_spawnworld.tscn")
const AreaData = preload("res://game/areas.gd")
const EncData = preload("res://game/encounters.gd")

var lines: Array[String] = []
var failures := 0
var points_tested := 0

func feet(t: Vector2i) -> Vector2:
	return Vector2(t.x * TILE + 24, t.y * TILE + 40)

func collect_points() -> Array:
	var raw: Array = []
	raw.append({"label": "new_game_spawn", "area": "home_valley", "pos": Vector2(984, 1968)})
	raw.append({"label": "faint_respawn_home_valley_rest_house", "area": "home_valley", "pos": Vector2(30 * 48 + 24, 33 * 48 + 40)})
	var specs: Dictionary = AreaData.all()
	for id in specs:
		var sp: Vector2i = specs[id].get("spawn", Vector2i(20, 26))
		raw.append({"label": "area_spawn", "area": id, "pos": feet(sp)})
	for id in specs:
		for trig in specs[id].get("triggers", []):
			raw.append({"label": "arrival_from_" + id, "area": String(trig["to"]), "pos": feet(trig["spawn"])})
	for st in EncData.STATIONS:
		raw.append({"label": "rail_arrival_" + String(st["id"]), "area": String(st["area"]), "pos": feet(st["pos"])})
	# dedupe by area+pos, merging labels
	var seen := {}
	var out: Array = []
	for p in raw:
		var key := "%s|%d|%d" % [p["area"], int(p["pos"].x), int(p["pos"].y)]
		if seen.has(key):
			var e: Dictionary = out[int(seen[key])]
			if not String(e["label"]).contains(p["label"]): e["label"] = String(e["label"]) + "+" + String(p["label"])
		else:
			seen[key] = out.size()
			out.append(p.duplicate())
	return out

func _ready() -> void:
	GS.qa_mode = true
	GS.starter_choice = "embercalf" # lift the town gate; party stays empty (no encounters)
	GS.party.clear()
	var pts := collect_points()
	lines.append("SPAWN_WALK points=%d" % pts.size())
	for p in pts:
		await test_point(p)
	lines.append("SPAWN_WALK %s points=%d failures=%d" % ["ALL_PASS" if failures == 0 else "FAILURES_PRESENT", points_tested, failures])
	DirAccess.make_dir_recursive_absolute("res://qa/fullgame")
	var f := FileAccess.open("res://qa/fullgame/spawn_walk_log.txt", FileAccess.WRITE)
	for l in lines: f.store_line(l)
	f.close()
	print("SPAWN_WALK_DONE failures=%d points=%d" % [failures, points_tested])
	get_tree().quit()

func test_point(p: Dictionary) -> void:
	points_tested += 1
	GS.area = String(p["area"])
	GS.player_pos = p["pos"]
	var w = WorldScene.instantiate()
	add_child(w)
	await get_tree().process_frame
	await get_tree().process_frame
	w.test_mode = true
	var spawn: Vector2 = w.player.position
	var dirs := {"right": Vector2.RIGHT, "left": Vector2.LEFT, "down": Vector2.DOWN, "up": Vector2.UP}
	var blocked: Array[String] = []
	var detail: Array[String] = []
	for n in dirs:
		w.player.position = spawn
		w.last_tile = w.tile_at(spawn)
		await get_tree().physics_frame
		var start: Vector2 = w.player.position
		w.test_drive = dirs[n]
		for i in 30: await get_tree().physics_frame
		w.test_drive = Vector2.ZERO
		var disp: Vector2 = w.player.position - start
		var dir: Vector2 = dirs[n]
		var along := disp.dot(dir)
		detail.append("%s=%.1f" % [n, along])
		if along < 20.0:
			var adj := false
			for d in [16.0, 32.0, 48.0, 64.0]:
				if w.is_solid_at(spawn + dir * d): adj = true
			blocked.append("%s(adj_solid=%s)" % [n, str(adj)])
	var ok := blocked.size() <= 1
	if not ok: failures += 1
	lines.append("%s %s @%s (%.0f,%.0f) [%s] blocked=%s" % ["PASS" if ok else "FAIL", p["label"], p["area"], spawn.x, spawn.y, " ".join(detail), "none" if blocked.is_empty() else ",".join(blocked)])
	print(lines[-1])
	remove_child(w)
	w.queue_free()
	await get_tree().process_frame
