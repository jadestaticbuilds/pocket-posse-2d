extends Node
# QA: spawn displacement measurement (see qa_spawnmeasure_boot.gd).
# From the TRUE New Game spawn, hold each direction ~0.5s (30 physics
# frames) via Input.action_press and record the actual position
# delta. The player is returned to the spawn point between
# directions (measurement harness only — each direction is measured
# from the same true spawn). Also records a 2s Down hold to show the
# full run to the south border fence.

var log: Array[String] = []

func note(s: String) -> void:
	log.append(s)
	print(s)
	var f := FileAccess.open("res://qa/spawn_measure_log.txt", FileAccess.WRITE)
	for l in log: f.store_line(l)
	f.close()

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

func _ready() -> void:
	await get_tree().process_frame
	# title -> New Game (focused by default) -> world
	var spent := 0
	while scene_kind() != "title" and spent < 900:
		await tick(1); spent += 1
	await tick(10)
	await tap("ui_accept")
	spent = 0
	while scene_kind() != "world" and spent < 900:
		await tick(1); spent += 1
	await tick(10)
	var w = get_tree().current_scene
	var spawn: Vector2 = w.player.position
	note("SPAWN_MEASURE spawn=(%.1f, %.1f) area=%s mode=%s" % [spawn.x, spawn.y, w.current_area, w.mode])
	# The starter gate blocks leaving town NORTH only; it does not
	# affect these measurements (up is blocked by the station wall
	# first). Directions are measured in the shipped order below.
	for pair in [["down", "move_down"], ["up", "move_up"], ["right", "move_right"], ["left", "move_left"]]:
		w.player.position = spawn
		w.last_tile = w.tile_at(spawn)
		await tick(2)
		var start: Vector2 = w.player.position
		Input.action_press(pair[1])
		await tick(30) # ~0.5s at 60 physics fps
		Input.action_release(pair[1])
		await tick(2)
		var d: Vector2 = w.player.position - start
		note("HOLD %s 0.5s: delta=(%.1f, %.1f) |delta|=%.1f end=(%.1f, %.1f)" % [pair[0], d.x, d.y, d.length(), w.player.position.x, w.player.position.y])
	# One long Down hold: the full run to the south border fence.
	w.player.position = spawn
	w.last_tile = w.tile_at(spawn)
	await tick(2)
	var start2: Vector2 = w.player.position
	Input.action_press("move_down")
	await tick(120) # ~2s
	Input.action_release("move_down")
	await tick(2)
	var d2: Vector2 = w.player.position - start2
	note("HOLD down 2.0s: delta=(%.1f, %.1f) end=(%.1f, %.1f) end_tile=%s" % [d2.x, d2.y, w.player.position.x, w.player.position.y, w.tile_at(w.player.position)])
	note("SPAWN_MEASURE_DONE")
	get_tree().quit()
