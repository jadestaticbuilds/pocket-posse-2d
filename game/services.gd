class_name Services
extends RefCounted
## S1: economy, tutors, telegraph trade, railroad, Preserve rules,
## and the shared service/dialogue UI (focus pattern: Buttons, first
## button grabs focus, arrows + Z/Enter, pointer unchanged — the same
## pattern as the fixed title/battle menus).
## Every service has a pure logic core (buy/teach/execute_trade/
## travel/preserve_check) that the UI calls and the QA script drives.

static var _layer: CanvasLayer = null
static var _dlg_open := false

# ------------------------------------------------------------- UI core
static func _scene_root(gs) -> Node:
	var tree = gs.get_tree()
	if tree and tree.current_scene: return tree.current_scene
	return gs

static func _world_busy(gs, busy: bool) -> void:
	# Service overlays must freeze the world: without this the player
	# could walk and trigger encounters behind an open shop or dialogue
	# (review item 20). The world registers itself in the "world" group.
	var tree = gs.get_tree()
	if tree:
		var w = tree.get_first_node_in_group("world")
		if w and w.has_method("set_service_open"):
			w.set_service_open(busy)

static func close_ui(gs) -> void:
	if _layer and is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	_dlg_open = false
	_world_busy(gs, false)
	if gs.get_viewport(): gs.get_viewport().gui_release_focus()

static func _panel(gs) -> PanelContainer:
	close_ui(gs)
	_layer = CanvasLayer.new()
	_layer.layer = 40
	_scene_root(gs).add_child(_layer)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98,0.94,0.85,0.98); sb.border_color = Color(0.35,0.22,0.1)
	sb.set_border_width_all(3); sb.set_corner_radius_all(6)
	sb.content_margin_left = 16; sb.content_margin_right = 16; sb.content_margin_top = 12; sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -360; panel.offset_right = 360; panel.offset_top = -280; panel.offset_bottom = 280
	_layer.add_child(panel)
	_world_busy(gs, true)
	return panel

static func _label(text: String, size: int = 20) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.16,0.1,0.04))
	return l

static func show_menu(gs, title: String, subtitle: String, buttons: Array) -> void:
	var panel := _panel(gs)
	var vb := VBoxContainer.new(); panel.add_child(vb)
	vb.add_child(_label(title, 24))
	if subtitle != "": vb.add_child(_label(subtitle, 17))
	var first: Button = null
	for b in buttons:
		var btn := Button.new()
		btn.text = b["text"]
		UIKit.style_button(btn)
		btn.add_theme_font_size_override("font_size", 19)
		btn.pressed.connect(b["cb"])
		vb.add_child(btn)
		if first == null: first = btn
	UIKit.clamp_panel(panel)
	if first: first.call_deferred("grab_focus")

static func show_dialogue(gs, who: String, lines: Array, choices: Array = [], on_done: Callable = Callable()) -> void:
	var panel := _panel(gs)
	_dlg_open = true
	var vb := VBoxContainer.new(); panel.add_child(vb)
	if who != "": vb.add_child(_label(who, 16))
	var body := _label("", 20)
	body.custom_minimum_size = Vector2(660, 150)
	vb.add_child(body)
	var queue: Array = lines.duplicate()
	# Choice buttons are built exactly once. The old code cleared the
	# captured `choices` array by reassignment inside the lambda, which
	# does not reliably mutate the captured variable — extra Continue
	# presses could rebuild (duplicate) the choice buttons (item 33).
	var state := {"choices_shown": false}
	var step := func():
		if not queue.is_empty():
			body.text = str(queue.pop_front())
		elif choices.size() > 0:
			if state["choices_shown"]: return
			state["choices_shown"] = true
			for c in choices:
				var btn := Button.new()
				btn.text = c["text"]
				UIKit.style_button(btn)
				btn.add_theme_font_size_override("font_size", 19)
				var cid: String = c["id"]
				btn.pressed.connect(func():
					var res: Dictionary = Story.on_choice(gs, cid)
					show_dialogue(gs, res.get("who",""), res.get("lines",[]), [], on_done))
				vb.add_child(btn)
				btn.call_deferred("grab_focus")
			# The panel just grew by the choice rows: re-clamp.
			UIKit.clamp_panel(panel)
		else:
			close_ui(gs)
			if on_done.is_valid(): on_done.call()
	var next_btn := Button.new()
	next_btn.text = "Continue"
	UIKit.style_button(next_btn)
	next_btn.add_theme_font_size_override("font_size", 19)
	next_btn.pressed.connect(step)
	vb.add_child(next_btn)
	UIKit.clamp_panel(panel)
	next_btn.call_deferred("grab_focus")
	step.call()

# ----------------------------------------------------------------- shop
static func shop_first_visit(gs) -> bool:
	# Stage 1 retrofit: the first 5 Snare Orbs are free, once, on
	# Sage's account (flag first_orbs_free). Paid after.
	if bool(gs.flag("first_orbs_free", false)): return false
	gs.set_flag("first_orbs_free")
	gs.orbs += 5
	gs.save_game()
	return true

static func buy(gs, item_id: String, qty: int = 1) -> Dictionary:
	if not GameData.SHOP.has(item_id): return {"ok": false, "msg": "The store does not stock that."}
	var price := int(GameData.SHOP[item_id]["price"]) * qty
	if gs.money < price: return {"ok": false, "msg": "Not enough coin. The counter is patient, but it is not free."}
	gs.money -= price
	if item_id == "orb": gs.orbs += qty
	else:
		if not gs.items.has(item_id): gs.items[item_id] = 0
		gs.items[item_id] = int(gs.items[item_id]) + qty
	gs.save_game()
	return {"ok": true, "msg": "Bought %s x%d for %d." % [GameData.SHOP[item_id]["name"], qty, price]}

static func use_item(gs, item_id: String, member_idx: int) -> Dictionary:
	if member_idx < 0 or member_idx >= gs.party.size(): return {"ok": false, "msg": "No such critter."}
	if int(gs.items.get(item_id, 0)) <= 0: return {"ok": false, "msg": "None left."}
	var m: Dictionary = gs.party[member_idx]
	var maxhp := GameData.maxhp(m["species"], int(m["level"]))
	if int(m["hp"]) <= 0: return {"ok": false, "msg": "%s is down. The Rest House first." % GameData.SPECIES[m["species"]]["name"]}
	if int(m["hp"]) >= maxhp: return {"ok": false, "msg": "%s is already whole." % GameData.SPECIES[m["species"]]["name"]}
	gs.items[item_id] = int(gs.items[item_id]) - 1
	if item_id == "saguaro_bloom":
		m["hp"] = maxhp; m["status"] = ""
		gs.save_game()
		return {"ok": true, "msg": "The Saguaro Bloom opens over %s. Whole again, every part." % GameData.SPECIES[m["species"]]["name"]}
	var heal := int(GameData.SHOP.get(item_id, {}).get("heal", 0))
	m["hp"] = mini(maxhp, int(m["hp"]) + heal)
	gs.save_game()
	return {"ok": true, "msg": "%s drank the tonic. HP %d/%d." % [GameData.SPECIES[m["species"]]["name"], int(m["hp"]), maxhp]}

static func open_shop(gs, town_id: String) -> void:
	if shop_first_visit(gs):
		show_dialogue(gs, "General Store", [
			"Snare Orbs are in the glass case there, fresh off the wagon.",
			"First five go on Sage's account. She vouched for you, and her word is good at this counter. After that, they are 200 apiece, same as everywhere the railroad reaches."])
		return
	_open_shop_menu(gs, town_id)

static func _open_shop_menu(gs, town_id: String) -> void:
	var sub := "Coin: %d    Snare Orbs: %d    Trail Tonics: %d" % [gs.money, gs.orbs, int(gs.items.get("tonic",0))]
	if town_id == "vesper": sub += "\nAlba sells a short list from the hotel pantry, at old prices. The store across the street is closed for the season. It has been, for nineteen years."
	var buttons: Array = [
		{"text":"Snare Orb — 200","cb": func(): var r = buy(gs,"orb",1); show_dialogue(gs,"General Store",[r["msg"]],[], func(): _open_shop_menu(gs, town_id))},
		{"text":"Snare Orbs x5 — 1000","cb": func(): var r = buy(gs,"orb",5); show_dialogue(gs,"General Store",[r["msg"]],[], func(): _open_shop_menu(gs, town_id))},
		{"text":"Trail Tonic — 300 (heals 60 HP on the trail)","cb": func(): var r = buy(gs,"tonic",1); show_dialogue(gs,"General Store",[r["msg"]],[], func(): _open_shop_menu(gs, town_id))},
	]
	if int(gs.items.get("tonic",0)) > 0 or int(gs.items.get("saguaro_bloom",0)) > 0:
		buttons.append({"text":"Use an item on a critter","cb": func(): _open_use_item_menu(gs, town_id)})
	buttons.append({"text":"Leave the counter","cb": func(): close_ui(gs)})
	show_menu(gs, "General Store", sub, buttons)

static func _open_use_item_menu(gs, town_id: String) -> void:
	var buttons: Array = []
	for i in gs.party.size():
		var m: Dictionary = gs.party[i]
		var item_id := "tonic" if int(gs.items.get("tonic",0)) > 0 else "saguaro_bloom"
		buttons.append({"text":"%s — %s Lv%d HP %d/%d" % [item_id.capitalize(), GameData.SPECIES[m["species"]]["name"], int(m["level"]), int(m["hp"]), GameData.maxhp(m["species"], int(m["level"]))],
			"cb": func(idx: int = i, it: String = item_id): var r = use_item(gs, it, idx); show_dialogue(gs,"",[r["msg"]],[], func(): _open_shop_menu(gs, town_id))})
	buttons.append({"text":"Back","cb": func(): _open_shop_menu(gs, town_id)})
	show_menu(gs, "Use Item", "Tonics: %d    Saguaro Blooms: %d" % [int(gs.items.get("tonic",0)), int(gs.items.get("saguaro_bloom",0))], buttons)

# ---------------------------------------------------------------- tutors
static func tutor_compat(gs, tutor_id: String, member: Dictionary, move_name: String) -> Dictionary:
	if not GameData.TUTORS.has(tutor_id): return {"ok": false, "msg": "No such tutor."}
	var tut: Dictionary = GameData.TUTORS[tutor_id]
	var sp: String = member["species"]
	if tutor_id == "sage":
		# Relearner: any move in the line's earlier learnset, free.
		# Signatures: starter lines only, their own line's signature.
		var in_learnset := false
		for e in GameData.LEARNSETS.get(sp, []):
			if e[1] == move_name: in_learnset = true
		var sig_lines := {"Furnace Charge":["embercalf","coalsteer","emberbull"],"Deluge":["puddlehound","rainhound","floodhound"],"Ambush":["bramblekit","briarcat","thornlynx"]}
		if sig_lines.has(move_name): return {"ok": sig_lines[move_name].has(sp), "msg": "That signature belongs to another line."}
		return {"ok": in_learnset, "msg": "Sage's field book only holds what this line once knew."}
	if not tut["moves"].has(move_name): return {"ok": false, "msg": "%s does not teach that." % tut["who"]}
	match tutor_id:
		"blacksmith":
			if move_name == "Shod Kick" and not GameData.HOOFED.has(sp):
				return {"ok": false, "msg": "Shod Kick is for anything with hooves. This one has none."}
		"wellkeeper":
			if move_name == "Geyser Vent" and not ["spoutback","geyserback"].has(sp):
				return {"ok": false, "msg": "Geyser Vent is for the Spoutback line's kin."}
			if GameData.SPECIES[sp]["types"].has("Water"):
				return {"ok": false, "msg": "Water critters learn their water at the river. The well-keeper teaches land critters that live by carried water."}
		"alba":
			if not gs.has_badge("vesper"):
				return {"ok": false, "msg": "Alba teaches after dark, in the courtyard, only to critters she has seen behave well in her hotel. Earn the Vesper Badge first."}
	return {"ok": true, "msg": ""}

static func teach(gs, tutor_id: String, member: Dictionary, move_name: String) -> Dictionary:
	var compat := tutor_compat(gs, tutor_id, member, move_name)
	if not compat["ok"]: return compat
	if member["moves"].has(move_name): return {"ok": false, "msg": "%s already knows %s." % [GameData.SPECIES[member["species"]]["name"], move_name]}
	var tutored: Array = member.get("tutored", [])
	if tutored.has(move_name): return {"ok": false, "msg": "A tutor teaches each move once per critter. That lesson is spent."}
	var cost := int(GameData.TUTOR_COSTS.get(tutor_id, 0))
	if gs.money < cost: return {"ok": false, "msg": "The lesson costs %d in work or goods. You have %d." % [cost, gs.money]}
	gs.money -= cost
	var note := ""
	if member["moves"].size() >= 4:
		var old: String = member["moves"].pop_front()
		note = " Forgetting %s to make room." % old
	member["moves"].append(move_name)
	tutored.append(move_name)
	member["tutored"] = tutored
	gs.save_game()
	return {"ok": true, "msg": "%s learned %s from %s.%s" % [GameData.SPECIES[member["species"]]["name"], move_name, GameData.TUTORS[tutor_id]["who"], note]}

static func open_tutor(gs, tutor_id: String) -> void:
	if not GameData.TUTORS.has(tutor_id):
		show_dialogue(gs, "", ["No tutor answers to that name here."]); return
	var tut: Dictionary = GameData.TUTORS[tutor_id]
	var buttons: Array = []
	for i in gs.party.size():
		var m: Dictionary = gs.party[i]
		buttons.append({"text":"%s Lv%d" % [GameData.SPECIES[m["species"]]["name"], int(m["level"])],
			"cb": func(idx: int = i): _open_tutor_moves(gs, tutor_id, idx)})
	buttons.append({"text":"Leave","cb": func(): close_ui(gs)})
	var cost := int(GameData.TUTOR_COSTS.get(tutor_id, 0))
	show_menu(gs, tut["who"], "%s. Lessons: %s. Cost: %s." % [tut["place"], ", ".join(tut["moves"]), ("free" if cost == 0 else "%d coin" % cost)], buttons)

static func _open_tutor_moves(gs, tutor_id: String, member_idx: int) -> void:
	var tut: Dictionary = GameData.TUTORS[tutor_id]
	var m: Dictionary = gs.party[member_idx]
	var moves: Array = tut["moves"].duplicate()
	if tutor_id == "sage":
		moves = []
		for e in GameData.LEARNSETS.get(m["species"], []):
			if not moves.has(e[1]): moves.append(e[1])
	var buttons: Array = []
	for mv in moves:
		buttons.append({"text": mv, "cb": func(name: String = mv): var r = teach(gs, tutor_id, gs.party[member_idx], name); show_dialogue(gs, tut["who"], [r["msg"]], [], func(): open_tutor(gs, tutor_id))})
	buttons.append({"text":"Back","cb": func(): open_tutor(gs, tutor_id)})
	show_menu(gs, "Teach %s" % GameData.SPECIES[m["species"]]["name"], "Knows: %s" % ", ".join(m["moves"]), buttons)

# ----------------------------------------------------------------- trade
static func execute_trade(gs, trade_id: String) -> Dictionary:
	var offer: Dictionary = {}
	for t in GameData.TRADES:
		if t["id"] == trade_id: offer = t
	if offer.is_empty(): return {"ok": false, "msg": "Pearl has no such offer on her wire."}
	if bool(offer.get("once", false)) and bool(gs.flag("trade_" + trade_id, false)):
		return {"ok": false, "msg": "That trade is already on Pearl's book, witnessed and closed."}
	var give: String = offer["give"]
	var found_in := ""
	var found_idx := -1
	var found_level := 0
	for i in gs.party.size():
		var m: Dictionary = gs.party[i]
		if m["species"] == give and not bool(m.get("guest", false)) and not bool(m.get("night_guest", false)):
			found_in = "party"; found_idx = i; found_level = int(m["level"]); break
	if found_in == "":
		for i in gs.box.size():
			if gs.box[i]["species"] == give:
				found_in = "box"; found_idx = i; found_level = int(gs.box[i]["level"]); break
	if found_in == "":
		return {"ok": false, "msg": "You have no %s to trade, in the posse or at the ranch." % GameData.SPECIES[give]["name"]}
	if found_in == "party": gs.party.remove_at(found_idx)
	else: gs.box.remove_at(found_idx)
	var got: Dictionary = gs.new_member(offer["receive"], found_level)
	if gs.party.size() < 6: gs.party.append(got)
	else: gs.box.append(got)
	gs.ranch_count = gs.box.size()
	if bool(offer.get("once", false)): gs.set_flag("trade_" + trade_id)
	gs.save_game()
	return {"ok": true, "msg": "Pearl witnesses it on the wire: %s goes east, and a %s Lv%d comes back over the counter." % [GameData.SPECIES[give]["name"], GameData.SPECIES[offer["receive"]]["name"], found_level]}

static func open_trade(gs) -> void:
	var buttons: Array = []
	for t in GameData.TRADES:
		var have := false
		for m in gs.party + gs.box:
			if m["species"] == t["give"]: have = true
		buttons.append({"text":"Give %s -> receive %s%s" % [GameData.SPECIES[t["give"]]["name"], GameData.SPECIES[t["receive"]]["name"], "" if have else "  (none to give)"],
			"cb": func(id := String(t["id"])): var r = execute_trade(gs, id); show_dialogue(gs, "Pearl Sandoval", [r["msg"]], [], func(): open_trade(gs))})
	buttons.append({"text":"Leave the counter","cb": func(): close_ui(gs)})
	show_menu(gs, "Telegraph Office — Pearl Sandoval", "The wire is this world's link cable. Pearl knows everything said on it and repeats none of it.", buttons)

# ------------------------------------------------------------- ranch box
# Critters sent to the Critter Ranch when the posse is full must be
# retrievable (review item 12 — before this, the box was write-only
# except as trade stock). Amos & Ruth run this counter at the ranch.
static func ranch_deposit(gs, idx: int) -> Dictionary:
	if idx < 0 or idx >= gs.party.size(): return {"ok": false, "msg": "No such critter."}
	if gs.party.size() <= 1: return {"ok": false, "msg": "Your last critter walks with you. The road is not safe empty-handed."}
	var m: Dictionary = gs.party[idx]
	if bool(m.get("guest", false)) or bool(m.get("night_guest", false)):
		return {"ok": false, "msg": "%s is a guest, not a boarder. It cannot be boxed at the ranch." % GameData.SPECIES[m["species"]]["name"]}
	gs.party.remove_at(idx)
	gs.box.append(m)
	gs.ranch_count = gs.box.size()
	gs.save_game()
	return {"ok": true, "msg": "%s settles into the pens. Ruth writes the name in the field book." % GameData.SPECIES[m["species"]]["name"]}

static func ranch_withdraw(gs, idx: int) -> Dictionary:
	if idx < 0 or idx >= gs.box.size(): return {"ok": false, "msg": "No such critter at the ranch."}
	if gs.party.size() >= 6: return {"ok": false, "msg": "Your posse is full at six. Leave one here first."}
	var m: Dictionary = gs.box[idx]
	gs.box.remove_at(idx)
	gs.party.append(m)
	gs.ranch_count = gs.box.size()
	gs.save_game()
	return {"ok": true, "msg": "%s comes out of the pen and falls in beside you." % GameData.SPECIES[m["species"]]["name"]}

static func open_ranch_box(gs) -> void:
	var buttons: Array = []
	for i in gs.party.size():
		var m: Dictionary = gs.party[i]
		if bool(m.get("guest", false)) or bool(m.get("night_guest", false)): continue
		buttons.append({"text": "Leave %s Lv%d at the ranch" % [GameData.SPECIES[m["species"]]["name"], int(m["level"])],
			"cb": func(idx: int = i): var r = ranch_deposit(gs, idx); show_dialogue(gs, "Critter Ranch", [r["msg"]], [], func(): open_ranch_box(gs))})
	for i in gs.box.size():
		var m: Dictionary = gs.box[i]
		buttons.append({"text": "Take %s Lv%d back out" % [GameData.SPECIES[m["species"]]["name"], int(m["level"])],
			"cb": func(idx: int = i): var r = ranch_withdraw(gs, idx); show_dialogue(gs, "Critter Ranch", [r["msg"]], [], func(): open_ranch_box(gs))})
	buttons.append({"text": "Back to the road", "cb": func(): close_ui(gs)})
	show_menu(gs, "Critter Ranch — the pens", "Posse: %d of 6. Boarding here: %d. Amos keeps the pens by habitat; Ruth keeps the book." % [gs.party.size(), gs.box.size()], buttons)

# -------------------------------------------------------------- railroad
# Station data is W1's Encounters.STATIONS (id/area/tile pos/name);
# GameData.STATIONS is only a fallback if that file is absent.
static func stations_list() -> Array:
	var out: Array = []
	for s in Encounters.STATIONS:
		var tile: Vector2i = s["pos"]
		out.append({"id": s["id"], "name": s["name"], "area": s["area"],
			"pos": [tile.x * 48 + 24, tile.y * 48 + 40]})
	if out.is_empty():
		for s in GameData.STATIONS: out.append(s)
	return out

static func station_reached(gs, station_id: String) -> void:
	gs.set_flag("station_" + station_id)

static func current_town_area(gs) -> String:
	# The player opens the railroad from INSIDE a depot interior, whose
	# area id (int_tp_depot, ...) matches no station — the old code
	# compared it directly and no station ever unlocked (review item
	# 10). An interior's exit trigger names its town; resolve through it.
	var here: String = gs.area
	var specs: Dictionary = Areas.all()
	if specs.has(here) and bool(specs[here].get("interior", false)):
		var trigs: Array = specs[here].get("triggers", [])
		if not trigs.is_empty(): return String(trigs[0]["to"])
	return here

static func mark_current_station(gs) -> void:
	var here := current_town_area(gs)
	for s in stations_list():
		if s["area"] == here: station_reached(gs, s["id"])

static func travel(gs, station_id: String) -> Dictionary:
	var st: Dictionary = {}
	for s in stations_list():
		if s["id"] == station_id: st = s
	if st.is_empty(): return {"ok": false, "msg": "No such station on the timetable."}
	if not bool(gs.flag("station_" + station_id, false)):
		return {"ok": false, "msg": "The railroad only stops for you at stations you have reached on foot first."}
	gs.area = st["area"]
	gs.player_pos = Vector2(float(st["pos"][0]), float(st["pos"][1]))
	gs.set_flag("rail_arrival", station_id)
	gs.save_game()
	if not gs.qa_mode and gs.get_tree() and gs.get_tree().current_scene:
		gs.get_tree().change_scene_to_file("res://game/world.tscn")
	return {"ok": true, "msg": "The train sets you down at %s." % st["name"]}

static func open_railroad(gs) -> void:
	mark_current_station(gs)
	var here := current_town_area(gs)
	var buttons: Array = []
	for s in stations_list():
		if s["area"] == here: continue
		if not bool(gs.flag("station_" + String(s["id"]), false)): continue
		buttons.append({"text":"Ride to %s" % s["name"],
			"cb": func(id := String(s["id"])): var r = travel(gs, id); if not r["ok"]: show_dialogue(gs, "Depot", [r["msg"]])})
	if buttons.is_empty():
		show_dialogue(gs, "Depot", ["No other station on your timetable yet. The railroad stops for you only where you have already arrived on foot."])
		return
	buttons.append({"text":"Stay","cb": func(): close_ui(gs)})
	show_menu(gs, "The Railroad", "Stations you have reached. Arrival is at the Rest House door unless the station landing is marked.", buttons)

# -------------------------------------------------------------- preserve
static func is_preserve(gs) -> bool:
	return gs.area == "preserve" or bool(gs.flag("in_preserve", false))

static func preserve_maybe_reset(gs) -> void:
	if not is_preserve(gs) and bool(gs.flag("preserve_visit", false)):
		gs.flags["preserve_catches"] = 0
		gs.flags["preserve_visit"] = false

static func preserve_check(gs, species: String) -> Dictionary:
	preserve_maybe_reset(gs)
	if not is_preserve(gs): return {"allowed": true, "msg": ""}
	if GameData.PRESERVE_COUNTED.has(species):
		return {"allowed": false, "msg": "The wardens are counting that kind this season. Observe only. Warden Duarte's word, and she was a poacher before she was a warden: she knows a thrown orb when she sees one."}
	if int(gs.flag("preserve_catches", 0)) >= 2:
		return {"allowed": false, "msg": "Two catches per visit in the Preserve. That is the warden's word, and it is the whole of it."}
	return {"allowed": true, "msg": ""}

static func preserve_note_catch(gs) -> void:
	if is_preserve(gs):
		gs.flags["preserve_visit"] = true
		gs.flags["preserve_catches"] = int(gs.flag("preserve_catches", 0)) + 1

# ------------------------------------------------------------------ time
static func advance_time(gs, mins: int) -> void:
	# Delegates to GS.advance_minutes, which wraps the clock AND
	# advances the day (and handles the Coyote's dawn departure).
	gs.advance_minutes(mins)

static func dlg_active() -> bool:
	return _dlg_open and _layer != null and is_instance_valid(_layer)
