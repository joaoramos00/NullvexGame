extends "res://tests/_final_stage_check.gd"

func _ready() -> void:
	var scene := load_stage(10)
	await get_tree().process_frame
	common(scene, 2, ["Nullvex"])
	await player_lands()
	finish()
