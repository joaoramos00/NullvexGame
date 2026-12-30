extends Node

# Relatório de contatos entre terrenos, fase a fase.
func _ready() -> void:
	await get_tree().process_frame
	for sid in [0,1,2,3,4,5,6,7,8,9,10,11]:
		var path := "res://stages/stage_%02d/stage_%02d.tscn" % [sid, sid]
		if not ResourceLoader.exists(path):
			print("stage %02d: (sem cena)" % sid)
			continue
		StageManager.current_stage_id = sid
		GameManager.reset()
		var stage: Node = load(path).instantiate()
		get_tree().root.add_child(stage)
		await get_tree().process_frame
		await get_tree().process_frame
		if stage.has_method("terrain_link_report"):
			var r: Dictionary = stage.terrain_link_report()
			print("stage %02d: pecas=%d  juntas=%d  conflitos=%d  faltando=%d" % [
				sid, int(r["pieces"]), int(r["cells_with_link"]),
				r["conflicts"].size(), r["missing_variants"].size()])
			if sid in [9, 10]:
				var sides: Dictionary = r["sides"]
				var ks: Array = sides.keys()
				ks.sort_custom(func(x, y): return x.x < y.x)
				for k: Vector2i in ks:
					print("          junta %s em (%d, %d)" % [
						String(",").join((sides[k] as Dictionary).keys()), k.x, k.y])
		else:
			print("stage %02d: (sem relatorio)" % sid)
		stage.queue_free()
		await get_tree().process_frame
	get_tree().quit(0)
