extends Node2D
## QA screenshot harness (Xvfb): 
##   godot --path . res://game/qa_shot2.tscn -- area:<id> <px> <py> <time_min> <name>
##   godot --path . res://game/qa_shot2.tscn -- battle:<trainer_id> <name>
## Saves res://qa/fullgame/shots/<name>.png

func _ready() -> void:
	GS.qa_mode = true
	GS.starter_choice = "embercalf"
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		get_tree().quit(); return
	var mode := String(args[0])
	DirAccess.make_dir_recursive_absolute("res://qa/fullgame/shots")
	if mode.begins_with("battle:"):
		var tid := mode.substr(7)
		var name := String(args[1]) if args.size() > 1 else "battle_" + tid
		GS.party.clear()
		GS.party.append(GS.new_member("emberbull", 64))
		GS.party.append(GS.new_member("floodhound", 64))
		var t := Trainers.get_trainer(tid)
		GS.battle_kind = "boss"
		GS.battle_trainer = t.duplicate(true)
		var first: Dictionary = t["team"][0]
		GS.battle_enemy = GS.new_member(first["species"], int(first["level"]))
		GS.pending_battle_return = true
		var scene: PackedScene = load("res://game/battle.tscn")
		add_child(scene.instantiate())
		await get_tree().create_timer(1.6).timeout
		await shot(name)
		get_tree().quit()
		return
	# area mode
	var area_id := mode.substr(5)
	GS.area = area_id
	if args.size() > 2:
		GS.player_pos = Vector2(float(args[1]), float(args[2]))
	if args.size() > 3:
		GS.time_min = int(args[3])
	var sname := String(args[4]) if args.size() > 4 else "area_" + area_id
	var wscene: PackedScene = load("res://game/qa_spawnworld.tscn")
	add_child(wscene.instantiate())
	await get_tree().create_timer(1.4).timeout
	await shot(sname)
	get_tree().quit()

func shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://qa/fullgame/shots/%s.png" % name)
	print("QA2_SHOT ", name)
