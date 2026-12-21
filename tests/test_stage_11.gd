extends "res://tests/_final_stage_check.gd"

func _ready() -> void:
	var scene := load_stage(11)
	await get_tree().process_frame
	common(scene, 1, ["NullvexTrue"])
	await player_lands()
	finish()
