extends Control
## Pocket Posse — the MAP panel (Dec 27, 2026). A full-screen
## schematic drawn entirely from MapData (itself derived from the
## real Areas geography): one labeled box per outdoor area, boxes
## filled with each area's own ground colour, connecting lines for
## trigger links, exit ticks on box edges where the area's exit
## triggers sit, and the player's box highlighted with a dot at
## their relative position inside the area — so the player can see
## where they stand in relation to the boundaries. Deliberately not
## very specific, per George's ask.
##
## Label rule (George, Dec 26, 2026 — big, always visible, never
## overlapping): the grid layout guarantees one box per cell, names
## start at 26px and shrink per label only as far as needed to fit
## their box, never below 20px; every label that shrank is recorded
## in `shrunk_labels`.
class_name MapView

const MapDataScr = preload("res://game/map_data.gd")
const PK = preload("res://game/paper_kit.gd") # Paper conversion toolkit
const PaperGrainShader = preload("res://game/paper_grain.gdshader")

const BASE_FONT := 26
const MIN_FONT := 20
const CREAM := Color(0.98, 0.93, 0.80)
const INK := Color(0.20, 0.12, 0.05)
const GOLD := Color(1.0, 0.78, 0.35)
const PANEL_BG := Color(0.14, 0.10, 0.06, 0.98)

var specs: Dictionary = {}
var pos: Dictionary = {}
var pairs: Array = []
var ticks: Dictionary = {} # id -> [{dir, frac}]
var bounds := Rect2i(0, 0, 1, 1)
var overflow_ids: Array = []
var displaced_ids: Array = []
var current_box := ""
var current_full_name := ""
var inside_name := ""
var player_rel := Vector2(-1, -1) # x < 0: no dot (player indoors)
var label_sizes: Dictionary = {}

# Paper conversion: the same faint screen-space grain overlay the
# world uses (shared paper_grain shader, strength 0.12), as a
# mouse-transparent child so it sits over the panel drawing.
func _ready() -> void:
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = PaperGrainShader
	rect.material = m
	add_child(rect)
var shrunk_labels: Array = []

# Called by world.open_map(). Recomputes the (cheap) layout and the
# label sizes for the current view size, then redraws.
func refresh(area_id: String, resolved: Dictionary, rel: Vector2) -> void:
	var all := MapDataScr.compute_all()
	specs = all["specs"]
	pos = all["pos"]
	pairs = all["pairs"]
	bounds = all["bounds"]
	overflow_ids = all["overflow"]
	displaced_ids = all["displaced"]
	ticks.clear()
	for id in specs:
		ticks[id] = MapDataScr.exit_ticks(id, specs)
	current_box = String(resolved.get("box", "home_valley"))
	inside_name = String(resolved.get("inside", ""))
	player_rel = rel
	current_full_name = String(specs.get(current_box, {}).get("name", current_box))
	compute_label_sizes(_box_size().x)
	queue_redraw()

func _grid_area() -> Rect2:
	# Panel space reserved for the box grid: title band on top,
	# YOU ARE HERE footer at the bottom.
	return Rect2(24, 84, size.x - 48, size.y - 84 - 64)

func _cell_size() -> Vector2:
	var ga := _grid_area()
	return Vector2(ga.size.x / maxf(1.0, float(bounds.size.x)),
		ga.size.y / maxf(1.0, float(bounds.size.y)))

func _box_size() -> Vector2:
	return _cell_size() - Vector2(8, 8)

func _box_rect(id: String) -> Rect2:
	var ga := _grid_area()
	var cell := _cell_size()
	var gp: Vector2i = pos.get(id, Vector2i.ZERO)
	var origin := ga.position + Vector2(float(gp.x - bounds.position.x) * cell.x,
		float(gp.y - bounds.position.y) * cell.y) + Vector2(4, 4)
	return Rect2(origin, _box_size())

# Per-label font sizes: start at BASE_FONT, shrink only the labels
# that do not fit their box, never below MIN_FONT.
func compute_label_sizes(box_w: float) -> void:
	label_sizes.clear()
	shrunk_labels.clear()
	var font := ThemeDB.fallback_font
	for id in specs:
		var text := MapDataScr.map_name(id, specs)
		var sz := BASE_FONT
		while sz > MIN_FONT and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > box_w - 8.0:
			sz -= 1
		label_sizes[id] = sz
		if sz < BASE_FONT: shrunk_labels.append(id)

func _text_color_for(fill: Color) -> Color:
	var lum := 0.299 * fill.r + 0.587 * fill.g + 0.114 * fill.b
	return CREAM if lum < 0.42 else INK

func _draw() -> void:
	if specs.is_empty(): return
	var font := ThemeDB.fallback_font
	# panel
	draw_rect(Rect2(Vector2.ZERO, size), PANEL_BG)
	draw_rect(Rect2(Vector2(6, 6), size - Vector2(12, 12)), Color(0.45, 0.33, 0.18), false, 3.0)
	# deckled cream sheet edges just inside the panel rim
	var dw := 15.0
	var dstrips := [Rect2(0, 0, size.x, dw), Rect2(0, size.y - dw, size.x, dw), Rect2(0, 0, dw, size.y), Rect2(size.x - dw, 0, dw, size.y)]
	for di in dstrips.size():
		draw_colored_polygon(PK.torn_points(dstrips[di], 42000 + di, 3.0, 46.0), Color(PK.CREAM_LIGHT, 0.55))
	# title + close hint
	draw_string(font, Vector2(0, 52), "MAP OF THE VALLEY", HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, CREAM)
	var hint := "M / X / Esc — close"
	var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(font, Vector2(size.x - hw - 28, 52), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.85, 0.78, 0.62))
	# connecting lines first, under the boxes
	for pr in pairs:
		var a: Rect2 = _box_rect(String(pr[0]))
		var b: Rect2 = _box_rect(String(pr[1]))
		draw_line(a.get_center(), b.get_center(), Color(0.62, 0.50, 0.32), 3.0)
	# boxes
	for id in specs:
		var r := _box_rect(id)
		var spec: Dictionary = specs[id]
		var fill: Color = spec.get("ground", Color(0.74, 0.62, 0.40))
		var is_cur: bool = id == current_box
		if is_cur: fill = Color(0.98, 0.72, 0.30)
		draw_colored_polygon(PK.torn_points(r, 43000 + int(abs(id.hash()) % 10000), 2.0, 26.0), fill)
		draw_rect(r, GOLD if is_cur else Color(0.30, 0.20, 0.10), false, 4.0 if is_cur else 2.0)
		# exit ticks: small cream marks on the edges where this
		# area's exit triggers sit along its boundary
		for tk in ticks.get(id, []):
			var dir: Vector2i = tk["dir"]
			var frac: float = tk["frac"]
			var p := Vector2.ZERO
			var q := Vector2.ZERO
			if dir == Vector2i(0, -1):
				p = Vector2(r.position.x + frac * r.size.x, r.position.y)
				q = p + Vector2(0, -8)
			elif dir == Vector2i(0, 1):
				p = Vector2(r.position.x + frac * r.size.x, r.position.y + r.size.y)
				q = p + Vector2(0, 8)
			elif dir == Vector2i(-1, 0):
				p = Vector2(r.position.x, r.position.y + frac * r.size.y)
				q = p + Vector2(-8, 0)
			elif dir == Vector2i(1, 0):
				p = Vector2(r.position.x + r.size.x, r.position.y + frac * r.size.y)
				q = p + Vector2(8, 0)
			draw_line(p, q, CREAM, 3.0)
		# name
		var text := MapDataScr.map_name(id, specs)
		var sz: int = int(label_sizes.get(id, BASE_FONT))
		var tc := _text_color_for(fill)
		draw_string(font, Vector2(r.position.x, r.get_center().y + sz * 0.36),
			text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, sz, tc)
	# current-area marker: gold chevron above the box, dot inside it
	if pos.has(current_box):
		var r := _box_rect(current_box)
		var cx := r.get_center().x
		var tri := PackedVector2Array([Vector2(cx - 10, r.position.y - 16),
			Vector2(cx + 10, r.position.y - 16), Vector2(cx, r.position.y - 4)])
		draw_colored_polygon(tri, GOLD)
		if player_rel.x >= 0.0:
			var dot := r.position + Vector2(player_rel.x * r.size.x, player_rel.y * r.size.y)
			draw_circle(dot, 9.0, INK)
			draw_circle(dot, 6.5, GOLD)
	# footer: where you are, in words
	var foot := "YOU ARE HERE: %s" % current_full_name
	if inside_name != "":
		foot += "  —  inside: %s" % inside_name
	draw_string(font, Vector2(0, size.y - 24), foot, HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, GOLD)
