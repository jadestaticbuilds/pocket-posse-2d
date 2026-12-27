extends RefCounted
## Pocket Posse — encounter data: all 19 tables transcribed EXACTLY from
## ~/workspace/pocket-posse-design/ENCOUNTERS.md (species id, method string,
## level lo/hi, share). Shares verified to sum to 100 per table — see verify_all().
## Also holds the railroad STATIONS list (S1 consumes) and the tapping FLYERS set.
class_name Encounters

# rows: [species_id, method, level_lo, level_hi, share]
const TABLES := {
	1: {"name": "The Valley Grass — Home Valley (tall grass)", "rows": [
		["dustbunny", "Tall grass", 2, 5, 25],
		["prairiedog", "Tall grass", 2, 5, 20],
		["yipster", "Tall grass", 2, 5, 20],
		["meadowpip", "Tall grass", 3, 5, 15],
		["tumblin", "Tall grass", 3, 5, 10],
		["pollenpuff", "Tall grass", 4, 5, 5],
		["sagefawn", "Tall grass", 4, 5, 5],
	]},
	2: {"name": "Sage's Pond and the Orchard Edge — Home Valley (water's edge)", "rows": [
		["pebblenewt", "Water's edge, wading", 3, 6, 30],
		["tadlet", "Water's edge, wading", 3, 6, 25],
		["pollenpuff", "Water's edge", 4, 6, 15],
		["dartnymph", "Water's edge", 4, 6, 15],
		["meadowpip", "Water's edge", 3, 6, 10],
		["sagefawn", "Water's edge", 5, 6, 5],
	]},
	3: {"name": "The Old Stage Road (dry grass and scrub)", "rows": [
		["sandjack", "Dry grass and scrub", 6, 10, 20],
		["zipchick", "Dry grass and scrub", 6, 10, 20],
		["yipster", "Dry grass and scrub", 6, 9, 15],
		["tumblin", "Dry grass and scrub", 6, 10, 15],
		["dustbunny", "Dry grass and scrub", 6, 9, 10],
		["spoutback", "Dry grass and scrub", 8, 10, 10],
		["prairiedog", "Dry grass and scrub", 6, 9, 10],
	]},
	4: {"name": "Caliche Flats (desert scrub)", "rows": [
		["sandjack", "Scrub", 9, 13, 15],
		["rattlecoil", "Scrub", 9, 13, 15],
		["pebbadillo", "Scrub", 9, 13, 15],
		["cliffkid", "Scrub", 10, 13, 15],
		["stinglet", "Scrub", 10, 13, 10],
		["trapjaw", "Scrub (sand pits)", 10, 13, 10],
		["solizard", "Scrub", 9, 13, 10],
		["dustvulture", "Scrub", 11, 13, 5],
		["dunefox", "Scrub", 11, 13, 5],
	]},
	5: {"name": "The Saguaro Stand (scrub, dusk)", "rows": [
		["cactowl", "Scrub", 11, 15, 20],
		["rattlecoil", "Scrub", 11, 15, 15],
		["solizard", "Scrub", 11, 14, 15],
		["cliffkid", "Scrub", 12, 15, 10],
		["pebbadillo", "Scrub", 11, 15, 10],
		["dunefox", "Scrub", 12, 15, 10],
		["dustvulture", "Scrub", 12, 15, 10],
		["duskspinner", "Dusk", 13, 15, 5],
		["saguarowl", "Scrub, dusk (evolved, wild)", 14, 15, 5],
	]},
	6: {"name": "The Wetland Reeds (reeds, wading)", "rows": [
		["reedheron", "Water's edge, wading", 14, 18, 20],
		["pebbotter", "Wading", 14, 18, 20],
		["tadlet", "Wading", 14, 17, 15],
		["gnawkit", "Water's edge", 15, 18, 15],
		["dartnymph", "Water's edge", 14, 18, 15],
		["reedserpent", "Reeds, wading", 16, 18, 10],
		["croakit", "Wading (evolved, wild)", 17, 18, 5],
	]},
	7: {"name": "The Millpond and the River Landing (wading, bank casting)", "rows": [
		["mudwhisk", "Bank casting", 15, 20, 20],
		["basklet", "Wading", 15, 19, 20],
		["pebbotter", "Wading", 15, 19, 15],
		["plungelet", "Water's edge", 16, 20, 15],
		["croakit", "Wading (evolved, wild)", 16, 19, 10],
		["reedheron", "Wading", 15, 19, 10],
		["snapclaw", "Bank casting", 18, 20, 5],
		["grandwhisk", "Bank casting (evolved, wild)", 19, 20, 5],
	]},
	8: {"name": "The Preserve Canyon (warden rules, canyon scrub)", "rows": [
		["cactowl", "Scrub, warden rules", 20, 25, 15],
		["dunefox", "Scrub, warden rules", 21, 25, 15],
		["crageagle", "Scrub, warden rules", 21, 25, 15],
		["cliffkid", "Scrub, warden rules", 20, 24, 10],
		["burrowarden", "Scrub, warden rules (evolved, wild)", 22, 25, 10],
		["saguarowl", "Scrub, warden rules (evolved, wild)", 22, 25, 10],
		["mesaram", "Scrub, warden rules (evolved, wild)", 23, 25, 10],
		["bouldillo", "Scrub, warden rules (evolved, wild)", 22, 25, 10],
		["scorpiarch", "Scrub, warden rules (evolved, wild)", 24, 25, 5],
	]},
	9: {"name": "The Canyon Walls (cliff scrub)", "rows": [
		["cliffswallow", "Scrub", 26, 30, 20],
		["crageagle", "Scrub", 26, 30, 15],
		["cliffkid", "Scrub", 26, 29, 15],
		["mesalope", "Scrub", 27, 30, 15],
		["breezeling", "Scrub", 27, 30, 10],
		["pebbadillo", "Scrub", 26, 29, 10],
		["solizard", "Scrub", 26, 29, 10],
		["dunefox", "Scrub", 28, 30, 5],
	]},
	10: {"name": "Echo Cave, the Upper Dark (cave dark, by lamp)", "rows": [
		["echobat", "Cave dark", 27, 32, 25],
		["gloammole", "Cave dark", 27, 32, 20],
		["sporecap", "Cave dark", 28, 32, 15],
		["clacklet", "Cave dark", 28, 32, 15],
		["orebeetle", "Cave dark", 29, 32, 10],
		["paleling", "Cave dark, cave pools", 29, 32, 10],
		["stalaglet", "Cave dark", 30, 32, 5],
	]},
	11: {"name": "The Mesa Climb (terraced scrub)", "rows": [
		["mesatort", "Scrub", 33, 38, 20],
		["mesalope", "Scrub", 33, 38, 20],
		["cliffswallow", "Scrub", 33, 37, 15],
		["driftseed", "Scrub, wind", 34, 38, 15],
		["galeglider", "Scrub, wind", 34, 38, 15],
		["breezeling", "Scrub, wind", 33, 38, 10],
		["flintmartin", "Scrub (evolved, wild)", 36, 38, 5],
	]},
	12: {"name": "The Mesa Top and the Dawn Shelf (high grass, dawn)", "rows": [
		["sunhawkchick", "High grass", 35, 40, 20],
		["stormchick", "High grass", 35, 40, 20],
		["galeglider", "High grass, wind", 35, 39, 15],
		["dawnmanta", "Dawn", 36, 40, 10],
		["breezeling", "High grass, wind", 35, 39, 10],
		["driftseed", "High grass, wind", 35, 39, 10],
		["skyleviathan", "Dawn", 38, 40, 5],
		["solarhawk", "High grass (evolved, wild)", 38, 40, 5],
		["parachutebloom", "High grass, wind (evolved, wild)", 38, 40, 5],
	]},
	13: {"name": "Vesper Flats, the Empty Buildings (ruins, night by lantern)", "rows": [
		["ashpup", "Ruins, night", 39, 44, 20],
		["hushlet", "Ruins, night", 39, 44, 20],
		["cindermoth", "Ruins, night", 39, 44, 15],
		["ashraven", "Ruins, night", 39, 44, 15],
		["foalshade", "Ruins, night", 40, 44, 15],
		["coalkitten", "Ruins, night", 40, 44, 10],
		["cryptpossum", "Ruins, night", 42, 44, 5],
	]},
	14: {"name": "Vesper Flats, the Dry Spring (night by lantern, the spring basin)", "rows": [
		["wispling", "Night, spring basin", 39, 44, 25],
		["lunalace", "Night", 39, 44, 20],
		["ashpup", "Night", 39, 44, 15],
		["mooncoyote", "Night (evolved, wild)", 41, 44, 10],
		["hushlet", "Night", 39, 43, 10],
		["cindermoth", "Night", 39, 43, 10],
		["mareshade", "Night (evolved, wild)", 42, 44, 5],
		["jacklight", "Night, spring basin (evolved, wild)", 42, 44, 5],
	]},
	15: {"name": "The Storm Plains, Fair Weather (plains grass)", "rows": [
		["plainscalf", "Plains grass", 44, 49, 20],
		["galepup", "Plains grass", 44, 49, 20],
		["ranchpup", "Plains grass, near the station corrals", 44, 49, 20],
		["strawling", "Plains grass, field edges", 44, 49, 15],
		["thunderbison", "Plains grass (evolved, wild)", 47, 49, 10],
		["stormboomer", "The storm warning (the still hour before a storm)", 46, 49, 5],
		["hurrihare", "Plains grass (evolved, wild)", 46, 49, 5],
		["sageheeler", "Near the station corrals (evolved, wild)", 47, 49, 5],
	]},
	16: {"name": "The Storm Plains, Storm On (storm weather only)", "rows": [
		["stormwolf", "Storm weather", 46, 51, 20],
		["galepup", "Storm weather", 46, 50, 15],
		["thunderwing", "Storm weather (evolved, wild)", 47, 51, 15],
		["stormchick", "Storm weather", 46, 50, 15],
		["plainscalf", "Storm weather", 46, 50, 10],
		["sparkfly", "Storm weather, rail sparks in the rain", 47, 51, 10],
		["thunderbison", "Storm weather (evolved, wild)", 48, 51, 10],
		["tempestalpha", "Storm weather (evolved, wild)", 50, 51, 5],
	]},
	17: {"name": "The Rail Line and the Fairground Edge (rail scrub, dusk)", "rows": [
		["coalhopper", "Rail scrub", 49, 54, 25],
		["sparkfly", "Rail scrub, dusk", 49, 54, 20],
		["ranchpup", "Rail scrub, fairground edge", 49, 53, 15],
		["roadraptor", "Rail scrub (evolved, wild)", 51, 54, 15],
		["strawling", "Field edges", 49, 53, 10],
		["ironcharger", "Rail scrub (evolved, wild)", 52, 54, 10],
		["scarewarden", "Field edges (evolved, wild)", 52, 54, 5],
	]},
	18: {"name": "Echo Cave, the Deep Dark (cave dark, by lamp)", "rows": [
		["sonarwing", "Cave dark (evolved, wild)", 49, 54, 15],
		["gemmaw", "Cave dark (evolved, wild)", 49, 54, 15],
		["ashnewt", "Cave dark, the hot dark", 49, 54, 15],
		["boreling", "Cave dark", 49, 54, 15],
		["glowshroom", "Cave dark (evolved, wild)", 50, 54, 10],
		["stalaglet", "Cave dark", 49, 53, 5],
		["tunnelwyrm", "Cave dark (evolved, wild)", 51, 54, 5],
		["abyssalelder", "Cave dark, cave pools (evolved, wild)", 51, 54, 5],
		["crystalback", "Cave dark (evolved, wild)", 51, 54, 5],
		["veilspinner", "Cave dark", 52, 54, 5],
		["magmasal", "Cave dark, the hot dark (evolved, wild)", 52, 54, 5],
	]},
	19: {"name": "The Living Mountain Crossing (high scrub, in the mountain's shadow)", "rows": [
		["plateauback", "High scrub (evolved, wild)", 56, 62, 20],
		["mesaroc", "High scrub (evolved, wild)", 57, 62, 20],
		["zephyrcoil", "High scrub, wind (evolved, wild)", 57, 62, 15],
		["pronghornelder", "High scrub (evolved, wild)", 56, 62, 15],
		["galeglider", "High scrub, wind", 56, 60, 10],
		["auroramanta", "Dawn and dusk (evolved, wild)", 58, 62, 10],
		["solarhawk", "High scrub (evolved, wild)", 58, 62, 5],
		["tempestroc", "Storm weather on the crossing (evolved, wild)", 59, 62, 5],
	]},
}

# Species that can fall out of a tapped tank / dead cottonwood / hollow post
# (roosting and flying rows, ENCOUNTERS.md "Tapping the tank").
const FLYERS := ["echobat","sonarwing","cliffswallow","flintmartin","cactowl","saguarowl","hushlet","widowowl","ashraven","meadowpip","ariallark","sparkfly","dawnmanta","auroramanta","breezeling","galeglider","stormchick","sunhawkchick"]

# Railroad stations (S1 railroad UI consumes this). pos = tile in the area.
const STATIONS := [
	{"id": "home_valley", "area": "home_valley", "pos": Vector2i(19, 21), "name": "Home Valley (stage stop)"},
	{"id": "caliche_crossing", "area": "trading_post", "pos": Vector2i(19, 15), "name": "Caliche Crossing"},
	{"id": "merritt_landing", "area": "river_landing", "pos": Vector2i(19, 15), "name": "Merritt Landing"},
	{"id": "echo_gulch", "area": "mining_town", "pos": Vector2i(19, 15), "name": "Echo Gulch"},
	{"id": "alto_mesa", "area": "mesa_settlement", "pos": Vector2i(19, 15), "name": "Alto Mesa"},
	{"id": "fair_junction", "area": "railroad_town", "pos": Vector2i(19, 15), "name": "Fair Junction"},
]

static func verify_all() -> String:
	var lines: Array[String] = []
	var ok := true
	for id in TABLES:
		var s := 0
		for row in TABLES[id]["rows"]: s += int(row[4])
		if s != 100: ok = false
		lines.append("table %d sum=%d %s" % [int(id), s, "OK" if s == 100 else "FAIL"])
	lines.append("ENCOUNTERS_VERIFY %s (%d tables)" % ["ALL_100" if ok else "FAILURES", TABLES.size()])
	return "\n".join(lines)
