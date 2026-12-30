extends Node

# Dumpa pontos de captura por fase, a partir das PECAS de terreno: um ponto no
# centro de pecas espalhadas ao longo da fase. Pontos escolhidos no ar dariam
# ceu vazio nos dois lados e a comparacao nao diria nada.
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.lstrip("-").split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var n_per := int(args.get("n", "6"))
	var lines: PackedStringArray = []
	await get_tree().process_frame
	for sid in range(int(args.get("from", "4")), int(args.get("to", "11")) + 1):
		var path := "res://stages/stage_%02d/stage_%02d.tscn" % [sid, sid]
		if not ResourceLoader.exists(path):
			continue
		StageManager.current_stage_id = sid
		GameManager.reset()
		var stage: Node = load(path).instantiate()
		get_tree().root.add_child(stage)
		for i in 12:
			await get_tree().process_frame
		var rects: Array = []
		_collect(stage, rects)
		rects.sort_custom(func(a, b): return a.position.x < b.position.x)
		if rects.is_empty():
			stage.queue_free()
			continue
		var step: int = maxi(1, rects.size() / n_per)
		var i := 0
		var taken := 0
		while i < rects.size() and taken < n_per:
			var r: Rect2 = rects[i]
			var c := r.get_center()
			lines.append("%d,%d,%d" % [sid, int(c.x), int(c.y) - 200])
			taken += 1
			i += step
		print("PTS %02d pecas=%d pontos=%d" % [sid, rects.size(), taken])
		stage.queue_free()
		await get_tree().process_frame
	var f := FileAccess.open(String(args.get("out", "/tmp/pts.csv")), FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	print("PTS_DONE total=%d" % lines.size())
	get_tree().quit(0)

func _collect(n: Node, out: Array) -> void:
	if n is StaticBody2D:
		for c in n.get_children():
			if c is CollisionShape2D and (c as CollisionShape2D).shape is RectangleShape2D:
				var sh := (c as CollisionShape2D).shape as RectangleShape2D
				var p: Vector2 = (n as Node2D).global_position + (c as Node2D).position
				if sh.size.x >= 128.0 and sh.size.y >= 64.0:
					out.append(Rect2(p - sh.size * 0.5, sh.size))
	for c in n.get_children():
		_collect(c, out)
