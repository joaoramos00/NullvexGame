extends "res://tests/_final_stage_check.gd"

func _ready() -> void:
	var scene := load_stage(9)
	await get_tree().process_frame
	common(scene, 7, ["Ignarath","Cryovex","Voltrix","Gravitus","Galerix","Umbraex","Luxar","Terragor"])
	await player_lands()
	finish()
