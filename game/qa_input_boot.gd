extends Node
# QA (fix pass, gate A): INPUT-ONLY playthrough bootstrap.
# Writes a save file with a strong test party (the gate explicitly
# allows stats injected via a save file written beforehand), attaches
# the driver to the root so it survives scene changes, and loads the
# real title screen. The driver then plays the whole game using only
# synthetic input: InputEventAction presses and held movement actions.
# It never assigns GS.area, never calls start_* functions, and never
# warps: every step is walked, every fight is fought through the UI.
# Run: godot --headless --path . res://game/qa_input.tscn
# Log: res://qa/input_playthrough_log.txt

func _ready() -> void:
	Engine.time_scale = 3.0
	GS.delete_save()
	# Top base-stat non-legendary species + a Mooncoyote (the Coyote
	# leg needs one in the party), all level 70, moves from learnsets.
	var scored: Array = []
	for sp in GameData.SPECIES:
		if sp in ["ancientsaguaro", "livingmountain", "dawnphoenix", "undergroundriver", "eclipsecoyote"]:
			continue
		var d: Dictionary = GameData.SPECIES[sp]
		var bst := int(d["hp"]) + int(d["atk"]) + int(d["def"]) + int(d["spd"])
		scored.append([bst, sp])
	scored.sort()
	scored.reverse()
	GS.party.clear(); GS.box.clear(); GS.badges.clear(); GS.flags.clear()
	var picked: Array = []
	for row in scored:
		if picked.size() >= 4: break
		picked.append(String(row[1]))
	picked.append("mooncoyote")
	for sp in picked:
		GS.party.append(GS.new_member(sp, 70))
	GS.money = 9999
	GS.orbs = 10
	GS.starter_choice = ""
	GS.area = "home_valley"
	GS.player_pos = Vector2(984, 1968)
	GS.player_facing = "down"
	GS.time_min = 600
	GS.day = 0
	GS.save_game()
	var driver = load("res://game/qa_input_driver.gd").new()
	driver.name = "QaInputDriver"
	get_tree().root.add_child.call_deferred(driver)
	get_tree().change_scene_to_file.call_deferred("res://game/title.tscn")
