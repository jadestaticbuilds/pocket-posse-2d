extends Node
## Autoload GS: party, inventory, position, save/load (user://save.json).

var party: Array = [] # each: {species, level, xp, hp, status, dust_turns, poison_turns}
var orbs: int = 0
var starter_choice: String = ""
var ranch_count: int = 0
var area: String = "town"
var player_pos: Vector2 = Vector2(960, 1560)
var player_facing: String = "down"
var has_save: bool = false
var qa_mode: bool = false
var qa_log: Array[String] = []
var pending_battle_return: bool = false
var faint_message: bool = false
var qa_playthrough: bool = false
var qa_stage: int = 0
var qa_battle_done: bool = false
var battle_enemy: Dictionary = {}
var battle_seed: int = 12345

# --- Full-game shared state (coordinator API surface, Dec 26, 2026) ---
# S1 (systems workstream) owns implementations from here down; W1 (world)
# codes against these names. Save/load extension is S1's job: persist
# money/badges/flags/box/time_min/weather and migrate Stage 1 saves.
var money: int = 0
var badges: Array = [] # badge ids: brand, weir, warden, headframe, terrace, vesper, windmill, rodeo
var flags: Dictionary = {} # story/event flags, e.g. "gang1_done", "met_saguaro"
var box: Array = [] # ranch-stored critters (same member dict shape as party)
var time_min: int = 600 # game clock, minutes from midnight (starts 10:00)
var weather: String = "" # area weather override, e.g. "storm" on the Storm Plains
var battle_kind: String = "wild" # wild | trainer | boss | rival | gang | legendary
var battle_trainer: Dictionary = {} # {id, name, team:[{species,level}], reward, lines...}
var pending_story: String = "" # story trigger id to resume after a battle

func has_badge(b: String) -> bool:
	return badges.has(b)

func set_flag(f: String, v: Variant = true) -> void:
	flags[f] = v

func flag(f: String, default_v: Variant = false) -> Variant:
	return flags.get(f, default_v)

var items: Dictionary = {"tonic": 0, "saguaro_bloom": 0} # consumables (SHOP in data.gd)
var qa_systems: bool = false

# --- Fix pass (Dec 26, 2026, post-review) ---
var day: int = 0 # days since New Game; time_min is time-of-day [0,1440)
var rng := RandomNumberGenerator.new() # shared world RNG, seeded ONCE per session
var tapped_tiles: Array = [] # tank/cottonwood taps persist across scene reloads
var battle_context: String = "" # "" | "water" | "casting" | "tap" — set by world at encounter start
var last_load_error: String = "" # why the last load_game() failed (shown on the title screen)

func advance_minutes(n: int) -> void:
	# The clock wraps at midnight and the DAY advances with it (the old
	# code wrapped time_min alone, so day was always 0 and the Eclipse
	# Coyote's covered-moon night, day % 7 == 6, could never occur).
	var total := time_min + n
	if total >= 0:
		day += total / 1440
		time_min = total % 1440
	else:
		time_min = total
	# A night guest leaves at dawn, whenever the clock gets there.
	if bool(flags.get("coyote_night_active", false)) and time_min >= 300 and time_min < 1140:
		Story.coyote_leave_at_dawn(self)

# --- Trigger implementations (S1). W1 calls these. ---
func _begin_battle(trainer: Dictionary, kind: String) -> void:
	if trainer.is_empty(): return
	battle_kind = kind
	battle_trainer = trainer.duplicate(true)
	var first: Dictionary = trainer["team"][0]
	battle_enemy = new_member(first["species"], int(first["level"]))
	pending_battle_return = true
	if qa_systems:
		qa_log.append("BEGIN_BATTLE kind=%s id=%s team=%d" % [kind, trainer.get("id",""), trainer["team"].size()])
		return
	var tree := get_tree()
	if tree and tree.current_scene:
		tree.change_scene_to_file("res://game/battle.tscn")

func start_trainer_battle(id: String) -> void:
	var t := Trainers.get_trainer(id)
	if t.is_empty():
		qa_log.append("UNKNOWN_TRAINER " + id)
		return
	_begin_battle(t, "boss" if Trainers.is_boss_id(id) else "trainer")

func start_boss_battle(id: String) -> void:
	var t := Trainers.get_trainer(id)
	if t.is_empty():
		qa_log.append("UNKNOWN_BOSS " + id)
		return
	_begin_battle(t, "boss")

func start_rival(n: int) -> void:
	if n == 4:
		# Encounter 4 is the stopped train: Sadie fights beside the
		# player (sequential gang battles), not against them.
		start_story("gang4_train")
		return
	_begin_battle(Trainers.sadie_team(n, starter_choice), "rival")

func start_gang_battle(id: String) -> void:
	var t := Trainers.get_trainer(id)
	if t.is_empty():
		qa_log.append("UNKNOWN_GANG " + id)
		return
	_begin_battle(t, "gang")

func start_legendary(id: String) -> void:
	start_story(id)

func start_story(id: String) -> void:
	# Battle beats chain off the dialogue; dialogue beats are shown
	# through the services overlay. In QA mode, effects still apply.
	var beat: Dictionary = Story.begin(self, id)
	if id in ["gang4_train", "gang6_deepcave"]:
		# These beats open with narration, then hand to a battle/chain —
		# but only if the beat actually armed one. A finished chain must
		# never replay (review item 2b): gang4 arms flags["battle_chain"],
		# gang6 arms pending_story == "gang6_resolution".
		if qa_systems:
			qa_log.append("STORY " + id)
		else:
			Services.show_dialogue(self, beat.get("who",""), beat.get("lines",[]), [], func():
				if id == "gang4_train":
					if flags.has("battle_chain"): start_gang_battle("dutch_crew1")
				elif id == "gang6_deepcave":
					if pending_story == "gang6_resolution": start_gang_battle("silas"))
		return
	if id == "gang5_hotel":
		if qa_systems:
			qa_log.append("STORY " + id)
		else:
			Services.show_dialogue(self, beat.get("who",""), beat.get("lines",[]), [], func():
				if flags.has("battle_chain"): start_gang_battle("felix_hotel"))
		return
	if qa_systems:
		qa_log.append("STORY " + id)
	else:
		Services.show_dialogue(self, beat.get("who",""), beat.get("lines",[]), beat.get("choices",[]))

func open_shop(town_id: String) -> void:
	Services.open_shop(self, town_id)

func open_tutor(tutor_id: String) -> void:
	Services.open_tutor(self, tutor_id)

func open_trade() -> void:
	Services.open_trade(self)

func open_railroad() -> void:
	Services.open_railroad(self)

func _ready() -> void:
	# Keyboard-only play: menus are Buttons, navigated with the ui_* focus
	# actions (arrows). ui_accept already has Enter/Space; add Z so the
	# game's confirm key also activates a focused button. Pointer unchanged.
	if InputMap.has_action("ui_accept"):
		var has_z := false
		for ev in InputMap.action_get_events("ui_accept"):
			if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_Z:
				has_z = true
		if not has_z:
			var ev := InputEventKey.new()
			ev.physical_keycode = KEY_Z
			InputMap.action_add_event("ui_accept", ev)
	rng.randomize() # once per session — never reseeded per scene entry
	has_save = FileAccess.file_exists("user://save.json")
	var args := OS.get_cmdline_user_args()
	if "--qa-playthrough" in args or "--qa-shot" in args or "--dir-test" in args:
		qa_mode = true

func new_member(sp: String, lvl: int) -> Dictionary:
	return {"species": sp, "level": lvl, "xp": 0,
		"hp": GameData.maxhp(sp, lvl), "status": "", "dust_turns": 0, "poison_turns": 0,
		"sleep_turns": 0,
		"moves": GameData.moves_at_level(sp, lvl)}

func heal_all() -> void:
	for m in party:
		m["hp"] = GameData.maxhp(m["species"], int(m["level"]))
		m["status"] = ""
		m["dust_turns"] = 0
		m["poison_turns"] = 0
		m["sleep_turns"] = 0

func party_alive() -> bool:
	for m in party:
		if int(m["hp"]) > 0: return true
	return false

func first_alive_index() -> int:
	for i in party.size():
		if int(party[i]["hp"]) > 0: return i
	return 0

func _normalise_member(d: Dictionary) -> Dictionary:
	# JSON numbers come back as floats; normalise. Missing keys (Stage 1
	# saves, older member dicts) fall back to defaults — migration path.
	var m := {"species": d["species"], "level": int(d["level"]), "xp": int(d.get("xp", 0)),
		"hp": int(d["hp"]), "status": d.get("status", ""), "dust_turns": int(d.get("dust_turns", 0)),
		"poison_turns": int(d.get("poison_turns", 0)), "sleep_turns": int(d.get("sleep_turns", 0)),
		"moves": d.get("moves", GameData.moves_at_level(d["species"], int(d["level"])))}
	m["hp"] = clampi(int(m["hp"]), 0, GameData.maxhp(m["species"], int(m["level"])))
	for opt in ["guest", "night_guest", "crossing", "crossing_kind"]:
		if d.has(opt): m[opt] = bool(d[opt])
	if d.has("tutored"): m["tutored"] = d["tutored"]
	return m

const SAVE_PATH := "user://save.json"
const SAVE_TMP := "user://save.json.tmp"
const SAVE_BAK := "user://save.json.bak"

func save_game() -> void:
	var data := {"party": party, "orbs": orbs, "starter": starter_choice,
		"ranch": ranch_count, "area": area, "pos": [player_pos.x, player_pos.y],
		"facing": player_facing,
		# S1 extension (save v2). Stage 1 readers ignore unknown keys.
		"v": 2, "money": money, "badges": badges, "flags": flags, "box": box,
		"time_min": time_min, "day": day, "weather": weather, "battle_kind": battle_kind,
		"items": items, "tapped": tapped_tiles}
	# Write to a temp file first, keep the last good save as a backup,
	# then rename over the real save — a crash mid-write can no longer
	# truncate the only copy (review item 30).
	var f := FileAccess.open(SAVE_TMP, FileAccess.WRITE)
	if not f: return
	f.store_string(JSON.stringify(data))
	f.close()
	if FileAccess.file_exists(SAVE_PATH) and _read_save_file(SAVE_PATH) is Dictionary:
		DirAccess.rename_absolute(SAVE_PATH, SAVE_BAK)
	DirAccess.rename_absolute(SAVE_TMP, SAVE_PATH)
	has_save = true

func _read_save_file(path: String) -> Variant:
	if not FileAccess.file_exists(path): return null
	var f := FileAccess.open(path, FileAccess.READ)
	if not f: return null
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed

func _member_valid(d: Variant) -> bool:
	if not (d is Dictionary): return false
	if not d.has("species") or not GameData.SPECIES.has(String(d["species"])): return false
	if not d.has("level") or not d.has("hp"): return false
	var lvl := int(d["level"])
	return lvl >= 1 and lvl <= 100

func load_game() -> bool:
	last_load_error = ""
	var parsed: Variant = _read_save_file(SAVE_PATH)
	if not (parsed is Dictionary):
		# Fall back to the last good backup before giving up.
		var bak: Variant = _read_save_file(SAVE_BAK)
		if bak is Dictionary:
			parsed = bak
			last_load_error = "Main save was unreadable; restored the backup save."
		else:
			if FileAccess.file_exists(SAVE_PATH):
				last_load_error = "The save file could not be read."
			return false
	for m in parsed.get("party", []):
		if not _member_valid(m):
			last_load_error = "The save file holds a critter this build does not know."
			return false
	for m in parsed.get("box", []):
		if not _member_valid(m):
			last_load_error = "The save file holds a critter this build does not know."
			return false
	party.clear()
	for m in parsed.get("party", []):
		party.append(_normalise_member(m))
	orbs = maxi(0, int(parsed.get("orbs", 0)))
	starter_choice = parsed.get("starter", "")
	ranch_count = int(parsed.get("ranch", 0))
	area = parsed.get("area", "town")
	var p: Array = parsed.get("pos", [960, 1560])
	if p.size() < 2: p = [960, 1560]
	player_pos = Vector2(float(p[0]), float(p[1]))
	player_facing = parsed.get("facing", "down")
	# S1 extension: every key defaults, so a Stage 1-format save (no
	# money/badges/flags/box/time/weather/items) loads clean.
	money = maxi(0, int(parsed.get("money", 0)))
	badges.clear()
	for b in parsed.get("badges", []): badges.append(String(b))
	flags = parsed.get("flags", {}).duplicate(true) if parsed.get("flags", {}) is Dictionary else {}
	# Chain state never survives a reload: battle_chain / on_chain_done
	# describe a battle sequence in progress, and a stale chain made the
	# next WILD win pop a gang fight after loading (review item 4).
	flags.erase("battle_chain")
	flags.erase("on_chain_done")
	pending_story = ""
	box.clear()
	for m in parsed.get("box", []):
		box.append(_normalise_member(m))
	if ranch_count == 0 and box.size() > 0: ranch_count = box.size()
	day = maxi(0, int(parsed.get("day", 0)))
	time_min = int(parsed.get("time_min", 600))
	if time_min >= 1440 or time_min < 0: # legacy saves could carry a raw minute count
		day += time_min / 1440 if time_min >= 0 else 0
		time_min = time_min % 1440 if time_min >= 0 else 600
	tapped_tiles.clear()
	for t in parsed.get("tapped", []): tapped_tiles.append(String(t))
	weather = String(parsed.get("weather", ""))
	battle_kind = String(parsed.get("battle_kind", "wild"))
	items = {"tonic": 0, "saguaro_bloom": 0}
	var saved_items: Variant = parsed.get("items", {})
	if saved_items is Dictionary:
		for k in saved_items: items[k] = int(saved_items[k])
	has_save = true
	return party.size() > 0 or starter_choice == ""

func delete_save() -> void:
	for path in [SAVE_PATH, SAVE_TMP, SAVE_BAK]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	has_save = false

func make_baked_sprite(critter_name: String, display_h: float) -> AnimatedSprite2D:
	var manifest: Dictionary = {}
	var f := FileAccess.open("res://assets/manifest.json", FileAccess.READ)
	if f:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary: manifest = parsed
	var info: Dictionary = manifest.get("critters", {}).get(critter_name, {})
	# Per-critter "cell" wins (slim pass, Dec 30, 2026: most species
	# ship 192px cells; heroes keep the global 256).
	var cell: float = float(info.get("cell", manifest.get("cell", 256)))
	var foot_y: float = float(info.get("foot_y", cell))
	var pix_h: float = float(info.get("pixel_height", cell))
	var tex: Texture2D = load("res://assets/%s" % info.get("sheet", critter_name + "_sheet.png"))
	if tex == null:
		# Species whose baked sheet is not merged yet: a plain placeholder
		# texture keeps battle/world functional instead of crashing on a
		# null atlas. Replaced by real art at the Phase 3 manifest merge.
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.55, 0.42, 0.28))
		tex = ImageTexture.create_from_image(img)
		cell = 64.0; foot_y = 64.0; pix_h = 64.0
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	var anims: Dictionary = info.get("animations", {})
	for anim_name in anims:
		var a: Dictionary = anims[anim_name]
		sf.add_animation(anim_name)
		sf.set_animation_loop(anim_name, true)
		sf.set_animation_speed(anim_name, float(a.get("fps", 8)))
		for i in int(a.get("frames", 1)):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2((int(a.get("col", 0)) + i) * cell, int(a.get("row", 0)) * cell, cell, cell)
			sf.add_frame(anim_name, at)
	if anims.is_empty():
		# Unmerged species: single-frame stand-ins so play() calls are safe.
		for anim_name in ["down_idle", "up_idle", "side_idle"]:
			sf.add_animation(anim_name)
			sf.set_animation_loop(anim_name, true)
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(0, 0, cell, cell)
			sf.add_frame(anim_name, at)
	var s := AnimatedSprite2D.new()
	s.sprite_frames = sf
	var k := display_h / pix_h
	s.scale = Vector2(k, k)
	s.offset = Vector2(0, cell * 0.5 - foot_y)
	return s

func static_frame_texture(critter_name: String) -> Texture2D:
	var manifest: Dictionary = {}
	var f := FileAccess.open("res://assets/manifest.json", FileAccess.READ)
	if f:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary: manifest = parsed
	var info: Dictionary = manifest.get("critters", {}).get(critter_name, {})
	var tex: Texture2D = load("res://assets/%s" % info.get("sheet", critter_name + "_sheet.png"))
	var at := AtlasTexture.new()
	at.atlas = tex
	var cell: float = float(info.get("cell", manifest.get("cell", 256)))
	at.region = Rect2(0, 0, cell, cell)
	return at
