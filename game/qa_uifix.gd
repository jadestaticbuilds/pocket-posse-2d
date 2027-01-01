extends Node
## QA screenshot harness (Xvfb) — UI FIX verification (Jan 1, 2027).
## Boots the real world/title scenes and opens the real panels the
## real way (open_rest_menu / open_menu / Services.show_dialogue /
## title._on_new_game_pressed), then screenshots at 1280x720.
##   godot --path . res://game/qa_uifix.tscn -- --uifix <shot> <tag>
##   shots: rest | menu | choice | confirm     tag: before | after
## Saves res://qa/uifix_<shot>_<tag>.png

var shot := "rest"
var tag := "before"
const TILE := 48

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--uifix")
	if i >= 0 and i + 2 < args.size():
		shot = args[i + 1]
		tag = args[i + 2]
	GS.qa_mode = true
	if shot == "confirm":
		_boot_title()
	else:
		_boot_world()

func _snap() -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://qa")
	var img := get_viewport().get_texture().get_image()
	var path := "res://qa/uifix_%s_%s.png" % [shot, tag]
	img.save_png(path)
	print("UIFIX saved ", path)
	get_tree().quit()

func _boot_world() -> void:
	GS.area = "town"
	GS.time_min = 701 # 11:41 — the clock in George's screenshot
	GS.player_pos = Vector2(31 * TILE + 24, 40 * TILE) # in front of the Rest House
	GS.player_facing = "up"
	var w = load("res://game/world.tscn").instantiate()
	add_child(w)
	await get_tree().create_timer(1.0).timeout
	# Stand where George stood: street in front of the Rest House,
	# camera centred on the player (right side of town).
	w.player.position = Vector2(31 * TILE + 24, 40 * TILE)
	if shot == "choice":
		# Far west edge of town, by Amos Callahan's tile (2,33):
		# the camera clamps at the map's left edge.
		w.player.position = Vector2(3 * TILE + 24, 34 * TILE)
	w.camera.position = w.player.position
	w.camera.reset_smoothing()
	await get_tree().create_timer(0.4).timeout
	match shot:
		"rest":
			w.open_rest_menu()
		"menu":
			w.open_menu()
		"choice":
			Services.show_dialogue(GS, "Amos Callahan",
				[], # no lines: the choice buttons appear immediately
				[{"text": "Walk over to the ranch", "id": "harness_a"},
				 {"text": "Just passing through", "id": "harness_b"}],
				Callable())
	await get_tree().create_timer(0.8).timeout
	_snap()

func _boot_title() -> void:
	# A real save on disk, so New Game takes the confirm path.
	GS.party.clear()
	GS.party.append(GS.new_member("embercalf", 5))
	GS.starter_choice = "embercalf"
	GS.save_game()
	var t = load("res://game/title.tscn").instantiate()
	add_child(t)
	await get_tree().create_timer(1.0).timeout
	t._on_new_game_pressed()
	await get_tree().create_timer(0.8).timeout
	_snap()
