extends Node

# Varredura em pontos FIXOS, lidos de um CSV "stage,x,y". Serve para capturar a
# mesma lista em duas versões do projeto e comparar — sem isso cada versão
# escolheria pontos próprios e a comparação não significaria nada.

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.lstrip("-").split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var out_dir: String = args.get("out", "/tmp/sweep")
	var csv: String = args.get("pts", "")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var by: Dictionary = {}
	for line in FileAccess.get_file_as_string(csv).split("\n"):
		var p := line.strip_edges().split(",")
		if p.size() != 3:
			continue
		var sid := int(p[0])
		if not by.has(sid):
			by[sid] = []
		by[sid].append(Vector2(float(p[1]), float(p[2])))
	await get_tree().process_frame
	var sids: Array = by.keys()
	sids.sort()
	for sid: int in sids:
		var path := "res://stages/stage_%02d/stage_%02d.tscn" % [sid, sid]
		if not ResourceLoader.exists(path):
			continue
		StageManager.current_stage_id = sid
		GameManager.reset()
		var stage: Node = load(path).instantiate()
		get_tree().root.add_child(stage)
		for i in 12:
			await get_tree().process_frame
		var cam := Camera2D.new()
		cam.zoom = Vector2.ONE
		get_tree().root.add_child(cam)
		cam.make_current()
		for pt: Vector2 in by[sid]:
			cam.position = pt
			for i in 4:
				await get_tree().process_frame
			var f := "%s/s%02d_%d.png" % [out_dir, sid, int(pt.x)]
			get_viewport().get_texture().get_image().save_png(f)
			print("FIX_SHOT %02d x=%d" % [sid, int(pt.x)])
		cam.queue_free()
		stage.queue_free()
		await get_tree().process_frame
	print("FIX_DONE")
	get_tree().quit(0)
