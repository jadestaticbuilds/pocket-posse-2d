extends Node2D
## Pocket Posse Stage 1 — overworld: Home Valley town + Route 1 (The Valley Grass).
## Tile-based (48px tiles), code-drawn frontier architecture: flat adobe roofs,
## timber porches, water tower, jade lantern. No imported building art.

const TILE := 48
const COLS := 40
const ROWS := 44
const TOWN_TOP := 22 # rows >= TOWN_TOP are town; above is Route 1
const SPEED := 215.0

var rng := RandomNumberGenerator.new()
var player: Node2D
var player_dir := "down"
var player_moving := false
var walk_phase := 0.0
var camera: Camera2D
var drawer: Node2D
var npcs: Array = [] # {node, name, tile:Vector2i, kind}
var solids: Array[Rect2] = [] # pixel rects
var grass_tiles: Array[Vector2i] = []
var last_tile := Vector2i(-1, -1)
var ui_layer: CanvasLayer
var dialogue_panel: PanelContainer
var dialogue_label: Label
var dialogue_name: Label
var dialogue_queue: Array = []
var dialogue_callback := ""
var menu_panel: PanelContainer
var party_panel: PanelContainer
var starter_panel: PanelContainer
var mode := "play" # play, dialogue, menu, party, starter
var test_drive := Vector2.ZERO
var test_mode := false
var gate_msg_cooldown := 0.0

# --- Full-game world system (W1) ---
var current_area := "home_valley"
var area_spec: Dictionary = {}
var cur_cols := COLS
var cur_rows := ROWS
var tint: CanvasModulate
var hud_label: Label
var lamp: PointLight2D
var pending_action: Dictionary = {}
var pending_tutor := "" # tutor to open after a dialogue closes (Sage/Alba)
var service_open := false
var storm_phase := "fair" # fair | warning | storm (Storm Plains cycle)
var storm_timer := 0.0
var step_counter := 0
const EncData = preload("res://game/encounters.gd")
const AreaData = preload("res://game/areas.gd")
const MapDataScr = preload("res://game/map_data.gd")
const MapViewScr = preload("res://game/map_view.gd")
var map_panel # MapView (untyped: called dynamically, like the QA drivers)
var map_close_btn: Button
const BOSS_BADGE := {"ross":"brand","tobe":"weir","ines":"warden","brandt":"headframe","sel":"terrace","alba":"vesper","bea":"windmill","frankie":"rodeo"}

# buildings: name, tile rect, wall color, roof color, door tile, label
var buildings := [
	{"name":"Ma's Ranch House","rect":Rect2i(3,34,6,5),"wall":Color(0.85,0.66,0.47),"kind":"adobe"},
	{"name":"Sage's Field Station","rect":Rect2i(14,35,8,5),"wall":Color(0.88,0.70,0.50),"kind":"station"},
	{"name":"Rest House","rect":Rect2i(28,34,6,5),"wall":Color(0.90,0.74,0.55),"kind":"rest"},
	{"name":"General Store","rect":Rect2i(24,26,6,5),"wall":Color(0.62,0.47,0.33),"kind":"store"},
	{"name":"Hartley House","rect":Rect2i(5,27,5,4),"wall":Color(0.82,0.62,0.44),"kind":"adobe"},
	{"name":"Brooks House","rect":Rect2i(31,27,5,4),"wall":Color(0.80,0.60,0.42),"kind":"adobe"},
]

func _ready() -> void:
	# The world RNG is GS's shared generator, seeded once per session.
	# The old code reseeded it to a fixed 987654 on EVERY scene entry,
	# replaying the same encounter sequence after every battle (item 5).
	rng = GS.rng
	add_to_group("world")
	_add_inputs()
	_determine_area()
	# Arriving anywhere that is not the Preserve ends a Preserve visit:
	# the two-catch count resets when the player LEAVES (item 17).
	Services.preserve_maybe_reset(GS)
	_build_solids()
	_build_world()
	_build_player()
	_build_npcs()
	_resolve_label_overlaps()
	_build_camera()
	_build_ui()
	_build_tint_and_hud()
	if GS.qa_mode:
		print(EncData.verify_all())
	if GS.faint_message:
		GS.faint_message = false
		show_dialogue("...", ["You came to at the Rest House. Nettie had your posse rested and fed before you even sat up."])
	var args := OS.get_cmdline_user_args()
	if "--dir-test" in args:
		test_mode = true
		run_dir_test(false)
	elif "--spawn-test" in args:
		test_mode = true
		run_dir_test(true)
	elif GS.qa_playthrough and GS.qa_stage == 3:
		qa_post_battle()
	elif GS.qa_playthrough and GS.qa_stage == 1:
		run_qa_world_beats()
	elif "--qa-shot" in args:
		var idx := args.find("--qa-shot")
		var shot := "town"
		if idx + 1 < args.size(): shot = args[idx + 1]
		run_qa_shot(shot)

func _add_inputs() -> void:
	_add("move_left",[KEY_A,KEY_LEFT]); _add("move_right",[KEY_D,KEY_RIGHT])
	_add("move_up",[KEY_W,KEY_UP]); _add("move_down",[KEY_S,KEY_DOWN])
	_add("interact",[KEY_Z,KEY_E,KEY_SPACE,KEY_ENTER])
	_add("game_menu",[KEY_ESCAPE,KEY_X,KEY_M])
	_add("map_open",[KEY_M])
func _add(a:StringName, codes:Array)->void:
	if not InputMap.has_action(a): InputMap.add_action(a)
	for c in codes:
		var ev:=InputEventKey.new(); ev.physical_keycode=c; InputMap.action_add_event(a,ev)

func tile_rect_px(r:Rect2i)->Rect2:
	return Rect2(r.position.x*TILE, r.position.y*TILE, r.size.x*TILE, r.size.y*TILE)

func _build_solids() -> void:
	if current_area != "home_valley":
		_build_solids_generic()
		return
	for b in buildings:
		solids.append(tile_rect_px(b["rect"]))
	# water tower legs block (beside Rest House)
	solids.append(Rect2(32*TILE, 30*TILE, 2*TILE, 3*TILE))
	# pond (Sage's Pond, town SE edge) — visual only, solid
	solids.append(Rect2(35*TILE, 39*TILE, 5*TILE, 5*TILE))
	# world border fences: route sides + town sides, with gate gap at cols 19-20
	for y in ROWS:
		solids.append(Rect2(0, y*TILE, TILE, TILE))
		solids.append(Rect2((COLS-1)*TILE, y*TILE, TILE, TILE))
	for x in COLS:
		solids.append(Rect2(x*TILE, 0, TILE, TILE))
		solids.append(Rect2(x*TILE, (ROWS-1)*TILE, TILE, TILE))
	# horizontal fence lines along route (corrals) with gaps
	for x in range(2, 14):
		solids.append(Rect2(x*TILE, 10*TILE, TILE, TILE))
	for x in range(26, 38):
		solids.append(Rect2(x*TILE, 16*TILE, TILE, TILE))
	# NPC solids added dynamically in _physics via npc tiles

func is_solid_at(px: Vector2) -> bool:
	for r in solids:
		if r.has_point(px): return true
	for n in npcs:
		var nt: Vector2 = n["node"].position
		if Rect2(nt.x-16, nt.y-30, 32, 32).has_point(px): return true
	return false

func tile_at(px: Vector2) -> Vector2i:
	return Vector2i(int(px.x/TILE), int(px.y/TILE))

func is_grass_tile(t: Vector2i) -> bool:
	return grass_tiles.has(t)

func _build_world() -> void:
	if current_area != "home_valley":
		_build_world_generic()
		return
	# tall grass patches on Route 1
	var patches := [Rect2i(4,4,8,5), Rect2i(16,3,9,5), Rect2i(28,5,8,6), Rect2i(6,13,7,5), Rect2i(24,12,6,4), Rect2i(15,17,10,4)]
	for p in patches:
		for y in range(p.position.y, p.position.y+p.size.y):
			for x in range(p.position.x, p.position.x+p.size.x):
				grass_tiles.append(Vector2i(x,y))
	drawer = WorldDrawer.new()
	drawer.world = self
	drawer.z_index = -10
	add_child(drawer)
	var ysort := Node2D.new()
	ysort.name = "YSort"
	ysort.y_sort_enabled = true
	add_child(ysort)
	# building + prop drawers under ysort
	for b in buildings:
		var bd := BuildingDrawer.new()
		bd.info = b
		bd.position = Vector2(b["rect"].position.x*TILE, b["rect"].position.y*TILE)
		ysort.add_child(bd)
		var lbl := _float_label(b["name"], 34)
		lbl.size = Vector2(380, 50)
		lbl.position = bd.position + Vector2(0, -56)
		add_child(lbl)
	# water tower drawer
	var wt := TowerDrawer.new()
	wt.position = Vector2(32*TILE, 30*TILE)
	ysort.add_child(wt)
	# signs
	_make_sign(Vector2(19.5*TILE, 21.2*TILE), "ROUTE 1 - VALLEY GRASS")
	_make_sign(Vector2(20*TILE, 33*TILE), "HOME VALLEY")

func _make_sign(pos:Vector2, text:String)->void:
	var l := _float_label(text, 30)
	# plate fits the text (long area signs must not clip), min 360 wide
	var tw := l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 36.0
	var w := maxf(360.0, tw)
	l.size = Vector2(w, 44)
	l.position = pos - Vector2(w * 0.5, 52)
	add_child(l)

# Floating world labels (building names, NPC names, signs). George's phone
# verdict (Dec 26, 2026, playing Stage 1 inside GameCast): the original
# 13-15px brown-on-sand labels were unreadable without screenshot-zooming.
# Treatment: ~2.3x type (NPC 30px, buildings 34px, signs 30px), cream text
# on a translucent dark-brown plate with rounded corners — reads against
# sandy ground, keeps the frontier palette. The game renders inside
# GameCast's screen (narrower than the phone), so sizes err large.
# See NOTES.md.
func _float_label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color(0.98, 0.93, 0.80))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.10, 0.05, 0.80)
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	l.add_theme_stylebox_override("normal", sb)
	l.set_meta("float_label", true)
	return l

# Label layout rule (George, Dec 26, 2026): floating labels are BIG and
# ALWAYS VISIBLE, but NEVER OVERLAP another label. After placement, each
# label whose plate intersects an already-placed plate is staggered to
# the nearest free spot near its anchor (down first, then up, then
# diagonals, then further down) — plates stack like signs on a post
# instead of covering each other, and every label stays within ~170px
# horizontally / ~450px vertically of the person or building it names.
# People and buildings are static, so placement-time resolution holds
# for the whole visit. Applies to every area (this runs in _ready for
# both the Stage 1 town and generic areas).
func _resolve_label_overlaps() -> void:
	var labels: Array[Label] = []
	for child in get_children():
		if child is Label and child.has_meta("float_label"):
			labels.append(child)
	# topmost anchors keep their spots; lower labels stagger around them
	labels.sort_custom(func(a: Label, b: Label) -> bool: return a.position.y < b.position.y)
	var steps: Array[Vector2] = [Vector2.ZERO]
	for dy in [56.0, -56.0, 112.0, -112.0, 168.0, 224.0, 280.0, 336.0, 392.0, 448.0]:
		steps.append(Vector2(0, dy))
		if absf(dy) <= 112.0:
			steps.append(Vector2(-170, dy))
			steps.append(Vector2(170, dy))
	# Extended search: the fixed step list above can run out in a crowd.
	# Keep staggering further (down, then up, then wider) until a free
	# spot is found — the old last-resort +448 was placed UNCHECKED and
	# could still overlap, and nothing clamped labels to the area
	# (review item 31).
	for k in range(9, 41):
		steps.append(Vector2(0, 56.0 * k))
		steps.append(Vector2(0, -56.0 * k))
		if k <= 16:
			steps.append(Vector2(-170.0 * (k - 7), 56.0 * k))
			steps.append(Vector2(170.0 * (k - 7), 56.0 * k))
	var placed: Array[Rect2] = []
	for l in labels:
		var base := l.position
		var chosen := base
		var found := false
		for off in steps:
			var r := Rect2(base + off, l.size).grow(3.0)
			var hit := false
			for p in placed:
				if r.intersects(p):
					hit = true
					break
			if not hit:
				chosen = base + off
				found = true
				break
		if not found: chosen = base + Vector2(0, 448)
		# Every label, the fallback included, is clamped into the area.
		chosen.x = clampf(chosen.x, 0.0, maxf(0.0, cur_cols * TILE - l.size.x))
		chosen.y = clampf(chosen.y, 0.0, maxf(0.0, cur_rows * TILE - l.size.y))
		l.position = chosen
		placed.append(Rect2(chosen, l.size).grow(3.0))

func _build_player() -> void:
	player = PersonDrawer.new()
	player.set_kind("player", player_dir, false, 0.0)
	player.position = GS.player_pos
	$YSort.add_child(player)

func _build_camera() -> void:
	camera = Camera2D.new()
	camera.zoom = Vector2(1.15, 1.15)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.limit_left = 0; camera.limit_top = 0
	camera.limit_right = cur_cols*TILE; camera.limit_bottom = cur_rows*TILE
	add_child(camera)
	camera.make_current()
	camera.position = player.position

func _build_npcs() -> void:
	if current_area != "home_valley":
		_build_npcs_generic()
		return
	var defs := [
		{"name":"Prof. Elena Sage","tile":Vector2i(18,34),"kind":"sage","shirt":Color(0.35,0.45,0.3)},
		{"name":"Ma Hartley","tile":Vector2i(6,33),"kind":"ma","shirt":Color(0.65,0.3,0.22)},
		{"name":"Nettie Brooks","tile":Vector2i(31,33),"kind":"nettie","shirt":Color(0.2,0.5,0.42)},
		{"name":"Storekeeper Felix","tile":Vector2i(27,31),"kind":"store","shirt":Color(0.45,0.35,0.2)},
		{"name":"Old Cobb","tile":Vector2i(12,30),"kind":"town1","shirt":Color(0.5,0.42,0.3)},
		{"name":"Sadie Larkin","tile":Vector2i(24,36),"kind":"town2","shirt":Color(0.55,0.25,0.35)},
	]
	for d in defs:
		var node := PersonDrawer.new()
		node.set_kind(d["kind"], "down", false, 0.0)
		node.shirt = d["shirt"]
		node.position = Vector2(d["tile"].x*TILE+24, d["tile"].y*TILE+40)
		$YSort.add_child(node)
		var lbl := _float_label(d["name"], 30)
		lbl.size = Vector2(280, 44)
		lbl.position = node.position + Vector2(-140, -112)
		add_child(lbl)
		npcs.append({"node":node,"name":d["name"],"kind":d["kind"],"tile":d["tile"]})
	# Full-game additions on the Stage 1 map: the Critter Ranch couple (west
	# edge, by Ma's) and a railroad stage-stop agent by the Route 1 sign.
	var extra := [
		{"name":"Amos Callahan","tile":Vector2i(2,33),"kind":"gen","shirt":Color(0.42,0.36,0.26),"def":{"name":"Amos Callahan","tile":Vector2i(2,33),"shirt":Color(0.42,0.36,0.26),"lines":["Amos Callahan, Critter Ranch, just west through the gap. Pond pen, shade pen, burrow field. Walk over with me."],"action":{"type":"ranch"}}},
		{"name":"Ruth Callahan","tile":Vector2i(2,35),"kind":"gen","shirt":Color(0.55,0.35,0.30),"def":{"name":"Ruth Callahan","tile":Vector2i(2,35),"shirt":Color(0.55,0.35,0.30),"lines":["Ruth Callahan. I keep the field book of every critter ever left at the ranch. Amos keeps the pens. Fifty-one years, and we finish each other's counts."],"action":{"type":"ranch"}}},
		{"name":"Depot Agent","tile":Vector2i(22,21),"kind":"gen","shirt":Color(0.35,0.32,0.45),"def":{"name":"Depot Agent","tile":Vector2i(22,21),"shirt":Color(0.35,0.32,0.45),"lines":["Stage stop for now, till the railroad builds west. The railroad office keeps the station list and the tickets."],"action":{"type":"railroad"}}},
		{"name":"Ranch Hand June","tile":Vector2i(17,12),"kind":"gen","shirt":Color(0.50,0.44,0.30),"def":{"name":"Ranch Hand June","tile":Vector2i(17,12),"shirt":Color(0.50,0.44,0.30),"lines":["June walks this grass every day and races anybody coming the other way."],"action":{"type":"trainer","id":"route1_hand"}}},
	]
	for d in extra:
		var node := PersonDrawer.new()
		node.set_kind("town1", "down", false, 0.0)
		node.shirt = d["shirt"]
		node.position = Vector2(d["tile"].x*TILE+24, d["tile"].y*TILE+40)
		$YSort.add_child(node)
		var lbl := _float_label(d["name"], 30)
		lbl.size = Vector2(280, 44)
		lbl.position = node.position + Vector2(-140, -112)
		add_child(lbl)
		npcs.append({"node":node,"name":d["name"],"kind":"gen","tile":d["tile"],"def":d["def"]})

# ---------------------------------------------------------------- UI
func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98,0.94,0.85,0.97)
	sb.border_color = Color(0.35,0.22,0.1)
	sb.set_border_width_all(3); sb.set_corner_radius_all(6)
	sb.content_margin_left=14; sb.content_margin_right=14; sb.content_margin_top=10; sb.content_margin_bottom=10
	p.add_theme_stylebox_override("panel", sb)
	return p

func _build_ui() -> void:
	ui_layer = CanvasLayer.new(); ui_layer.layer = 30; add_child(ui_layer)
	dialogue_panel = _panel()
	dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue_panel.offset_left=60; dialogue_panel.offset_right=-60; dialogue_panel.offset_top=-150; dialogue_panel.offset_bottom=-24
	var vb := VBoxContainer.new(); dialogue_panel.add_child(vb)
	dialogue_name = Label.new(); dialogue_name.add_theme_font_size_override("font_size",16)
	dialogue_name.add_theme_color_override("font_color", Color(0.45,0.2,0.05))
	vb.add_child(dialogue_name)
	dialogue_label = Label.new(); dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.add_theme_font_size_override("font_size",20)
	dialogue_label.add_theme_color_override("font_color", Color(0.15,0.1,0.05))
	vb.add_child(dialogue_label)
	var hint := Label.new(); hint.text = "Z / Enter: continue"
	hint.add_theme_font_size_override("font_size",13); vb.add_child(hint)
	dialogue_panel.visible = false
	ui_layer.add_child(dialogue_panel)
	menu_panel = _panel()
	menu_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	menu_panel.offset_left=-260; menu_panel.offset_right=-30; menu_panel.offset_top=-120; menu_panel.offset_bottom=120
	menu_panel.visible=false; ui_layer.add_child(menu_panel)
	party_panel = _panel()
	party_panel.set_anchors_preset(Control.PRESET_CENTER)
	party_panel.offset_left=-330; party_panel.offset_right=330; party_panel.offset_top=-260; party_panel.offset_bottom=260
	party_panel.visible=false; ui_layer.add_child(party_panel)
	starter_panel = _panel()
	starter_panel.set_anchors_preset(Control.PRESET_CENTER)
	starter_panel.offset_left=-430; starter_panel.offset_right=430; starter_panel.offset_top=-250; starter_panel.offset_bottom=250
	starter_panel.visible=false; ui_layer.add_child(starter_panel)
	# The MAP panel (Dec 27, 2026): full-screen schematic, drawn by
	# MapView from the real geography data. Its Close button exists
	# for pointer/touch players; keyboard players close with M/X/Esc.
	map_panel = MapViewScr.new()
	map_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_panel.visible = false
	ui_layer.add_child(map_panel)
	map_close_btn = Button.new()
	map_close_btn.text = "Close"
	map_close_btn.add_theme_font_size_override("font_size", 20)
	map_close_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	map_close_btn.offset_left = -150; map_close_btn.offset_right = -24
	map_close_btn.offset_top = -58; map_close_btn.offset_bottom = -18
	map_close_btn.pressed.connect(close_map)
	map_panel.add_child(map_close_btn)

func show_dialogue(who:String, lines:Array, callback:String="") -> void:
	get_viewport().gui_release_focus() # Z/Enter must advance dialogue, not a stale button
	mode = "dialogue"
	dialogue_queue = lines.duplicate()
	dialogue_callback = callback
	dialogue_name.text = who
	dialogue_panel.visible = true
	_next_dialogue_line()

func _next_dialogue_line() -> void:
	if dialogue_queue.is_empty():
		dialogue_panel.visible = false
		mode = "play"
		var cb := dialogue_callback; dialogue_callback = ""
		if cb != "": call(cb)
	else:
		dialogue_label.text = dialogue_queue.pop_front()

# ---------------------------------------------------------------- interaction
func facing_dir_vec() -> Vector2:
	match player_dir:
		"down": return Vector2(0, 1)
		"up": return Vector2(0, -1)
		"left": return Vector2(-1, 0)
		"right": return Vector2(1, 0)
	return Vector2.ZERO

# The point interaction actually reaches for: half a tile in front
# of the feet. facing_tile() used to step a FULL tile from
# position + (0,-8). The player position is the feet point, and
# collision stops the feet at the edge of whatever they walked
# into — inside the target's tile band for a 32px NPC rect, in the
# next tile for a building — so the extra step overshot one tile
# PAST the target whenever the player hugged it (the natural way
# to talk or open a door): Sage from the north read the station's
# tile, Sage from the east read the tile beyond her, a hugged door
# read the tile two rows up. try_interact then matched nothing
# and fell through to the placeholder line, and whether it worked
# at all depended on which pixel of the last step the feet
# stopped on. The Gate A QA driver masked it by standing a full
# tile back and reading the real facing_tile() to dance around
# the overshoot; a player can't see the facing tile. A point
# probe lands in the target's tile from every HUG approach, at
# every stop phase — but only from hug range: it cannot reach
# across the tile in between when the player stops a step early.
# That gap is what the far tier below is for; the two tiers
# together cover hug and one-tile-short, nearest first.
# (Cold-start gate: game/qa_coldstart.tscn.)
func facing_probe() -> Vector2:
	return player.position + facing_dir_vec() * 26.0

func facing_tile() -> Vector2i:
	return tile_at(facing_probe())

# Far tier: a full tile's reach plus a step. Consulted ONLY when
# the near probe matched nothing (see try_interact). The 26px
# near probe alone left a dead zone: a player who stops anywhere
# in the far half of the tile in front of a target — the natural
# result of a short key tap, or of an open-loop hold on a slow
# clock — pressed talk and got the placeholder line from every
# NPC and door (the Dec 27 live-check failure, reproduced by the
# cold-start gate's full-tile-short legs). A full-tile probe
# covers every stop position inside the facing tile.
func facing_probe_far() -> Vector2:
	return player.position + facing_dir_vec() * (TILE + 2.0)

func facing_tile_far() -> Vector2i:
	return tile_at(facing_probe_far())

func try_interact() -> void:
	# Nearest match wins: the near tier runs first, so hugging a
	# target can never overshoot to whatever stands behind it (the
	# original full-tile bug); the far tier only fires when the
	# near probe found nothing at all, i.e. the player stopped a
	# step early. A target BEYOND an adjacent NPC is two tiles
	# away and out of the far probe's reach, so it cannot win
	# over the adjacent one.
	if _interact_at(facing_tile(), facing_probe()): return
	if _interact_at(facing_tile_far(), facing_probe_far()): return
	show_dialogue("", ["Nothing much here. Just good country."])

# One interaction tier against a facing tile + reach point.
# Returns true when something matched and handled the press.
func _interact_at(ft: Vector2i, probe: Vector2) -> bool:
	# bank casting: facing a marked bank/landing tile (or Sage's Pond itself)
	if _bank_tiles().has(ft) or (current_area == "home_valley" and Rect2i(35,39,5,5).has_point(ft)):
		roll_casting()
		return true
	# tapping the tank: facing a tank / dead cottonwood / hollow post
	if _tap_tiles().has(ft):
		roll_tap(ft)
		return true
	for n in npcs:
		var nt: Vector2 = n["node"].position
		# Tile match, or the reach point inside the NPC's own solid
		# (grown a little for corner approaches, where the feet stop
		# a few pixels outside the NPC's tile column/row).
		if Vector2i(n["tile"]) == ft or tile_at(n["node"].position) == ft or Rect2(nt.x - 16, nt.y - 30, 32, 32).grow(10.0).has_point(probe):
			if n.has("def"): talk_generic(n["def"], n["name"])
			else: talk_to(n["kind"], n["name"])
			return true
	# doors: tile just inside building bottom edge, or the reach
	# point inside the door's DRAWN rect (grown a little, the same
	# treatment NPCs get above) — a drawn door is centred on the
	# building's centre line and can straddle a tile boundary, so
	# the tile match alone misses a player facing its other half.
	for b in _active_buildings():
		var r: Rect2i = b["rect"]
		var door := Vector2i(r.position.x + r.size.x/2, r.position.y + r.size.y)
		if ft == door or ft == door + Vector2i(0,-1) or _door_drawn_rect(b).grow(10.0).has_point(probe):
			enter_building(b)
			return true
	return false

# The rect a building's door is actually drawn in, world pixels.
# BuildingDrawer draws the door at local Rect2(w/2 - 17, h - 62,
# 34, 62) from a node placed at the building tile rect's origin,
# so the door centres on the building's centre line — for an
# even-width building that line IS a tile boundary. The Field
# Station's door spans x 847-881 across tiles 17/18 while the
# tile match only names column 18: a player hugging the wall in
# front of the door's left half (feet x 847-863, tile 17) looked
# straight at the door and got the placeholder line (Dec 27,
# 2026, verified on the live build; cold-start gate leg
# station_door_left_half_hug_offers_starter).
func _door_drawn_rect(b: Dictionary) -> Rect2:
	var r: Rect2i = b["rect"]
	var w := r.size.x * float(TILE)
	var h := r.size.y * float(TILE)
	var origin := Vector2(r.position.x * TILE, r.position.y * TILE)
	return Rect2(origin + Vector2(w / 2 - 17, h - 62), Vector2(34, 62))

func enter_building(b:Dictionary) -> void:
	if b.has("interior"):
		var target: String = b["interior"]
		var spec: Dictionary = AreaData.all().get(target, {})
		var sp: Vector2i = spec.get("spawn", Vector2i(10, 10))
		travel_to(target, sp)
		return
	match b["kind"]:
		"station": talk_to("sage","Prof. Elena Sage")
		"rest": talk_to("nettie","Nettie Brooks")
		"store": talk_to("store","Storekeeper Felix")
		"adobe":
			if b["name"].begins_with("Ma"): talk_to("ma","Ma Hartley")
			else: show_dialogue(b["name"], ["A neighbour's house. The door is open but nobody calls you in today."])
		_: show_dialogue(b["name"], ["Locked up for now."])

func talk_to(kind:String, who:String) -> void:
	match kind:
		"sage":
			if GS.starter_choice == "":
				show_dialogue(who, [
					"Well now. Thirty years I walked this valley with a notebook, and the map on that wall is every mile of it.",
					"You're fixing to walk the grass, and nobody walks the Valley Grass empty-handed. Out back in the corral I've got three youngsters raised at this station.",
					"Embercalf, fire on its tail. Puddlehound, rain in its crest. Bramblekit, leaf and thorn. Pick the one you'll walk far with."],
					"open_starter_pick")
			else:
				# Sage is the move relearner (TYPES_AND_MOVES tutor
				# rules): after the starter talk, her menu opens (item 11).
				pending_tutor = "sage"
				show_dialogue(who, ["How's that %s of yours coming along? Walk far, write it down, and come tell me what the country taught you." % GameData.SPECIES[GS.starter_choice]["name"],
					"And if one of your posse has forgotten a move it once knew, my field book keeps them all. Let us look."], "open_pending_tutor")
		"ma":
			show_dialogue(who, ["Howdy, hon. Sit a minute. Soup's on, and a rested posse walks twice as far.","Your critters look brighter already. Off you go now, and mind the tall grass."], "heal_party_quiet")
		"nettie":
			show_dialogue(who, ["Welcome to the Rest House, traveller. Beds are made, soup's on, and the jade lantern stays lit for whoever's still out on the road.","There. Every critter rested, fed, and cured of whatever the road gave them. No charge. There never is."], "nettie_after")
		"store":
			if GS.starter_choice == "":
				show_dialogue(who, ["Snare Orbs are in the glass case there. Go see Professor Sage first, then come back and we'll fix you up."])
			elif not bool(GS.flag("first_orbs_free", false)):
				# The first five are on Sage's account, ONCE — gated on
				# the same flag the shop system uses. The old Felix path
				# handed out five more every time orbs hit zero (item 13).
				show_dialogue(who, ["Snare Orbs? Got a glass case full of them, fresh off the wagon.","Tell you what: first five go on Sage's account. She vouched for you, and her word is good at this counter."], "give_orbs")
			else:
				show_dialogue(who, ["Counter's open, traveller. Orbs and tonics, same as everywhere the railroad reaches."], "open_home_shop")
		"town1":
			show_dialogue(who, ["I ferried half this valley across the river in my time. These days I mostly ferry gossip.","Route 1 north, through the gate. Mind the grass, it minds you back."])
		"town2":
			if GS.starter_choice != "" and not bool(GS.flag("rival1_done")):
				pending_action = {"type":"rival","n":1,"done_flag":"rival1_done"}
				show_dialogue(who, ["You got your starter too? Sage gave us the same morning, because the road is better argued with.", "Then argue it on the porch boards. Starters only. All enthusiasm."], "do_pending_action")
			else:
				show_dialogue(who, ["You got your starter appointment too? Sage gave us the same morning. Race you to the far fence.","Don't dawdle in town all day. The grass isn't going to walk itself."])

func nettie_after() -> void:
	heal_party_quiet()
	open_rest_menu()

func heal_party_quiet() -> void:
	GS.heal_all()
	if GS.qa_mode: GS.qa_log.append("HEALED party_size=%d" % GS.party.size())

func give_orbs() -> void:
	Services.shop_first_visit(GS) # flag-gated grant of the first 5, once

func open_home_shop() -> void:
	GS.open_shop("home_valley")

func open_starter_pick() -> void:
	mode = "starter"
	starter_panel.visible = true
	for c in starter_panel.get_children(): c.queue_free()
	var vb := VBoxContainer.new(); starter_panel.add_child(vb)
	var title := Label.new(); title.text = "Choose your starter — Sage's corral"
	title.add_theme_font_size_override("font_size",24)
	title.add_theme_color_override("font_color", Color(0.2,0.12,0.05)); vb.add_child(title)
	var hb := HBoxContainer.new(); hb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.add_child(hb)
	var first_btn: Button = null
	for sp in ["embercalf","puddlehound","bramblekit"]:
		var card := VBoxContainer.new(); hb.add_child(card)
		var tr := TextureRect.new()
		tr.texture = GS.static_frame_texture(sp)
		tr.custom_minimum_size = Vector2(220,220)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card.add_child(tr)
		var nl := Label.new()
		nl.text = "%s\nType: %s" % [GameData.SPECIES[sp]["name"], "/".join(GameData.SPECIES[sp]["types"])]
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_color_override("font_color", Color(0.2,0.12,0.05))
		nl.add_theme_font_size_override("font_size",18); card.add_child(nl)
		var btn := Button.new(); btn.text = "Walk with %s" % GameData.SPECIES[sp]["name"]
		btn.pressed.connect(_pick_starter.bind(sp))
		card.add_child(btn)
		if first_btn == null: first_btn = btn
	if first_btn: first_btn.call_deferred("grab_focus") # keyboard-only play

func _pick_starter(sp:String) -> void:
	GS.starter_choice = sp
	GS.party.append(GS.new_member(sp, 5))
	GS.orbs = 0
	starter_panel.visible = false
	get_viewport().gui_release_focus()
	GS.save_game()
	show_dialogue("Prof. Elena Sage", ["%s, then. Good choice. It chose you back, near as I can tell." % GameData.SPECIES[sp]["name"],
		"Stop at the General Store before the grass. Felix keeps Snare Orbs, and the first ones are on my account."])

# ---------------------------------------------------------------- menu / party
func open_menu() -> void:
	mode = "menu"; menu_panel.visible = true
	for c in menu_panel.get_children(): c.queue_free()
	var vb := VBoxContainer.new(); menu_panel.add_child(vb)
	var t := Label.new(); t.text = "MENU"; t.add_theme_font_size_override("font_size",22)
	t.add_theme_color_override("font_color", Color(0.2,0.12,0.05)); vb.add_child(t)
	var info := Label.new(); info.text = "Snare Orbs: %d\nRanch overflow: %d" % [GS.orbs, GS.ranch_count]
	info.add_theme_color_override("font_color", Color(0.2,0.12,0.05)); vb.add_child(info)
	var first_btn: Button = null
	for pair in [["PARTY","open_party"],["MAP","open_map"],["SAVE","do_save"],["TITLE","go_title"],["CLOSE","close_menu"]]:
		var b := Button.new(); b.text = pair[0]; b.pressed.connect(Callable(self, pair[1])); vb.add_child(b)
		if first_btn == null: first_btn = b
	if first_btn: first_btn.call_deferred("grab_focus") # keyboard-only play
func close_menu() -> void:
	menu_panel.visible=false; party_panel.visible=false
	get_viewport().gui_release_focus()
	if mode in ["menu","party"]: mode="play"
# The map is a reference, not a place: opening or closing it changes
# no game state — no clock advance (the clock freezes while it is
# open, see _process), no encounter rolls (mode != "play" blocks
# movement), no save writes.
func open_map() -> void:
	mode = "map"
	menu_panel.visible = false
	party_panel.visible = false
	var resolved := MapDataScr.resolve(current_area)
	var rel := Vector2(-1, -1) # indoors: parent town highlighted, no dot
	if not bool(resolved["interior"]):
		rel = MapDataScr.player_rel(tile_at(player.position), cur_cols, cur_rows)
	map_panel.refresh(current_area, resolved, rel)
	map_panel.visible = true
	if hud_label: hud_label.visible = false # the panel is the whole screen while it is open
	map_close_btn.call_deferred("grab_focus") # keyboard-only play
func close_map() -> void:
	if map_panel: map_panel.visible = false
	if hud_label: hud_label.visible = true
	get_viewport().gui_release_focus()
	if mode == "map": mode = "play"
func do_save() -> void:
	GS.player_pos = player.position; GS.area = current_area
	GS.player_facing = player_dir
	GS.save_game()
	close_menu()
	show_dialogue("", ["Saved. The field book remembers."])
func go_title() -> void:
	# Save before leaving: TITLE used to discard all unsaved progress
	# without a word (review item 22). Save-then-title, always.
	GS.player_pos = player.position; GS.area = current_area
	GS.player_facing = player_dir
	GS.save_game()
	get_tree().change_scene_to_file("res://game/title.tscn")
func open_party() -> void:
	mode = "party"; menu_panel.visible=false; party_panel.visible=true
	for c in party_panel.get_children(): c.queue_free()
	var vb := VBoxContainer.new(); party_panel.add_child(vb)
	var t := Label.new(); t.text = "YOUR POSSE   (Snare Orbs: %d)" % GS.orbs
	t.add_theme_font_size_override("font_size",22)
	t.add_theme_color_override("font_color", Color(0.2,0.12,0.05)); vb.add_child(t)
	if GS.party.is_empty():
		var l := Label.new(); l.text = "No critters yet. See Professor Sage at the Field Station."
		l.add_theme_color_override("font_color", Color(0.2,0.12,0.05)); vb.add_child(l)
	for i in GS.party.size():
		var m: Dictionary = GS.party[i]
		var row := HBoxContainer.new(); vb.add_child(row)
		var tr := TextureRect.new(); tr.texture = GS.static_frame_texture(m["species"])
		tr.custom_minimum_size = Vector2(72,72); tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr)
		var maxhp := GameData.maxhp(m["species"], int(m["level"]))
		var l := Label.new()
		l.text = "%s%s  Lv%d   HP %d/%d%s" % ["(lead) " if i==0 else "", GameData.SPECIES[m["species"]]["name"], int(m["level"]), int(m["hp"]), maxhp, ("  ["+m["status"]+"]") if m["status"]!="" else ""]
		l.add_theme_font_size_override("font_size",18)
		l.add_theme_color_override("font_color", Color(0.2,0.12,0.05)); row.add_child(l)
		var bar := ProgressBar.new(); bar.min_value=0; bar.max_value=maxhp; bar.value=int(m["hp"]); bar.show_percentage=false
		bar.custom_minimum_size = Vector2(140,18); row.add_child(bar)
		if i != 0 and int(m["hp"]) > 0:
			var b := Button.new(); b.text="Make lead"; b.pressed.connect(_set_lead.bind(i)); row.add_child(b)
	var close := Button.new(); close.text="Close"; close.pressed.connect(close_menu); vb.add_child(close)
	close.call_deferred("grab_focus") # keyboard-only play
func _set_lead(i:int) -> void:
	var m = GS.party[i]; GS.party.remove_at(i); GS.party.insert(0, m)
	open_party()

# ---------------------------------------------------------------- movement
func _unhandled_input(event:InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if mode == "dialogue": _next_dialogue_line()
		elif mode == "play": try_interact()
	elif event.is_action_pressed("map_open"):
		# M opens the map straight from the overworld (it is checked
		# before game_menu, which also carries KEY_M for the pause).
		if mode == "play": open_map()
		elif mode == "map": close_map()
	elif event.is_action_pressed("game_menu"):
		if mode == "play": open_menu()
		elif mode in ["menu","party"]: close_menu()
		elif mode == "map": close_map()

func _physics_process(delta:float) -> void:
	gate_msg_cooldown = maxf(0.0, gate_msg_cooldown - delta)
	# Keep GameState's position continuously current, so ANY battle —
	# wild, trainer, boss, chain — returns the player to the exact
	# spot the fight started (review item 21; _begin_battle used to
	# leave player_pos at whatever the last save/travel set).
	if player:
		GS.player_pos = player.position
		GS.area = current_area
		GS.player_facing = player_dir
	if mode != "play":
		player_moving = false
		return
	var iv := test_drive if test_mode else Input.get_vector("move_left","move_right","move_up","move_down")
	# 4-direction: dominant axis only
	if absf(iv.x) > absf(iv.y): iv = Vector2(signf(iv.x), 0)
	elif absf(iv.y) > 0.0: iv = Vector2(0, signf(iv.y))
	player_moving = iv != Vector2.ZERO
	if player_moving:
		if iv.y > 0: player_dir = "down"
		elif iv.y < 0: player_dir = "up"
		elif iv.x < 0: player_dir = "left"
		else: player_dir = "right"
		walk_phase += delta * 9.0
		var step := iv * SPEED * delta
		var np := player.position + step
		# Collision probe at the feet themselves (was np + (0,-6)). The old
		# 6px upward offset is larger than one physics step (~3.6px), which
		# left an inescapable band along every wall's south edge: a player
		# standing flush against a wall (e.g. the old New Game spawn) had
		# every probe sample inside the wall in all four directions and
		# could never move again. Sampling where the feet actually stand
		# makes any standable position escapable. See NOTES.md.
		var probe := np
		if not is_solid_at(probe + Vector2(-10,0)) and not is_solid_at(probe + Vector2(10,0)) and not is_solid_at(probe):
			# gate: no leaving town north without a starter
			if current_area == "home_valley" and GS.starter_choice == "" and np.y < TOWN_TOP*TILE and player.position.y >= TOWN_TOP*TILE:
				if gate_msg_cooldown <= 0.0:
					gate_msg_cooldown = 3.0
					show_dialogue("Old Cobb", ["Whoa there. Nobody walks the Valley Grass empty-handed. Professor Sage at the Field Station has a critter with your name on it."])
			else:
				player.position = np
		player.position.x = clampf(player.position.x, TILE+16, cur_cols*TILE-TILE-16)
		player.position.y = clampf(player.position.y, TILE+30, cur_rows*TILE-10)
		var pd := player as PersonDrawer
		pd.set_kind("player", player_dir, true, walk_phase)
		# encounter check on new tile
		var t := tile_at(player.position)
		if t != last_tile:
			var prev_tile := last_tile
			last_tile = t
			step_counter += 1
			if check_triggers(t, prev_tile):
				return
			if GS.party.size() > 0 and GS.party_alive():
				var zid := zone_at(t)
				if zid.has("table"):
					var tbl: int = zid["table"]
					if current_area == "storm_plains":
						tbl = 16 if storm_phase == "storm" else 15
					if rng.randf() < float(zid.get("rate", 0.10)):
						var roll := roll_table(tbl)
						if not roll.is_empty():
							start_encounter(roll[0], tbl, roll[1])
	else:
		var pd := player as PersonDrawer
		pd.set_kind("player", player_dir, false, 0.0)
	camera.position = player.position

func start_encounter(forced_species:String="", table_id:int=1, forced_level:int=0, context:String="") -> void:
	var sp := forced_species
	var lvl := forced_level
	if sp == "":
		var roll := roll_table(table_id)
		if roll.is_empty(): return
		sp = roll[0]; lvl = int(roll[1])
	if lvl <= 0: lvl = 3
	var foe := GS.new_member(sp, lvl)
	GS.battle_enemy = foe
	GS.battle_kind = "wild"
	# Battle context for the catch modifiers and the Dustblind
	# wet-clear (items 27/29): wading and pond-edge fights are "water".
	if context == "":
		var pt := tile_at(player.position)
		for w in area_spec.get("waters", []):
			if bool(w.get("wading", false)) and (w["rect"] as Rect2i).has_point(pt): context = "water"
		if context == "" and current_area == "home_valley" and zone_at(pt).get("table", 0) == 2: context = "water"
	GS.battle_context = context
	GS.player_pos = player.position
	GS.player_facing = player_dir
	GS.area = current_area
	GS.pending_battle_return = true
	get_tree().change_scene_to_file("res://game/battle.tscn")


# ---------------------------------------------------------------- world system (W1)
func _determine_area() -> void:
	var args := OS.get_cmdline_user_args()
	var want := ""
	if "--qa-shot" in args:
		var idx := args.find("--qa-shot")
		if idx + 1 < args.size() and String(args[idx + 1]).begins_with("area:"):
			want = String(args[idx + 1]).substr(5)
		elif idx + 1 < args.size() and String(args[idx + 1]).begins_with("map:"):
			want = String(args[idx + 1]).substr(4)
	if "--dir-test" in args or "--spawn-test" in args or GS.qa_playthrough:
		want = "home_valley"
	var from_save := false
	if want == "":
		want = GS.area
		from_save = true
		if want in ["town", "route", ""]: want = "home_valley"
	var specs := AreaData.all()
	if want != "home_valley" and not specs.has(want): want = "home_valley"
	current_area = want
	if current_area == "home_valley":
		area_spec = {"name": "Home Valley", "cols": COLS, "rows": ROWS, "dark": false}
	else:
		area_spec = specs[current_area]
	cur_cols = int(area_spec.get("cols", COLS)); cur_rows = int(area_spec.get("rows", ROWS))
	if current_area != "home_valley":
		# Arrival in a generic area: trust GS.player_pos only when it pairs
		# with this same area (travel/battle/save all set area+pos together);
		# otherwise (e.g. --qa-shot area:<id> from the title) use the spec spawn.
		var sp: Vector2i = area_spec.get("spawn", Vector2i(20, 26))
		var inb := GS.player_pos.x >= 0 and GS.player_pos.x < cur_cols * TILE and GS.player_pos.y >= 0 and GS.player_pos.y < cur_rows * TILE
		if not inb or not from_save:
			GS.player_pos = Vector2(sp.x * TILE + 24, sp.y * TILE + 40)

func _active_buildings() -> Array:
	if current_area == "home_valley": return buildings
	return area_spec.get("buildings", [])

func _bank_tiles() -> Array:
	if current_area == "home_valley": return []
	return area_spec.get("banks", [])

func _tap_tiles() -> Array:
	return area_spec.get("taps", [])

func travel_to(area_id: String, spawn_tile: Vector2i) -> void:
	GS.area = area_id
	GS.player_pos = Vector2(spawn_tile.x * TILE + 24, spawn_tile.y * TILE + 40)
	if area_id != "storm_plains" and GS.weather in ["storm", "warning"]:
		GS.weather = ""
	get_tree().change_scene_to_file("res://game/world.tscn")

func _build_solids_generic() -> void:
	for b in area_spec.get("buildings", []):
		solids.append(tile_rect_px(b["rect"]))
	for w in area_spec.get("waters", []):
		if not bool(w.get("wading", false)):
			solids.append(tile_rect_px(w["rect"]))
	for f in area_spec.get("furniture", []):
		solids.append(tile_rect_px(f["rect"]))
	for y in cur_rows:
		solids.append(Rect2(0, y * TILE, TILE, TILE))
		solids.append(Rect2((cur_cols - 1) * TILE, y * TILE, TILE, TILE))
	for x in cur_cols:
		solids.append(Rect2(x * TILE, 0, TILE, TILE))
		solids.append(Rect2(x * TILE, (cur_rows - 1) * TILE, TILE, TILE))

func _build_world_generic() -> void:
	var gd := GenericDrawer.new()
	gd.spec = area_spec
	gd.z_index = -10
	add_child(gd)
	var ysort := Node2D.new()
	ysort.name = "YSort"
	ysort.y_sort_enabled = true
	add_child(ysort)
	for b in area_spec.get("buildings", []):
		var bd := BuildingDrawer.new()
		bd.info = b
		bd.position = Vector2(b["rect"].position.x * TILE, b["rect"].position.y * TILE)
		ysort.add_child(bd)
		var lbl := _float_label(b["name"], 34)
		lbl.size = Vector2(380, 50)
		lbl.position = bd.position + Vector2(0, -56)
		add_child(lbl)
	for s in area_spec.get("signs", []):
		_make_sign(s["pos"], s["text"])

func _build_npcs_generic() -> void:
	for d in area_spec.get("npcs", []):
		var node := PersonDrawer.new()
		node.set_kind("town1", "down", false, 0.0)
		node.shirt = d["shirt"]
		var tile: Vector2i = d["tile"]
		node.position = Vector2(tile.x * TILE + 24, tile.y * TILE + 40)
		$YSort.add_child(node)
		var lbl := _float_label(d["name"], 30)
		lbl.size = Vector2(280, 44)
		lbl.position = node.position + Vector2(-140, -112)
		add_child(lbl)
		npcs.append({"node": node, "name": d["name"], "kind": "gen", "tile": tile, "def": d})

func zone_at(t: Vector2i) -> Dictionary:
	if current_area == "home_valley":
		if grass_tiles.has(t): return {"table": 1, "rate": 0.10}
		var edge := false
		for x in range(34, 40): if t == Vector2i(x, 38): edge = true
		for y in range(39, 44): if t == Vector2i(34, y): edge = true
		if edge: return {"table": 2, "rate": 0.08}
		return {}
	for z in area_spec.get("zones", []):
		if (z["rect"] as Rect2i).has_point(t): return z
	return {}

func check_triggers(t: Vector2i, prev: Vector2i) -> bool:
	if current_area == "home_valley":
		# THE road out (review item 1): Route 1 runs to the map's north
		# edge, and the Old Stage Road begins there. This branch used to
		# return false unconditionally, sealing the whole game inside
		# Home Valley. Arrival from the Stage Road lands at (19,2) —
		# one tile south, so it cannot bounce straight back.
		if t == Vector2i(19, 1) or t == Vector2i(20, 1):
			travel_to("old_stage_road", Vector2i(t.x, 27))
			return true
		return false
	for trig in area_spec.get("triggers", []):
		if Vector2i(trig["tile"]) != t: continue
		var blocked := ""
		if trig.has("req_badge") and not GS.has_badge(String(trig["req_badge"])): blocked = "badge"
		if trig.has("req_flag") and not bool(GS.flag(String(trig["req_flag"]))): blocked = "flag"
		if blocked == "" and String(trig["to"]) == current_area:
			# A same-area gate whose requirements are MET (the Preserve
			# canyon mouth, once registered) is a doorway, not a
			# teleporter: walk straight through (review item 17).
			return false
		if blocked != "":
			if prev.x >= 0:
				player.position = Vector2(prev.x * TILE + 24, prev.y * TILE + 40)
				last_tile = prev
			if gate_msg_cooldown <= 0.0:
				gate_msg_cooldown = 3.0
				var lines: Array = trig.get("block", ["The way on is closed for now."])
				show_dialogue("", lines)
			return true
		if trig.has("set_flag"): GS.set_flag(String(trig["set_flag"]), true)
		travel_to(String(trig["to"]), trig["spawn"])
		return true
	return false

# ---- clock / weather ----
func is_dawn() -> bool: return GS.time_min >= 300 and GS.time_min < 420
func is_dusk() -> bool: return GS.time_min >= 1020 and GS.time_min < 1140
func is_night() -> bool: return GS.time_min >= 1140 or GS.time_min < 300

func method_available(m: String, method_filter: String) -> bool:
	var ml := m.to_lower()
	if ml.contains("bank casting"): return method_filter == "casting"
	if method_filter == "casting": return false
	if ml.contains("storm warning"): return storm_phase == "warning"
	if ml.contains("dawn and dusk"): return is_dawn() or is_dusk()
	if ml.contains("storm weather"): return GS.weather == "storm" or storm_phase == "storm"
	if ml.contains("dawn"): return is_dawn()
	if ml.contains("dusk"): return is_dusk()
	if ml.contains("night"): return is_night()
	return true

func roll_table(table_id: int, method_filter: String = "") -> Array:
	var rows: Array = EncData.TABLES[table_id]["rows"]
	var pool: Array = []
	var total := 0
	for row in rows:
		if method_available(String(row[1]), method_filter):
			pool.append(row); total += int(row[4])
	if pool.is_empty() or total <= 0: return []
	var roll := rng.randi_range(1, total)
	var acc := 0
	for row in pool:
		acc += int(row[4])
		if roll <= acc:
			return [String(row[0]), rng.randi_range(int(row[2]), int(row[3]))]
	var last: Array = pool[pool.size() - 1]
	return [String(last[0]), rng.randi_range(int(last[2]), int(last[3]))]

func roll_casting() -> void:
	var tbl := 0
	if current_area == "home_valley": tbl = 2
	elif current_area in ["river_landing", "millpond"]: tbl = 7
	if tbl == 0:
		show_dialogue("", ["No casting here. The marked banks are at the river country and Sage's Pond."])
		return
	if GS.party.is_empty() or not GS.party_alive():
		show_dialogue("", ["You cast a tin lure and watch it glitter. Nothing comes. A posse would help."])
		return
	var roll := roll_table(tbl, "casting" if tbl == 7 else "")
	if roll.is_empty():
		show_dialogue("", ["You cast a tin lure. It glitters, sinks, and nothing takes it."])
	else:
		start_encounter(roll[0], tbl, roll[1], "casting")

func roll_tap(ft: Vector2i) -> void:
	var key := "%s:%d,%d" % [current_area, ft.x, ft.y]
	# Taps live in GameState: the world scene reloads constantly, and a
	# scene-local list forgot every tap on each reload (item 32).
	if GS.tapped_tiles.has(key):
		show_dialogue("", ["You already knocked that one. Only dust now."])
		return
	GS.tapped_tiles.append(key)
	var zid := zone_at(tile_at(player.position))
	if not zid.has("table"):
		show_dialogue("", ["You knock. A hollow sound, and dust. Nothing falls out but dust."])
		return
	if rng.randf() < 0.25:
		show_dialogue("", ["You knock. A hollow sound, and dust. Sometimes nothing falls out but dust."])
		return
	var rows: Array = EncData.TABLES[int(zid["table"])]["rows"]
	var pool: Array = []
	var total := 0
	for row in rows:
		if EncData.FLYERS.has(String(row[0])) and method_available(String(row[1]), ""):
			pool.append(row); total += int(row[4])
	if pool.is_empty():
		show_dialogue("", ["You knock. Something shifts inside, decides against it, and stays."])
		return
	var roll := rng.randi_range(1, total)
	var acc := 0
	for row in pool:
		acc += int(row[4])
		if roll <= acc:
			start_encounter(String(row[0]), int(zid["table"]), rng.randi_range(int(row[2]), int(row[3])), "tap")
			return

# ---- generic NPC dispatch (GS trigger stubs) ----
func talk_generic(def: Dictionary, who: String) -> void:
	var action: Dictionary = def.get("action", {})
	var lines: Array = def.get("lines", ["..."])
	var atype := String(action.get("type", ""))
	if atype == "boss":
		var badge := String(action.get("badge", ""))
		if badge != "" and GS.has_badge(badge):
			# Beaten bosses stay beaten (no re-fights, no repeat rewards).
			if action.has("tutor"):
				# Alba teaches in her courtyard once her badge is won.
				pending_tutor = String(action["tutor"])
				show_dialogue(who, action.get("post", lines), "open_pending_tutor")
			else:
				show_dialogue(who, action.get("post", lines))
			return
		if action.has("done_flag") and bool(GS.flag(String(action["done_flag"]))):
			show_dialogue(who, action.get("post", lines)); return
		if action.has("req_flag") and not bool(GS.flag(String(action["req_flag"]))):
			show_dialogue(who, action.get("req_lines", ["The gate first, traveller. Register with the Gate Warden, then we talk."])); return
	if atype == "trainer":
		# Route trainers fight once; after that, talk is talk (item 19).
		if bool(GS.flag("trainer_" + String(action.get("id", "")) + "_done", false)):
			var t := Trainers.get_trainer(String(action.get("id", "")))
			show_dialogue(who, t.get("win", lines)); return
	if atype == "rival":
		if action.has("req_badge") and not GS.has_badge(String(action["req_badge"])):
			show_dialogue(who, lines); return
		if action.has("done_flag") and bool(GS.flag(String(action["done_flag"]))):
			show_dialogue(who, lines); return
	if action.is_empty():
		show_dialogue(who, lines); return
	pending_action = action.duplicate()
	show_dialogue(who, lines, "do_pending_action")

func do_pending_action() -> void:
	var a := pending_action
	pending_action = {}
	match String(a.get("type", "")):
		"boss": GS.start_boss_battle(String(a["id"]))
		"trainer": GS.start_trainer_battle(String(a["id"]))
		"rival":
			# done_flag is set by Story.on_battle_won, on the WIN only.
			# Setting it here, before the fight, closed the rematch
			# forever after a loss (review item 16).
			GS.start_rival(int(a["n"]))
		"story":
			if String(a["id"]) == "gang2_powder" and bool(GS.flag("gang2_done", false)):
				# Pete's story is told; from then on he is the Assay
				# Office tutor of the design's tutor rules (item 11).
				GS.open_tutor("pete")
			else:
				GS.start_story(String(a["id"]))
		"legendary": GS.start_legendary(String(a["id"]))
		"shop":
			if a.has("story") and (not a.has("req_badge") or GS.has_badge(String(a["req_badge"]))) and not bool(GS.flag("gang1_done", false)):
				# The gang-1 beat plays as dialogue FIRST; the shop
				# opens only after it closes. The old code fired both
				# in the same tick and the shop panel ate the story
				# (review item 14).
				var town := String(a.get("town", ""))
				var beat: Dictionary = Story.begin(GS, String(a["story"]))
				Services.show_dialogue(GS, beat.get("who",""), beat.get("lines",[]), [], func(): GS.open_shop(town))
			else:
				GS.open_shop(String(a.get("town", "")))
		"tutor": GS.open_tutor(String(a["id"]))
		"trade": GS.open_trade()
		"railroad": GS.open_railroad()
		"heal":
			heal_party_quiet()
			if a.has("story") and a.has("req_badge") and GS.has_badge(String(a["req_badge"])) and not bool(GS.flag("gang5_done", false)) and not bool(GS.flag("gang5_started", false)):
				# The gang takes the hotel exactly once (item 2b): the
				# story plays INSTEAD of the rest menu, never under it,
				# and a later heal is just a heal.
				GS.start_story(String(a["story"]))
			else:
				open_rest_menu()
		"gate": GS.set_flag(String(a["flag"]), true)
		"ranch": travel_to("critter_ranch", Vector2i(15, 18))
		"ranch_box": Services.open_ranch_box(GS)

func open_rest_menu() -> void:
	mode = "menu"; menu_panel.visible = true
	for c in menu_panel.get_children(): c.queue_free()
	var vb := VBoxContainer.new(); menu_panel.add_child(vb)
	var t := Label.new(); t.text = "REST A WHILE?"
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", Color(0.2, 0.12, 0.05)); vb.add_child(t)
	var info := Label.new()
	info.text = "The clock reads %02d:%02d. Resting is free, like everything here." % [GS.time_min / 60, GS.time_min % 60]
	info.add_theme_color_override("font_color", Color(0.2, 0.12, 0.05)); vb.add_child(info)
	var first_btn: Button = null
	for pair in [["Rest until morning", "rest_until_morning"], ["Rest until evening", "rest_until_evening"], ["Head back out", "close_menu"]]:
		var b := Button.new(); b.text = pair[0]; b.pressed.connect(Callable(self, pair[1])); vb.add_child(b)
		if first_btn == null: first_btn = b
	if first_btn: first_btn.call_deferred("grab_focus")

func rest_until_morning() -> void:
	# Resting until morning means the NEXT 6am: if it is already past,
	# a day passes in the sleeping (review item 9 — the day counter
	# must be able to reach the Coyote's seventh night).
	if GS.time_min >= 360: GS.day += 1
	GS.time_min = 360
	GS.heal_all()
	close_menu()
	show_dialogue("", ["You rested until morning. First light, soup, and the road again."])

func rest_until_evening() -> void:
	if GS.time_min >= 1080: GS.day += 1
	GS.time_min = 1080
	GS.heal_all()
	close_menu()
	show_dialogue("", ["You rested until evening. The vesper hour, and the lamps coming on."])

func set_service_open(open: bool) -> void:
	# Called by Services when an overlay (shop/tutor/railroad/dialogue)
	# opens or closes: the player must not walk or trigger encounters
	# behind it (review item 20).
	service_open = open
	if open:
		if mode == "play": mode = "service"
	elif mode == "service":
		mode = "play"

func open_pending_tutor() -> void:
	if pending_tutor != "":
		var t := pending_tutor
		pending_tutor = ""
		GS.open_tutor(t)

# ---- tint, lamp, HUD, clock ----
var time_acc := 0.0
func _build_tint_and_hud() -> void:
	tint = CanvasModulate.new()
	add_child(tint)
	if bool(area_spec.get("dark", false)):
		tint.color = Color(0.30, 0.32, 0.45)
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var d := Vector2(x - 64, y - 64).length() / 64.0
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a))
		lamp = PointLight2D.new()
		lamp.texture = ImageTexture.create_from_image(img)
		lamp.texture_scale = 3.4
		lamp.energy = 1.35
		lamp.color = Color(1.0, 0.85, 0.6)
		player.add_child(lamp)
	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 16)
	hud_label.add_theme_color_override("font_color", Color(0.98, 0.92, 0.78))
	hud_label.add_theme_color_override("font_shadow_color", Color(0.1, 0.06, 0.02, 0.8))
	hud_label.add_theme_constant_override("shadow_offset_x", 1)
	hud_label.add_theme_constant_override("shadow_offset_y", 1)
	hud_label.position = Vector2(12, 8)
	ui_layer.add_child(hud_label)

func _tint_for_time() -> Color:
	var h := GS.time_min / 60.0
	var keys := [[0.0, Color(0.32, 0.36, 0.55)], [5.0, Color(0.32, 0.36, 0.55)], [7.0, Color(1.02, 0.82, 0.62)],
		[12.0, Color(1.0, 0.96, 0.88)], [17.0, Color(1.0, 0.90, 0.75)], [19.0, Color(1.05, 0.68, 0.50)],
		[21.0, Color(0.40, 0.42, 0.60)], [24.0, Color(0.32, 0.36, 0.55)]]
	for i in range(keys.size() - 1):
		if h >= keys[i][0] and h <= keys[i + 1][0]:
			var f: float = (h - float(keys[i][0])) / maxf(0.01, float(keys[i + 1][0]) - float(keys[i][0]))
			return (keys[i][1] as Color).lerp(keys[i + 1][1], f)
	return Color(1, 1, 1)

func _process(delta: float) -> void:
	# Day/night clock: 1 game-minute per real second of walking around.
	# advance_minutes wraps the clock AND advances GS.day (item 9).
	# While the MAP is open the clock and the storm cycle freeze:
	# consulting the map must not cost the player any time.
	if mode != "map":
		time_acc += delta
		while time_acc >= 1.0:
			time_acc -= 1.0
			GS.advance_minutes(1)
	if current_area == "storm_plains" and mode != "map":
		storm_timer += delta
		var cyc := fmod(storm_timer, 150.0)
		var ph := "fair"
		if cyc >= 100.0: ph = "storm"
		elif cyc >= 75.0: ph = "warning"
		if ph != storm_phase:
			storm_phase = ph
			GS.weather = "storm" if ph == "storm" else ("warning" if ph == "warning" else "")
	if tint and not bool(area_spec.get("dark", false)):
		tint.color = _tint_for_time()
	if hud_label:
		var wtxt := ""
		if current_area == "storm_plains":
			wtxt = "  |  storm on the plains" if storm_phase == "storm" else ("  |  the air goes still..." if storm_phase == "warning" else "  |  fair weather")
		elif GS.weather == "storm":
			wtxt = "  |  storm"
		hud_label.text = "%s   %02d:%02d%s" % [String(area_spec.get("name", current_area)), GS.time_min / 60, GS.time_min % 60, wtxt]


# ---------------------------------------------------------------- QA
func screenshot(name:String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("res://qa/stage1")
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://qa/stage1/%s.png" % name)
	print("QA_SHOT ", name)

func run_qa_shot(shot:String) -> void:
	await get_tree().process_frame
	if shot.begins_with("map:"):
		# Map screenshot for the record: the area was selected in
		# _determine_area; open the real map panel over it.
		await get_tree().create_timer(0.6).timeout
		open_map()
		await get_tree().create_timer(0.6).timeout
		await get_tree().process_frame
		await get_tree().process_frame
		DirAccess.make_dir_recursive_absolute("res://qa")
		var mimg := get_viewport().get_texture().get_image()
		mimg.save_png("res://qa/map_%s.png" % current_area)
		print("QA_MAP_SHOT ", current_area)
		get_tree().quit()
		return
	if shot.begins_with("area:"):
		await get_tree().create_timer(0.8).timeout
		await screenshot("area_" + current_area)
		get_tree().quit()
		return
	match shot:
		"town":
			player.position = Vector2(20*TILE, 32*TILE); camera.position = player.position; camera.reset_smoothing()
		"route1":
			if GS.party.is_empty(): GS.party.append(GS.new_member("embercalf",5)); GS.starter_choice="embercalf"
			player.position = Vector2(20*TILE, 8*TILE); camera.position = player.position; camera.reset_smoothing()
		"starter_pick":
			player.position = Vector2(18*TILE, 33*TILE); camera.position = player.position; camera.reset_smoothing()
			open_starter_pick()
		"party":
			if GS.party.is_empty(): GS.party.append(GS.new_member("embercalf",5)); GS.starter_choice="embercalf"; GS.orbs=5
			open_party()
		"battle":
			if GS.party.is_empty(): GS.party.append(GS.new_member("embercalf",5)); GS.starter_choice="embercalf"
			start_encounter("dustbunny")
			return
	await get_tree().create_timer(0.8).timeout
	await screenshot(shot)
	get_tree().quit()

func run_dir_test(from_spawn: bool) -> void:
	# Drives start from the ACTUAL New Game spawn (player.position as set
	# from GS.player_pos by _build_player). The pre-fix test teleported to
	# an open street tile first, which is why it passed while the shipped
	# spawn was permanently trapped against the Field Station wall.
	await get_tree().process_frame
	GS.starter_choice = "embercalf" # lift the gate for the test
	var spawn := player.position
	var dirs := {"right":Vector2.RIGHT,"left":Vector2.LEFT,"down":Vector2.DOWN,"up":Vector2.UP}
	var lines: Array[String] = []
	var all_ok := true
	lines.append("%s from spawn (%.0f, %.0f)" % ["SPAWN_TEST" if from_spawn else "DIRECTION_TEST", spawn.x, spawn.y])
	if from_spawn:
		# Root-cause assertion: the spawn's own collision footprint is clear.
		var clear := not is_solid_at(spawn) and not is_solid_at(spawn + Vector2(-10,0)) and not is_solid_at(spawn + Vector2(10,0))
		if not clear: all_ok = false
		lines.append("spawn_footprint_clear: %s" % ("PASS" if clear else "FAIL"))
	for n in dirs:
		player.position = spawn
		last_tile = tile_at(spawn)
		await get_tree().physics_frame
		var start := player.position
		test_drive = dirs[n]
		for i in 30: await get_tree().physics_frame
		test_drive = Vector2.ZERO
		var disp := player.position - start
		var dir: Vector2 = dirs[n]
		var along := disp.dot(dir)
		var perp := (disp - dir*along).length()
		var ok := along > 20.0 and perp < along*0.35
		if not ok: all_ok = false
		lines.append("%s: disp=(%.1f, %.1f) along=%.1f perp=%.1f %s" % [n, disp.x, disp.y, along, perp, "PASS" if ok else "FAIL"])
	lines.append("%s %s" % ["SPAWN_TEST" if from_spawn else "DIRECTION_TEST", "ALL_PASS" if all_ok else "FAILURES_PRESENT"])
	DirAccess.make_dir_recursive_absolute("res://qa/stage1")
	var f := FileAccess.open("res://qa/stage1/%s" % ("spawn_test_log.txt" if from_spawn else "dir_test_log.txt"), FileAccess.WRITE)
	for l in lines: f.store_line(l); print(l)
	f.close()
	get_tree().quit()

func run_qa_world_beats() -> void:
	# Stage 1 of playthrough: starter pick screenshot + pick, town, route, force battle.
	await get_tree().process_frame
	player.position = Vector2(18*TILE, 33*TILE); camera.position = player.position; camera.reset_smoothing()
	open_starter_pick()
	await get_tree().create_timer(0.6).timeout
	await screenshot("starter_pick")
	_pick_starter("embercalf")
	dialogue_panel.visible = false; mode = "play"
	GS.qa_log.append("STARTER embercalf party=%d" % GS.party.size())
	player.position = Vector2(20*TILE, 32*TILE); camera.position = player.position; camera.reset_smoothing()
	await get_tree().create_timer(0.6).timeout
	await screenshot("town")
	# store: get orbs via keeper logic
	talk_to("store","Storekeeper Felix")
	while mode == "dialogue": _next_dialogue_line()
	GS.qa_log.append("ORBS %d" % GS.orbs)
	# route
	player.position = Vector2(20*TILE, 8*TILE); camera.position = player.position; camera.reset_smoothing()
	last_tile = tile_at(player.position)
	await get_tree().create_timer(0.6).timeout
	await screenshot("route1")
	GS.qa_stage = 2
	GS.save_game()
	start_encounter("dustbunny")

func qa_post_battle() -> void:
	# called on return from battle in playthrough
	await get_tree().process_frame
	open_party()
	await get_tree().create_timer(0.6).timeout
	await screenshot("party")
	close_menu()
	# hurt the lead a little then heal at Rest House for a visible heal beat
	if GS.party.size() > 0: GS.party[0]["hp"] = maxi(1, int(GS.party[0]["hp"]) - 5)
	player.position = Vector2(31*TILE, 33*TILE); camera.position = player.position; camera.reset_smoothing()
	talk_to("nettie","Nettie Brooks")
	while mode == "dialogue": _next_dialogue_line()
	GS.qa_log.append("AFTER_HEAL hp=%d" % int(GS.party[0]["hp"]))
	await get_tree().create_timer(0.5).timeout
	await screenshot("heal")
	# save, wipe, reload
	GS.player_pos = player.position; GS.area = "town"
	GS.save_game()
	var saved_species: String = GS.party[0]["species"]
	var saved_n := GS.party.size()
	GS.party.clear()
	var ok := GS.load_game()
	GS.qa_log.append("RELOAD ok=%s party=%d species=%s pos_ok=%s" % [str(ok), GS.party.size(), GS.party[0]["species"] if GS.party.size()>0 else "none", str(GS.player_pos == player.position)])
	player.position = GS.player_pos; camera.position = player.position; camera.reset_smoothing()
	await get_tree().create_timer(0.6).timeout
	await screenshot("reloaded")
	DirAccess.make_dir_recursive_absolute("res://qa/stage1")
	var f := FileAccess.open("res://qa/stage1/playthrough_log.txt", FileAccess.WRITE)
	for l in GS.qa_log: f.store_line(l)
	f.store_line("PLAYTHROUGH saved_species=%s saved_n=%d" % [saved_species, saved_n])
	f.close()
	print("QA_PLAYTHROUGH_DONE")
	get_tree().quit()

func _ready_post_battle_check() -> void:
	pass

# ---------------------------------------------------------------- drawers
class WorldDrawer:
	extends Node2D
	var world
	func _draw() -> void:
		var T := 48
		for y in 44:
			for x in 40:
				var r := Rect2(x*T, y*T, T, T)
				var col: Color
				if y < 22: # route: lighter dry grass/dirt
					col = Color(0.76,0.66,0.42) if (x+y)%7==0 else Color(0.72,0.63,0.40)
				else:
					col = Color(0.78,0.64,0.40) if (x+y)%7==0 else Color(0.74,0.60,0.37)
				# dirt path: vertical road col 19-20 + town main street row 32-33 + east-west row 32
				if x in [19,20] or (y in [32,33] and x>=2 and x<38) or (x in [26,27] and y>=26 and y<34):
					col = Color(0.83,0.70,0.50)
				draw_rect(r, col)
				if world and world.grass_tiles.has(Vector2i(x,y)):
					draw_rect(r, Color(0.42,0.55,0.24))
					for i in 3:
						var bx := x*T + 8 + i*14 + ((x*7+y*13) % 5)
						draw_line(Vector2(bx, y*T+T-3), Vector2(bx+4, y*T+14+((x+i) % 3)*4), Color(0.31,0.45,0.17), 3.5)
						draw_line(Vector2(bx+6, y*T+T-3), Vector2(bx+2, y*T+20), Color(0.38,0.52,0.21), 3.0)
		# pond
		draw_rect(Rect2(35*T,39*T,5*T,5*T), Color(0.35,0.55,0.62))
		draw_rect(Rect2(35*T,39*T,5*T,6), Color(0.55,0.72,0.78))
		# fence lines visual (route corrals)
		for x in range(2,14): draw_rect(Rect2(x*T,10*T+20,T,7), Color(0.45,0.33,0.2))
		for x in range(26,38): draw_rect(Rect2(x*T,16*T+20,T,7), Color(0.45,0.33,0.2))
		# border fence visual
		for x in 40:
			draw_rect(Rect2(x*T,2,T,6), Color(0.45,0.33,0.2))
			draw_rect(Rect2(x*T,43*T+40,T,6), Color(0.45,0.33,0.2))

class BuildingDrawer:
	extends Node2D
	var info: Dictionary = {}
	func _ready() -> void: y_sort_enabled = true
	func _draw() -> void:
		var r: Rect2i = info["rect"]
		var w := r.size.x*48.0; var h := r.size.y*48.0
		var wall: Color = info["wall"]
		# shadow
		draw_rect(Rect2(6,h-8,w,10), Color(0,0,0,0.18))
		# walls
		draw_rect(Rect2(0,26,w,h-26), wall)
		draw_rect(Rect2(0,26,w,6), wall.darkened(0.15))
		# flat adobe roof with parapet + vigas (beam ends)
		draw_rect(Rect2(-4,0,w+8,30), wall.darkened(0.28))
		draw_rect(Rect2(-4,0,w+8,6), wall.darkened(0.4))
		for i in range(0, int(w), 34):
			draw_rect(Rect2(i,30,16,7), Color(0.4,0.28,0.16))
		# porch: timber posts + porch roof across the front
		draw_rect(Rect2(-6,h-64,w+12,10), Color(0.5,0.36,0.2))
		for i in range(6, int(w)-4, 56):
			draw_rect(Rect2(i,h-58,7,58), Color(0.42,0.3,0.17))
		# door (center bottom) + windows
		var dx := w/2 - 17
		draw_rect(Rect2(dx,h-62,34,62), Color(0.36,0.24,0.13))
		draw_rect(Rect2(dx+3,h-59,28,59), Color(0.45,0.31,0.17))
		draw_circle(Vector2(dx+27,h-30),3, Color(0.8,0.7,0.4))
		for wx in [w*0.2, w*0.72]:
			draw_rect(Rect2(wx,58,30,34), Color(0.25,0.3,0.32))
			draw_rect(Rect2(wx+3,61,24,28), Color(0.55,0.65,0.66))
		match info["kind"]:
			"station":
				# glasshouse lean-to on the right side
				draw_rect(Rect2(w-6,40,64,h-40), Color(0.6,0.75,0.7,0.85))
				for i in range(0,64,16): draw_rect(Rect2(w-6+i,40,3,h-40), Color(0.4,0.45,0.4))
				draw_rect(Rect2(w-10,32,72,10), Color(0.45,0.4,0.35))
			"rest":
				# jade lantern over the door
				draw_circle(Vector2(w/2, h-78), 10, Color(0.15,0.75,0.5))
				draw_circle(Vector2(w/2, h-78), 6, Color(0.5,0.95,0.75))
				draw_rect(Rect2(w/2-1,h-92,2,6), Color(0.3,0.2,0.1))
			"timber":
				# pitched iron roof (river / mining country)
				var roof := PackedVector2Array([Vector2(-6, 30), Vector2(w / 2, -16), Vector2(w + 6, 30)])
				draw_colored_polygon(roof, Color(0.45, 0.44, 0.44))
				draw_line(Vector2(-6, 30), Vector2(w / 2, -16), Color(0.32, 0.31, 0.31), 3)
				draw_line(Vector2(w + 6, 30), Vector2(w / 2, -16), Color(0.32, 0.31, 0.31), 3)
			"brick":
				# railroad money: brick walls + grey iron roof band
				draw_rect(Rect2(-4, 8, w + 8, 22), Color(0.52, 0.50, 0.50))
				for i in range(0, int(w), 26): draw_rect(Rect2(i, 12, 2, 14), Color(0.40, 0.22, 0.16))
			"stone":
				draw_rect(Rect2(-4, 4, w + 8, 26), wall.darkened(0.35))
				for i in range(0, int(w), 30): draw_rect(Rect2(i, 34, 3, h - 40), wall.darkened(0.2))
			"tent":
				var tent := PackedVector2Array([Vector2(0, h), Vector2(w / 2, 6), Vector2(w, h)])
				draw_colored_polygon(tent, wall)
				draw_line(Vector2(w / 2, 6), Vector2(w / 2, h), wall.darkened(0.3), 3)
			"store":
				# hanging sign + barrels
				draw_rect(Rect2(w/2-52,44,104,22), Color(0.42,0.3,0.17))
				draw_rect(Rect2(w/2-52,44,104,3), Color(0.25,0.17,0.09))
				draw_circle(Vector2(24,h-14),11, Color(0.5,0.36,0.2))
				draw_circle(Vector2(48,h-12),10, Color(0.55,0.4,0.22))

class TowerDrawer:
	extends Node2D
	func _ready() -> void:
		var l := Label.new(); l.text="REST HOUSE"; l.add_theme_font_size_override("font_size",12)
		l.add_theme_color_override("font_color", Color(0.2,0.12,0.05)); l.position=Vector2(-6,62)
		add_child(l)
	func _draw() -> void:
		# water tower: timber legs + corrugated tank
		for lx in [6, 76]:
			draw_line(Vector2(lx,144), Vector2(lx+8,26), Color(0.42,0.3,0.17), 7)
		draw_line(Vector2(6,100), Vector2(84,60), Color(0.42,0.3,0.17), 4)
		draw_line(Vector2(84,100), Vector2(6,60), Color(0.42,0.3,0.17), 4)
		draw_rect(Rect2(0,0,96,58), Color(0.62,0.6,0.58))
		for i in range(0,58,10): draw_rect(Rect2(0,i,96,2), Color(0.5,0.48,0.46))
		draw_rect(Rect2(-4,-12,104,14), Color(0.55,0.4,0.28))

class PersonDrawer:
	extends Node2D
	var kind := "player"
	var dir := "down"
	var moving := false
	var phase := 0.0
	var shirt := Color(0.3,0.4,0.55)
	func set_kind(k:String, d:String, m:bool, p:float) -> void:
		if k!=kind or d!=dir or m!=moving or absf(p-phase)>0.01:
			kind=k; dir=d; moving=m; phase=p; queue_redraw()
	func _draw() -> void:
		# origin at feet. Simple frontier kid / townsfolk: boots, legs (2-frame), shirt, head, hat.
		var leg := 0.0
		if moving: leg = sin(phase) * 5.0
		draw_ellipse_shadow()
		var skin := Color(0.85,0.62,0.45)
		var pants := Color(0.35,0.28,0.2)
		var hatc := Color(0.55,0.4,0.22) if kind=="player" else Color(0.45,0.35,0.24)
		if kind != "player": hatc = shirt.darkened(0.3)
		var sc: Color = Color(0.3,0.42,0.6) if kind=="player" else shirt
		# legs
		draw_rect(Rect2(-11,-24+maxf(0.0,leg)*0.3,8,24-maxf(0.0,leg)*0.3), pants)
		draw_rect(Rect2(3,-24+maxf(0.0,-leg)*0.3,8,24-maxf(0.0,-leg)*0.3), pants)
		# boots
		draw_rect(Rect2(-12,-4+maxf(0.0,leg)*0.3,10,4), Color(0.3,0.2,0.12))
		draw_rect(Rect2(2,-4+maxf(0.0,-leg)*0.3,10,4), Color(0.3,0.2,0.12))
		# body
		draw_rect(Rect2(-14,-52,28,30), sc)
		draw_rect(Rect2(-14,-52,28,5), sc.darkened(0.2))
		# arms (side view: one arm)
		if dir == "left": draw_rect(Rect2(-20,-50,7,24), sc.darkened(0.1))
		elif dir == "right": draw_rect(Rect2(13,-50,7,24), sc.darkened(0.1))
		else:
			draw_rect(Rect2(-20,-50,7,24), sc.darkened(0.1))
			draw_rect(Rect2(13,-50,7,24), sc.darkened(0.1))
		# head
		if dir == "up":
			draw_circle(Vector2(0,-62),11, hatc.darkened(0.1))
		else:
			draw_circle(Vector2(0,-62),11, skin)
			if dir == "down":
				draw_circle(Vector2(-4,-60),1.8, Color(0.1,0.08,0.06))
				draw_circle(Vector2(4,-60),1.8, Color(0.1,0.08,0.06))
			elif dir == "left":
				draw_circle(Vector2(-6,-60),1.8, Color(0.1,0.08,0.06))
			elif dir == "right":
				draw_circle(Vector2(6,-60),1.8, Color(0.1,0.08,0.06))
		# hat: brim + crown (frontier wide brim, flat)
		draw_rect(Rect2(-16,-76,32,5), hatc)
		draw_rect(Rect2(-9,-86,18,11), hatc)
		draw_rect(Rect2(-9,-79,18,3), hatc.darkened(0.25))
	func draw_ellipse_shadow() -> void:
		var pts := PackedVector2Array()
		for i in 16:
			var a := TAU*i/16.0
			pts.append(Vector2(cos(a)*17, sin(a)*5-2))
		draw_colored_polygon(pts, Color(0,0,0,0.22))


class GenericDrawer:
	extends Node2D
	var spec: Dictionary = {}
	func _draw() -> void:
		var T := 48
		var cols: int = spec.get("cols", 40)
		var rows: int = spec.get("rows", 30)
		var g1: Color = spec.get("ground", Color(0.74, 0.62, 0.40))
		var g2: Color = spec.get("ground2", Color(0.70, 0.58, 0.37))
		var interior := bool(spec.get("interior", false))
		for y in rows:
			for x in cols:
				var r := Rect2(x * T, y * T, T, T)
				draw_rect(r, g1 if (x + y) % 7 == 0 else g2)
				if interior and (x == 0 or y == 0 or x == cols - 1 or y == rows - 1):
					draw_rect(r, Color(0.30, 0.22, 0.14))
		for p in spec.get("paths", []):
			var pr: Rect2i = p
			for y in range(pr.position.y, pr.position.y + pr.size.y):
				for x in range(pr.position.x, pr.position.x + pr.size.x):
					draw_rect(Rect2(x * T, y * T, T, T), spec.get("path", Color(0.83, 0.70, 0.50)))
		for w in spec.get("waters", []):
			var wr: Rect2i = w["rect"]
			draw_rect(Rect2(wr.position.x * T, wr.position.y * T, wr.size.x * T, wr.size.y * T), Color(0.35, 0.55, 0.62))
			draw_rect(Rect2(wr.position.x * T, wr.position.y * T, wr.size.x * T, 6), Color(0.55, 0.72, 0.78))
		var zcols := {"tall": Color(0.42, 0.55, 0.24), "dry": Color(0.66, 0.55, 0.30), "scrub": Color(0.60, 0.50, 0.28),
			"reeds": Color(0.35, 0.55, 0.35), "plains": Color(0.50, 0.58, 0.26), "high": Color(0.55, 0.60, 0.30),
			"cave": Color(0.38, 0.35, 0.40), "ruins": Color(0.45, 0.42, 0.40), "spring": Color(0.40, 0.52, 0.45), "rail": Color(0.55, 0.48, 0.36)}
		for z in spec.get("zones", []):
			var zr: Rect2i = z["rect"]
			var zc: Color = zcols.get(String(z["kind"]), Color(0.5, 0.5, 0.3))
			for y in range(zr.position.y, zr.position.y + zr.size.y):
				for x in range(zr.position.x, zr.position.x + zr.size.x):
					draw_rect(Rect2(x * T, y * T, T, T), zc)
					for i in 3:
						var bx := x * T + 8 + i * 14 + ((x * 7 + y * 13) % 5)
						draw_line(Vector2(bx, y * T + T - 3), Vector2(bx + 4, y * T + 14 + ((x + i) % 3) * 4), zc.darkened(0.25), 3.0)
		for f in spec.get("furniture", []):
			var fr: Rect2i = f["rect"]
			draw_rect(Rect2(fr.position.x * T, fr.position.y * T, fr.size.x * T, fr.size.y * T), f["color"])
			draw_rect(Rect2(fr.position.x * T, fr.position.y * T, fr.size.x * T, 5), (f["color"] as Color).darkened(0.25))
		# place flavour by area id
		match String(spec.get("id", "")):
			"rail_line":
				for yy in [15.0, 16.0]:
					draw_line(Vector2(0, yy * T + 20), Vector2(cols * T, yy * T + 20), Color(0.40, 0.36, 0.34), 5)
				# the stopped train, east: engine + two cars, no wreck
				draw_rect(Rect2(28 * T, 13 * T, 8 * T, 2 * T), Color(0.25, 0.23, 0.25))
				draw_rect(Rect2(28 * T, 13 * T, 8 * T, 10), Color(0.45, 0.30, 0.22))
				for wx in range(29, 36): draw_circle(Vector2(wx * T, 15 * T + 2), 9, Color(0.12, 0.11, 0.12))
			"storm_plains":
				# windmill circle at Bea's station
				var c := Vector2(20 * T, 8 * T)
				draw_line(c + Vector2(-26, 60), c + Vector2(0, -40), Color(0.42, 0.36, 0.30), 6)
				draw_line(c + Vector2(26, 60), c + Vector2(0, -40), Color(0.42, 0.36, 0.30), 6)
				for i in 6:
					var a := TAU * i / 6.0
					draw_line(c + Vector2(0, -52), c + Vector2(cos(a) * 30, -52 + sin(a) * 30), Color(0.50, 0.44, 0.36), 4)
			"vesper_flats":
				# dry spring basin: cracked pale earth south of the street
				draw_rect(Rect2(14 * T, 20 * T, 12 * T, 8 * T), Color(0.78, 0.70, 0.55))
				draw_rect(Rect2(23 * T, 25 * T, 3 * T, 3 * T), Color(0.40, 0.58, 0.38))
			"preserve":
				# canyon walls shading the west half
				draw_rect(Rect2(0, 0, 3 * T, rows * T), Color(0.55, 0.42, 0.30, 0.55))
				draw_rect(Rect2(0, 0, T, rows * T), Color(0.48, 0.36, 0.26, 0.6))
			"high_noon":
				# terraced stone rings
				for i in 4:
					draw_arc(Vector2(20 * T, 8 * T), 90 + i * 46, 0, TAU, 48, Color(0.60, 0.50, 0.36), 10)
			"county_fair":
				draw_arc(Vector2(20 * T, 13 * T), 150, 0, TAU, 64, Color(0.55, 0.42, 0.28), 8)
				for x in range(4, 36, 6):
					draw_rect(Rect2(x * T, 22 * T, 3 * T, 2 * T), Color(0.80, 0.74, 0.62))
