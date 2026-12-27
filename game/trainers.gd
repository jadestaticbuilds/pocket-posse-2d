class_name Trainers
extends RefCounted
## S1: trainer / boss / elite / champion / rival / gang team data.
## Law: CAST.md (teams, level bands, questions). Species keys are
## data.gd SPECIES keys. A trainer dict:
## {id, name, title, team:[{species,level}], reward, badge (or ""),
##  pre:[lines before the fight], win:[lines], lose:[lines],
##  question (bosses), class (reward scaling key)}

static func _t(sp: String, lvl: int) -> Dictionary:
	return {"species": sp, "level": lvl}

static func reward_for(avg_lvl: float, team_size: int, cls: String) -> int:
	var per: int = int({"trainer": 15, "rival": 25, "gang": 20, "boss": 40, "elite": 60, "champion": 100}.get(cls, 15))
	return int(round(avg_lvl * float(per))) + 40 * team_size

static func _finish(d: Dictionary) -> Dictionary:
	var tot := 0.0
	for m in d["team"]: tot += float(m["level"])
	d["reward"] = reward_for(tot / maxf(1.0, float(d["team"].size())), d["team"].size(), d.get("class", "trainer"))
	return d

const BOSSES := {
"ross": {"id":"ross","name":"Ross Calloway","title":"Ranch Boss of the Trading Post","class":"boss","badge":"brand",
	"team":[], "question":"Any fool can start a herd. What are you going to do on the bad year?",
	"pre":["Ross Calloway does his own branding work, and he is doing it now.","Any fool can start a herd. What are you going to do on the bad year?","Show me in the yard. That is the only answer I take."],
	"win":["Hm. You work like somebody who plans to still be here in the bad year.","The Brand Badge is yours. Earned, not given."],
	"lose":["Come back when your posse works like you mean it."]},
"tobe": {"id":"tobe","name":"Tobias \"Tobe\" Merritt","title":"Ranch Boss of the River Landing","class":"boss","badge":"weir",
	"team":[], "question":"Everybody downstream is thirsty. Who do you open the gate for first?",
	"pre":["Tobe Merritt, third generation at this mill. The weir was my grandfather's, the blame is mine.","Everybody downstream is thirsty. Who do you open the gate for first?","Mind the millpond. Grandwhisk has opinions."],
	"win":["Ha! Even Grandwhisk approves, and he approves of nothing before noon.","The Weir Badge. Mind how you carry it downstream."],
	"lose":["No shame in it. The river beats everybody some days."]},
"ines": {"id":"ines","name":"Chief Warden Ines Duarte","title":"Ranch Boss of the Preserve","class":"boss","badge":"warden",
	"team":[], "question":"Out there it is not yours because you can catch it. What makes anything yours?",
	"pre":["Chief Warden Duarte runs the Preserve, and the rules in her canyon are hers because she earned them the hard way.","Out there it is not yours because you can catch it. What makes anything yours?","Answer with your posse. That is the only language the canyon grades."],
	"win":["You fought like somebody who knows the difference between taking and keeping.","The Warden Badge. The canyon will remember how you carried yourself."],
	"lose":["The Preserve keeps its own counsel. Come back quieter."]},
"brandt": {"id":"brandt","name":"Foreman Cole Brandt","title":"Ranch Boss of the Mining Town","class":"boss","badge":"headframe",
	"team":[], "question":"Everything down there is worth money except the men. What do you do with a fact like that?",
	"pre":["Foreman Brandt reads his accident ledger every night. Tonight the yard lights are Gemmaw's.","Everything down there is worth money except the men. What do you do with a fact like that?","Shift change. We fight now, or not at all."],
	"win":["You fight like somebody who watches the man beside them. That is rarer than ore.","The Headframe Badge. Do not spend it carelessly."],
	"lose":["Back to the surface with you. The mine will still be here."]},
"sel": {"id":"sel","name":"Anselmo \"Sel\" Quintero","title":"Ranch Boss of the Mesa Settlement","class":"boss","badge":"terrace",
	"team":[], "question":"We keep everything here. It is slow and it is heavy. What is worth keeping at that price?",
	"pre":["Sel Quintero keeps the terraces. Nothing here is new, and everything here is kept.","We keep everything here. It is slow and it is heavy. What is worth keeping at that price?","One critter per terrace, upward, without hurry. That is how this town does everything."],
	"win":["You climbed without hurrying and without stopping. The town notices a thing like that.","The Terrace Badge. May what you keep be worth the keeping."],
	"lose":["The terraces have waited a hundred years. They can wait for you to be ready."]},
"alba": {"id":"alba","name":"Alba Reyes","title":"Keeper of the Vesper Hotel","class":"boss","badge":"vesper",
	"team":[], "question":"Some things are worth keeping even when the world has moved on. What are you keeping?",
	"pre":["Alba Reyes keeps the Vesper Hotel: register open, lamps trimmed, beds made in rooms nobody sleeps in.","Some things are worth keeping even when the world has moved on. What are you keeping?","We fight in the courtyard, after dark, by lamplight. The town's new residents will attend."],
	"win":["You kept your feet and your temper in a strange house at night. That is the whole test.","The Vesper Badge. The lamps stay lit for you here, whenever you come back."],
	"lose":["The hotel has waited nineteen years. It can wait one more night for you."]},
"bea": {"id":"bea","name":"Beatrice \"Bea\" Hollander","title":"Ranch Boss of the Storm Plains Station","class":"boss","badge":"windmill",
	"team":[], "question":"I own more land than you will walk in a year. Tell me what it is for.",
	"pre":["Bea Hollander owns the biggest grazing station on the storm plains, and she fights as a business proposition.","I own more land than you will walk in a year. Tell me what it is for.","Beat me, and the station's gates, wells, and short cuts are open to you for good."],
	"win":["Well. The gates, the wells, and the short cuts are yours, as agreed. A Hollander pays her propositions.","The Windmill Badge. Do not let the plains catch you unready."],
	"lose":["The proposition stands whenever you are ready to try it again."]},
"frankie": {"id":"frankie","name":"Frankie Delacroix","title":"Ranch Boss of Railroad Town","class":"boss","badge":"rodeo",
	"team":[], "question":"Everybody is watching. What do you owe the ones who came to see?",
	"pre":["Frankie Delacroix, rodeo champion, has broken every bone a rider can break and come back grinning.","Everybody is watching. What do you owe the ones who came to see?","A clean fight, in the ring, with the whole fair watching. And if a critter gets hurt for entertainment, I stop it myself. Badge or no badge."],
	"win":["That was a show worth the ticket and a fight worth the badge. Both, at once. Not many manage it.","The Rodeo Badge. The fair will talk about this one."],
	"lose":["The crowd still got its money's worth. Come back and give them a better ending."]},
}

const ELITES := {
"gideon": {"id":"gideon","name":"Gideon Marsh","title":"of the High Noon Grounds","class":"elite","badge":"",
	"team":[], "question":"",
	"pre":["Gideon Marsh, retired warden of the deep cave roads, has not seen noon in forty years. He chose the first yard on purpose."],
	"win":["The dark keeps its own time. You kept yours. Pass on."],
	"lose":["The deep roads are patient. So is he."]},
"odessa": {"id":"odessa","name":"Odessa Vale","title":"of the High Noon Grounds","class":"elite","badge":"",
	"team":[], "question":"",
	"pre":["Odessa Vale walks caravans through mirage country. She has never lost a traveller. Only, once, a road."],
	"win":["You saw what was actually in front of you. Most do not. Pass on."],
	"lose":["The mirage keeps what it catches. Walk it off and return."]},
"aurelio": {"id":"aurelio","name":"Captain Aurelio Paz","title":"of the High Noon Grounds","class":"elite","badge":"",
	"team":[], "question":"",
	"pre":["Captain Aurelio Paz keeps the storm glass and calls the weather for three towns. He has read this sky already."],
	"win":["The glass said a change was coming. It did not say it was you. Pass on."],
	"lose":["Weather turns. So will your luck. Return at noon."]},
"hattie": {"id":"hattie","name":"Hattie Lindqvist","title":"of the High Noon Grounds","class":"elite","badge":"",
	"team":[], "question":"",
	"pre":["Hattie Lindqvist rides toward the fronts everyone else rides from. The railroad's weather scout, and the last yard before the high ring."],
	"win":["You rode straight at it. That is the only credential this yard checks. The high ring is yours to climb."],
	"lose":["Even storm chasers get rained out. Dry off and come back."]},
}

const CHAMPION := {"id":"eli","name":"Elias \"Eli\" Ward","title":"Champion of the High Noon Grounds","class":"champion","badge":"",
	"team":[], "question":"You have seen the whole of it now. What is it for?",
	"pre":["Eli Ward has waited at the high ring for someone worth the walk up.","You have seen the whole of it now. What is it for?","He does not explain what it is. By now, you know."],
	"win":["There it is. That is the answer, and you carried it up yourself.","The grounds are quiet. Somewhere below, a valley goes on being a valley. Walk the crossing when you are ready. Quietly."],
	"lose":["Ward was never waiting for the strongest. He was waiting for the one who kept coming. Come again."]}

const GANG := {
"felix_road": {"id":"felix_road","name":"Felix Aranda","title":"Dry River Gang fence","class":"gang","badge":"",
	"team":[], "question":"",
	"pre":["Felix Aranda, the gang's fence. Former store clerk. The only one in it for the money."],
	"win":["Felix runs east, the way he always meant to. The orbs stay."],
	"lose":["Felix slips away into the scrub, pockets jingling."]},
"dutch_crew1": {"id":"dutch_crew1","name":"Baggage Car Riders","title":"Dry River Gang","class":"gang","badge":"",
	"team":[], "question":"",
	"pre":["The first car is held by two of Dutch's riders. Sadie covers the baggage car behind you."],
	"win":["The car is yours. Boots on the roof say the next car heard it."],
	"lose":["The riders hold the car. The train stands quiet in open country."]},
"dutch_crew2": {"id":"dutch_crew2","name":"Powder Car Riders","title":"Dry River Gang","class":"gang","badge":"",
	"team":[], "question":"",
	"pre":["The powder car. The riders here are the careful ones, and the powder is already gone."],
	"win":["The car is empty and swept clean. Whatever was here left before the train stopped."],
	"lose":["The riders hold the powder car, careful as church."]},
"dutch_train": {"id":"dutch_train","name":"Marcus \"Dutch\" Doyle","title":"Dry River Gang","class":"gang","badge":"",
	"team":[], "question":"",
	"pre":["Dutch Doyle stopped this train the way a man parks a carriage. He is not proud of the rest of it.","You want to know what the firing was for. Nobody ever asked me that but Silas.","Then let us finish the asking."],
	"win":["Dutch sets his hat down on the roof of the car, careful, like the train was his.","The powder was moved two nights past, friend. We won everything here except the point."],
	"lose":["Dutch shakes his head, almost sorry. The train stays stopped."]},
"felix_hotel": {"id":"felix_hotel","name":"Felix Aranda","title":"Dry River Gang fence","class":"gang","badge":"",
	"team":[], "question":"",
	"pre":["Felix has the hotel's dining room for a map room and the till for a strongbox. Alba is at your shoulder in her own house."],
	"win":["Felix goes out a window he did not open gently. The dining room is a dining room again."],
	"lose":["Felix barricades the dining room door with nineteen years of furniture."]},
"rider_hotel": {"id":"rider_hotel","name":"Hotel Riders","title":"Dry River Gang","class":"gang","badge":"",
	"team":[], "question":"",
	"pre":["Two riders in the corridor of made beds. They look ashamed of the beds, a little. It does not stop them."],
	"win":["The corridor is quiet. Alba straightens one blanket as she passes, without breaking stride."],
	"lose":["The riders hold the corridor. The lamps burn steady."]},
"dutch_hotel": {"id":"dutch_hotel","name":"Marcus \"Dutch\" Doyle","title":"Dry River Gang","class":"gang","badge":"",
	"team":[], "question":"",
	"pre":["Dutch stands in the hotel yard with his hands where you can see them.","I was asked to hold a house that was never mine to hold. Ask me something better and I will stand aside from the rest of it.","One more fight, then. For the asking."],
	"win":["Dutch steps aside and opens the yard gate himself.","Silas went down to the deep cave with Ruthie and the powder. Whatever you are going to ask him, ask it plain."],
	"lose":["Dutch holds the yard, quiet and unhappy about it."]},
"silas": {"id":"silas","name":"Silas Marlowe","title":"of the Dry River Gang","class":"gang","badge":"",
	"team":[], "question":"",
	"pre":["Silas Marlowe was born in the Vesper Hotel. He grew up in its dining room. He has come down into the dark to un-drown his childhood.","The spring did not fail. It was taken. Blast the wall, and the river runs home.","Fight me if you have to. The charges are Ruthie's, and Ruthie has not lit them."],
	"win":["Silas stands in the dark with the powder at his feet, beaten and not beaten, which is not the same thing."],
	"lose":["Silas turns back to the dig face. The dark keeps its counsel."]},
"ruthie": {"id":"ruthie","name":"Ruthie Kane","title":"the gang's powder hand","class":"gang","badge":"",
	"team":[], "question":"",
	"pre":["Ruthie Kane, the best powder hand Brandt ever had. Her charges in this cave are smaller than Silas asked for. Every one."],
	"win":["Ruthie looks at her own unlit charges and laughs, once, like a weight coming off."],
	"lose":["Ruthie shakes her head. Not like this, she says."]},
}

# Ordinary route trainers: a handful per road, simple local teams.
const ROUTE_TRAINERS := {
"route1_hand": {"id":"route1_hand","name":"Ranch Hand June","title":"Home Valley hand","class":"trainer","badge":"",
	"team":[], "question":"", "pre":["June walks this grass every day and races anybody coming the other way."], "win":["June tips her hat. Fair race."], "lose":["June grins. The grass is hers today."]},
"stage_road_driver": {"id":"stage_road_driver","name":"Wagon Driver Ortiz","title":"Old Stage Road","class":"trainer","badge":"",
	"team":[], "question":"", "pre":["Ortiz drove the Vesper road in its good years and still keeps the schedule."], "win":["Ortiz checks his watch. Right on time, he says."], "lose":["Ortiz shrugs. Road keeps its own time."]},
"caliche_herder": {"id":"caliche_herder","name":"Herder Vance","title":"Caliche Flats","class":"trainer","badge":"",
	"team":[], "question":"", "pre":["Vance herds goats across the caliche and fights to pass the noon hour."], "win":["Vance whistles his herd back into line."], "lose":["Vance settles back into the shade, unbothered."]},
"wetland_fisher": {"id":"wetland_fisher","name":"Fisher Ana","title":"Wetland Reeds","class":"trainer","badge":"",
	"team":[], "question":"", "pre":["Ana casts from this bank every morning and defends the spot like a deed."], "win":["Ana concedes the bank until tomorrow."], "lose":["Ana casts again, serene. The bank is hers."]},
"canyon_watcher": {"id":"canyon_watcher","name":"Warden Iker","title":"Preserve warden","class":"trainer","badge":"",
	"team":[], "question":"", "pre":["Warden Iker walks the canyon mouth. A sparring round is how wardens say hello."], "win":["Iker nods once. The canyon approves."], "lose":["Iker resets his stance. Again, he says."]},
"mesa_mason": {"id":"mesa_mason","name":"Mason Tere","title":"Mesa terraces","class":"trainer","badge":"",
	"team":[], "question":"", "pre":["Tere repairs the terrace she is standing on, every day, whether it needs it or not."], "win":["Tere pats the wall. Good bones, she says, meaning yours."], "lose":["Tere goes back to her wall. It waits. So does she."]},
"plains_rider": {"id":"plains_rider","name":"Station Rider Cole","title":"Storm Plains station","class":"trainer","badge":"",
	"team":[], "question":"", "pre":["Cole rides Bea Hollander's fence lines and has opinions about the weather."], "win":["Cole looks at the sky. Storm coming, he says. You should be inside it."], "lose":["Cole rides on. The fence line does not wait."]},
"rail_hand": {"id":"rail_hand","name":"Rail Hand Piotr","title":"Rail Line","class":"trainer","badge":"",
	"team":[], "question":"", "pre":["Piotr walks the rail line with a spike maul and a standing challenge."], "win":["Piotr drives one spike home in salute."], "lose":["Piotr shoulders the maul. Line is his."]},
}

static func _teams() -> Dictionary:
	# Teams are built here (not in the consts) so _finish can price them.
	var b := {}
	for id in BOSSES:
		var d: Dictionary = BOSSES[id].duplicate(true)
		match id:
			"ross": d["team"] = [_t("sandjack",11),_t("zipchick",12),_t("spoutback",12),_t("embercalf",14)]
			"tobe": d["team"] = [_t("croakit",17),_t("pebbotter",18),_t("reedheron",19),_t("grandwhisk",20)]
			"ines": d["team"] = [_t("cactowl",23),_t("bouldillo",24),_t("crageagle",25),_t("mesaram",26)]
			"brandt": d["team"] = [_t("echobat",29),_t("clacklet",30),_t("anvilbeetle",31),_t("gemmaw",32)]
			"sel": d["team"] = [_t("cliffswallow",35),_t("mesatort",36),_t("galeglider",37),_t("plateauback",38)]
			"alba": d["team"] = [_t("ashwing",41),_t("shadepanther",42),_t("widowowl",42),_t("omenraven",43),_t("dreadstallion",44)]
			"bea": d["team"] = [_t("sageheeler",47),_t("stormwolf",48),_t("coalhopper",49),_t("thunderbison",50)]
			"frankie": d["team"] = [_t("ariallark",52),_t("roadraptor",53),_t("ironcharger",54),_t("tempestalpha",55)]
		b[id] = _finish(d)
	var e := {}
	for id in ELITES:
		var d: Dictionary = ELITES[id].duplicate(true)
		match id:
			"gideon": d["team"] = [_t("sonarwing",58),_t("glowshroom",59),_t("stalaguard",60),_t("gemmaw",60),_t("mycelord",62)]
			"odessa": d["team"] = [_t("siroccofox",59),_t("carrionking",60),_t("pyrebask",60),_t("saguarath",61),_t("miragewraith",63)]
			"aurelio": d["team"] = [_t("thunderwing",60),_t("zephyrider",61),_t("skyleviathan",62),_t("solarhawk",62),_t("tempestroc",64)]
			"hattie": d["team"] = [_t("stormwolf",61),_t("thunderwing",62),_t("sparkfly",62),_t("thunderbison",63),_t("auroramanta",65)]
		e[id] = _finish(d)
	var c: Dictionary = CHAMPION.duplicate(true)
	c["team"] = [_t("mesaroc",62),_t("dreadstallion",63),_t("thunderbison",63),_t("tempestroc",64),_t("miragewraith",64),_t("elderhart",65)]
	var g := {}
	for id in GANG:
		var d: Dictionary = GANG[id].duplicate(true)
		match id:
			"felix_road": d["team"] = [_t("dunefox",28),_t("duskspinner",29),_t("siroccofox",30)]
			"dutch_crew1": d["team"] = [_t("ranchpup",49),_t("coalhopper",49)]
			"dutch_crew2": d["team"] = [_t("strawling",49),_t("galepup",50)]
			"dutch_train": d["team"] = [_t("ironcharger",51),_t("stormwolf",50),_t("sparkfly",50)]
			"felix_hotel": d["team"] = [_t("siroccofox",52),_t("duskspinner",51),_t("veilspinner",53)]
			"rider_hotel": d["team"] = [_t("ashpup",52),_t("coalkitten",52)]
			"dutch_hotel": d["team"] = [_t("ironcharger",54),_t("stormwolf",53),_t("sparkfly",53)]
			"silas": d["team"] = [_t("mooncoyote",52),_t("shadepanther",53),_t("jacklight",53),_t("phantomcoyote",54),_t("mareshade",55)]
			"ruthie": d["team"] = [_t("boreling",48),_t("clacklet",49),_t("tunnelwyrm",50)]
		g[id] = _finish(d)
	var r := {}
	for id in ROUTE_TRAINERS:
		var d: Dictionary = ROUTE_TRAINERS[id].duplicate(true)
		match id:
			"route1_hand": d["team"] = [_t("dustbunny",4),_t("prairiedog",5)]
			"stage_road_driver": d["team"] = [_t("sandjack",8),_t("tumblin",8)]
			"caliche_herder": d["team"] = [_t("cliffkid",11),_t("pebbadillo",12)]
			"wetland_fisher": d["team"] = [_t("pebbotter",16),_t("dartnymph",16)]
			"canyon_watcher": d["team"] = [_t("cactowl",22),_t("cliffkid",22)]
			"mesa_mason": d["team"] = [_t("mesatort",34),_t("mesalope",34)]
			"plains_rider": d["team"] = [_t("ranchpup",46),_t("galepup",46)]
			"rail_hand": d["team"] = [_t("coalhopper",51),_t("sparkfly",51)]
		r[id] = _finish(d)
	return {"bosses": b, "elites": e, "champion": c, "gang": g, "route": r}

static func get_trainer(id: String) -> Dictionary:
	var all := _teams()
	for bucket in ["bosses","elites","gang","route"]:
		if all[bucket].has(id): return all[bucket][id]
	if id == "eli": return all["champion"]
	return {}

static func is_boss_id(id: String) -> bool:
	return BOSSES.has(id) or ELITES.has(id) or id == "eli"

# Sadie Larkin: her starter is the line strong against the player's
# (Fire > Grass > Water > Fire). Teams per CAST.md's five encounters.
static func sadie_starter_for(player_starter: String) -> String:
	match player_starter:
		"embercalf": return "puddlehound"
		"puddlehound": return "bramblekit"
		"bramblekit": return "embercalf"
	return "puddlehound"

static func sadie_team(n: int, player_starter: String) -> Dictionary:
	var base := sadie_starter_for(player_starter)
	var mid: String = String({"puddlehound":"rainhound","bramblekit":"briarcat","embercalf":"coalsteer"}[base])
	var fin: String = String({"puddlehound":"floodhound","bramblekit":"thornlynx","embercalf":"emberbull"}[base])
	var team: Array = []
	match n:
		1: team = [_t(base,5)]
		2: team = [_t(mid,21),_t("pebbotter",19),_t("dartnymph",18)]
		3: team = [_t(fin,44),_t("shadepanther",42),_t("ashwing",42),_t("mooncoyote",41)]
		5: team = [_t(fin,60),_t("tempestalpha",59),_t("sageheeler",59),_t("ironcharger",59),_t("grovehart",58)]
		_: team = [_t(base,5)]
	var pre: Array = []
	var win: Array = []
	match n:
		1:
			pre = ["Sadie Larkin got the same morning appointment as you, and she has been waiting on the porch boards to say so.","Race you, then. Right here. Starter against starter, all enthusiasm."]
			win = ["Best thing that ever happened, whichever way it went. You heard her say it."]
		2:
			pre = ["The river landing bridge. Sadie's starter has reached its middle stage, or she says it has.","She keeps a field book now, in imitation of Sage. It is better organised than yours. She will tell you so."]
			win = ["Sadie writes the result in the field book, in handwriting like print."]
		3:
			pre = ["Vesper Flats. Sadie got here first and helped Alba for a week without being asked.","She is angry. Not at you. At the railroad, the territory, everyone who let this town empty.","For once she is not having fun. This is the hardest she has ever fought you."]
			win = ["Sadie looks at the empty street a long while. Somebody should have said something years ago, she says."]
		5:
			pre = ["The High Noon Grounds gate. Sadie at full strength, both starters in their final stage, the whole road behind you both.","Whoever wins, she walks you up to the high ring. Somebody from the valley should."]
			win = ["He is just a man, she says, of Eli Ward, and that is the worst part.","Then she walks you up anyway, because Ward was never waiting for the strongest. He was waiting for the one who kept coming."]
		_: pre = ["Sadie Larkin, ready as ever."]
	return _finish({"id":"sadie%d" % n,"name":"Sadie Larkin","title":"your oldest friend","class":"rival","badge":"",
		"team":team,"question":"","pre":pre,"win":win,
		"lose":["Sadie does not gloat. Much. The road is better argued with, and she means to keep arguing."]})
