class_name Story
extends RefCounted
## S1: the 13-step story skeleton as playable beats, legendary
## dealings, and post-game. Law: CAST.md + ENCOUNTERS.md (DECIDED
## legendary terms) + ROSTER.md.
## Pattern: begin(gs, id) applies the beat's effects and returns
## {who, lines, choices} for the dialogue overlay (services.gd).
## Battle beats set GS.pending_story / GS.flags["battle_chain"] and
## hand off to GS battle entry points; battle.gd calls
## on_battle_won(gs) after every non-wild win.

const STARTER_FINALS := ["emberbull","floodhound","thornlynx"]
const STARTER_BASES := ["embercalf","puddlehound","bramblekit"]

static func begin(gs, id: String) -> Dictionary:
	match id:
		"gang1_orb_theft": return _gang1(gs)
		"gang2_powder": return _gang2(gs)
		"gang3_scouts": return _gang3(gs)
		"gang4_train": return _gang4(gs)
		"gang5_hotel": return _gang5(gs)
		"gang6_deepcave": return _gang6(gs)
		"gang6_resolution": return _gang6_resolution(gs)
		"saguaro_first": return _saguaro(gs)
		"phoenix_dawn": return _phoenix_dawn_or_join(gs)
		"phoenix_join": return _phoenix_join(gs)
		"river_deep": return _river_meet_or_guest(gs)
		"river_guest": return _river_guest(gs)
		"mountain_crossing": return _mountain_crossing(gs)
		"mountain_kind": return _mountain_kind(gs)
		"champion_resolution": return _champion_resolution(gs)
		"credits": return _credits(gs)
		"coyote_night": return _coyote_night(gs)
	return {"who":"","lines":["Nothing stirs here yet."],"choices":[]}

static func _done(lines: Array, who: String = "") -> Dictionary:
	return {"who": who, "lines": lines, "choices": []}

# ---------------------------------------------------------------- gang
static func _gang1(gs) -> Dictionary:
	gs.set_flag("gang1_done")
	gs.set_flag("met_dry_river_name")
	return _done([
		"A case of Snare Orbs is gone from the General Store, taken in the night through the back boards.",
		"The keeper found one thing left behind: a spur rowel, old railroad issue, and a name the territory uses for riders nobody has caught at anything yet.",
		"The Dry River Gang. First time you have heard it. It will not be the last."], "Trading Post")

static func _gang2(gs) -> Dictionary:
	gs.set_flag("gang2_done")
	return _done([
		"Prospector Pete noticed first, the way he notices everything about rock and weight: the mine's blasting powder is short, and the shortage is growing.",
		"Foreman Brandt suspects his own men, and it is eating him alive. The truth is worse, and it has a name on old shift lists: Ruthie Kane, the best powder hand he ever had, let go in the accident year.",
		"No fight here. Just a shortage, and a town going tense."], "Mining Town")

static func _gang3(gs) -> Dictionary:
	gs.set_flag("gang3_done")
	gs.set_flag("sadie3_available")
	return _done([
		"Riders watched the Vesper Hotel for two nights and left before the third. Alba reports it the way she reports the weather.",
		"Sadie Larkin got here before you and helped Alba for a week without being asked. She is angry at everyone who let this town empty.",
		"They are coming for the one person who stayed. Alba does not look worried. That worries you more."], "Vesper Flats")

static func _gang4(gs) -> Dictionary:
	# The stopped train: sequential fights (noted simplification of the
	# designed double battle — player + Sadie side by side; here Sadie
	# covers the baggage car in the lines between the player's fights).
	if bool(gs.flag("gang4_done", false)):
		return _done(["The train runs its road again, on time, the way Dutch always meant it to. There is nothing left to win back here."], "The Rail Line")
	gs.set_flag("gang4_started")
	gs.flags["battle_chain"] = ["dutch_crew2","dutch_train"]
	gs.flags["on_chain_done"] = "gang4_after"
	gs.pending_story = ""
	return _done([
		"Dutch Doyle stops the train in open country, gently, the way a man parks a carriage. No wreck, no shouting. Just a train, standing, where no train stands.",
		"The gang wants the powder car and the baggage car of Snare Orbs. Sadie is a passenger, of course she is, and she takes the baggage car without being asked.",
		"She is magnificent and says so. Your car is the first one. Fight through."], "The Stopped Train")

static func gang4_after(gs) -> Dictionary:
	gs.set_flag("gang4_done")
	gs.flags.erase("on_chain_done")
	return _done([
		"Car by car, the train is yours again. Everything is won back except the point: the powder was already moved, two nights past.",
		"The gang needs a base near the cave road that nobody watches. Sadie looks west, toward a town with one lamp still lit.",
		"Dutch, before they ride off, tips his hat to the baggage car. Nobody ever asked him what the firing was for, except Silas. Remember that."], "The Stopped Train")

static func _gang5(gs) -> Dictionary:
	if bool(gs.flag("gang5_done", false)):
		return _done(["The hotel is Alba's again, lamps lit, register open. The gang does not hold this house twice."], "Vesper Hotel")
	gs.set_flag("gang5_started")
	gs.flags["battle_chain"] = ["rider_hotel","dutch_hotel"]
	gs.flags["on_chain_done"] = "gang5_after"
	return _done([
		"Alba's word came by a traveller on the old road, the only route left: lamps in windows that should be dark, horses in the pens, the dining room a map room.",
		"You clear the hotel with Alba, room by room, in a house you have been a guest in. Felix has the dining room. Start there."], "Vesper Hotel")

static func gang5_after(gs) -> Dictionary:
	gs.set_flag("gang5_done")
	gs.flags.erase("on_chain_done")
	return _done([
		"The hotel is Alba's again. In the dining room, under the gang's maps, sits the hotel register, open at a page signed in a hand she taught to write.",
		"Silas Marlowe was born in this hotel. Alba taught him his letters at that desk.",
		"They kept nothing. That is the whole of it, she says. And then, quieter: he has gone down to the deep cave, with Ruthie, and the powder."], "Vesper Hotel")

static func _gang6(gs) -> Dictionary:
	# Dialogue first, then the Silas fight; the resolution beat runs
	# after the battle via GS.pending_story. Reachable ONLY through the
	# Echo Cave beat (gang6_deepcave, Silas's own NPC) — the River's
	# meeting is a separate beat and must never arm this (item 7).
	if bool(gs.flag("gang_resolved", false)):
		return _done(["The dig face is quiet. The charges were never lit, the powder is surrendered, and the river runs its new course under all of it, unbothered."], "Echo Cave, the Deep Dark")
	gs.set_flag("gang6_started")
	gs.set_flag("met_river")
	gs.pending_story = "gang6_resolution"
	return _done([
		"The Deep Dark. Ruthie Kane has set the charges at the dig face, every one of them smaller than Silas asked for, and she will not light them. That is your opening.",
		"Pete's survey is in your pocket, and in your other pocket a shed scale the size of a dinner plate, glassy and river-green, that he found down here as a young man and never sold.",
		"And under all of it, the sound the cave has been making the whole game: the Underground River, in a new course, because the old one collapsed in a cave-in nobody caused and nobody could have prevented.",
		"Silas is at the dig face. Fight him first. Then let him hear it."], "Echo Cave, the Deep Dark")

static func _gang6_resolution(gs) -> Dictionary:
	gs.set_flag("gang6_done")
	gs.set_flag("gang_resolved")
	gs.set_flag("has_petes_scale")
	return _done([
		"Sadie brings Alba down into the cave, lamp in hand, register under her arm. Alba reads Silas the page he signed, in the hand she taught him, and asks him his own town's question back: what are you keeping?",
		"Silas looks at the unlit charges a long time. Then he puts the powder down.",
		"Not because he was beaten. The game does not pretend a fight fixed him. Because the river was not stolen. It left, the way rivers and towns and people do.",
		"After: Silas surrenders to Ines Duarte's wardens and will work the Preserve road crew under her eye, for as many years as the territory asks. Ruthie goes back to the mine at her old wage, because Brandt reads his ledger's accident column out loud to his owners. Doyle is hired by the railroad the same week. Felix runs east, and is a rumour in the sequel country.",
		"Pete gives you the scale. It is recognised by nothing and no one. It is a keepsake. It is also, Pete says, a scale. Both things."], "Echo Cave, the Deep Dark")

# ------------------------------------------------------------ legendary
static func _river_meet_or_guest(gs) -> Dictionary:
	# The Underground River NPC in the Deep Dark. Before the gang's end
	# this is a MEETING only — it used to route into _gang6 and arm the
	# Silas resolution, which the next trainer win then consumed,
	# skipping the Silas fight entirely (review item 7). After the
	# Champion, the same meeting becomes the guest offer (item 8).
	if bool(gs.flag("gang_resolved", false)) and bool(gs.flag("champion_done", false)):
		return _river_guest(gs)
	gs.set_flag("met_river")
	return _done([
		"Not a catch. A presence. A serpent longer than the cave, moving in its own new course, because the old one collapsed in a cave-in nobody caused.",
		"It regards you the way weather regards a fence. Whatever dealing you and it may have comes later, and on its terms, not yours."], "Echo Cave, the Deep Dark")

static func _saguaro(gs) -> Dictionary:
	gs.set_flag("met_saguaro")
	gs.set_flag("saguaro_kept")
	if bool(gs.flag("saguaro_bloom_given", false)):
		# The Bloom is a once-given gift (review item 18) — later visits
		# are company, not a refill.
		return _done([
			"The Ancient Saguaro stands where it stood. Keeping company is still the whole of the dealing here.",
			"It does not bloom twice for the same keeper. The one Bloom was the gift; the standing is the rest."], "The Saguaro Stand")
	gs.set_flag("saguaro_bloom_given")
	if not gs.items.has("saguaro_bloom"): gs.items["saguaro_bloom"] = 0
	gs.items["saguaro_bloom"] = int(gs.items["saguaro_bloom"]) + 1
	gs.set_flag("has_saguaro_bloom")
	return _done([
		"The Ancient Saguaro stands over the Trading Post's road. It was old when the town was founded. Someone at the post says it has moved once.",
		"Felix's poachers have marked it for its spine-rack and its bloom crown. You keep one night's watch over it, with the wardens' word behind you, and turn them off with Alba's lesson before Alba has taught it: some things are kept by staying.",
		"Afterward it blooms, out of season, once. The Field Guide records it as met and kept company, a category of its own. It does not join you. A rooted elder cannot walk with a posse, and nobody pretends otherwise.",
		"You carry one Saguaro Bloom, the rarest healing in the territory. Use it the way it was given: by staying."], "The Saguaro Stand")

static func _phoenix_dawn_or_join(gs) -> Dictionary:
	# The Dawn Phoenix NPC on the mesa top is the single caller for both
	# beats (review item 8): the dawn meeting before the Champion, and
	# the joining — on its decided terms — after.
	if bool(gs.flag("champion_done", false)) and bool(gs.flag("phoenix_kept_up", false)) and not bool(gs.flag("phoenix_joined", false)):
		return _phoenix_join(gs)
	return _phoenix_dawn(gs)

static func _phoenix_dawn(gs) -> Dictionary:
	gs.set_flag("met_phoenix")
	gs.set_flag("phoenix_kept_up")
	return {"who":"The Dawn Shelf","lines":[
		"The Dawn Phoenix carries the dawn up the mesa side, and the whole town saw it yesterday the way weather is seen.",
		"This dawn, you keep up with it on foot, from the mesa foot to the Dawn Shelf, before the light tops the rim. Your Sky critters pace it. Nothing carries you.",
		"You kept up. It is not angry and it is not tame. Dawn is a schedule, not a mood, and it remembers who ran beside it."],
		"choices":[{"text":"Watch it rise","id":"phoenix_watch"},{"text":"Throw a Snare Orb","id":"phoenix_throw"}]}

static func phoenix_choice(gs, choice_id: String) -> Dictionary:
	if choice_id == "phoenix_throw":
		gs.set_flag("phoenix_orb_thrown")
		gs.orbs = maxi(0, gs.orbs - 1) if gs.orbs > 0 else gs.orbs
		return _done(["The orb goes wide into the first light, the way every orb thrown at dawn must. The Phoenix does not startle. It simply files you, somewhere in its long memory, under people who threw.","It will not land for you now. Not ever. The Guide keeps count."], "The Dawn Shelf")
	gs.set_flag("phoenix_respected")
	return _done(["You watch it rise, and it watches you back, once, the way dawn watches anything that is awake for it.","If you never throw, there may come a dawn after the Champion when it lands. The Guide keeps count."], "The Dawn Shelf")

static func _phoenix_join(gs) -> Dictionary:
	if not bool(gs.flag("champion_done", false)):
		return _done(["The Dawn Shelf is empty. The Phoenix lands only after the Champion, and only for a climber it remembers kindly."], "The Dawn Shelf")
	if bool(gs.flag("phoenix_orb_thrown", false)):
		return _done(["The Phoenix crosses the sky at its hour and does not land. An orb was thrown once, and the Guide keeps count."], "The Dawn Shelf")
	if bool(gs.flag("phoenix_joined", false)):
		return _done(["The Phoenix is already walking with you, at its own choosing."], "The Dawn Shelf")
	if not bool(gs.flag("phoenix_kept_up", false)):
		return _done(["You have not kept up with it yet. It lands only for someone who ran beside the dawn once before."], "The Dawn Shelf")
	var m: Dictionary = gs.new_member("dawnphoenix", 55)
	_add_member(gs, m)
	gs.set_flag("phoenix_joined")
	return _done(["On the first dawn after the Champion, you climb to the Dawn Shelf, and the Phoenix lands.","Not caught. Never caught. It joins a climber who never threw an orb at it, in any meeting, ever. The Guide records the landing in its own hand."], "The Dawn Shelf")

static func _river_guest(gs) -> Dictionary:
	if not bool(gs.flag("champion_done", false)):
		return _done(["The Deep Dark keeps its counsel. The River offers its company only after the High Noon Grounds."], "Echo Cave, the Deep Dark")
	if bool(gs.flag("river_guest_joined", false)):
		return _done(["The River is already travelling with you, on its own terms."], "Echo Cave, the Deep Dark")
	if gs.orbs > 0:
		return _done(["You are carrying Snare Orbs, and the River can smell them the way you can smell rain. Come back carrying none at all, none in the bag, and walk to the water."], "Echo Cave, the Deep Dark")
	var m: Dictionary = gs.new_member("undergroundriver", 55)
	m["guest"] = true
	gs.party.append(m) # a guest is never boxed at the ranch; it rides in the party or not at all
	gs.set_flag("river_guest_joined")
	return _done(["You walk to the water carrying nothing that catches, and the River offers what it offered nothing else in the game: to travel a while in your company.","It joins as a guest, with a guest's rights. It cannot be boxed at the Critter Ranch, and it will leave when it chooses."], "Echo Cave, the Deep Dark")

static func _mountain_crossing(gs) -> Dictionary:
	if not bool(gs.flag("champion_done", false)):
		return _done(["The Crossing waits above the high ring. The Champion first."], "The High Noon Grounds")
	gs.set_flag("crossing_done")
	gs.set_flag("game_complete")
	for m in gs.party:
		m["crossing"] = true
	return _done([
		"You cross the Living Mountain on foot, at walking pace, your whole posse out and following, the way you cross a room where someone is sleeping.",
		"No battles on the crossing. Nothing wild lives on the mountain itself, or nothing admits to it.",
		"Every critter that crossed without running, fighting, or being recalled carries the Guide's crossing mark now. Every Rest House keeper in the territory will know it on sight.",
		"The Champion asked what it is for. The crossing was the answer, given in the manner of the walking."], "The Living Mountain Crossing")

static func _mountain_kind(gs) -> Dictionary:
	if not bool(gs.flag("crossing_done", false)):
		return _done(["The mountain sleeps. The kind waking comes after the quiet crossing, not instead of it."], "The Living Mountain")
	var has_phoenix := false
	for m in gs.party:
		if m["species"] == "dawnphoenix": has_phoenix = true
	if not has_phoenix:
		return _done(["Waking it kindly means waking it to something: the return of the Dawn Phoenix's dawn over its shoulder, at the Phoenix's choosing. Bring the Phoenix, at dawn."], "The Living Mountain")
	gs.set_flag("mountain_awake_kindly")
	for m in gs.party:
		m["crossing_kind"] = true
	return _done([
		"At dawn, with the Phoenix riding the first light over the mountain's shoulder, you cross a second time.",
		"The Living Mountain wakes the way a held note ends: not startled, not summoned. Woken to something, at the Phoenix's choosing, not yours.",
		"It does not join you. It is a mountain. What it gives is the crossing, and this time, the waking. The Guide's final entry is written in a steady hand."], "The Living Mountain")

static func _coyote_night(gs) -> Dictionary:
	var cond := coyote_conditions(gs)
	if not cond["ok"]:
		return _done([cond["why"]], "Vesper Flats")
	var m: Dictionary = gs.new_member("eclipsecoyote", 50)
	m["night_guest"] = true
	gs.party.append(m)
	gs.set_flag("coyote_night_active")
	return _done([
		"The moon is covered, and in the open street your Mooncoyote yips first. Down the dark of the town, something answers.",
		"The Eclipse Coyote comes to look at what its descendant has become. The two regard each other, and your Mooncoyote learns Moon Yip's true form from having been answered.",
		"It walks with you tonight, one night at a time, the way the moon is a member of the sky. It leaves at dawn."], "Vesper Flats")

static func coyote_conditions(gs) -> Dictionary:
	# Covered moon: every 7th night of the game clock.
	if not bool(gs.flag("champion_done", false)):
		return {"ok": false, "why": "Vesper sleeps its ordinary sleep. The Coyote answers only on post-game eclipse nights."}
	if gs.area not in ["vesper", "vesper_flats"] and not bool(gs.flag("in_vesper", false)):
		return {"ok": false, "why": "The Coyote answers at Vesper Flats, and nowhere else."}
	# Day count lives in GS.day now (time_min is time-of-day only); the
	# time_min/1440 term keeps legacy raw-minute states working.
	var day := int(gs.day) + int(gs.time_min / 1440)
	var minute := int(gs.time_min % 1440)
	var night := minute >= 1140 or minute < 300
	if day % 7 != 6 or not night:
		return {"ok": false, "why": "The moon is uncovered tonight. The covered-moon night comes every seventh night, and the Coyote keeps that calendar exactly."}
	var has_moon := false
	for m in gs.party:
		if m["species"] == "mooncoyote": has_moon = true
	if not has_moon:
		return {"ok": false, "why": "No Mooncoyote walks with you. The Coyote answers a descendant's yip, and no other call."}
	if bool(gs.flag("coyote_night_active", false)):
		return {"ok": false, "why": "The Coyote is already walking with you tonight."}
	return {"ok": true, "why": ""}

static func coyote_leave_at_dawn(gs) -> bool:
	if not bool(gs.flag("coyote_night_active", false)): return false
	for i in range(gs.party.size() - 1, -1, -1):
		if bool(gs.party[i].get("night_guest", false)):
			gs.party.remove_at(i)
	gs.set_flag("coyote_night_active", false)
	return true

# ------------------------------------------------------------- post-game
static func _champion_resolution(gs) -> Dictionary:
	if bool(gs.flag("champion_resolution_done", false)):
		return _done([], "The High Noon Grounds") # resolution runs exactly once
	gs.set_flag("champion_resolution_done")
	var lines := [
		"Below the high ring, Sage is waiting with the station's second litter, bred from her own lines: the starter youngsters you did not choose, grown old enough to walk far with somebody.",
		"One comes with you now. The second comes when your own starter reaches its final stage, the way these things have always been earned: by walking."]
	var got := second_litter(gs, true)
	if got != "": lines.append("%s joins your posse. The second litter, first of two." % GameData.SPECIES[got]["name"])
	return _done(lines, "The High Noon Grounds")

static func second_litter(gs, at_champion: bool) -> String:
	# Gives the next unchosen starter base the player does not yet own.
	# First at Champion resolution; second once the player's own
	# starter has reached its final stage (check_second_litter).
	var unchosen: Array = []
	for b in STARTER_BASES:
		if b != gs.starter_choice: unchosen.append(b)
	for sp in unchosen:
		if bool(gs.flag("litter_" + sp, false)): continue
		if not at_champion and not _starter_is_final(gs): return ""
		gs.set_flag("litter_" + sp)
		_add_member(gs, gs.new_member(sp, 5))
		return sp
	return ""

static func _starter_is_final(gs) -> bool:
	for m in gs.party + gs.box:
		if STARTER_FINALS.has(m["species"]): return true
	return false

static func check_second_litter(gs) -> String:
	if not bool(gs.flag("champion_done", false)): return ""
	return second_litter(gs, false)

static func _credits(gs) -> Dictionary:
	gs.set_flag("credits_seen")
	return _done([
		"POCKET POSSE",
		"A frontier of adobe, timber, iron, and rain.",
		"For the ones who stayed, the ones who put the powder down, and the one who kept coming.",
		"The crossing mark is in the Guide. The lamps are lit. The road is yours from here."], "Credits")

static func _add_member(gs, m: Dictionary) -> void:
	if bool(m.get("guest", false)):
		gs.party.append(m)
	elif gs.party.size() < 6:
		gs.party.append(m)
	else:
		gs.box.append(m)
		gs.ranch_count = gs.box.size()

# ------------------------------------------------------- battle outcomes
# Called by battle.gd after any non-wild win. Handles badges, elite /
# champion flags, rival bookkeeping, gang chain bookkeeping, money is
# paid by battle.gd from the trainer dict. Returns extra lines to show.
static func on_battle_won(gs) -> Array:
	var lines: Array = []
	var t: Dictionary = gs.battle_trainer
	var id: String = t.get("id", "")
	var kind: String = gs.battle_kind
	if kind == "boss":
		var badge: String = t.get("badge", "")
		if badge != "" and not gs.has_badge(badge):
			gs.badges.append(badge)
			lines.append("You earned the %s Badge." % badge.capitalize())
		if Trainers.ELITES.has(id):
			gs.set_flag("elite_" + id + "_done")
		if id == "eli":
			gs.set_flag("champion_done")
			var res := _champion_resolution(gs)
			lines.append_array(res["lines"])
			lines.append_array(_credits(gs)["lines"])
	if kind == "rival":
		gs.set_flag(id + "_done")
		# The world's rematch gate reads rival<n>_done; it is set HERE,
		# on the win, never before the fight (review item 16 — a loss
		# used to close the rematch forever).
		if id.begins_with("sadie"):
			gs.set_flag("rival" + id.trim_prefix("sadie") + "_done")
		if id == "sadie1": gs.set_flag("sadie_met")
	if kind == "trainer":
		# Route trainers are one-time fights (review item 19 wiring).
		gs.set_flag("trainer_" + id + "_done")
	if kind == "gang":
		gs.set_flag("beat_" + id + "_done")
	var litter := check_second_litter(gs)
	if litter != "":
		lines.append("Word reaches you from Sage's Field Station: your starter has reached its final stage, and the second of the second litter is ready. %s joins your posse." % GameData.SPECIES[litter]["name"])
	gs.save_game()
	return lines

static func on_choice(gs, choice_id: String) -> Dictionary:
	if choice_id.begins_with("phoenix_"):
		return phoenix_choice(gs, choice_id)
	return _done([])
