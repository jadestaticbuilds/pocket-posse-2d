extends RefCounted
## Pocket Posse — MAP data (Dec 27, 2026, George's ask: "a reference of
## where I am in relation to the boundaries; doesn't need to be very
## specific"). The schematic is DERIVED from the real geography data,
## never hand-drawn: outdoor areas are Areas.all() minus interiors,
## plus Home Valley (hand-built in world.gd, so its spec is supplied
## here with its real north-exit triggers injected — the same tiles
## world.check_triggers walks through).
##
## Layout rule: a trigger sitting on an area's north edge leads to the
## area placed one grid step north, and likewise for S/E/W. Edges are
## walked both ways (the reverse step is the opposite direction), so
## an area reached through a building door — Echo Cave, entered from
## Echo Gulch — still places, off its own south-edge exit triggers.
## BFS runs from Home Valley. If a wanted cell is already taken, the
## area takes the nearest free cell and is recorded in `displaced`;
## anything the graph never reaches goes in a tidy overflow row along
## the bottom and is recorded in `overflow`. Nothing is silently
## dropped: qa_map asserts every outdoor area appears exactly once.
class_name MapData

const AreaData = preload("res://game/areas.gd")

# Short labels for the map boxes (full names live in the specs and are
# used for the YOU ARE HERE footer). Anything not listed here uses its
# spec name with a leading "The " stripped.
const SHORT_NAMES := {
	"old_stage_road": "Old Stage Road",
	"saguaro_stand": "Saguaro Stand",
	"millpond": "Millpond",
	"preserve": "Preserve",
	"mesa_climb": "Mesa Climb",
	"mesa_top": "Mesa Top",
	"vesper_flats": "Vesper Flats",
	"storm_plains": "Storm Plains",
	"rail_line": "Rail Line",
	"county_fair": "County Fair",
	"high_noon": "High Noon",
	"living_mountain": "Living Mountain",
	"critter_ranch": "Critter Ranch",
	"echo_cave_upper": "Cave Upper",
	"echo_cave_deep": "Cave Deep",
	"canyon_walls": "Cottonwood",
}

static func home_valley_spec() -> Dictionary:
	# Mirrors world.gd: 40x44, north-edge exit tiles (19,1)/(20,1) walk
	# to the Old Stage Road (arrival one tile south, at row 27 there).
	return {"id": "home_valley", "name": "Home Valley", "cols": 40, "rows": 44,
		"ground": Color(0.74, 0.60, 0.37), "dark": false,
		"triggers": [
			{"tile": Vector2i(19, 1), "to": "old_stage_road", "spawn": Vector2i(19, 27)},
			{"tile": Vector2i(20, 1), "to": "old_stage_road", "spawn": Vector2i(20, 27)}]}

static func outdoor_specs() -> Dictionary:
	var out := {}
	out["home_valley"] = home_valley_spec()
	var all := AreaData.all()
	for id in all:
		var s: Dictionary = all[id]
		if bool(s.get("interior", false)): continue
		out[id] = s
	return out

static func map_name(id: String, specs: Dictionary) -> String:
	if SHORT_NAMES.has(id): return String(SHORT_NAMES[id])
	var n := String(specs.get(id, {}).get("name", id))
	if n.begins_with("The "): n = n.substr(4)
	return n

# Which edge of an area a trigger tile sits on, as a grid step
# (north = (0,-1)). Border rows/cols are walls; exit triggers sit one
# tile inside them, or on the last walkable row/col — hence <=1 and
# >= size-2. Interior triggers (e.g. the Preserve's canyon-mouth gate)
# return ZERO and form no map edge.
static func edge_dir(tile: Vector2i, cols: int, rows: int) -> Vector2i:
	if tile.y <= 1: return Vector2i(0, -1)
	if tile.y >= rows - 2: return Vector2i(0, 1)
	if tile.x <= 1: return Vector2i(-1, 0)
	if tile.x >= cols - 2: return Vector2i(1, 0)
	return Vector2i.ZERO

static func _add_edge(edges: Dictionary, a: String, b: String, dir: Vector2i) -> void:
	var list: Array = edges[a]
	for e in list:
		if String(e["to"]) == b and Vector2i(e["dir"]) == dir: return
	list.append({"to": b, "dir": dir})

# id -> [{to, dir}] — every trigger link between two outdoor areas,
# stored in both directions (reverse carries the opposite step).
static func build_edges(specs: Dictionary) -> Dictionary:
	var edges := {}
	for id in specs: edges[id] = []
	for id in specs:
		var s: Dictionary = specs[id]
		for t in s.get("triggers", []):
			var to := String(t["to"])
			if to == id or not specs.has(to): continue
			var dir := edge_dir(Vector2i(t["tile"]), int(s["cols"]), int(s["rows"]))
			if dir == Vector2i.ZERO: continue
			_add_edge(edges, id, to, dir)
			_add_edge(edges, to, id, -dir)
	return edges

# Exit ticks for one area: [{dir, frac}] — one per edge trigger tile,
# frac = position along that edge (0..1), so the map can mark where
# the area's exits actually sit on its boundary.
static func exit_ticks(id: String, specs: Dictionary) -> Array:
	var out: Array = []
	if not specs.has(id): return out
	var s: Dictionary = specs[id]
	var cols := int(s["cols"]); var rows := int(s["rows"])
	for t in s.get("triggers", []):
		var to := String(t["to"])
		if to == id or not specs.has(to): continue
		var tile := Vector2i(t["tile"])
		var dir := edge_dir(tile, cols, rows)
		if dir == Vector2i.ZERO: continue
		var frac := 0.5
		if dir.y != 0: frac = float(tile.x) / maxf(1.0, float(cols - 1))
		else: frac = float(tile.y) / maxf(1.0, float(rows - 1))
		out.append({"dir": dir, "frac": frac})
	return out

# When the wanted cell is taken, slide along the edge the area hangs
# from: for a north/south link, try the cells either side of the want
# (same row — the area stays on its side of the link); for an east/
# west link, the cells above/below it (same column). Then one step
# further out, then the diagonals, then a plain ring search. This
# keeps the schematic compact and roughly truthful (the Critter Ranch
# slides west along Home Valley's north row; Vesper Flats slides
# north up Alto Mesa's west column instead of pushing the whole
# storm chain a column wider).
static func _nearest_free(want: Vector2i, occupied: Dictionary, dir: Vector2i) -> Vector2i:
	var pa := Vector2i(dir.y, -dir.x) # perpendicular, first choice
	var pb := Vector2i(-dir.y, dir.x)
	var cands: Array[Vector2i] = [pa, pb, dir, pa + dir, pb + dir, pa - dir, pb - dir, -dir]
	for off in cands:
		var c := want + off
		if not occupied.has(c): return c
	for r in range(1, 8):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r: continue
				var c := want + Vector2i(dx, dy)
				if not occupied.has(c): return c
	return want + Vector2i(8, 0) # unreachable in a 24-area world; kept total

# BFS layout from Home Valley.
# Returns {pos: {id: Vector2i}, displaced: [ids], overflow: [ids],
#          bounds: Rect2i} — overflow areas are placed in a row just
# below the BFS bounds (y = bounds.end.y), left to right.
static func compute_layout(specs: Dictionary, edges: Dictionary) -> Dictionary:
	var pos := {"home_valley": Vector2i.ZERO}
	var occupied := {Vector2i.ZERO: "home_valley"}
	var displaced: Array = []
	var queue: Array = ["home_valley"]
	while not queue.is_empty():
		var cur: String = String(queue.pop_front())
		for e in edges.get(cur, []):
			var to := String(e["to"])
			if pos.has(to): continue
			var want: Vector2i = Vector2i(pos[cur]) + Vector2i(e["dir"])
			var cell := want
			if occupied.has(cell):
				cell = _nearest_free(want, occupied, Vector2i(e["dir"]))
				displaced.append(to)
			pos[to] = cell
			occupied[cell] = to
			queue.append(to)
	var minx := 0; var miny := 0; var maxx := 0; var maxy := 0
	for id in pos:
		var p: Vector2i = pos[id]
		minx = mini(minx, p.x); miny = mini(miny, p.y)
		maxx = maxi(maxx, p.x); maxy = maxi(maxy, p.y)
	var overflow: Array = []
	for id in specs:
		if not pos.has(id): overflow.append(id)
	overflow.sort()
	var ox := minx
	for id in overflow:
		pos[id] = Vector2i(ox, maxy + 1)
		ox += 1
	if not overflow.is_empty():
		maxx = maxi(maxx, ox - 1); maxy += 1
	return {"pos": pos, "displaced": displaced, "overflow": overflow,
		"bounds": Rect2i(minx, miny, maxx - minx + 1, maxy - miny + 1)}

static func compute_all() -> Dictionary:
	var specs := outdoor_specs()
	var edges := build_edges(specs)
	var layout := compute_layout(specs, edges)
	# Unique undirected link pairs for the connecting lines.
	var pairs: Array = []
	var seen := {}
	for a in edges:
		for e in edges[a]:
			var b := String(e["to"])
			var key: String = a + "|" + b if a < b else b + "|" + a
			if seen.has(key): continue
			seen[key] = true
			pairs.append([a, b])
	return {"specs": specs, "edges": edges, "pairs": pairs,
		"pos": layout["pos"], "displaced": layout["displaced"],
		"overflow": layout["overflow"], "bounds": layout["bounds"]}

# Where the player is, in map terms. Outdoors: the area itself.
# Indoors: the parent town (via the interior's exit trigger) plus the
# interior's own name, so the map can say "inside: <name>".
static func resolve(area_id: String) -> Dictionary:
	if area_id == "home_valley":
		return {"box": "home_valley", "inside": "", "interior": false}
	var all := AreaData.all()
	var s: Dictionary = all.get(area_id, {})
	if s.is_empty():
		return {"box": "home_valley", "inside": "", "interior": false}
	if bool(s.get("interior", false)):
		var parent := ""
		var tr: Array = s.get("triggers", [])
		if not tr.is_empty(): parent = String(tr[0]["to"])
		return {"box": parent, "inside": String(s.get("name", area_id)), "interior": true}
	return {"box": area_id, "inside": "", "interior": false}

# The player's position inside an area, as a 0..1 fraction of its
# tile grid — where the dot goes inside the area's map box.
static func player_rel(tile: Vector2i, cols: int, rows: int) -> Vector2:
	return Vector2((float(tile.x) + 0.5) / maxf(1.0, float(cols)),
		(float(tile.y) + 0.5) / maxf(1.0, float(rows)))
