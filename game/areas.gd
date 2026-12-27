extends RefCounted
## Pocket Posse — world geography data (W1). Every area except Home Valley
## (which keeps its Stage 1 hand-built layout in world.gd) is described here
## as a spec dict consumed by world.gd's generic builder.
## Spec: {id,name,cols,rows,ground,ground2,path,paths,zones,buildings,npcs,
##        triggers,signs,waters,banks,taps,furniture,dark,spawn}
## NPC action dicts route to the GS trigger stubs (see world.gd talk_generic).
class_name Areas

static func _b(name: String, x: int, y: int, w: int, h: int, wall: Color, kind: String, interior: String = "") -> Dictionary:
	var d := {"name": name, "rect": Rect2i(x, y, w, h), "wall": wall, "kind": kind}
	if interior != "": d["interior"] = interior
	return d

static func _n(name: String, x: int, y: int, shirt: Color, lines: Array, action: Dictionary = {}) -> Dictionary:
	var d := {"name": name, "tile": Vector2i(x, y), "shirt": shirt, "lines": lines}
	if not action.is_empty(): d["action"] = action
	return d

static func _z(x: int, y: int, w: int, h: int, table: int, kind: String, rate: float = 0.10) -> Dictionary:
	return {"rect": Rect2i(x, y, w, h), "table": table, "kind": kind, "rate": rate}

static func _t(x: int, y: int, to: String, sx: int, sy: int, req_badge: String = "", req_flag: String = "", block: Array = [], set_flag: String = "") -> Dictionary:
	var d := {"tile": Vector2i(x, y), "to": to, "spawn": Vector2i(sx, sy)}
	if req_badge != "": d["req_badge"] = req_badge
	if req_flag != "": d["req_flag"] = req_flag
	if not block.is_empty(): d["block"] = block
	if set_flag != "": d["set_flag"] = set_flag
	return d

static func _s(x: int, y: int, text: String) -> Dictionary:
	return {"pos": Vector2(x * 48 + 24, y * 48 + 24), "text": text}

static func _w(x: int, y: int, w: int, h: int, wading: bool = false) -> Dictionary:
	return {"rect": Rect2i(x, y, w, h), "wading": wading}

static func _f(x: int, y: int, w: int, h: int, col: Color, label: String = "") -> Dictionary:
	return {"rect": Rect2i(x, y, w, h), "color": col, "label": label}

static func _town(id: String, name: String, ground: Color, ground2: Color) -> Dictionary:
	return {"id": id, "name": name, "cols": 40, "rows": 30, "ground": ground, "ground2": ground2,
		"path": Color(0.83, 0.70, 0.50), "paths": [Rect2i(19, 1, 2, 28), Rect2i(2, 15, 36, 2)],
		"zones": [], "buildings": [], "npcs": [], "triggers": [], "signs": [], "waters": [],
		"banks": [], "taps": [], "furniture": [], "dark": false, "spawn": Vector2i(20, 26)}

static func _route(id: String, name: String, ground: Color, ground2: Color, cols: int = 40, rows: int = 30) -> Dictionary:
	var d := _town(id, name, ground, ground2)
	d["cols"] = cols; d["rows"] = rows
	return d

static func _interior(id: String, name: String, exit_to: String, ex: int, ey: int, kind: String) -> Dictionary:
	return {"id": id, "name": name, "cols": 20, "rows": 14, "ground": Color(0.55, 0.42, 0.28), "ground2": Color(0.52, 0.40, 0.26),
		"path": Color(0.55, 0.42, 0.28), "paths": [], "zones": [], "buildings": [], "npcs": [], "signs": [], "waters": [],
		"banks": [], "taps": [], "dark": false, "spawn": Vector2i(10, 10), "interior": true, "kind": kind,
		"triggers": [_t(10, 12, exit_to, ex, ey)], "furniture": [
			_f(2, 2, 4, 2, Color(0.45, 0.32, 0.18), "counter"), _f(14, 2, 4, 2, Color(0.4, 0.3, 0.2), "shelves"),
			_f(2, 9, 3, 2, Color(0.5, 0.36, 0.2), "table"), _f(15, 9, 3, 2, Color(0.48, 0.34, 0.19), "stove")]}

static func all() -> Dictionary:
	var A := {}
	var d: Dictionary

	# ---------------- OLD STAGE ROAD (table 3) ----------------
	d = _route("old_stage_road", "The Old Stage Road", Color(0.74, 0.63, 0.40), Color(0.70, 0.59, 0.37))
	d["zones"] = [_z(3, 4, 12, 9, 3, "dry"), _z(25, 4, 12, 9, 3, "dry"), _z(4, 18, 13, 8, 3, "dry"), _z(24, 18, 12, 8, 3, "dry")]
	d["signs"] = [_s(20, 27, "OLD STAGE ROAD - CALICHE CROSSING NORTH"), _s(8, 10, "A stopped stagecoach, long emptied.")]
	d["npcs"] = [_n("Line Rider", 22, 14, Color(0.4, 0.35, 0.25), ["Dry grass and scrub country now. Critters hear you sooner here, so walk soft.", "Caliche Crossing is north. Ross Calloway brands his herd in the yard there."]),
		_n("Wagon Driver Ortiz", 12, 20, Color(0.38, 0.42, 0.3), ["Ortiz drove the Vesper road in its good years and still keeps the schedule."], {"type": "trainer", "id": "stage_road_driver"})]
	d["triggers"] = [_t(19, 28, "home_valley", 19, 2), _t(20, 28, "home_valley", 20, 2),
		_t(19, 1, "trading_post", 19, 27), _t(20, 1, "trading_post", 20, 27)]
	A["old_stage_road"] = d

	# ---------------- CALICHE CROSSING — Desert Trading Post (pueblo adobe) ----------------
	d = _town("trading_post", "Caliche Crossing", Color(0.80, 0.66, 0.44), Color(0.76, 0.62, 0.41))
	d["buildings"] = [
		_b("General Store", 4, 5, 8, 5, Color(0.85, 0.68, 0.48), "store", "int_tp_store"),
		_b("Rest House", 28, 5, 7, 5, Color(0.88, 0.70, 0.50), "rest", "int_tp_rest"),
		_b("Railroad Depot", 16, 5, 7, 4, Color(0.55, 0.32, 0.24), "brick", "int_tp_depot"),
		_b("Telegraph Office", 30, 19, 6, 4, Color(0.82, 0.64, 0.45), "adobe", "int_tp_telegraph"),
		_b("Adobe House", 5, 20, 6, 4, Color(0.84, 0.65, 0.46), "adobe"),
		_b("Adobe House", 13, 21, 5, 4, Color(0.81, 0.62, 0.43), "adobe")]
	d["signs"] = [_s(20, 13, "CALICHE CROSSING"), _s(33, 12, "BRANDING YARD - ROSs CALLOWAY".replace("ROss", "ROSS")), _s(6, 16, "CALICHE FLATS EAST - SAGUARO STAND BEYOND")]
	d["npcs"] = [
		_n("Ross Calloway", 33, 14, Color(0.5, 0.28, 0.16), ["So you are the one Sage sent up the road. I am Ross Calloway. I run cattle and I do my own branding.", "Any fool can start a herd. What are you going to do on the bad year? Answer me in the yard, with your posse."], {"type": "boss", "id": "ross", "badge": "brand", "post": ["Brand Badge sits right on you. Bad years come for everybody. Walk like you know it."]}),
		_n("Branding Hand", 30, 12, Color(0.45, 0.38, 0.28), ["Ross brands every calf himself. Says a brand is a promise you make in iron."]),
		_n("Wagon Driver", 10, 14, Color(0.38, 0.42, 0.3), ["Road east runs through the Caliche Flats. Mind the sand pits. Things wait in them."])]
	d["triggers"] = [_t(19, 28, "old_stage_road", 19, 2), _t(20, 28, "old_stage_road", 20, 2),
		_t(19, 1, "wetland_road", 19, 27, "brand", "", ["The road north is wetlands country, and Tobe Merritt's weir keeps it wet. Ross's Brand Badge opens this road. Win it in the branding yard first."]),
		_t(20, 1, "wetland_road", 20, 27, "brand", "", ["The road north is wetlands country. Ross's Brand Badge opens this road. Win it in the branding yard first."]),
		_t(38, 15, "caliche_flats", 2, 15), _t(38, 16, "caliche_flats", 2, 16)]
	A["trading_post"] = d

	# ---------------- CALICHE FLATS (table 4) ----------------
	d = _route("caliche_flats", "Caliche Flats", Color(0.82, 0.68, 0.45), Color(0.78, 0.64, 0.42))
	d["zones"] = [_z(4, 4, 14, 10, 4, "scrub"), _z(22, 4, 14, 10, 4, "scrub"), _z(5, 18, 13, 8, 4, "scrub"), _z(23, 18, 13, 8, 4, "scrub")]
	d["npcs"] = [_n("Herder Vance", 14, 14, Color(0.44, 0.38, 0.26), ["Vance herds goats across the caliche and fights to pass the noon hour."], {"type": "trainer", "id": "caliche_herder"})]
	d["signs"] = [_s(20, 15, "CALICHE FLATS"), _s(34, 8, "SAGUARO STAND EAST - BRAND BADGE COUNTRY")]
	d["triggers"] = [_t(1, 15, "trading_post", 37, 15), _t(1, 16, "trading_post", 37, 16),
		_t(38, 15, "saguaro_stand", 2, 15, "brand", "", ["The Saguaro Stand is old country. The wardens' word and Ross's Brand Badge open it."]), _t(38, 16, "saguaro_stand", 2, 16, "brand", "", ["The Saguaro Stand is old country. Ross's Brand Badge opens it."])]
	A["caliche_flats"] = d

	# ---------------- SAGUARO STAND (table 5 + Ancient Saguaro) ----------------
	d = _route("saguaro_stand", "The Saguaro Stand", Color(0.80, 0.65, 0.43), Color(0.76, 0.61, 0.40))
	d["zones"] = [_z(4, 4, 14, 10, 5, "scrub"), _z(22, 4, 14, 10, 5, "scrub"), _z(5, 18, 30, 8, 5, "scrub")]
	d["signs"] = [_s(20, 8, "THE SAGUARO STAND - WALK QUIET")]
	d["npcs"] = [
		_n("The Ancient Saguaro", 20, 6, Color(0.25, 0.45, 0.25), ["It was old when the town was founded. Someone swears it has moved once, in living memory.", "It does not fight and cannot be fought. Keeping company is the whole of the dealing here."], {"type": "legendary", "id": "saguaro_first"}),
		_n("Warden Scout", 17, 8, Color(0.35, 0.4, 0.3), ["Poachers marked this stand for spine-rack and bloom crown. A night's watch is owed here. The wardens remember who keeps it."])]
	d["triggers"] = [_t(1, 15, "caliche_flats", 37, 15), _t(1, 16, "caliche_flats", 37, 16)]
	A["saguaro_stand"] = d

	# ---------------- REEDWATER ROAD / WETLANDS (table 6, Cobb's Crossing) ----------------
	d = _route("wetland_road", "Reedwater Road", Color(0.55, 0.62, 0.38), Color(0.51, 0.58, 0.35))
	d["waters"] = [_w(1, 13, 38, 3, true)]
	d["zones"] = [_z(3, 4, 14, 7, 6, "reeds"), _z(23, 4, 14, 7, 6, "reeds"), _z(3, 18, 14, 8, 6, "reeds"), _z(23, 18, 14, 8, 6, "reeds"), _z(2, 13, 36, 3, 6, "reeds", 0.08)]
	d["banks"] = [Vector2i(19, 12), Vector2i(20, 12), Vector2i(19, 17), Vector2i(20, 17)]
	d["signs"] = [_s(20, 20, "COBB'S CROSSING - WADE SLOW"), _s(20, 6, "MERRITT LANDING NORTH")]
	d["npcs"] = [_n("Old Cobb", 22, 18, Color(0.5, 0.42, 0.3), ["I ferried this reach sixty years. I ferried Vesper Flats out, family by family, the year the spring failed. I remember the order they left in.", "Charge is what you think it is worth, in coin or news. Wade slow. The reeds decide if you are worth meeting."]),
		_n("Fisher Ana", 8, 10, Color(0.42, 0.44, 0.34), ["Ana casts from this bank every morning and defends the spot like a deed."], {"type": "trainer", "id": "wetland_fisher"})]
	d["triggers"] = [_t(19, 28, "trading_post", 19, 2), _t(20, 28, "trading_post", 20, 2),
		_t(19, 1, "river_landing", 19, 27), _t(20, 1, "river_landing", 20, 27)]
	A["wetland_road"] = d

	# ---------------- MERRITT LANDING — River Landing (timber/boardwalk) ----------------
	d = _town("river_landing", "Merritt Landing", Color(0.60, 0.64, 0.42), Color(0.56, 0.60, 0.39))
	d["waters"] = [_w(30, 20, 9, 9, true)]
	d["buildings"] = [
		_b("The Mill", 4, 5, 8, 6, Color(0.55, 0.44, 0.32), "timber"),
		_b("Rest House", 28, 5, 7, 5, Color(0.62, 0.50, 0.36), "rest", "int_rl_rest"),
		_b("General Store", 16, 5, 7, 5, Color(0.58, 0.46, 0.33), "store", "int_rl_store"),
		_b("Railroad Depot", 30, 19, 7, 4, Color(0.55, 0.32, 0.24), "brick", "int_rl_depot"),
		_b("Landing House", 5, 20, 6, 4, Color(0.60, 0.48, 0.35), "timber")]
	d["zones"] = [_z(30, 20, 9, 9, 7, "reeds", 0.08)]
	d["banks"] = [Vector2i(29, 22), Vector2i(29, 24), Vector2i(32, 19), Vector2i(35, 19)]
	d["signs"] = [_s(20, 13, "MERRITT LANDING"), _s(33, 12, "MILL YARD AND WEIR"), _s(34, 18, "THE MILLPOND - CAST FROM MARKED BANKS")]
	d["npcs"] = [
		_n("Tobe Merritt", 33, 14, Color(0.30, 0.42, 0.45), ["Tobe Merritt, miller, third generation. The weir my grandfather built is why the wetlands are wetlands.", "Everybody downstream is thirsty. Who do you open the gate for first? Show me at the weir, with your posse."], {"type": "boss", "id": "tobe", "badge": "weir", "post": ["Weir Badge earned. The Grandwhisk approves, and around here that is the higher office."]}),
		_n("Sadie Larkin", 28, 22, Color(0.55, 0.25, 0.35), ["Beat you to the landing. My starter grew up on the road, near as I can tell. I keep a field book now, like Sage. It is better organised than yours."], {"type": "rival", "n": 2, "req_badge": "weir", "done_flag": "rival2_done"}),
		_n("Well-Keeper", 24, 12, Color(0.35, 0.45, 0.5), ["I keep the well and the water levels. Water moves can be learned by the patient."], {"type": "tutor", "id": "wellkeeper"}),
		_n("Net Mender", 12, 14, Color(0.42, 0.40, 0.30), ["Cast a tin lure from a marked bank and the hunters come to you. Wading is honest work, but casting is dinner."])]
	d["triggers"] = [_t(19, 28, "wetland_road", 19, 2), _t(20, 28, "wetland_road", 20, 2),
		_t(38, 15, "millpond", 2, 15), _t(38, 16, "millpond", 2, 16),
		_t(19, 1, "canyon_walls", 19, 27), _t(20, 1, "canyon_walls", 20, 27)]
	A["river_landing"] = d

	# ---------------- MILLPOND (table 7) ----------------
	d = _route("millpond", "The Millpond", Color(0.58, 0.62, 0.40), Color(0.54, 0.58, 0.37))
	d["waters"] = [_w(10, 6, 20, 14, true)]
	d["zones"] = [_z(10, 6, 20, 14, 7, "reeds", 0.08), _z(3, 22, 12, 6, 7, "reeds"), _z(25, 22, 12, 6, 7, "reeds")]
	d["banks"] = [Vector2i(9, 10), Vector2i(9, 14), Vector2i(30, 10), Vector2i(30, 14), Vector2i(16, 5), Vector2i(22, 5), Vector2i(16, 20), Vector2i(22, 20)]
	d["signs"] = [_s(20, 24, "THE MILLPOND - GRANDWHISK COUNTRY")]
	d["triggers"] = [_t(1, 15, "river_landing", 37, 15), _t(1, 16, "river_landing", 37, 16)]
	A["millpond"] = d

	# ---------------- CANYON WALLS ROAD (table 9, tapping country) ----------------
	d = _route("canyon_walls", "Cottonwood Road", Color(0.72, 0.58, 0.40), Color(0.68, 0.54, 0.37))
	d["zones"] = [_z(3, 4, 14, 10, 9, "scrub"), _z(23, 4, 14, 10, 9, "scrub"), _z(4, 18, 13, 8, 9, "scrub"), _z(24, 18, 12, 8, 9, "scrub")]
	d["taps"] = [Vector2i(10, 10), Vector2i(30, 8), Vector2i(12, 22), Vector2i(29, 21)]
	d["signs"] = [_s(20, 15, "COTTONWOOD ROAD"), _s(10, 9, "WINDMILL TANK - TAP IT AND SEE"), _s(6, 15, "THE PRESERVE - WARDEN'S GATE WEST")]
	d["npcs"] = [_n("Tank Keeper", 14, 14, Color(0.45, 0.38, 0.26), ["Knock a windmill tank or a dead cottonwood before you trust it. Half the sky lives in them. Once per tank, mind."])]
	d["triggers"] = [_t(19, 28, "river_landing", 19, 2), _t(20, 28, "river_landing", 20, 2),
		_t(1, 15, "preserve", 37, 15, "weir", "", ["The Preserve gate is warden country. Tobe's Weir Badge opens the road this far."]), _t(1, 16, "preserve", 37, 16, "weir", "", ["The Preserve gate is warden country. Tobe's Weir Badge opens the road this far."]),
		_t(19, 1, "mining_town", 19, 27, "warden", "", ["Echo Gulch and the mine lie north. Chief Warden Ines Duarte's Warden Badge opens this road. Win it in the Preserve canyon."]),
		_t(20, 1, "mining_town", 20, 27, "warden", "", ["Echo Gulch lies north. The Warden Badge opens this road."])]
	A["canyon_walls"] = d

	# ---------------- THE PRESERVE (table 8, warden rules) ----------------
	d = _route("preserve", "The Preserve", Color(0.70, 0.56, 0.38), Color(0.66, 0.52, 0.35))
	d["zones"] = [_z(3, 4, 15, 10, 8, "scrub", 0.09), _z(3, 17, 15, 9, 8, "scrub", 0.09), _z(21, 4, 10, 8, 8, "scrub", 0.09)]
	d["buildings"] = [_b("Warden Station", 30, 20, 7, 5, Color(0.60, 0.48, 0.34), "station", "int_preserve_station")]
	d["signs"] = [_s(35, 13, "THE PRESERVE - WARDEN RULES"), _s(34, 17, "RULES: TWO CATCHES PER VISIT. WARDEN'S CHOICE OF GROUND. THE SEASON'S COUNTED SPECIES ARE OBSERVE-ONLY. REGISTER AT THE GATE.")]
	d["npcs"] = [
		_n("Gate Warden", 36, 14, Color(0.32, 0.40, 0.28), ["Stop at the gate and register. Two catches per visit, warden's choice of ground, and the season's counted species are observe-only. Those are the rules inside this canyon.", "Registering your visit now. Walk it, watch, and be watched."], {"type": "gate", "flag": "preserve_visit"}),
		_n("Chief Warden Ines Duarte", 24, 8, Color(0.30, 0.36, 0.24), ["Ines Duarte. I was a poacher as a girl, the best in three counties. That is why the wardens hired me, and why I am hard on orb thieves.", "Out there it is not yours because you can catch it. What makes anything yours? Answer it in the canyon, on my ground."], {"type": "boss", "id": "ines", "badge": "warden", "req_flag": "preserve_visit", "post": ["Warden Badge earned. The canyon is a little less afraid of you now. That is the highest praise it gives."]}),
		_n("Felix Aranda", 8, 22, Color(0.42, 0.30, 0.34), ["Just a traveller, friend. Just passing through the canyon. Nothing in my bags worth a warden's time."]),
		_n("Warden", 33, 27, Color(0.34, 0.40, 0.27), ["Six of us on rotation. Ex-poachers, ex-riders, and one ex-clerk who came for the quiet and stayed for the work."]),
		_n("Warden Iker", 30, 10, Color(0.34, 0.40, 0.27), ["Warden Iker walks the canyon mouth. A sparring round is how wardens say hello."], {"type": "trainer", "id": "canyon_watcher"})]
	# The canyon mouth is a fence line at column 20 with a five-row gate:
	# solid fence above and below, gate triggers on EVERY gate row
	# (row 13 used to be an ungated hole you could stroll through
	# sideways — review item 17). Registered walkers pass freely;
	# the unregistered are turned back with the warden's message.
	d["furniture"] = [_f(20, 1, 1, 11, Color(0.45, 0.33, 0.2), "gate fence"), _f(20, 17, 1, 12, Color(0.45, 0.33, 0.2), "gate fence")]
	d["spawn"] = Vector2i(35, 15) # east of the gate, by the Gate Warden (the route default sat on the new fence line)
	d["triggers"] = [_t(38, 15, "canyon_walls", 2, 15), _t(38, 16, "canyon_walls", 2, 16),
		_t(20, 12, "preserve", 20, 13, "", "preserve_visit", ["The canyon mouth is gated. Register with the Gate Warden first. The rules are on the sign, and the wardens mean them."]),
		_t(20, 13, "preserve", 20, 13, "", "preserve_visit", ["The canyon mouth is gated. Register with the Gate Warden first."]),
		_t(20, 14, "preserve", 20, 13, "", "preserve_visit", ["The canyon mouth is gated. Register with the Gate Warden first."]),
		_t(20, 15, "preserve", 20, 13, "", "preserve_visit", ["The canyon mouth is gated. Register with the Gate Warden first."]),
		_t(20, 16, "preserve", 20, 13, "", "preserve_visit", ["The canyon mouth is gated. Register with the Gate Warden first."])]
	A["preserve"] = d

	# ---------------- ECHO GULCH — Mining Town (timber, stone, headframe) ----------------
	d = _town("mining_town", "Echo Gulch", Color(0.66, 0.56, 0.42), Color(0.62, 0.52, 0.39))
	d["buildings"] = [
		_b("Mine Yard & Headframe", 4, 4, 9, 6, Color(0.50, 0.42, 0.34), "timber"),
		_b("Echo Cave Mouth", 30, 4, 7, 5, Color(0.42, 0.38, 0.36), "stone", "echo_cave_upper"),
		_b("Assay Office", 16, 5, 7, 5, Color(0.58, 0.54, 0.48), "stone", "int_mt_assay"),
		_b("Rest House", 28, 19, 7, 5, Color(0.60, 0.48, 0.35), "rest", "int_mt_rest"),
		_b("General Store", 5, 20, 7, 5, Color(0.56, 0.44, 0.32), "store", "int_mt_store"),
		_b("Railroad Depot", 17, 20, 7, 4, Color(0.55, 0.32, 0.24), "brick", "int_mt_depot"),
		_b("Prospector Tents", 32, 12, 5, 3, Color(0.78, 0.72, 0.60), "tent")]
	d["signs"] = [_s(20, 13, "ECHO GULCH"), _s(8, 12, "MINE YARD - SHIFT CHANGE FIGHTS"), _s(33, 11, "ECHO CAVE - TAKE A LAMP")]
	d["npcs"] = [
		_n("Foreman Cole Brandt", 8, 13, Color(0.35, 0.30, 0.28), ["Cole Brandt. I own this mine the way a man owns a fire: it feeds the whole town and it will kill somebody if I look away.", "Everything down there is worth money except the men. What do you do with a fact like that? The yard, at shift change. Bring your posse."], {"type": "boss", "id": "brandt", "badge": "headframe", "post": ["Headframe Badge. My Gemmaw lit your fight fair. The ledger has a column for that too, starting tonight."]}),
		_n("Ruthie Kane", 24, 14, Color(0.48, 0.32, 0.24), ["Ruthie Kane. Best powder hand Brandt ever had, once. Let go in the accident year. I do not talk about powder anymore."]),
		_n("Miner", 14, 12, Color(0.40, 0.36, 0.30), ["Powder's gone missing from the stores. Brandt suspects his own men, and it is eating him alive. Pete at the assay office noticed first."])]
	d["triggers"] = [_t(19, 28, "canyon_walls", 19, 2), _t(20, 28, "canyon_walls", 20, 2),
		_t(19, 1, "mesa_climb", 19, 27, "headframe", "", ["The Mesa Climb rises north. Foreman Brandt's Headframe Badge opens this road. Win it in the mine yard."]),
		_t(20, 1, "mesa_climb", 20, 27, "headframe", "", ["The Mesa Climb rises north. The Headframe Badge opens this road."])]
	A["mining_town"] = d

	# ---------------- ECHO CAVE, UPPER DARK (table 10, cave dark by lamp) ----------------
	d = _route("echo_cave_upper", "Echo Cave — Upper Dark", Color(0.30, 0.28, 0.30), Color(0.27, 0.25, 0.27), 36, 24)
	d["dark"] = true
	d["paths"] = [Rect2i(17, 1, 3, 22)]
	d["zones"] = [_z(3, 3, 13, 8, 10, "cave", 0.12), _z(20, 3, 13, 8, 10, "cave", 0.12), _z(3, 14, 13, 7, 10, "cave", 0.12), _z(20, 14, 13, 7, 10, "cave", 0.12)]
	d["signs"] = [_s(18, 20, "ECHO CAVE - UPPER DARK. BEYOND THE LAMP, THEY COME TO THE LIGHT.")]
	d["npcs"] = [_n("Lamp Keeper", 18, 19, Color(0.45, 0.40, 0.22), ["Lamp lit? Good. Standing still in the dark works too. The dark is patient, and so are they."])]
	d["triggers"] = [_t(17, 22, "mining_town", 33, 11), _t(18, 22, "mining_town", 33, 11), _t(19, 22, "mining_town", 33, 11),
		_t(17, 1, "echo_cave_deep", 18, 21, "rodeo", "", ["The deep dark is below, and the gang's finale waits in it. Frankie's Rodeo Badge opens the deep road."]),
		_t(18, 1, "echo_cave_deep", 18, 21, "rodeo", "", ["The deep dark waits. The Rodeo Badge opens the deep road."]),
		_t(19, 1, "echo_cave_deep", 18, 21, "rodeo", "", ["The deep dark waits. The Rodeo Badge opens the deep road."])]
	d["spawn"] = Vector2i(18, 20)
	A["echo_cave_upper"] = d

	# ---------------- ECHO CAVE, DEEP DARK (table 18, gang finale) ----------------
	d = _route("echo_cave_deep", "Echo Cave — Deep Dark", Color(0.24, 0.22, 0.26), Color(0.21, 0.19, 0.23), 36, 24)
	d["dark"] = true
	d["paths"] = [Rect2i(17, 1, 3, 22)]
	d["zones"] = [_z(3, 3, 13, 8, 18, "cave", 0.12), _z(20, 3, 13, 8, 18, "cave", 0.12), _z(3, 14, 13, 7, 18, "cave", 0.12), _z(20, 14, 13, 7, 18, "cave", 0.12)]
	d["signs"] = [_s(18, 20, "THE DEEP DARK. THE CAVE HAS BEEN MAKING A SOUND THE WHOLE GAME.")]
	d["npcs"] = [
		_n("Silas Marlowe", 18, 8, Color(0.30, 0.26, 0.30), ["You hear it too, then. The river is down here, in a new course, because the old one fell in. Ruthie's charges are set. She will not light them. That is your opening, and we both know it."], {"type": "story", "id": "gang6_deepcave"}),
		_n("The Underground River", 18, 5, Color(0.20, 0.40, 0.48), ["Not a catch. A presence. A serpent longer than the cave, moving in its own new course, because the old one collapsed in a cave-in nobody caused."], {"type": "legendary", "id": "river_deep"})]
	d["triggers"] = [_t(17, 22, "echo_cave_upper", 18, 2), _t(18, 22, "echo_cave_upper", 18, 2), _t(19, 22, "echo_cave_upper", 18, 2)]
	d["spawn"] = Vector2i(18, 20)
	A["echo_cave_deep"] = d

	# ---------------- MESA CLIMB (table 11) ----------------
	d = _route("mesa_climb", "The Mesa Climb", Color(0.74, 0.58, 0.40), Color(0.70, 0.54, 0.37))
	d["zones"] = [_z(3, 4, 14, 10, 11, "scrub"), _z(23, 4, 14, 10, 11, "scrub"), _z(4, 18, 13, 8, 11, "scrub"), _z(24, 18, 12, 8, 11, "scrub")]
	d["signs"] = [_s(20, 15, "THE MESA CLIMB - IN ORDER, UPWARD, WITHOUT HURRY")]
	d["triggers"] = [_t(19, 28, "mining_town", 19, 2), _t(20, 28, "mining_town", 20, 2),
		_t(19, 1, "mesa_settlement", 19, 27), _t(20, 1, "mesa_settlement", 20, 27)]
	A["mesa_climb"] = d

	# ---------------- ALTO MESA — Mesa Settlement (sandstone terraces) ----------------
	d = _town("mesa_settlement", "Alto Mesa", Color(0.78, 0.62, 0.42), Color(0.74, 0.58, 0.39))
	d["buildings"] = [
		_b("Meeting House", 16, 4, 8, 5, Color(0.66, 0.58, 0.48), "stone"),
		_b("Rest House", 28, 5, 7, 5, Color(0.76, 0.60, 0.42), "rest", "int_ms_rest"),
		_b("General Store", 5, 5, 7, 5, Color(0.74, 0.58, 0.40), "store", "int_ms_store"),
		_b("Telegraph Office", 30, 19, 6, 4, Color(0.75, 0.59, 0.41), "adobe", "int_ms_telegraph"),
		_b("Terrace House", 5, 20, 6, 4, Color(0.77, 0.61, 0.43), "adobe"),
		_b("Terrace House", 13, 21, 5, 4, Color(0.73, 0.57, 0.40), "adobe")]
	d["signs"] = [_s(20, 13, "ALTO MESA - NOTHING NEW IN A HUNDRED YEARS"), _s(33, 12, "THE TERRACED RING"), _s(8, 16, "LADDERS UP TO THE MESA TOP AND THE DAWN SHELF")]
	d["npcs"] = [
		_n("Anselmo 'Sel' Quintero", 33, 14, Color(0.45, 0.36, 0.22), ["Sel Quintero. I decide which of the old houses gets repaired this year, and which one waits.", "We keep everything here. It is slow and it is heavy. What is worth keeping at that price? The ring answers it one terrace at a time, upward."], {"type": "boss", "id": "sel", "badge": "terrace", "post": ["Terrace Badge. My Plateauback carries a better town than mine, he says. Nothing on it is waiting for repairs."]}),
		_n("Map-Maker", 24, 12, Color(0.40, 0.38, 0.30), ["I draw the mesa the way it repairs itself: one terrace at a time. Sky moves are learned by watching the dawn shelf. "], {"type": "tutor", "id": "mapmaker"}),
		_n("Terrace Keeper", 12, 14, Color(0.48, 0.40, 0.28), ["At dawn the whole town saw the Phoenix carry the light up the mesa side. The way weather is seen. Nobody cheered. Everybody watched."]),
		_n("Mason Tere", 16, 18, Color(0.46, 0.40, 0.30), ["Tere repairs the terrace she is standing on, every day, whether it needs it or not."], {"type": "trainer", "id": "mesa_mason"})]
	d["triggers"] = [_t(19, 28, "mesa_climb", 19, 2), _t(20, 28, "mesa_climb", 20, 2),
		_t(38, 15, "mesa_top", 2, 15), _t(38, 16, "mesa_top", 2, 16),
		_t(1, 15, "vesper_flats", 37, 15, "terrace", "", ["The old road west goes to Vesper Flats, a town the railroad left. Sel's Terrace Badge opens this road."]),
		_t(1, 16, "vesper_flats", 37, 16, "terrace", "", ["The old road west goes to Vesper Flats. The Terrace Badge opens this road."])]
	A["mesa_settlement"] = d

	# ---------------- MESA TOP / DAWN SHELF (table 12 + Dawn Phoenix) ----------------
	d = _route("mesa_top", "Mesa Top and the Dawn Shelf", Color(0.76, 0.62, 0.42), Color(0.72, 0.58, 0.39))
	d["zones"] = [_z(4, 4, 14, 10, 12, "high"), _z(22, 4, 14, 10, 12, "high"), _z(5, 18, 30, 8, 12, "high")]
	d["signs"] = [_s(20, 8, "THE DAWN SHELF - FIRST LIGHT COUNTRY")]
	d["npcs"] = [_n("Dawn Phoenix", 20, 6, Color(0.85, 0.55, 0.20), ["It carries the dawn up the mesa side. Keep up with it on foot, from the mesa foot to this shelf, before the light tops the rim. Fail, and it is simply gone for the day. Dawn is a schedule, not a mood."], {"type": "legendary", "id": "phoenix_dawn"})]
	d["triggers"] = [_t(1, 15, "mesa_settlement", 37, 15), _t(1, 16, "mesa_settlement", 37, 16)]
	A["mesa_top"] = d

	# ---------------- VESPER FLATS — ghost town (tables 13/14) ----------------
	d = _town("vesper_flats", "Vesper Flats", Color(0.62, 0.55, 0.44), Color(0.58, 0.51, 0.41))
	d["buildings"] = [
		_b("Vesper Hotel", 5, 5, 9, 6, Color(0.60, 0.50, 0.40), "timber", "int_vesper_hotel"),
		_b("General Store (closed)", 28, 5, 8, 5, Color(0.58, 0.48, 0.38), "store", "int_vesper_store"),
		_b("Assay Office (empty)", 17, 5, 6, 4, Color(0.60, 0.54, 0.46), "stone", "int_vesper_store"),
		_b("Empty House", 6, 20, 6, 4, Color(0.59, 0.49, 0.39), "adobe", "int_vesper_store"),
		_b("Empty House", 30, 20, 6, 4, Color(0.57, 0.47, 0.37), "adobe", "int_vesper_store")]
	d["zones"] = [_z(14, 20, 12, 8, 14, "spring", 0.09)]
	d["signs"] = [_s(20, 13, "VESPER FLATS - THE EVENING HOUR"), _s(20, 19, "THE DRY SPRING - ONE GREEN CORNER STILL SEEPS"), _s(33, 12, "HOTEL COURTYARD - LAMPLIGHT AFTER DARK")]
	d["npcs"] = [
		_n("Alba Reyes", 33, 14, Color(0.35, 0.30, 0.38), ["Alba Reyes. I came to the hotel as a cook, and I inherited it by staying. Register is open, lamps are trimmed, beds are made.", "Some things are worth keeping even when the world has moved on. What are you keeping? In my courtyard, after dark, by lamplight. Those are my terms."], {"type": "boss", "id": "alba", "badge": "vesper", "tutor": "alba", "post": ["Vesper Badge. You kept your word and your lamp lit. The town notices that. I notice it.", "And after dark, in this courtyard, I teach what the night teaches. Bring a critter that has behaved well in my hotel, and we will see to its lessons."]}),
		_n("Sadie Larkin", 24, 22, Color(0.55, 0.25, 0.35), ["I got here first. Helped Alba a week without being asked. Riders watched this hotel two nights running, and left. I am angry, and not at you. At everyone who let this town empty."], {"type": "rival", "n": 3, "done_flag": "rival3_done"}),
		_n("Traveller", 12, 14, Color(0.44, 0.38, 0.30), ["Scouts watched the hotel for two nights and left. Alba reports it the way she reports the weather."], {"type": "story", "id": "gang3_scouts"}),
		_n("The Dry Spring", 20, 24, Color(0.30, 0.42, 0.45), ["Dry cracked earth, and one green corner where something still seeps. At night the Wispling line drifts where the water was. If a Mooncoyote yips in the open street tonight, something may answer."], {"type": "legendary", "id": "coyote_night"})]
	d["triggers"] = [_t(38, 15, "mesa_settlement", 2, 15), _t(38, 16, "mesa_settlement", 2, 16),
		_t(1, 15, "storm_plains", 37, 15, "vesper", "", ["The Storm Plains open west, and Bea Hollander's station gates with them. Alba's Vesper Badge opens this road. Win it in the hotel courtyard, after dark."]),
		_t(1, 16, "storm_plains", 37, 16, "vesper", "", ["The Storm Plains open west. The Vesper Badge opens this road."])]
	A["vesper_flats"] = d

	# ---------------- STORM PLAINS (tables 15/16, Bea's station) ----------------
	d = _route("storm_plains", "The Storm Plains", Color(0.66, 0.66, 0.40), Color(0.62, 0.62, 0.37))
	d["zones"] = [_z(3, 4, 15, 10, 15, "plains", 0.10), _z(22, 4, 15, 10, 15, "plains", 0.10), _z(4, 18, 14, 8, 15, "plains", 0.10), _z(23, 18, 14, 8, 15, "plains", 0.10)]
	d["signs"] = [_s(20, 8, "BEA HOLLANDER'S STATION - THE WINDMILL CIRCLE"), _s(20, 20, "STORM COUNTRY. WHEN THE AIR GOES STILL, LISTEN FOR BOOMING.")]
	d["npcs"] = [
		_n("Beatrice 'Bea' Hollander", 20, 10, Color(0.30, 0.38, 0.48), ["Bea Hollander. Biggest grazing station on the plains, a day's ride in every direction, run from a windmill circle my grandmother planted.", "I own more land than you will walk in a year. Tell me what it is for. Beat me, and my gates, wells, and short cuts are yours for good. That is a business proposition."], {"type": "boss", "id": "bea", "badge": "windmill", "post": ["Windmill Badge. Gates, wells, and short cuts are open to you for good. A deal is a deal."]}),
		_n("Station Hand", 26, 12, Color(0.44, 0.40, 0.30), ["When a storm is on the plains, the fair-weather table is done. Nothing about it is safe, and Bea will tell you so herself."]),
		_n("Station Rider Cole", 14, 20, Color(0.42, 0.40, 0.30), ["Cole rides Bea Hollander's fence lines and has opinions about the weather."], {"type": "trainer", "id": "plains_rider"})]
	d["triggers"] = [_t(38, 15, "vesper_flats", 2, 15), _t(38, 16, "vesper_flats", 2, 16),
		_t(1, 15, "rail_line", 37, 15, "windmill", "", ["The rail line runs west, and a train is stopped on it, gently, the way a man parks a carriage. Bea's Windmill Badge opens this road."]),
		_t(1, 16, "rail_line", 37, 16, "windmill", "", ["The rail line runs west. The Windmill Badge opens this road."])]
	A["storm_plains"] = d

	# ---------------- RAIL LINE + STOPPED TRAIN (table 17, gang beat 4) ----------------
	d = _route("rail_line", "The Rail Line", Color(0.68, 0.60, 0.42), Color(0.64, 0.56, 0.39))
	d["zones"] = [_z(3, 4, 14, 9, 17, "rail"), _z(23, 4, 14, 9, 17, "rail"), _z(4, 19, 13, 8, 17, "rail"), _z(24, 19, 12, 8, 17, "rail")]
	d["signs"] = [_s(20, 15, "THE RAIL LINE - FAIRGROUND EDGE EAST OF FAIR JUNCTION"), _s(31, 15, "A STOPPED TRAIN. NO WRECK. SOMEONE STOPPED IT GENTLY.")]
	d["npcs"] = [
		_n("Dutch Doyle", 31, 13, Color(0.32, 0.34, 0.40), ["Dutch Doyle. I can stop a train anywhere, gently, without wrecking it. I was fired for running an engine past a washed-out bridge to get a town its medicine. Silas is the only man who ever asked what the firing was for."], {"type": "story", "id": "gang4_train"}),
		_n("Sadie Larkin", 28, 17, Color(0.55, 0.25, 0.35), ["Of course I was a passenger. The powder was already moved, but the baggage car is ours to save. I cover the baggage car. I am magnificent, and I will say so."]),
		_n("Rail Hand Piotr", 12, 10, Color(0.40, 0.38, 0.32), ["Piotr walks the rail line with a spike maul and a standing challenge."], {"type": "trainer", "id": "rail_hand"})]
	d["triggers"] = [_t(38, 15, "storm_plains", 2, 15), _t(38, 16, "storm_plains", 2, 16),
		_t(1, 15, "railroad_town", 37, 15), _t(1, 16, "railroad_town", 37, 16)]
	A["rail_line"] = d

	# ---------------- FAIR JUNCTION — Railroad Town (brick and iron) + County Fair ----------------
	d = _town("railroad_town", "Fair Junction", Color(0.70, 0.62, 0.46), Color(0.66, 0.58, 0.43))
	d["buildings"] = [
		_b("Railroad Depot", 16, 4, 8, 5, Color(0.55, 0.32, 0.24), "brick", "int_rt_depot"),
		_b("Rest House", 28, 5, 7, 5, Color(0.64, 0.50, 0.36), "rest", "int_rt_rest"),
		_b("General Store", 5, 5, 7, 5, Color(0.60, 0.46, 0.33), "store", "int_rt_store"),
		_b("Hollis's Forge", 5, 20, 7, 5, Color(0.48, 0.40, 0.36), "stone", "int_rt_forge"),
		_b("Telegraph Office", 30, 20, 6, 4, Color(0.62, 0.50, 0.38), "brick", "int_rt_telegraph"),
		_b("Bank", 17, 20, 6, 4, Color(0.58, 0.34, 0.26), "brick")]
	d["signs"] = [_s(20, 13, "FAIR JUNCTION"), _s(33, 15, "COUNTY FAIRGROUND EAST"), _s(8, 16, "HIGH NOON ROAD NORTH - RODEO BADGE COUNTRY")]
	d["npcs"] = [_n("Fair Hand", 24, 12, Color(0.46, 0.36, 0.26), ["Fair's in. Frankie Delacroix runs the rodeo ring and the whole fair with it. Public fight, crowd and all. That is exactly how Frankie wants it."])]
	d["triggers"] = [_t(38, 15, "rail_line", 2, 15), _t(38, 16, "rail_line", 2, 16),
		_t(38, 22, "county_fair", 2, 15), _t(38, 23, "county_fair", 2, 16),
		_t(19, 1, "high_noon", 19, 27, "rodeo", "", ["The High Noon Grounds stand in the Living Mountain's shadow. Frankie's Rodeo Badge opens this road. Win it in the rodeo ring, in front of the whole fair."]),
		_t(20, 1, "high_noon", 20, 27, "rodeo", "", ["The High Noon Grounds stand north. The Rodeo Badge opens this road."])]
	A["railroad_town"] = d

	# ---------------- COUNTY FAIR (rodeo ring, Frankie) ----------------
	d = _route("county_fair", "The County Fair", Color(0.72, 0.64, 0.44), Color(0.68, 0.60, 0.41))
	d["signs"] = [_s(20, 8, "THE RODEO RING"), _s(20, 22, "CANVAS BOOTHS - CONTESTS ARE CRITTER SKILL EVENTS IN THE RING")]
	d["npcs"] = [
		_n("Frankie Delacroix", 20, 12, Color(0.55, 0.30, 0.20), ["Frankie Delacroix. Rodeo champion. I have broken every bone a rider can break and come back grinning.", "Everybody is watching. What do you owe the ones who came to see? We settle it in the ring, in front of all of them. And if a critter is hurt for entertainment, I stop the fight. Badge or no badge."], {"type": "boss", "id": "frankie", "badge": "rodeo", "post": ["Rodeo Badge, earned in front of everybody. You fought clean with a crowd watching. That is the whole test."]}),
		_n("Fairgoer", 14, 18, Color(0.50, 0.42, 0.30), ["Skill events in the ring, not slot machines. The fair is a working fair."])]
	d["triggers"] = [_t(1, 15, "railroad_town", 37, 22), _t(1, 16, "railroad_town", 37, 23)]
	A["county_fair"] = d

	# ---------------- HIGH NOON GROUNDS (four yards + Champion) ----------------
	d = _route("high_noon", "The High Noon Grounds", Color(0.76, 0.62, 0.42), Color(0.72, 0.58, 0.39))
	d["buildings"] = [_b("Fair Camp (canvas)", 5, 22, 7, 4, Color(0.78, 0.72, 0.60), "tent", "int_hn_camp")]
	d["signs"] = [_s(20, 24, "THE HIGH NOON GROUNDS - FOUR YARDS, ONE HIGH RING"), _s(20, 6, "THE HIGH RING - IN THE LIVING MOUNTAIN'S SHADOW")]
	d["npcs"] = [
		_n("Sadie Larkin", 20, 25, Color(0.55, 0.25, 0.35), ["Last one, then. Full strength, both starters grown. Whoever wins, I walk you up to the high ring. Somebody from the valley should."], {"type": "rival", "n": 5, "done_flag": "rival5_done"}),
		_n("Gideon Marsh", 8, 18, Color(0.34, 0.32, 0.36), ["Gideon Marsh. Retired warden of the deep cave roads. I have not seen noon in forty years, and I chose the first yard on purpose."], {"type": "boss", "id": "gideon", "badge": "", "done_flag": "elite_gideon_done", "post": ["The first yard is yours. The dark taught you well."]}),
		_n("Odessa Vale", 31, 18, Color(0.50, 0.36, 0.24), ["Odessa Vale. I walk caravans through mirage country. I have never lost a traveller. Only, once, a road."], {"type": "boss", "id": "odessa", "badge": "", "done_flag": "elite_odessa_done", "req_flag": "elite_gideon_done", "req_lines": ["The yards are taken in order, traveller. Gideon's dark yard is first. It is always first."], "post": ["The second yard is yours. You found the road I lost."]}),
		_n("Captain Aurelio Paz", 8, 10, Color(0.30, 0.40, 0.50), ["Captain Aurelio Paz, mesa sky watcher. I keep the storm glass and call the weather for three towns."], {"type": "boss", "id": "aurelio", "badge": "", "done_flag": "elite_aurelio_done", "req_flag": "elite_odessa_done", "req_lines": ["In order, sky watcher to sky watcher. Odessa's yard stands between us. Walk it first."], "post": ["The third yard is yours. Clear skies behind you."]}),
		_n("Hattie Lindqvist", 31, 10, Color(0.42, 0.30, 0.40), ["Hattie Lindqvist. Storm chaser, the railroad's weather scout. I ride toward the fronts everyone else rides from."], {"type": "boss", "id": "hattie", "badge": "", "done_flag": "elite_hattie_done", "req_flag": "elite_aurelio_done", "req_lines": ["Aurelio reads the sky before I ride it. His yard first, then mine. That is the order of the grounds."], "post": ["The fourth yard is yours. Ride on up. He is waiting."]}),
		_n("Eli Ward, Champion", 20, 5, Color(0.40, 0.30, 0.20), ["Elias Ward. First champion of these grounds, back when they were just a ring of stones. Sage and I surveyed this whole territory together, once.", "You have seen the whole of it now. What is it for? I ask it before the fight, not after. By now, you know what it is."], {"type": "boss", "id": "eli", "badge": "", "done_flag": "champion_done", "req_flag": "elite_hattie_done", "req_lines": ["Ward is not being rude. The high ring is earned in order: four yards, then the Champion. Hattie's yard is the last of the four."], "post": ["Walk the crossing quietly, with your whole posse out. The manner of it is the answer."]})]
	d["triggers"] = [_t(19, 28, "railroad_town", 19, 2), _t(20, 28, "railroad_town", 20, 2),
		_t(19, 1, "living_mountain", 19, 27, "", "champion_done", ["The crossing is the last dealing of the story, and it comes after the Champion. Eli Ward waits at the high ring."]),
		_t(20, 1, "living_mountain", 20, 27, "", "champion_done", ["The crossing comes after the Champion. Eli Ward waits at the high ring."])]
	A["high_noon"] = d

	# ---------------- LIVING MOUNTAIN CROSSING (table 19) ----------------
	d = _route("living_mountain", "The Living Mountain Crossing", Color(0.72, 0.60, 0.42), Color(0.68, 0.56, 0.39))
	d["zones"] = [_z(3, 4, 14, 10, 19, "high"), _z(23, 4, 14, 10, 19, "high"), _z(4, 18, 13, 8, 19, "high"), _z(24, 18, 12, 8, 19, "high")]
	d["signs"] = [_s(20, 24, "THE CROSSING - WALKING PACE. WHOLE POSSE OUT. NO RUNNING, NO FIGHTING ON THE MOUNTAIN ITSELF.")]
	d["npcs"] = [
		_n("The Crossing", 20, 25, Color(0.45, 0.38, 0.30), ["Cross quietly, the way you cross a room where someone is sleeping. Any critter that crosses without running, fighting, or being recalled earns the Guide's crossing mark."], {"type": "legendary", "id": "mountain_crossing"}),
		_n("The Far Side", 20, 4, Color(0.45, 0.38, 0.30), ["There is a second, harder crossing: waking it kindly. Waking it to something, at the Dawn Phoenix's choosing, not yours. That is post-game country, and it keeps."], {"type": "legendary", "id": "mountain_kind"})]
	d["triggers"] = [_t(19, 28, "high_noon", 19, 2), _t(20, 28, "high_noon", 20, 2)]
	A["living_mountain"] = d

	# ---------------- CRITTER RANCH (Home Valley edge; via Amos & Ruth) ----------------
	d = _route("critter_ranch", "The Critter Ranch", Color(0.72, 0.64, 0.40), Color(0.68, 0.60, 0.37), 30, 22)
	d["paths"] = [Rect2i(14, 1, 2, 20), Rect2i(2, 11, 26, 2)]
	d["buildings"] = [_b("Ranch House (Callahan)", 11, 3, 8, 5, Color(0.82, 0.62, 0.44), "adobe")]
	d["signs"] = [_s(15, 13, "CRITTER RANCH - POND PEN, SHADE PEN, BURROW FIELD"), _s(15, 19, "SOUTH GATE - HOME VALLEY")]
	d["npcs"] = [
		_n("Amos Callahan", 12, 12, Color(0.42, 0.36, 0.26), ["Amos Callahan. I keep the habitat pens: pond, shade, and burrow field. Critters left here are kept by habitat, not by box.", "Leave one with me, or take one back out — the pens are a counter, not a vault."], {"type": "ranch_box"}),
		_n("Ruth Callahan", 18, 12, Color(0.55, 0.35, 0.30), ["Ruth Callahan. I keep the field book of every critter ever left here, in handwriting like print. Fifty-one years married, and we still finish each other's counts.", "Who is boarding, and who is walking out? Show me the book."], {"type": "ranch_box"})]
	d["triggers"] = [_t(14, 20, "home_valley", 2, 37), _t(15, 20, "home_valley", 2, 37)]
	d["spawn"] = Vector2i(15, 18)
	A["critter_ranch"] = d

	# ---------------- INTERIORS ----------------
	var rest_lines := ["Welcome to the Rest House. Beds are made, soup's on, and the jade lantern stays lit for whoever is still out on the road.", "There. Every critter rested, fed, and cured. No charge. There never is."]
	var shop_lines := ["General Store. Snare Orbs in the glass case, tins and tools on the shelves, and the notice board by the door."]
	var depot_lines := ["The depot. Ticket office, waiting room with a stove, and the timetable board. The train is a place you ride, not a menu."]
	var tele_lines := ["The telegraph office. Trades with far towns are made over this counter, with the operator as witness. The wire is this world's link cable."]
	var defs := [
		["int_tp_rest", "Rest House — Caliche Crossing", "trading_post", 31, 12, "rest", "Rest Keeper Marta", rest_lines, {"type": "heal"}],
		["int_tp_store", "General Store — Caliche Crossing", "trading_post", 8, 12, "store", "Storekeeper", ["Snare Orbs in the glass case. A case of them went missing in the night, not long after the Brand Badge was won here. First anybody heard the name Dry River."], {"type": "shop", "town": "trading_post", "story": "gang1_orb_theft", "req_badge": "brand"}],
		["int_tp_depot", "Railroad Depot — Caliche Crossing", "trading_post", 19, 11, "depot", "Depot Agent", depot_lines, {"type": "railroad"}],
		["int_tp_telegraph", "Telegraph Office — Caliche Crossing", "trading_post", 33, 25, "telegraph", "Telegraph Operator", tele_lines, {"type": "trade"}],
		["int_rl_rest", "Rest House — Merritt Landing", "river_landing", 31, 12, "rest", "Rest Keeper June", rest_lines, {"type": "heal"}],
		["int_rl_store", "General Store — Merritt Landing", "river_landing", 19, 12, "store", "Storekeeper", shop_lines, {"type": "shop", "town": "river_landing"}],
		["int_rl_depot", "Railroad Depot — Merritt Landing", "river_landing", 33, 25, "depot", "Depot Agent", depot_lines, {"type": "railroad"}],
		["int_mt_rest", "Rest House — Echo Gulch", "mining_town", 31, 26, "rest", "Rest Keeper Ada", rest_lines, {"type": "heal"}],
		["int_mt_store", "General Store — Echo Gulch", "mining_town", 8, 27, "store", "Storekeeper", shop_lines, {"type": "shop", "town": "mining_town"}],
		["int_mt_depot", "Railroad Depot — Echo Gulch", "mining_town", 20, 26, "depot", "Depot Agent", depot_lines, {"type": "railroad"}],
		["int_mt_assay", "Assay Office — Echo Gulch", "mining_town", 19, 12, "assay", "Prospector Pete", ["Pete. Forty years assaying ore in this town. The mine's blasting powder is going missing from the stores, and I noticed first, and I will be believed last.", "In my back room is a shed scale the size of a dinner plate, glassy and river-green. I found it in the deep cave as a young man and never sold it. Selling it would mean admitting what it came off of."], {"type": "story", "id": "gang2_powder"}],
		["int_ms_rest", "Rest House — Alto Mesa", "mesa_settlement", 31, 12, "rest", "Rest Keeper Ines-Maria", rest_lines, {"type": "heal"}],
		["int_ms_store", "General Store — Alto Mesa", "mesa_settlement", 8, 12, "store", "Storekeeper", shop_lines, {"type": "shop", "town": "mesa_settlement"}],
		["int_ms_telegraph", "Telegraph Office — Alto Mesa", "mesa_settlement", 33, 25, "telegraph", "Telegraph Operator", tele_lines, {"type": "trade"}],
		["int_rt_rest", "Rest House — Fair Junction", "railroad_town", 31, 12, "rest", "Rest Keeper Bea-Lou", rest_lines, {"type": "heal"}],
		["int_rt_store", "General Store — Fair Junction", "railroad_town", 8, 12, "store", "Storekeeper", shop_lines, {"type": "shop", "town": "railroad_town"}],
		["int_rt_depot", "Railroad Depot — Fair Junction", "railroad_town", 20, 11, "depot", "Depot Agent", depot_lines, {"type": "railroad"}],
		["int_rt_forge", "Hollis's Forge — Fair Junction", "railroad_town", 8, 27, "forge", "Hollis Pryor", ["Hollis Pryor. This forge is the warmest room in the new country. I made every hinge in the depot by hand, and I will tell you so.", "My anvil is a section of the first rail laid in this territory, cut down. Iron moves are taught here, to critters that need shoeing and riders that need patience."], {"type": "tutor", "id": "blacksmith"}],
		["int_rt_telegraph", "Telegraph Office — Fair Junction", "railroad_town", 33, 26, "telegraph", "Pearl Sandoval", ["Pearl Sandoval, fastest key in the territory. I know everything said on my wire and I repeat none of it.", "Trades are made over this counter, with me as witness."], {"type": "trade"}],
		["int_preserve_station", "Warden Station — The Preserve", "preserve", 32, 27, "station_house", "Warden", ["Warden station. Beds for wardens and weather for everybody. Rest if you need it; the canyon keeps its own hours."], {"type": "heal"}],
		["int_hn_camp", "Fair Camp — High Noon Grounds", "high_noon", 8, 28, "camp", "Camp Keeper", ["A fair camp of canvas and wagons, gathered for the season. Soup's on. Rest before the yards, traveller."], {"type": "heal"}],
	]
	for df in defs:
		var ii := _interior(df[0], df[1], df[2], df[3], df[4], df[5])
		ii["npcs"] = [_n(df[6], 10, 5, Color(0.35, 0.42, 0.35), df[7], df[8])]
		A[df[0]] = ii
	# Vesper Hotel: courtyard rooms, dining room set for guests, gang beat 5.
	var vh := _interior("int_vesper_hotel", "Vesper Hotel", "vesper_flats", 9, 13, "hotel")
	vh["cols"] = 30; vh["rows"] = 18; vh["spawn"] = Vector2i(15, 14)
	vh["triggers"] = [_t(15, 16, "vesper_flats", 9, 13)]
	vh["zones"] = [_z(2, 2, 8, 6, 13, "ruins", 0.08), _z(20, 2, 8, 6, 13, "ruins", 0.08), _z(2, 10, 8, 5, 13, "ruins", 0.08)]
	vh["furniture"] = [_f(12, 3, 6, 2, Color(0.45, 0.32, 0.18), "dining table, set for guests"), _f(24, 12, 4, 2, Color(0.4, 0.3, 0.2), "register desk"), _f(3, 12, 4, 2, Color(0.48, 0.36, 0.22), "made beds")]
	vh["npcs"] = [_n("Alba Reyes (hotel desk)", 24, 10, Color(0.35, 0.30, 0.38), ["The register is open at the last signed page. The dining room is set for a dinner that ended years ago. My own room is behind the kitchen, the only lived-in room.", "The hotel is the Rest House here. My lamps, my beds, my stalls. Rest, traveller."], {"type": "heal", "story": "gang5_hotel", "req_badge": "rodeo"})]
	vh["signs"] = [_s(15, 6, "HOTEL REGISTER - OPEN AT THE LAST SIGNED PAGE")]
	A["int_vesper_hotel"] = vh
	# Vesper store / empty buildings: enterable, stocked under dust, ruins table.
	var vs := _interior("int_vesper_store", "Empty Buildings — Vesper Flats", "vesper_flats", 32, 12, "ruin")
	vs["zones"] = [_z(2, 2, 7, 5, 13, "ruins", 0.08), _z(11, 2, 7, 5, 13, "ruins", 0.08), _z(2, 8, 7, 4, 13, "ruins", 0.08), _z(11, 8, 7, 4, 13, "ruins", 0.08)]
	vs["npcs"] = [_n("Dust and Shelves", 10, 5, Color(0.5, 0.46, 0.4), ["Stocked shelves under dust. Tins with old labels. The till is closed. The store across the street has been closed for the season for nineteen years."])]
	vs["signs"] = [_s(10, 12, "CLOSED FOR THE SEASON")]
	A["int_vesper_store"] = vs
	return A
