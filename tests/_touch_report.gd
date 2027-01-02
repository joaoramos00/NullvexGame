extends Node

# Dois terrenos DIFERENTES chegam a se tocar nas fases? Checagem no nível dos
# retângulos de colisão, sem grade e sem filtro de alinhamento — a pergunta é
# só "encostam?".
const EPS := 1.0

func _ready() -> void:
	await get_tree().process_frame
	for sid in range(0, 12):
		var path := "res://stages/stage_%02d/stage_%02d.tscn" % [sid, sid]
		if not ResourceLoader.exists(path):
			continue
		StageManager.current_stage_id = sid
		GameManager.reset()
		var stage: Node = load(path).instantiate()
		get_tree().root.add_child(stage)
		await get_tree().process_frame
		await get_tree().process_frame
		var pieces: Array = []
		for child in stage.get_children():
			if not child is StaticBody2D or child.has_meta("skip_base_draw"):
				continue
			for sc in child.get_children():
				if sc is CollisionShape2D and sc.shape is RectangleShape2D:
					var sz: Vector2 = (sc.shape as RectangleShape2D).size
					var ct: Vector2 = (child as Node2D).position + (sc as Node2D).position
					var tex: Texture2D = null
					if stage.has_method("_terrain_tex_of"):
						tex = stage._terrain_tex_of(child, ct)
					if tex != null:
						pieces.append([Rect2(ct - sz * 0.5, sz), tex.resource_path, String(child.name)])
		var touches: Array = []
		for i in pieces.size():
			for j in range(i + 1, pieces.size()):
				if pieces[i][1] == pieces[j][1]:
					continue
				var a: Rect2 = pieces[i][0]
				var b: Rect2 = pieces[j][0]
				var h_touch := absf(a.end.x - b.position.x) < EPS or absf(b.end.x - a.position.x) < EPS
				var v_touch := absf(a.end.y - b.position.y) < EPS or absf(b.end.y - a.position.y) < EPS
				var y_overlap: float = minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y)
				var x_overlap: float = minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x)
				if (h_touch and y_overlap > EPS) or (v_touch and x_overlap > EPS):
					touches.append("%s|%s %s<->%s" % [
						String(pieces[i][1]).get_file(), String(pieces[j][1]).get_file(),
						pieces[i][2], pieces[j][2]])
		print("stage %02d: pecas=%d  contatos_entre_materiais=%d" % [sid, pieces.size(), touches.size()])
		for t in touches.slice(0, 6):
			print("          %s" % t)
		stage.queue_free()
		await get_tree().process_frame
	get_tree().quit(0)
