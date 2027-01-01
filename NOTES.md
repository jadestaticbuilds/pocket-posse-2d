# Pocket Posse 2D — Look Proof: Build Notes

## VALLEY MAP (Dec 27, 2026 — George's ask)

George: "Can you put a map in the game somewhere so I have a reference
of where I am in relation to the boundaries. Doesn't need to be very
specific." Shipped: a MAP entry in the pause menu (PARTY, MAP, SAVE,
TITLE, CLOSE) and the M key in the overworld (M/X/Esc closes). A
full-screen schematic panel (game/map_view.gd) drawn from data
derived by game/map_data.gd — never a hand-drawn picture.

**Derivation rule (the invariant)**: outdoor areas = Areas.all()
minus interiors + home_valley (hand spec in map_data.gd with its real
north-exit trigger tiles injected, the same tiles
world.check_triggers walks). A trigger on an area's N/S/E/W edge
(edge_dir: y<=1 north, y>=rows-2 south, x<=1 west, x>=cols-2 east;
interior triggers like the Preserve gate return ZERO and form no
edge) links to its target one grid step that way; edges are stored
both ways, so door-entered areas (Echo Cave, via its own south
triggers) still place. BFS from home_valley; a taken cell slides
along the edge it hangs from (perpendicular first — ranch slides
west along Home Valley's north row, Vesper Flats slides north up
Alto Mesa's west column); anything unplaced would go in a recorded
overflow row (none needed). Result: 24/24 areas on a 7x12 grid,
overflow=[], displaced=[critter_ranch, echo_cave_upper,
vesper_flats, county_fair]. resolve(): interiors highlight their
parent town (exit trigger's "to") and the footer adds "inside:
<name>". The current box is warm-highlighted with a gold chevron
and a dot at the player's relative tile position
((tile+0.5)/cols,rows) — position relative to the boundaries is
the whole point. Exit ticks mark each box edge where the area's
exit triggers sit. Boxes are filled with each area's own ground
colour; names are short map labels (full names in the footer),
26px base, shrunk per label to fit, floor 20px (7 labels shrink:
old_stage_road 21, trading_post 20, saguaro_stand 22, wetland_road
20, river_landing 21, living_mountain 20, critter_ranch 25; short
labels "Cave Upper"/"Cave Deep"/"Cottonwood"/"High Noon").

**State rule**: the map is a reference, not a place — mode "map"
blocks movement/encounters like every menu, and _process FREEZES
the game clock and the Storm Plains cycle while it is open. The
input gate proves clock/day/position/save-file are all untouched
across an open. HUD hides while the panel is open.

**QA**: qa_map.tscn (data gate: layout completeness, 91 trigger
links resolve + symmetric, resolve() x5, dot math, label fit at
floor) ALL_PASS; qa_map_input.tscn (input-only: Continue -> pause
-> MAP, M open/close, state untouched, walk resumes) ALL_PASS, 15
legs. Regression: qa_fixpass, qa_systems, qa_coldstart ALL_PASS,
spawn-walk 159/159, direction + spawn tests ALL_PASS. Screenshots
qa/map_home_valley.png + qa/map_trading_post.png; staged web build
cold-booted locally and the map opened in it with the M key
(qa/map_web_open.png). Staged pck 65,460,756 B / 5 parts, md5
ef4722b59cc039f972f6650162e38844, stitch MATCH; wasm unchanged
(83e2f97ab834d857572e3da40d56e70d, MATCH). Publish = browser upload
of web/ (parent's step, as usual).

## DOOR DRAWN-RECT MATCH (Dec 27, 2026 — live-build finding)
## DOOR DRAWN-RECT MATCH (Dec 27, 2026 — live-build finding)

**Bug**: door interaction matched on tile only. A building's drawn
door is centred on the building's centre line (BuildingDrawer:
local Rect2(w/2 - 17, h - 62, 34, 62)), which for an even-width
building falls ON a tile boundary — the Field Station's door spans
x 847-881 across tiles 17/18, but the tile match only ever named
column 18 (door tile (18,40) and (18,39)). A player hugging the
wall in front of the door's LEFT half (feet x 847-863, tile 17)
looked straight at the door, pressed interact, and got the
placeholder "Nothing much here. Just good country." NPCs never
had this bug: they also match on the probe point inside a grown
rect. Doors didn't.

**Fix** (`game/world.gd` only): new helper `_door_drawn_rect(b)`
derives each door's drawn rect from its building dict exactly as
BuildingDrawer draws it (tile-rect origin + (w/2 - 17, h - 62),
size 34x62) — no per-building hardcoding, so every door in every
area gets it. `_interact_at`'s door test is now: tile match OR
the tier's probe point inside the drawn rect grown by 10px (the
NPC growth). Two-tier order (near before far) and nearest-wins
are unchanged; NPCs are still tested before doors, banks/taps
before both.

**Regression leg** (`game/qa_coldstart_driver.gd`): new attempt 0,
`station_door_left_half_hug_offers_starter` — walk to tile
(17,41), pulse east to feet x ~851, hug the station wall facing
north, interact, require Sage's starter offer. The older door
approaches became fallbacks 1-3 (the full-tile-short block is now
guarded by `if not offered` like the others). PRE-FIX this leg
FAILED with the exact live symptom (hug pos (851.4, 1921.4),
facing tile (17,39), placeholder line; the fallback far-tier leg
then completed the run, legs_failed=1). POST-FIX the same
position (851.4, 1921.4) opens Sage's "Well now..." dialogue and
the gate is ALL_PASS.

**Suites re-run post-fix**: cold-start gate ALL_PASS
(legs_failed=0); spawn-walk 159/159 ALL_PASS; fixpass ALL_PASS
(failures=0); direction test ALL_PASS. (One pre-existing noise
line in the spawn-walk harness — a `test_mode` assignment error
inside qa_spawnwalk.gd's own test_point, in a file this fix does
not touch; the suite still tested all 159 points, failures=0.)

**Staged, NOT published**: re-exported and re-staged (pck
65,334,336 bytes / 5 parts, md5 46cc347b4085081867fc85c0d3881120,
stitch MATCH; wasm md5 83e2f97ab834d857572e3da40d56e70d, MATCH,
unchanged). Changed files vs the live build (pck md5
6cb636b31d4f7b18ab06e8f99fabea34): index.pck.0, index.pck.4 and
game.html (its pck size reference) only — parts 1-3 and all other
files byte-identical. Cold-boot of the exact staged files +
staged web cold-start test (qa/coldstart_web_test.py, local
server, fresh profile): starter_panel_found True, title/world/
starter-pick screenshots in qa/. Publishing is the parent's step.

## COLD-START STARTER BLOCKER FIX (Dec 27, 2026 — live-build report)

**Bug**: in a brand-new game, Prof. Sage never offered the starter.
Talking to Sage, Sadie, or the Field Station door from a cold start
produced only the placeholder line "Nothing much here. Just good
country." No starter → Old Cobb's gate → the published game could
not progress at all. (Stage 1's Sage wiring itself was fine.)

**Root cause** (`game/world.gd` `facing_tile()`): it computed
`tile_at(player.position + (0,-8))` and then stepped a FULL tile in
the facing direction. `player.position` is the feet point, and
collision stops the feet at the edge of whatever the player walked
into — inside the target's tile band for a 32×32 NPC rect, in the
next tile out for a full-tile building solid. The extra step
therefore overshot one tile PAST the target whenever the player
hugged it, which is the natural way to talk or open a door: a
hugged Field Station door read facing tile (18,38) instead of the
door tiles (18,40)/(18,39); Sage from the north read the station's
tile (18,35), from the east a tile beyond her; from the south she
is walled off by the station itself. `try_interact()` matched
nothing and fell through to the placeholder. Whether an approach
worked at all depended on which pixel of the final step the feet
stopped on (the ~3.6px window north of an NPC's rect straddles a
tile boundary), so the same approach could pass in one run and
fail in the next.

**Why QA missed it**: Gate A's input driver never hugged a target.
It stands a full tile south of doors (`use_door_tile`) and its
`face_target()` reads the REAL `facing_tile()` and performs a
back-off "dance" when it overshoots — a correction no player can
make, because the facing tile is invisible in play. Its own
comments recorded the overshoot ("reads one tile too far"). Gate A
also began from an injected save with a 5-member party, so the
cold-start empty-party Sage path was never the path under test;
the scripted playthroughs call `talk_to`/`_pick_starter` directly.

**Fix** (`game/world.gd` only): interaction now uses a point probe
— `facing_probe()` = feet + facing × 26px, and `facing_tile()` is
the tile containing that point. The probe lands in the target's
tile from every approach at every stop phase. `try_interact()`'s
NPC loop additionally accepts the probe inside the NPC's solid
rect grown by 10px (corner approaches). All other invariants
(spawn/probe collision, labels, keyboard menus, save confirm)
untouched.

**Regression gate** (new, `game/qa_coldstart.tscn`): a TRUE cold
start — boot deletes the save and writes nothing; input only;
title → New Game → hug the Field Station door → starter pick
(Embercalf) → hug Felix → 5 orbs → walk north past Old Cobb →
Old Stage Road. Runs at time_scale 1.0 on purpose (a sped-up
clock changes step size and can land the feet in the lucky part
of the overshoot window). Pre-fix it FAILS at the door leg with
the exact live symptom (hug pos (898, 1921.4), facing (18,38),
placeholder line); post-fix ALL_PASS. A one-off north-hug check
(Sage hugged from the north, feet at y=1641.9) also verified
post-fix: facing (18,34), starter offered. Log:
qa/coldstart_log.txt.

**Suites re-run post-fix**: cold-start gate ALL_PASS (headless and
xvfb); spawn-walk 159/159 ALL_PASS; direction test ALL_PASS;
spawn test ALL_PASS; Stage 1 scripted playthrough ALL_PASS (must
run under xvfb-run, NOT --headless: its title screenshot crashes
on the dummy renderer and aborts run_qa_title before
start_new_game — pre-existing, unrelated). Gate A: the first
post-fix run failed at the River Landing depot approach ("Could
not approach NPC: Depot Agent" → the Fair Junction ride and
everything downstream cascaded); a full re-run with the fix in
place passed ALL legs (legs_failed=0), including that ride, and
a targeted depot repro (interior spawn, Gate A's own talk_to)
reached the agent on attempt 0. Verdict: Gate A run variance,
not a regression from this fix — but Gate A remains a flaky
gate; trust it only as best-of-runs, and trust the cold-start
gate for the starter path specifically.

**Staged-build verification**: re-exported and re-staged
(pck 65,098,348 bytes / 5 parts, md5 88a8cd47…, stitch MATCH;
wasm md5 83e2f97a…, MATCH), then cold-booted from web/ in a fresh
Playwright profile and driven with keyboard input only
(qa/coldstart_web_test.py): title → New Game → hug the station
wall → probe west in pulses with E (interact-only key; Z/Enter
would also fire ui_accept and could press the focused starter
button) → Sage's starter panel reached and screenshotted
(qa/coldstart_staged_starter_pick.png). Open-loop hold timings
do NOT work for this: under SwiftShader the game clock runs at
a variable fraction of real time, so the same hold landed in
column 19 on one run and column 17 on the next — always probe
closed-loop in the web build.

## INTERACT REACH FIX — FAR TIER (Dec 27, 2026 — decisive live test)

**Question**: is the LIVE build fixed, or only the local staged
copy? Two fresh-profile live checks (Dec 27, ~8:30–8:52 AM ET)
still got the placeholder line from the door, Sage, and Felix,
while the local closed-loop web test passed.

**Byte verdict**: NOT a publish problem. Every file the live
site serves was fetched over HTTP and compared: all 17 files
byte-identical to the staged web/, pck stitch md5
88a8cd4754c215186e5583b294eb8b6b, 65,098,348 bytes, matching
game.html's reference and repo head 9e798879. The live build IS
the fixed build. (Headless Chromium on this VM cannot reach the
live URL — ERR_TUNNEL_CONNECTION_FAILED even via the egress
proxy — so the closed-loop test was run against a local server
serving the live-downloaded bytes; starter panel reached.)

**Real cause**: the 26px near probe only reaches across the
near half of the facing tile. Hug range works (both local tests
hug); a player who stops in the far half of the tile in front of
a target — a short tap, or an open-loop hold on a slow clock —
is in a dead zone and gets the placeholder from everything. The
live checkers stopped short; the local driver hugged. Both
results were correct reports of the same code.

**Fix** (`game/world.gd` only): `try_interact()` is now two
tiers over a shared `_interact_at(ft, probe)`. Near tier first
(feet + facing × 26px — hug behavior unchanged, nearest match
wins, no overshoot past a hugged target); far tier only when
near matched nothing (feet + facing × (TILE+2) = 50px — covers
every stop position inside the facing tile). A target beyond an
adjacent NPC is two tiles away, outside far reach, so it cannot
win over the adjacent one.

**Regression legs** (qa_coldstart_driver.gd): two full-tile-
short legs — the station door from deep in tile (18,41), and
Felix from the west edge of (26,31). Pre-fix both FAIL with the
exact live symptom (placeholder line); post-fix both PASS with
the real dialogue. Desktop cold-start gate ALL_PASS
(legs_failed=0); fixpass ALL_PASS; spawn-walk 159/159 ALL_PASS;
Gate A ran 43 PASS / 0 FAIL before a 900s timeout cut it before
its summary (documented flaky/long; no interact failures).
Staged web test (qa/coldstart_web_test.py) passes on the new
staged build.

**Staged, NOT published**: pck 65,333,712 bytes / 5 parts, md5
6cb636b31d4f7b18ab06e8f99fabea34, stitch MATCH; wasm md5
83e2f97ab834d857572e3da40d56e70d, MATCH (unchanged). Changed
parts vs the live build: index.pck.0 and index.pck.4 only
(parts 1–3 are byte-identical). Publishing is the parent's step.

## FLOATING LABEL SIZE FIX (Dec 26, 2026 — George's phone verdict in GameCast)

**Verdict**: the floating name labels over people and buildings were too
small to read on a phone (George could only read them by screenshotting
and zooming). The game renders inside GameCast's screen, narrower than
the full phone width, so label sizes err large.

**Treatment** (game/world.gd, shared helper `_float_label(text, size)`,
used by ALL floating-label sites — Stage 1 town builders, generic area
builders, generic NPCs, and `_make_sign`):
- Sizes: NPC names 13px → **30px**; building names 15px → **34px**;
  signs 14px → **30px** (roughly 2.3x across the board).
- Contrast: cream text (0.98, 0.93, 0.80) on a translucent dark-brown
  plate (0.16, 0.10, 0.05 @ 0.80 alpha), corner radius 7, content
  margins 12/5 — reads against sandy ground, keeps the frontier palette.
- Plates are fixed-size and centered on their anchor (NPC 280x44 above
  the head; building 380x50 above the roofline; sign 360x44).
- Sanity check: qa/stage1/area_home_valley.png rendered at 1280px and
  downscaled to 420px wide (GameCast screen scale) — "Sage's Field
  Station", "Prof. Elena Sage", "Sadie Larkin" all legible without
  zooming (qa/stage1/labels_phone_check.png).
- HUD clock text and dialogue/menu UI were NOT changed (panel UI, not
  floating labels).
- Sign plates auto-width to their text (font metrics at 30px, min
  360px) so long area signs never clip.

**Layout rule** (George, Dec 26, 2026, same verdict round): labels are
BIG and ALWAYS VISIBLE, but NEVER OVERLAP another label.
`_resolve_label_overlaps()` runs in `_ready` after all builders: labels
are placed topmost-anchor first; any plate intersecting an
already-placed plate (3px margin) is staggered to the nearest free
candidate near its anchor — down 56px steps first, then up, then
±170px diagonals, then further down to +448px — so plates stack like
signs on a post and stay attached to the person/building they name.
People and buildings are static, so placement-time resolution holds
for the whole visit; it covers every area through the shared builders.
Verified visually: Home Valley's Field Station cluster (sign + Sage +
building plate previously overlapped; now stacked with clear gaps) and
the High Noon Grounds (grounds sign over Sadie Larkin's plate, no
intersection). qa/stage1/area_home_valley.png, area_high_noon.png.

## SPAWN TRAP FIX + keyboard menus (Dec 26, 2026, urgent — found by GameCast verification)

**Bug**: New Game spawn was permanently trapped — no movement in any
direction (reproduced standalone: four 3-second keyboard holds, ~0%
pixel change).

**Root cause** (two halves, both in the shipped Stage 1 code):
1. `title.gd start_new_game()` spawned at (984, 1920) — feet exactly on
   the Field Station solid rect's south edge (rect tiles x14-21, y35-39
   → px y in [1680,1920), x in [672,1056)).
2. `world.gd` collision probe sampled at `np + (0,-6)`, ±10px in x. The
   6px upward offset is larger than one physics step (215/60 ≈ 3.58px),
   so from that spawn every probe sample landed inside the wall rect in
   all four directions, and since each step was rejected the position
   never advanced — an inescapable band along any wall's south edge,
   not just this spawn (a Continue/save parked flush against a wall
   would trap the same way).

**Fixes** (surgical; carry these forward into the full-game build):
- `game/title.gd`: spawn moved one tile south to (984, 1968), row 41,
  open ground south of the Field Station.
- `game/world.gd`: probe now samples at the feet themselves
  (`var probe := np`). Any standable position is escapable; walls still
  block correctly (spawn-test "up" drive stops with feet at the
  station's south edge, 46.6px). This also rescues any existing save
  parked at the old spawn — (984,1920) is not inside the rect, so it
  can simply walk away now.
- `game/world.gd run_dir_test(from_spawn)`: the direction test now
  drives FROM THE ACTUAL SPAWN instead of teleporting to an open
  street tile first (that teleport is why the old test passed while
  the bug shipped). New `--spawn-test` entry (via title.gd) runs it in
  spawn mode: asserts the spawn footprint is clear plus real
  displacement in all 4 directions. Logs:
  qa/stage1/spawn_test_log.txt, qa/stage1/dir_test_log.txt — both
  ALL_PASS (right/left 107.5, down 93.2 to the border fence, up 46.6
  to the station wall).

**Keyboard-reachable menus** (title/menus were pointer-only;
project sets emulate_mouse_from_touch=false): menus are Buttons, so
the fix is focus, not new input code. `game/game_state.gd` _ready adds
KEY_Z to the built-in ui_accept action (Enter/Space already there);
arrows navigate via the built-in ui_* focus actions. Focus is grabbed
on open and released on close: title New Game button (title.gd),
pause menu first button / party Close button / starter-pick first
button (world.gd, with gui_release_focus in close_menu, _pick_starter
and show_dialogue so Z advances dialogue instead of hitting a stale
button), and the first button of each battle menu (battle.gd
_menu_fresh flag in add_btn/clear_menu). Pointer behavior unchanged.
The staged build's boot screenshot shows New Game with the focus
highlight (qa/boot_stage1_fix.png).

**Re-verification**: scripted playthrough re-run PASSED end to end
(qa/stage1/playthrough_log.txt: starter → orbs 5 → battle caught,
party 2 → heal → save → reload verified). Plain headless boot clean.
Web export re-staged in web/ via tools/stage_web.py: wasm stitch md5
83e2f97ab834d857572e3da40d56e70d MATCH (engine unchanged); pck now
55,095,840 bytes in 5 parts, stitch md5 f0f7047274602c7dbb5cd104cc72f548
MATCH (pck grew from 33.7MB — the full-game workstream's assets ride
along in this same project). sw.js passes node --check. Cold-boot
test of the exact staged files PASSED (qa/boot_stage1_fix.png; only
console error is the known favicon 404). NOT uploaded — publishing is
the parent's step. (First export attempt failed because web-raw/ had
been deleted; the export needs the output directory to exist —
recreate it before exporting.)
- Pre-existing noise, untouched: the QA arg entry paths (--dir-test /
  --spawn-test / --qa-playthrough) print a remove_child error from
  change_scene_to_file called inside title._ready. It predates this
  fix, does not occur on the real button-press path, and all QA runs
  complete through it.



_Built Dec 26, 2026. Local only — nothing pushed or published. Publishing is handled centrally._

## MONSTER line · bold outline (Dec 26, 2026, George approved)

The line was rebuilt to George's verdicts: design language = **Fierce
Monster** (design round 2 winner), finish = **Style B bold outline**
(toon hard bands + inverted-hull outline), superseding the v1 cute line.

- **Models** (`~/workspace/pocket-posse-bake/`): `embercalf_monster.gd`
  reused as-is from design round 2; new `coalsteer_monster.gd` (heavier,
  horns thicker/longer, rock spreading spine→shoulders, chest ember
  cracks ~2× the calf's width: alpha-cut crust patches over an
  emission core + wide segments) and `emberbull_monster.gd` (heaviest,
  massive horns, full volcanic ridge, rock mantle over shoulders+chest,
  widest stance). Evolution = the landscape changes them; rock is grown
  geology, no worn gear; mature proportions, small eyes, no chibi.
- **Finish**: `monster_common.gd` style switch — `build("cartoon")`
  returns `toon_hard_tex.gdshader` materials (toon_hard's 3 bands +
  0.42 light scale, plus albedo-texture support so the hide gradient
  survives) and adds `outline.gdshader` hulls (width 0.016/0.020/0.024
  by stage) on every major part; tiny/emission parts opt out. Baked at
  512² by `bake_monster.gd`, downscaled to 256 cells with the
  premultiplied-alpha pass (`tools/assemble_monster.py`). 54 frames,
  same sheet/manifest format; pixel heights 226/224/225.
- **Game**: sheets + manifest swapped into `assets/`, title now
  "POCKET POSSE — MONSTER line · bold outline". Display heights and NPC
  homes unchanged (calf 190, Coalsteer 235 @ (430,300), Emberbull 275 @
  (−560,−300)). Direction test ALL PASS (scripted). QA shots
  `qa/shot_opening.png`, `qa/shot_walked.png`, `qa/shot_baked.png`
  (calf beside Emberbull) visually inspected.
- **Web**: export re-staged in `web/` — wasm stitch md5
  83e2f97ab834d857572e3da40d56e70d MATCH (engine binary unchanged), pck
  29,449,336 bytes, parts 13,171,585 / 13,171,585 / 3,106,166, stitch md5
  ea3e71b755f0c2a49091efda84b7d882 MATCH. Cold boot test of the exact
  staged files PASSED (`qa/boot_monster.png` — new title + monster calf
  rendered; only console error is the known favicon 404).
- **Publish state**: repo head verified a8f7e0b73b650e466026d1e917b53d8d1d0c710d
  (unchanged since the v1 publish). Upload of `web/` via the GitHub web
  UI (small commits, parts first, loader files last) is the remaining
  step — it needs the browser route; the connector cannot push binaries.
- Honest weaknesses: in side view the low-carried head tucks against the
  shoulder and reads small (the design was approved from down views);
  chest crack glow is partly occluded by the head/neck from the game's
  down camera (flank mantle stripes and foreleg ticks carry the ember
  read instead); toon bands facet the big torso masses into tonal
  patches in profile, as Style B did in round 1.

## BAKED look proof (Dec 26, 2026, George approved)

The player and two NPCs are now **baked** critters: real 3D models built from
primitives in `~/workspace/pocket-posse-bake/` (parameterized `ember_line.gd`
extending the 3D proof's kit + toon shader), posed procedurally by phase
(breathing, diagonal-pair leg swing, tail wag, flame flicker) and rendered
from a transparent 256×256 SubViewport at classic 3/4 angles — front-left
("down"), back-left ("up"), profile from −X ("side", faces screen-right;
the game flips it). 18 frames per critter (3 dirs × idle 2 + walk 4),
foot-baseline aligned and assembled by `pocket-posse-bake/tools/assemble_sheets.py`
into 1536×768 sheets + `assets/manifest.json`.

- **Embercalf** (player, 190 tall): ivory horns, flame tail; the old
  AI-painted `embercalf.png` is retired (file kept, unused). The 2D flame
  glow/light/embers stay, re-anchored per direction in `_process`.
- **Coalsteer** (NPC, 235 tall, home (430, 300)): flame gone inward —
  dark coal plates with emissive cracks on back/ribs, blackened curving
  horns, smaller blue-based tail flame, shoulder hump.
- **Emberbull** (NPC, 275 tall, home (−560, −300)): three-segment ember-glass
  horns (alpha raised to 0.88 + emission 3.2 after the first bake read as
  near-invisible in-scene), wider furnace seams, heaviest build.
- NPCs idle + slow-wander (42 u/s) around their home points with the same
  direction/flip logic as the player; Y-sorted with props like the vulture.
- Title label now reads "POCKET POSSE — BAKED look proof · Embercalf line".
- QA: direction test ALL PASS; Xvfb shots `qa/shot_opening_baked.png`,
  `qa/shot_walked_baked.png` (calf + Dustvulture), `qa/shot_baked.png`
  (calf + Emberbull, horns verified by crop) — all visually inspected.
  Local cold boot test of the staged export PASSED (`qa/boot_baked.png`,
  SwiftShader WebGL2 over localhost — scripted/local evidence only).
- Web export re-staged in `web/` (stitch md5 MATCH). index.pck is now
  27,138,072 bytes (sheets are stored losslessly, ~4.7 MB each raw).
  **Not pushed**: repo head ff910925 matches the previous local state, but
  the export is binary and prior publishes were browser web uploads
  (web-flow commits); the connector snapshot push rejects binary files.
  Upload of `web/` is pending the browser route.

## What was built

A Godot 4.7.2 (GL Compatibility) 2D project implementing the look proof: one walkable
sunset valley scene. Everything is assembled in code (`main.gd`) from the prepared
painterly art in `assets/`.

- **World**: the painted ground texture as a single sprite stretched over a
  2560×2560 world (see the tiling note below), plus 31 scattered props (signpost,
  grass tufts, shrubs, rocks, cacti) under a Y-sort root, so characters walk
  behind/in front of props correctly. All sprites use bottom-center ground origins.
- **Embercalf** (player, ~190 world units tall): WASD/arrows + a touch joystick
  (bottom-left, world-space visuals parented to the camera; mouse drag also drives
  it for desktop testing). Walk = gentle bob + squash-and-stretch; idle = slow
  breathing scale. Sprite flips horizontally with movement direction. Soft ellipse
  shadow, an additive glow + a real PointLight2D + a 14-particle ember emitter at
  the tail flame (flame centroid measured from the art: fraction (0.182, 0.502) of
  the trimmed sprite; the anchor mirrors when he turns).
- **Dustvulture** (~270 tall) standing in a clearing at (640, −430): idle only —
  soft bob, breathing scale, and a slow 1–2.4° lean every 5–10 s. Soft shadow.
  Set dressing, not a battle.
- **Atmosphere**: warm CanvasModulate grade (1.0, 0.90, 0.76), an additive warm
  glow band across the top of the screen, a soft vignette, and 36 drifting dust
  motes emitted in world space around the camera.
- **Camera**: Camera2D, zoom 1.45, position smoothing, limits at the world edge.
- **Overlay**: "POCKET POSSE 2D — look proof" label + controls hint, built with
  anchor presets + raw offsets (never `position` on in-tree Controls).

## Asset prep (tools/prep_assets.py)

Magenta keying took three iterations to get right; the final pipeline is:
distance-to-key alpha ramp → 1px grey-erosion of alpha → color decontamination
(un-blend `F = (obs − (1−a)·K)/a`, only where a ≥ 0.25) → strand-tip pull toward
the nearest solid color → transparent pixels inherit nearest-solid RGB so texture
filtering never samples raw magenta.

Failure modes found on the way: despill-only left a hot-pink silhouette line;
decontamination with a low alpha floor exploded into green garbage pixels at
strand tips (division by ~0.08). Final check composites (`qa/check/`) show clean
fur/feather edges at 2× nearest-neighbor zoom — the vulture's pink feather tint is
the art's own painted rim light, not spill. Characters trimmed and downscaled
(calf 624×820, vulture 698×980); props split by dilated-mask connected components
and named by position (cactus, rock, grass_tuft, shrub, signpost). Ground
converted as-is (1600×1600).

**Tiling note**: the ground was first laid as 2×2 mirror tiles — the painted dirt
path and rock clusters mirrored into obvious kaleidoscope/Rorschach symmetry.
Switched to one texture stretched over the whole world: slightly softer texel
density, but it reads as one natural valley floor with one trail. Right call.

## Verification (scripted/desktop evidence only — George's phone is the real test)

- Desktop runs with **zero script errors** (one real bug found and fixed en route:
  Godot 4 renamed `scale_amount_min/max` to `scale_min/max` on
  ParticleProcessMaterial; the first run's errors were all that one rename).
- **Direction test — ALL PASS** (`qa/dir_test_log.txt`): scripted drives in all 8
  directions displace exactly along the input vector (along = 132.5, perp = 0.0
  for every direction). Camera is fixed-orientation; this is the standing
  direction-test rule applied to the 2D movement code.
- QA screenshots rendered under Xvfb/llvmpipe at 1280×720 and inspected directly:
  `qa/shot_opening.png` (spawn: calf, signpost, tuft, shrub) and
  `qa/shot_walked.png` (calf beside the Dustvulture, cactus and shrub overlapping
  with correct Y-sort). No magenta fringe on either character in-scene; shadows
  present; scene warm and rich.
- **Web boot test PASSED, cold**: Chromium (SwiftShader WebGL2, fresh profile)
  against a local server: bootstrap registered the worker, redirected to
  game.html, the worker stitched the wasm, and the game rendered the same opening
  frame as desktop. Screenshot: `qa/boot_playwright.png`, script:
  `qa/boot_test.mjs` (Node Playwright — the Python playwright package is not
  installed on this VM; the 3D project's `qa/boot_test.py` pattern was followed,
  and an equivalent `qa/boot_test.py` is kept for reference). Only console error:
  a cosmetic `/favicon.ico` 404.

## Web export (staged in web/, ready to upload)

Raw export kept in `web-raw/`. Staged `web/` contains: bootstrap `index.html`,
`sw.js`, `game.html` (Godot shell + bounce-back guard), `index.js`, worklets,
icons, and:

| file | bytes |
|---|---|
| index.wasm (original, in web-raw/) | 39,514,754 |
| index.wasm.0 / .1 / .2 | 13,171,585 / 13,171,585 / 13,171,584 |
| index.pck (no split needed) | 16,165,552 |

Stitch check: md5 of the concatenated parts **83e2f97ab834d857572e3da40d56e70d**
equals the md5 of the original wasm — **MATCH**. `sw.js` passes `node --check`.
(The wasm md5 is identical to the 3D proof's — same engine binary; the game
itself lives in the pck.) The pck is 16 MB mostly because textures are stored
losslessly (the 1600² ground alone is ~10 MB raw); fine for this proof, worth
VRAM-compressing if the game grows.

## Honest caveats

- All evidence is desktop llvmpipe + SwiftShader WebGL over localhost. Touch
  feel, joystick ergonomics, phone performance, and the live HTTPS first load
  are **unverified** — George's phone verdict is the real test.
- The joystick at rest is deliberately faint (soft dark disc + cream knob,
  bottom-left); it is discoverable via the hint line but understated. If it
  reads as invisible on the phone, raise the base alpha.
- The flame glow is a stylized aura (additive sprite + PointLight2D + embers),
  slightly larger than life; it reads warm and magical in stills.
- The calf and vulture are single front-facing sprites: walking "up" still shows
  his face, and the flip only mirrors him left/right. Normal for a look proof;
  a real game needs directional art.
- The vulture's occasional "head-tilt" is a whole-sprite lean of 1–2.4° (there
  is no separate head to rotate in a single sprite).
- Ground texture stretched 1600px → 2560 units is a little soft under the
  characters' crispness; acceptable painterly depth cue at this zoom.

## STAGE 1 — Home Valley (Dec 26, 2026, WS-C)

The real game now boots here. Look-proof scene (main.gd/main.tscn) is retired
as the boot scene but kept on disk untouched; project.godot main scene =
res://game/title.tscn, autoload GS = game/game_state.gd.

- **Code**: game/data.gd (10x10 type chart, statuses + immunities, 29 moves,
  14 species with GBA bases + formulas maxhp=base+lvl*3+10, atk/def/spd=
  base+lvl*2, learnsets, display heights), game/game_state.gd (party/orbs/
  save JSON in user://save.json, baked-sprite factory), game/title.gd,
  game/world.gd, game/battle.gd. All scenes are code-built; world is a
  40x44 tile grid (48px tiles) drawn in code — ground/path/tall grass via a
  drawer node, buildings via per-building drawers.
- **World**: Home Valley town (rows 22-43): Ma's ranch house, Sage's Field
  Station (glasshouse lean-to), Rest House (corrugated water tower + jade
  lantern over the door), General Store (deep porch, hanging sign, barrels),
  2 more adobe houses, Sage's Pond (visual, solid), dirt roads, signs.
  Route 1 north (rows 0-21): dirt road, corral fences, 6 tall-grass patches.
  Flat adobe roofs with parapets + vigas everywhere; no curved/tiled roofs.
- **Display heights**: Embercalf 190 @ pixel_height 226, others proportional
  (190*pix/226, clamped 120-235). Yipster discounted to an effective 185
  (its 239 is ear-driven) so it does not tower over Embercalf. Meadowpip
  lands at ~134 (small quick bird, as designed).
- **Systems**: starter pick at the Field Station (sprite cards, L5, autosave;
  Sage/Cobb gate blocks leaving town north before the pick); Rest House +
  Ma both heal free (HP + all statuses); General Store gives the first 5
  Snare Orbs free on Sage's account (no currency invented — see trims);
  grass encounters 10%/step, weights 25/20/20/15/10 over 90, levels per
  ENCOUNTERS table 1; battle with FIGHT/SNARE/PARTY/RUN, GBA-spirit damage
  formula, STAB 1.5x, dual-type multiplication with 0x cells, crits
  (6% / 18% high-crit moves, none while Spooked), speed order, all five
  statuses per TYPES_AND_MOVES (Burn 1/8 + atk cut, Poison 1/8 growing,
  Drowse 1-3 turns/wake-on-hit/big catch bonus, Dustblind acc x2/3 for 3
  turns stacking as a condition, Spooked flinch + fade on landing a hit),
  type immunities to statuses; catch chance scales with missing HP, Drowse
  the big bonus; XP on KO only; level-ups, move learning, evolution checks
  at 16/32 with evo moves (Furnace Charge, Deluge, Briar Rush, Ambush);
  party cap 6 with Critter Ranch overflow count; faint = respawn healed at
  the Rest House with a message, no penalty; pause menu PARTY/SAVE/TITLE/
  CLOSE; party screen with lead switching and orb count.
- **QA (scripted/local evidence only — George's phone is the real verdict)**:
  headless boot clean, zero script errors. Direction test ALL PASS
  (qa/stage1/dir_test_log.txt: cardinals along=107.5, perp=0.0). Full
  scripted playthrough (--qa-playthrough, Xvfb) PASSED end to end
  (qa/stage1/playthrough_log.txt): title -> starter pick (Embercalf) ->
  store orbs 5 -> forced Dustbunny battle -> 2 fight turns -> catch
  (party 2, orbs 4) -> party screen -> Rest House heal (lead HP 68->73
  after a scripted 5 HP nick) -> save -> wipe -> reload verified
  (party=2, species and position persisted). Screenshots in qa/stage1/:
  title, town, starter_pick, route1, battle, party, heal, reloaded —
  all visually inspected by the builder.
- **Trims/choices**: (1) General Store: no currency invented; first 5 orbs
  free on Sage's account, later visits point at the next wagon. (2) In-battle
  PARTY switching IS included (cheap once the party screen existed); lead
  switching also available out of battle. (3) Move learning at 4 known:
  auto-replaces the oldest move with a message (design doc calls forgetting
  "a real choice" — a proper forget-choice UI is a later-stage item).
  (4) XP on KO only, none on catch. (5) Flinch (Hoof Stomp) is narrative
  only this stage; Spooked carries the real flinch mechanic. (6) World is
  one continuous map (town south, route north, gate between) rather than
  two scene loads — the transition is the town gate/fence line.
  (7) Human characters are simple code-drawn frontier figures (2-frame leg
  swing); critters carry the art, per the brief.
- **Honest weaknesses**: town ground is flat color tiles with a checker
  variation (reads clean, not painterly like the look proof's ground);
  tall-grass blades read a little regular/striped up close; NPC name labels
  can overlap building labels at some camera positions; player/NPC sprites
  are simple shapes next to the baked critters; battle backdrop is flat
  bands, not a painted scene. No sound, by design (sound stage unstarted).
  Web export NOT staged — coordinator's step.

## PAPER CONVERSION — Paper Storybook (Dec 30, 2026, George approved)

George's verdict on the real-motion animation proof: "This is the
language, convert the game." The whole game now renders in the
hand-cut paper language proven in ~/workspace/pocket-posse-paperproof/
(full record: CONVERT_NOTES.md there). Gameplay, story, saves and
balance are untouched; this is a rendering conversion.

- **World (world.gd)**: GenericDrawer generalised to paper for every
  area — seeded torn tone patches for ground, connected torn path
  pieces, torn water with an inner sheet, torn zone pieces with tuft
  stamps, furniture as stacked paper pieces, torn interior wall
  strips, deckled rim on outdoor maps. One shared grain overlay
  (paper_kit.gd). People are paper dolls: PersonDrawer paper_lift /
  paper_breath (shadow widens and lightens while moving, doll rises
  up to ~6.5 px, settles on stop; idle breathing bob). NPC/building
  label system unchanged.
- **Map (map_view.gd)**: grain overlay, deckled rim, torn area boxes;
  layout/labels/dot logic untouched.
- **Battle (battle.gd)**: one BackdropDrawer for all contexts
  (desert/water/cave/night/storm from area dark flag, weather,
  battle_context, clock) — torn-strip dioramas, platform mounds,
  contact shadows. Paper bursts for all 10 move types
  (spawn_paper_burst + BURSTS table; Fire = the proof's ember
  shards). Rattle: paper_rattle.gdshader band displacement + a
  damped-spring offset/rotation on every landed hit, both sprites;
  attacker flare (0.10 s lunge + 6% scale pulse). UI labels on
  cave/night backdrops are low-contrast — flagged, UI out of scope.
- **Critters (bake project)**: all 150 species got a paper plate
  pass (paper_piece three-sheet stacks: dark seam sheet, cream
  underlay, piece with warm cut hull; segmented paper horns where
  the pattern fits) and the smooth animation bake: idle 12 frames
  @ 8 fps (breathing wave travelling across the plate field), walk
  10 frames @ 10 fps (per-plate lag + settle overshoot), 3
  directions, 66 frames per species, 9,900 frames total. Sheets are
  22 columns (5,632 px wide) — sprite PNG bytes 43.2 MB -> 224.0 MB.
  Per-species exceptions (vellum-only legendaries, coil bands,
  cap domes, etc.) are listed in CONVERT_NOTES.md.
- **Real bug found by the gate and fixed in the game**: paper_kit
  blob_points jittered x/y independently, so neighbouring points on
  flat blobs (hat brims, bands, boots) could cross, making
  self-intersecting polygons the renderer dropped silently (which
  NPCs broke varied with the per-instance seed). Fixed with
  radial-only jitter — vertices stay on distinct rays in angular
  order, so the polygon is always simple. torn_points reviewed and
  left unchanged (its jitter cannot self-intersect in practice).
- **Gates (scripted evidence only — George's phone verdict is the
  real one)**: qa_coldstart ALL_PASS (headless + Xvfb, zero
  triangulation errors after the blob fix); qa_fullgame ALL_PASS
  failures=0 (49 checks, full story end to end); qa_systems
  ALL_PASS failures=0 (incl. save migration); spawn-walk 159/159;
  direction ALL_PASS; spawn ALL_PASS; encounter audit 19/19 tables,
  150/150 obtainable. Gate A (qa_input, the input-only 54-leg
  playthrough) did NOT sweep in a single run in this environment
  across 7 attempts — its failures move run to run (boss NPC
  approaches; the Phoenix dawn window) and trace to harness races
  under heavy rendering on this shared VM: the deferred
  scene-change window (current_scene briefly null) and triggers
  firing only on tile entry. The driver was hardened for both
  (await_world; goto_area step-off/step-on retry — no leg or
  assertion changed), which measurably deepened runs (early runs
  died at boss 1; later runs reach bosses 7–8). Every leg passed
  on this build in at least one run except the post-boss-8 tail in
  input form, which qa_fullgame covers on the identical build.
  qa_spawnworld.gd's pre-existing parse error is unchanged.
- **Web build**: wasm unchanged (md5 83e2f97ab834d857572e3da40d56e70d).
  PCK is now 227,330,712 bytes (md5 c5fd65c5fe30a6aeb77770f0947ea201),
  18 staged parts, both stitches md5-verified, staged files
  cold-booted locally (title renders the three paper starters).
  The size growth is the 22-column sheets; flagged to George as
  his call — nothing was cut. Rollback build: the map-era build,
  pck md5 ef4722b59cc039f972f6650162e38844 (65,460,756 bytes).
- **Slim pass (Dec 30, 2026, after George's go)**: the publish
  build is NOT the 227 MB one. The 144 non-hero species were
  re-assembled at 192px cells (heroes keep 256; spot check at
  battle size showed no visible softness); game_state.gd reads a
  per-critter "cell" from the manifest (both sprite builders).
  Publish PCK: 162,442,128 bytes, md5
  3600d6292d49d7b8d007ea8ff8ba261f, 13 staged parts, stitches
  verified, staged cold boot clean; spot gates qa_coldstart +
  qa_systems ALL_PASS on the slimmed build. Full record:
  paperproof CONVERT_NOTES.md, "Slim pass" section. Source sync
  note: game_state.gd + game/qa_slimshot.* postdate repo head
  4191cfb and ride the next connector push.
- **Honest gaps**: Fold & Flip (crease/fold animation) is absent —
  it needs per-species rigged geometry, not sprite sheets. Plate
  motion is deliberately subtle at phone size. Phone/GameCast
  performance is UNVERIFIED until George plays; all evidence here
  is desktop Xvfb/headless.

## UI FIX — popups on-screen + readable selection (Jan 1, 2027, George approved)

George's phone screenshot (paper build in GameCast, Rest House,
Home Valley) showed two defects: the "REST A WHILE?" panel ran off
the right edge of the screen with option text cut mid-word, and
the selected option was indistinguishable from the unselected
rows. Both fixed, rendering/UI only — no gameplay, text, balance
or save changes.

- **Root cause (off-screen)**: panels are anchor/offset Controls,
  but a Control's rendered size is max(anchor rect, combined
  minimum size). The rest menu reuses the 230px-wide pause-menu
  panel, and its clock Label had no autowrap, so the label's
  minimum width (~500px of unwrapped text) silently grew the
  panel past the right edge of the viewport. Lesson: **any long
  Label inside a fixed-width panel must wrap (or carry an explicit
  min width), or it will resize the panel** — anchor layout alone
  does not protect against minimum-size growth.
- **Decision — one shared helper, not per-panel hacks**: new
  `game/ui_kit.gd` (`class_name UIKit`) holds both fixes.
  `UIKit.clamp_panel(c, margin=16)` waits two frames for layout
  to settle, then clamps the panel's global rect inside
  `get_viewport_rect()` — the runtime ground truth, because this
  project uses stretch aspect **Expand**, under which the visible
  size is not the 1280×720 base (Godot 4 docs, "Multiple
  resolutions": with Expand the viewport grows in one direction
  with the window; anchors + containers are the base layout, the
  clamp is the safety net). `UIKit.style_button(b)` is the one
  selection treatment (below). Clamp is called at every panel
  open: world pause/rest/party/starter/dialogue, Services
  show_menu/show_dialogue (incl. a re-clamp when dialogue choices
  appear and grow the panel), title save-erase confirm.
- **Decision — selection = name-plate contrast**:
  `style_button` overrides only the Button "focus" stylebox with
  a dark-brown fill Color(0.16,0.10,0.05) and `font_focus_color`
  cream Color(0.98,0.93,0.80) — the exact plate colours of the
  world name labels, which George's screenshot showed reading
  well. Unselected rows keep the stock look. Applied at every
  Button creation site (world, services, title, battle). Focus
  is what ui_accept activates, so the dark bar IS the button a
  confirm press will choose.
- **Visual/behaviour agreement on the save-erase confirm**: the
  panel already landed focus on Cancel, but via a DEFERRED grab —
  for a frame the panel was visible while New Game still held
  focus, and with no visible selection treatment the focused
  button was unknowable. The grab is now immediate on show (and
  immediate back to New Game on cancel). What looks selected is
  selected, from the first frame.
- **Left as found (flagged, not changed)**: in Services dialogue
  choices, EVERY choice button defers a grab_focus, so focus (and
  now the dark bar) lands on the LAST choice. Visual and
  behaviour agree, so it is not a mismatch — but first-choice
  would be the more conventional default; changing it is a
  behaviour call for George, not a UI repair.
- **Verification (scripted evidence only)**: new harness
  game/qa_uifix.tscn boots the real scenes and opens the real
  panels. BEFORE shot reproduced George's screenshot exactly
  (panel off the right edge, "Rest until m...", all rows grey).
  AFTER shots (qa/uifix_*_after.png + 420px phone crops in the
  paperproof folder): rest panel fully on-screen with the clock
  text wrapped and readable and "Rest until morning" dark-barred;
  pause menu on-screen with PARTY dark-barred; a Services choice
  dialogue opened at the map's west edge, panel fully on-screen;
  title confirm with "Keep my save (Cancel)" dark-barred.
  Gates: qa_coldstart ALL_PASS legs_failed=0, qa_systems
  ALL_PASS failures=0.
- **Build note**: adding a class_name script requires an import
  pass before direct scene runs resolve it (`UIKit not declared`
  parse errors until .godot/global_script_class_cache.cfg lists
  it); the export pipeline handles it, raw `godot res://...`
  runs need `--import` once first.

## LABEL FIX — name plates always fully on-screen (Jan 1, 2027, George approved)

George approved this right after the UI FIX shipped: the floating
world name plates (his Dec 26, 2026 rule — bigger, always visible,
never overlapping) were clamped only to the AREA at placement
time, never to the camera view. A plate whose anchor stands
off-screen can still poke into the view and render cut at its
edge — "of. Elena Sage" in George's own phone screenshot, and the
live checker saw plates clipped on every side of Home Valley.
Fixed, rendering only — no gameplay, text, balance or save
changes; plate sizes, text and colours untouched.

- **Root cause**: plates are world-space Labels placed once by
  `_resolve_label_overlaps()`; the camera view is only ~1113
  world px wide (1280 / zoom 1.15, narrower still in GameCast's
  glass) while plates run 280–470 px wide, so any plate whose
  rect crosses the view edge is cut mid-text. Area-clamping at
  placement cannot prevent it — the view moves, the plates didn't.
- **Decision — recompute from base every frame, never rewrite
  placement**: `_resolve_label_overlaps()` now stores each
  plate's resolved position as meta `label_base` and collects the
  plates into `float_labels`. `_process` calls
  `_fit_labels_to_view()`, which derives every plate's drawn
  position from its base against the CURRENT view rect
  (camera.get_screen_center_position() ± viewport/zoom — the
  runtime ground truth under stretch aspect Expand, the same
  principle as `UIKit.clamp_panel`). Three cases, in order:
  (1) a plate fully inside the margin-shrunk view at base is
  claimed first and NEVER moves — mid-map rendering is
  byte-identical to placement; (2) a plate crossing an edge
  slides inward the minimum amount via the new pure helper
  `UIKit.clamp_pos_into(pos, size, bounds)`, and if the slide
  lands it on a claimed plate it staggers (down/up/side steps,
  same family as the placement resolver) to the nearest spot
  fully on-screen and overlap-free; (3) a plate wholly outside
  the view stays at base — pinning it to an edge would name
  people and buildings that are not on-screen at all. Margin is
  8 screen px so plates never kiss the glass. When the camera
  moves on, slid plates return to their bases on their own.
- **Lesson**: world-anchored UI inherits the camera's problems.
  Any element with an "always readable" requirement needs a
  per-frame view test, not a placement-time clamp; and the safe
  shape is base-position + derived offset, so the authored layout
  stays the single source of truth.
- **Verification (scripted evidence only)**: new harness
  game/qa_labelfix.tscn parks the camera at four fixed Home
  Valley spots and recomputes the invariants independently
  (cut / overlaps / moved-unneeded per plate). BEFORE: west
  cut=4, east cut=5 (Rest House plate among them), George's
  exact screenshot spot cut=3, Route 1 cut=1 — all FAIL. AFTER:
  all four PASS (cut=0, overlaps=0, moved_unneeded=0 across all
  18 plates per shot); the George-spot after shot shows "Prof.
  Elena Sage" and "Sage's Field Station" fully on-screen in a
  clean stack while every already-visible plate sits exactly
  where it always did. One honest trade-off: where a crossing
  plate's natural column is occupied, the stagger can park it a
  plate-height or two from its anchor (e.g. the ROUTE 1 sign
  rides above the Depot Agent plate at one camera band) — fully
  readable and overlap-free beats adjacent and cut. Gates:
  qa_coldstart ALL_PASS legs_failed=0, qa_systems ALL_PASS
  failures=0, qa_uifix rest/menu re-run confirms the Jan 1 panel
  clamp + dark-bar selection are unregressed. Screenshots:
  paperproof/qa/labelfix_* (full-size + 420px phone crops +
  a before|after comparison).
