extends Node
## QA screenshot harness (Xvfb) — LABEL FIX verification (Jan 1, 2027).
## Boots the real Home Valley world, parks the player/camera at fixed
## spots where floating name plates cross the view edge, screenshots,
## and prints a per-plate invariant report computed from first
## principles (camera centre + viewport/zoom — the same ground truth
## the fix uses, recomputed independently here):
##   LABELFIX <shot> <tag> plate="..." base=(x,y) pos=(x,y) fully_in=.. moved=..
##   LABELFIX <shot> <tag> RESULT PASS|FAIL cut=N overlaps=N moved_unneeded=N
## PASS (after) means: every plate intersecting the view is FULLY
## inside it, no two view plates overlap, and no plate whose base
## rect was already fully inside moved at all.
##   godot --path . res://game/qa_labelfix.tscn -- --labelfix <shot> <tag>
##   shots: west | east | george | mid     tag: before | after
## Saves res://qa/labelfix_<shot>_<tag>.png

var shot := "west"
var tag := "before"
const TILE := 48
# player tiles per shot:
#  west   (28,33) — camera near Rest House; Field Station + Sage
#                   plates cross the LEFT view edge (George's cut).
#  east   (22,36) — Rest House + Nettie plates cross the RIGHT edge.
#  george (31,40) — George's exact screenshot spot, Rest House front:
#                   two plates slide to the left edge, three stay put.
#  mid    (20,14) — Route 1: June + both signs fully inside; control
#                   shot, nothing may move.
const SPOTS := {
	"west": Vector2i(28, 33),
	"east": Vector2i(22, 36),
	"george": Vector2i(31, 40),
	"mid": Vector2i(20, 14),
}

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--labelfix")
	if i >= 0 and i + 2 < args.size():
		shot = args[i + 1]
		tag = args[i + 2]
	GS.qa_mode = true
	GS.area = "town"
	GS.time_min = 701 # 11:41 — the clock in George's screenshot
	var tile: Vector2i = SPOTS.get(shot, Vector2i(28, 33))
	GS.player_pos = Vector2(tile.x * TILE + 24, tile.y * TILE + 40)
	GS.player_facing = "up"
	var w = load("res://game/world.tscn").instantiate()
	add_child(w)
	await get_tree().create_timer(1.0).timeout
	w.player.position = GS.player_pos
	w.camera.position = w.player.position
	w.camera.reset_smoothing()
	# let the per-frame label fit (after-fix) settle on the final view
	await get_tree().create_timer(0.6).timeout
	_report(w)
	await _snap()

func _view_rect(w) -> Rect2:
	var center: Vector2 = w.camera.get_screen_center_position()
	var vsize: Vector2 = w.get_viewport_rect().size / w.camera.zoom
	return Rect2(center - vsize * 0.5, vsize)

func _report(w) -> void:
	var view := _view_rect(w)
	var plates: Array = []
	for child in w.get_children():
		if child is Label and child.has_meta("float_label"):
			plates.append(child)
	var cut := 0
	var overlaps := 0
	var moved_unneeded := 0
	var seen: Array[Rect2] = []
	for l in plates:
		var r := Rect2(l.position, l.size)
		var has_base: bool = l.has_meta("label_base")
		var base: Vector2 = l.position
		if has_base:
			base = l.get_meta("label_base")
		var base_r := Rect2(base, l.size)
		var intersects_view := r.intersects(view)
		var fully_in := view.encloses(r)
		var moved: bool = has_base and l.position != base
		if intersects_view and not fully_in:
			cut += 1
		# "unneeded" move = the plate was already fully inside the
		# margin-shrunk view (the fix's own definition of "not near
		# an edge") and still moved.
		var fit := view.grow(-8.0 / w.camera.zoom.x)
		if has_base and fit.encloses(base_r) and moved:
			moved_unneeded += 1
		if intersects_view:
			for p in seen:
				if r.grow(1.0).intersects(p):
					overlaps += 1
			seen.append(r)
		print("LABELFIX %s %s plate=\"%s\" base=(%d,%d) pos=(%d,%d) in_view=%s fully_in=%s moved=%s" % [
			shot, tag, l.text, int(base.x), int(base.y), int(l.position.x), int(l.position.y),
			str(intersects_view), str(fully_in), str(moved)])
	var ok := cut == 0 and overlaps == 0 and moved_unneeded == 0
	print("LABELFIX %s %s RESULT %s cut=%d overlaps=%d moved_unneeded=%d plates=%d" % [
		shot, tag, "PASS" if ok else "FAIL", cut, overlaps, moved_unneeded, plates.size()])

func _snap() -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://qa")
	var img := get_viewport().get_texture().get_image()
	var path := "res://qa/labelfix_%s_%s.png" % [shot, tag]
	img.save_png(path)
	print("LABELFIX saved ", path)
	get_tree().quit()
