extends Node2D
## QA screenshot harness (Xvfb) — SLIM PASS spot gate (Dec 30, 2026).
## Wild battle: hero emberbull (256 cell) vs slimmed dustbunny
## (192 cell). Fires one damaging move, then screenshots the foe at
## peak rattle (foe_rattle > 0.8) so the frame shows the slimmed
## species at battle size WITH the paper rattle displacement live.
##   godot --path . res://game/qa_slimshot.tscn
## Saves res://qa/slim_battle_rattle.png and res://qa/slim_battle_idle.png

var battle: Node = null
var t := 0.0
var stage := 0
var shot_done := false

func _ready() -> void:
	GS.qa_mode = true
	GS.starter_choice = "embercalf"
	GS.party.clear()
	GS.party.append(GS.new_member("emberbull", 64))
	GS.battle_kind = "wild"
	GS.battle_trainer = {}
	GS.battle_enemy = GS.new_member("dustbunny", 40)
	GS.pending_battle_return = true
	var bscene: PackedScene = load("res://game/battle.tscn")
	battle = bscene.instantiate()
	add_child(battle)

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("SLIMSHOT saved ", path)

func _process(delta: float) -> void:
	if battle == null:
		return
	t += delta
	if stage == 0 and t >= 2.0:
		stage = 1
		await _shot("res://qa/slim_battle_idle.png")
		battle._choose_move("Flame Hoof")
	elif stage == 1 and not shot_done and battle.foe_rattle > 0.8:
		shot_done = true
		stage = 2
		await _shot("res://qa/slim_battle_rattle.png")
		print("SLIMSHOT rattle captured at foe_rattle=", battle.foe_rattle)
		get_tree().quit()
	elif t >= 25.0:
		print("SLIMSHOT TIMEOUT foe_rattle=", battle.foe_rattle)
		get_tree().quit()
