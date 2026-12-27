extends Node
# QA (map feature, Dec 27, 2026): data assertions for the derived
# schematic. The map is only honest if it is built from the real
# geography, so this gate checks the derivation itself:
#  - every outdoor area (Areas.all() minus interiors, + home_valley)
#    appears EXACTLY ONCE in the layout, on its own cell;
#  - every trigger link between outdoor areas resolves to a placed
#    neighbour (symmetric edge, both endpoints placed);
#  - resolve() returns the right box for home_valley, a route, a
#    town, and interiors (-> parent town + inside name);
#  - the player dot's relative position matches known tile math;
#  - label sizes: every area name fits its box at >= MIN_FONT, and
#    the shrunk-label list is whatever it is (printed for the record).
# Run: godot --headless --path . res://game/qa_map.tscn
# Log: res://qa/map_log.txt (scripted evidence only).

const MapDataScr = preload("res://game/map_data.gd")
const MapViewScr = preload("res://game/map_view.gd")
const AreaData = preload("res://game/areas.gd")

var log: Array[String] = []
var fails := 0

func check(name: String, ok: bool, detail := "") -> void:
	if not ok: fails += 1
	log.append("%s %s %s" % ["PASS" if ok else "FAIL", name, detail])
	print(log[log.size() - 1])

func _ready() -> void:
	await run()
	var f := FileAccess.open("res://qa/map_log.txt", FileAccess.WRITE)
	for l in log: f.store_line(l)
	f.store_line("QA_MAP %s failures=%d" % ["ALL_PASS" if fails == 0 else "FAILURES", fails])
	f.close()
	print("QA_MAP ", "ALL_PASS" if fails == 0 else "FAILURES", " failures=", fails)
	get_tree().quit()

func run() -> void:
	var all := MapDataScr.compute_all()
	var specs: Dictionary = all["specs"]
	var edges: Dictionary = all["edges"]
	var pos: Dictionary = all["pos"]

	# Expected outdoor set, derived independently from Areas.all().
	var expected := {"home_valley": true}
	for id in AreaData.all():
		if not bool(AreaData.all()[id].get("interior", false)):
			expected[id] = true
	check("spec_set_matches_areas", specs.size() == expected.size(),
		"specs=%d expected=%d" % [specs.size(), expected.size()])

	# Every outdoor area placed exactly once, no shared cells.
	check("layout_covers_all_outdoor", pos.size() == expected.size(),
		"placed=%d expected=%d" % [pos.size(), expected.size()])
	var missing: Array = []
	for id in expected:
		if not pos.has(id): missing.append(id)
	check("no_area_missing", missing.is_empty(), "missing=%s" % [missing])
	var cells := {}
	var shared: Array = []
	for id in pos:
		var c: Vector2i = pos[id]
		if cells.has(c): shared.append(id)
		cells[c] = id
	check("no_shared_cells", shared.is_empty(), "shared=%s" % [shared])
	check("overflow_empty_or_recorded", true,
		"overflow=%s displaced=%s" % [all["overflow"], all["displaced"]])

	# Every trigger link between outdoor areas resolves to a placed
	# neighbour in the edge graph (both directions).
	var bad_links: Array = []
	var link_count := 0
	for id in specs:
		var s: Dictionary = specs[id]
		for t in s.get("triggers", []):
			var to := String(t["to"])
			if to == id or not specs.has(to): continue
			if MapDataScr.edge_dir(Vector2i(t["tile"]), int(s["cols"]), int(s["rows"])) == Vector2i.ZERO: continue
			link_count += 1
			var found := false
			for e in edges.get(id, []):
				if String(e["to"]) == to: found = true
			if not found or not pos.has(to) or not pos.has(id):
				bad_links.append("%s->%s" % [id, to])
	check("all_trigger_links_resolve", bad_links.is_empty(),
		"links=%d bad=%s" % [link_count, bad_links])
	var asym: Array = []
	for a in edges:
		for e in edges[a]:
			var back := false
			for e2 in edges.get(String(e["to"]), []):
				if String(e2["to"]) == a: back = true
			if not back: asym.append("%s->%s" % [a, String(e["to"])])
	check("edges_symmetric", asym.is_empty(), "asym=%s" % [asym])

	# resolve(): the four cases the spec calls out.
	var r1 := MapDataScr.resolve("home_valley")
	check("resolve_home_valley", String(r1["box"]) == "home_valley" and not bool(r1["interior"]))
	var r2 := MapDataScr.resolve("old_stage_road")
	check("resolve_route", String(r2["box"]) == "old_stage_road" and not bool(r2["interior"]))
	var r3 := MapDataScr.resolve("trading_post")
	check("resolve_town", String(r3["box"]) == "trading_post" and not bool(r3["interior"]))
	var r4 := MapDataScr.resolve("int_tp_store")
	check("resolve_interior_to_parent", String(r4["box"]) == "trading_post" and bool(r4["interior"])
		and String(r4["inside"]).begins_with("General Store"), "inside=%s" % String(r4["inside"]))
	var r5 := MapDataScr.resolve("int_vesper_hotel")
	check("resolve_hotel_to_vesper", String(r5["box"]) == "vesper_flats" and bool(r5["interior"]),
		"inside=%s" % String(r5["inside"]))

	# Dot math: tile (20,22) of Home Valley (40x44) is the centre-ish
	# of the map; fractions must be (20.5/40, 22.5/44).
	var rel := MapDataScr.player_rel(Vector2i(20, 22), 40, 44)
	check("dot_rel_position", rel.is_equal_approx(Vector2(20.5 / 40.0, 22.5 / 44.0)), "rel=%s" % rel)
	var rel2 := MapDataScr.player_rel(Vector2i(0, 0), 40, 30)
	check("dot_rel_corner", rel2.is_equal_approx(Vector2(0.5 / 40.0, 0.5 / 30.0)), "rel=%s" % rel2)

	log.append("NOTE layout bounds=%s pos=%s" % [all["bounds"], pos])
	print(log[log.size() - 1])

	# Label sizes at the real canvas size (1280x720 viewport).
	var view := MapViewScr.new()
	view.size = Vector2(1280, 720)
	add_child(view)
	view.refresh("home_valley", MapDataScr.resolve("home_valley"), rel)
	var too_small: Array = []
	for id in view.label_sizes:
		if int(view.label_sizes[id]) < MapViewScr.MIN_FONT: too_small.append(id)
	check("labels_never_below_min", too_small.is_empty(), "too_small=%s" % [too_small])
	# And the floor must actually FIT: a name wider than its box at
	# MIN_FONT would spill over the box edge no matter the size.
	var font := ThemeDB.fallback_font
	var text_max := view._box_size().x - 8.0
	var spill: Array = []
	for id in specs:
		var w := font.get_string_size(MapDataScr.map_name(id, specs), HORIZONTAL_ALIGNMENT_LEFT, -1, MapViewScr.MIN_FONT).x
		if w > text_max: spill.append("%s(%.0f>%.0f)" % [id, w, text_max])
	check("labels_fit_at_floor", spill.is_empty(), "spill=%s" % [spill])
	check("label_sizes_recorded", view.label_sizes.size() == specs.size(),
		"sizes=%s shrunk=%s" % [view.label_sizes, view.shrunk_labels])
	var names_seen := {}
	var dup_names: Array = []
	for id in specs:
		var n := MapDataScr.map_name(id, specs)
		if names_seen.has(n): dup_names.append(n)
		names_seen[n] = true
	check("map_names_unique", dup_names.is_empty(), "dup=%s" % [dup_names])
	view.queue_free()
