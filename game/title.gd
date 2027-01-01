extends Node2D
## Pocket Posse — title screen. Boots here.

var confirm_panel: PanelContainer
var status_label: Label
var new_game_btn: Button

func _ready() -> void:
	_add_inputs()
	_build()
	var args := OS.get_cmdline_user_args()
	if "--qa-playthrough" in args:
		GS.qa_playthrough = true
		GS.delete_save()
		run_qa_title()
	elif "--dir-test" in args or "--spawn-test" in args:
		start_new_game()
	elif "--qa-shot" in args:
		var idx := args.find("--qa-shot")
		var shot := "title"
		if idx + 1 < args.size(): shot = args[idx + 1]
		if shot == "title":
			await get_tree().create_timer(0.8).timeout
			DirAccess.make_dir_recursive_absolute("res://qa/stage1")
			var img := get_viewport().get_texture().get_image()
			img.save_png("res://qa/stage1/title.png")
			print("QA_SHOT title")
			get_tree().quit()
		else:
			start_new_game() # world handles its own qa-shot

func _add_inputs() -> void:
	for pair in [["move_left",[KEY_A,KEY_LEFT]],["move_right",[KEY_D,KEY_RIGHT]],["move_up",[KEY_W,KEY_UP]],["move_down",[KEY_S,KEY_DOWN]],["interact",[KEY_Z,KEY_E,KEY_SPACE,KEY_ENTER]],["game_menu",[KEY_ESCAPE,KEY_X,KEY_M]]]:
		if not InputMap.has_action(pair[0]): InputMap.add_action(pair[0])
		for c in pair[1]:
			var ev := InputEventKey.new(); ev.physical_keycode = c
			InputMap.action_add_event(pair[0], ev)

func _build() -> void:
	var bg := Polygon2D.new()
	bg.polygon = PackedVector2Array([Vector2(0,0),Vector2(1280,0),Vector2(1280,720),Vector2(0,720)])
	bg.color = Color(0.16,0.10,0.06)
	add_child(bg)
	# horizon band
	var hz := Polygon2D.new()
	hz.polygon = PackedVector2Array([Vector2(0,470),Vector2(1280,470),Vector2(1280,720),Vector2(0,720)])
	hz.color = Color(0.55,0.38,0.2)
	add_child(hz)
	# three starter sprites standing on the horizon
	var xs := [300, 640, 980]
	var sps := ["embercalf","puddlehound","bramblekit"]
	for i in 3:
		var s := GS.make_baked_sprite(sps[i], 240.0)
		s.position = Vector2(xs[i], 500)
		s.play("down_idle")
		add_child(s)
	var layer := CanvasLayer.new(); add_child(layer)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER_TOP)
	vb.offset_left=-300; vb.offset_right=300; vb.offset_top=60; vb.offset_bottom=400
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	layer.add_child(vb)
	var t := Label.new(); t.text = "POCKET POSSE"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size",72)
	t.add_theme_color_override("font_color", Color(0.98,0.85,0.55))
	t.add_theme_color_override("font_shadow_color", Color(0.1,0.05,0.02))
	t.add_theme_constant_override("shadow_offset_x",3); t.add_theme_constant_override("shadow_offset_y",3)
	vb.add_child(t)
	var sub := Label.new(); sub.text = "The Whole Valley"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size",26)
	sub.add_theme_color_override("font_color", Color(0.95,0.9,0.8))
	vb.add_child(sub)
	var spacer := Control.new(); spacer.custom_minimum_size = Vector2(1,240); vb.add_child(spacer)
	var nb := Button.new(); nb.text = "New Game"; UIKit.style_button(nb); nb.add_theme_font_size_override("font_size",26)
	nb.pressed.connect(_on_new_game_pressed); vb.add_child(nb)
	new_game_btn = nb
	nb.call_deferred("grab_focus") # keyboard-only play: arrows + Z/Enter
	if GS.has_save:
		var cb := Button.new(); cb.text = "Continue"; UIKit.style_button(cb); cb.add_theme_font_size_override("font_size",26)
		cb.pressed.connect(start_continue); vb.add_child(cb)
	status_label = Label.new(); status_label.text = ""
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size",18)
	status_label.add_theme_color_override("font_color", Color(0.95,0.6,0.45))
	vb.add_child(status_label)
	var hint := Label.new(); hint.text = "WASD / arrows to walk - Z to talk - X for menu"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(0.9,0.85,0.75))
	vb.add_child(hint)
	_build_confirm(layer)

func _build_confirm(layer: CanvasLayer) -> void:
	# New Game with an existing save asks first — one focused press used
	# to erase the only save with no confirmation (review item 3).
	confirm_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98,0.94,0.85,0.98); sb.border_color = Color(0.35,0.22,0.1)
	sb.set_border_width_all(3); sb.set_corner_radius_all(6)
	sb.content_margin_left = 18; sb.content_margin_right = 18; sb.content_margin_top = 14; sb.content_margin_bottom = 14
	confirm_panel.add_theme_stylebox_override("panel", sb)
	confirm_panel.set_anchors_preset(Control.PRESET_CENTER)
	confirm_panel.offset_left = -300; confirm_panel.offset_right = 300
	confirm_panel.offset_top = -110; confirm_panel.offset_bottom = 110
	var vb := VBoxContainer.new(); confirm_panel.add_child(vb)
	var q := Label.new()
	q.text = "A saved journey is in the field book.\nStart a new game and erase it?"
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_theme_font_size_override("font_size",22)
	q.add_theme_color_override("font_color", Color(0.2,0.12,0.05))
	vb.add_child(q)
	var erase := Button.new(); erase.text = "Erase it and start new"
	UIKit.style_button(erase)
	erase.add_theme_font_size_override("font_size",22)
	erase.pressed.connect(start_new_game); vb.add_child(erase)
	var cancel := Button.new(); cancel.text = "Keep my save (Cancel)"
	UIKit.style_button(cancel)
	cancel.add_theme_font_size_override("font_size",22)
	cancel.pressed.connect(_cancel_new_game); vb.add_child(cancel)
	confirm_panel.visible = false
	layer.add_child(confirm_panel)
	confirm_panel.set_meta("cancel_btn", cancel)

func _on_new_game_pressed() -> void:
	if GS.has_save and FileAccess.file_exists("user://save.json"):
		confirm_panel.visible = true
		UIKit.clamp_panel(confirm_panel)
		# Focus starts on Cancel: the destructive choice is never
		# the default. Grab IMMEDIATELY, not deferred: with the
		# deferred grab there was a window where the panel was on
		# screen while New Game still held focus, so a confirm
		# press could act on a button that was not the one the
		# panel presented as selected (Jan 1, 2027 UI fix — what
		# looks selected must BE selected).
		(confirm_panel.get_meta("cancel_btn") as Button).grab_focus()
	else:
		start_new_game()

func _cancel_new_game() -> void:
	confirm_panel.visible = false
	if new_game_btn: new_game_btn.grab_focus()

func start_new_game() -> void:
	GS.party.clear(); GS.orbs = 0; GS.starter_choice = ""; GS.ranch_count = 0
	# Full-game fields (coordinator integration fix): a New Game must not
	# inherit money/badges/flags/box/clock from a previous run.
	GS.money = 0; GS.badges.clear(); GS.flags.clear(); GS.box.clear()
	GS.time_min = 600; GS.day = 0; GS.tapped_tiles.clear(); GS.battle_context = ""
	GS.weather = ""; GS.items = {"tonic": 0, "saguaro_bloom": 0}
	GS.battle_kind = "wild"; GS.battle_trainer = {}; GS.pending_story = ""
	# Spawn one tile south of the old spot: (20,40) put the feet exactly on
	# the Field Station's south wall edge, where the old collision probe
	# trapped the player permanently. Row 41 is open ground. See NOTES.md.
	GS.area = "town"; GS.player_pos = Vector2(20*48+24, 41*48)
	GS.player_facing = "up"
	GS.delete_save()
	if GS.qa_playthrough: GS.qa_stage = 1
	get_tree().change_scene_to_file("res://game/world.tscn")

func start_continue() -> void:
	if GS.load_game():
		if GS.last_load_error != "" and status_label:
			# Backup was restored: say so, briefly, before walking on.
			print("CONTINUE_NOTE ", GS.last_load_error)
		get_tree().change_scene_to_file("res://game/world.tscn")
	elif status_label:
		# Never a silent dead button (review item 30).
		status_label.text = GS.last_load_error if GS.last_load_error != "" else "The save file could not be read."

func run_qa_title() -> void:
	await get_tree().create_timer(0.8).timeout
	DirAccess.make_dir_recursive_absolute("res://qa/stage1")
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://qa/stage1/title.png")
	print("QA_SHOT title")
	GS.qa_log.append("TITLE ok")
	start_new_game()
