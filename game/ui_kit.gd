class_name UIKit
extends RefCounted
## Shared UI helpers (Jan 1, 2027) — the ONE place panels and
## buttons get their viewport safety and their selection look.
##
## Why this exists: panels were positioned by hand-tuned anchor
## offsets and nothing checked the result against the viewport. A
## Control's rendered size is max(anchor rect, combined minimum
## size), so one unwrapped long Label silently grew the Rest
## House menu past the right edge of the screen (George's phone
## screenshot, Jan 1, 2027: "Rest until m...", "Head bac...").
## And every Button used the untouched default theme, whose focus
## indication is a faint outline in the same colour as the text —
## the selected row was indistinguishable at phone size.
##
## The docs-endorsed base stays anchors + containers (Godot 4
## docs, "Size and anchors" / "Multiple resolutions"); note that
## with stretch aspect = Expand the visible size is NOT the
## 1280x720 base, so get_viewport_rect() is the runtime ground
## truth and the clamp below is the safety net on top of the
## anchor layout.

const SEL_BG := Color(0.16, 0.10, 0.05, 0.97) # world name-plate brown
const SEL_TEXT := Color(0.98, 0.93, 0.80) # world name-plate cream

## The one selection treatment for every choice list/menu in the
## game: the focused button becomes a dark bar with cream text —
## the same contrast as the floating name plates, which read well
## on George's phone. Unselected rows keep the stock look. Focus
## is what ui_accept activates, so what LOOKS selected IS what a
## confirm press will choose.
static func style_button(b: Button) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = SEL_BG
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	b.add_theme_stylebox_override("focus", sb)
	b.add_theme_color_override("font_focus_color", SEL_TEXT)

## Clamp a panel fully inside the visible viewport with a margin,
## once its contents have laid out (two frames: containers settle
## their minimum sizes a frame after the panel is shown). Safe to
## call fire-and-forget every time a panel opens; a panel closed
## again before the frames pass is left alone.
static func clamp_panel(c: Control, margin: float = 16.0) -> void:
	if c == null or not is_instance_valid(c):
		return
	var tree := c.get_tree()
	if tree == null:
		return
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(c) or not c.visible:
		return
	var vp := c.get_viewport_rect().size
	var r := c.get_global_rect()
	var pos := r.position
	pos.x = clampf(pos.x, margin, maxf(margin, vp.x - margin - r.size.x))
	pos.y = clampf(pos.y, margin, maxf(margin, vp.y - margin - r.size.y))
	if pos != r.position:
		c.set_global_position(pos)

## Clamp a rect of `size` at `pos` fully inside `bounds`, moving it
## the minimum amount. The maxf guard keeps a rect larger than the
## bounds pinned at the bounds' origin instead of inverting the
## clamp range. Pure math, shared by clamp_panel above and by
## world.gd's floating name plates (Jan 1, 2027 label fix), which
## live in world space and must fit inside the camera's view rect.
static func clamp_pos_into(pos: Vector2, size: Vector2, bounds: Rect2) -> Vector2:
	return Vector2(
		clampf(pos.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x - size.x)),
		clampf(pos.y, bounds.position.y, maxf(bounds.position.y, bounds.end.y - size.y)))
