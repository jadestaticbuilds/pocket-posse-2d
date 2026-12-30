extends RefCounted
## Paper Storybook shared toolkit (live since the Dec 30, 2026 conversion).
## Static draw helpers used by the world/battle drawers to render the
## cut-paper collage look: torn edges with SEEDED deterministic jitter
## (stable between redraws), cream underlays at joins, layered soft
## "paper-lift" shadows. All drawing happens on the caller's CanvasItem
## during its _draw(). Nothing here touches gameplay state.

const CREAM := Color(0.96, 0.90, 0.76)
const CREAM_LIGHT := Color(0.99, 0.95, 0.84)
const SHADOW_COL := Color(0.20, 0.11, 0.05)

static func _rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r

# Perimeter points of a rect with seeded jitter — a hand-torn edge.
# Corners stay near-true so pieces still tile and meet.
static func torn_points(r: Rect2, seed: int, amp: float = 3.0, step: float = 30.0) -> PackedVector2Array:
	var rng := _rng(seed)
	var pts := PackedVector2Array()
	var corners := [r.position, r.position + Vector2(r.size.x, 0.0),
		r.position + r.size, r.position + Vector2(0.0, r.size.y)]
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		var n := maxi(1, int(a.distance_to(b) / step))
		for i in n:
			var p := a.lerp(b, float(i) / float(n))
			if i > 0:
				p += Vector2(rng.randf_range(-amp, amp), rng.randf_range(-amp, amp))
			pts.append(p)
	return pts

# Superellipse "blob" points — rounded hand-cut shapes (torsos, hat
# brims, platform mounds). n=2 is an ellipse, n=4 a rounded rect.
# Jitter is RADIAL ONLY (each point scaled along its own ray from the
# centre): independent x/y jitter let neighbouring points on flat
# blobs (hat brims, boots) cross each other, producing self-
# intersecting polygons the renderer refused to triangulate — the
# piece silently never drew, for whichever per-instance seeds rolled
# badly. Radial scaling keeps every vertex on its own ray, in strict
# angular order, so the polygon is always simple. (Fix Dec 30, 2026,
# found by the conversion gate run: triangulation errors at
# PersonDrawer brim/band/boot blobs.)
static func blob_points(center: Vector2, rx: float, ry: float, seed: int, amp: float = 1.4, n: float = 3.0, count: int = 22) -> PackedVector2Array:
	var rng := _rng(seed)
	var jamp := clampf(amp / maxf(minf(rx, ry), 0.001), 0.0, 0.4)
	var pts := PackedVector2Array()
	for i in count:
		var t := TAU * float(i) / float(count)
		var c := cos(t)
		var s := sin(t)
		var x := rx * signf(c) * pow(absf(c), 2.0 / n)
		var y := ry * signf(s) * pow(absf(s), 2.0 / n)
		pts.append(center + Vector2(x, y) * (1.0 + rng.randf_range(-jamp, jamp)))
	return pts

static func ellipse_points(center: Vector2, rx: float, ry: float, count: int = 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in count:
		var a := TAU * float(k) / float(count)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

# Soft shadow: layered, slightly growing silhouettes fake the blur.
static func draw_soft_shadow_rect(ci: CanvasItem, r: Rect2, offset: Vector2, seed: int) -> void:
	for i in range(3, 0, -1):
		var rr := Rect2(r.position + offset * (float(i) / 3.0), r.size).grow(float(i) * 1.2)
		ci.draw_colored_polygon(torn_points(rr, seed + 55, 3.0), Color(SHADOW_COL, 0.055))

static func draw_soft_ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, alpha: float = 0.20) -> void:
	for i in range(3, 0, -1):
		var f := 1.0 + 0.16 * float(i - 1)
		ci.draw_colored_polygon(ellipse_points(center, rx * f, ry * f), Color(SHADOW_COL, alpha / 3.0))

# A raised paper piece: soft offset shadow + cream underlay + torn fill.
static func draw_piece(ci: CanvasItem, r: Rect2, col: Color, seed: int, amp: float = 2.5, shadow: bool = true) -> void:
	if shadow:
		draw_soft_shadow_rect(ci, r, Vector2(5, 7), seed)
	ci.draw_colored_polygon(torn_points(r.grow(2.2), seed + 101, amp), CREAM)
	ci.draw_colored_polygon(torn_points(r, seed, amp), col)

# A flat ground piece: cream seam showing around the fill, no shadow.
static func draw_ground_piece(ci: CanvasItem, r: Rect2, col: Color, seed: int) -> void:
	ci.draw_colored_polygon(torn_points(r.grow(3.0), seed + 101, 4.0, 44.0), CREAM)
	ci.draw_colored_polygon(torn_points(r, seed, 4.0, 44.0), col)
