extends Node

# Varredura visual: percorre as 12 fases num único processo e salva um PNG por
# ponto de interesse. Pontos = as juntas entre terrenos (onde o encaixe tem de
# aparecer) + amostras uniformes ao longo da fase (para ver piso, parede, teto
# e plataforma no caso comum). Precisa de display real.
#
#   godot4 --path . --resolution 1920x1080 res://tests/_sweep.tscn -- --out=DIR
#
# Imprime SWEEP_SHOT por captura, com a fase e o x, para o relatório cruzar
# imagem com posição.

const SAMPLES := 3     # amostras uniformes por fase, além das juntas
const MAX_JOINTS := 3  # no máximo 3 juntas por fase (as 09 tem 21)

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.lstrip("-").split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var out_dir: String = args.get("out", "/tmp/sweep")
	DirAccess.make_dir_recursive_absolute(out_dir)
	await get_tree().process_frame
	for sid in range(0, 12):
		var path := "res://stages/stage_%02d/stage_%02d.tscn" % [sid, sid]
		if not ResourceLoader.exists(path):
			continue
		StageManager.current_stage_id = sid
		GameManager.reset()
		var stage: Node = load(path).instantiate()
		get_tree().root.add_child(stage)
		for i in 12:
			await get_tree().process_frame
		var pts := _points(stage)
		var cam := Camera2D.new()
		cam.zoom = Vector2.ONE
		get_tree().root.add_child(cam)
		cam.make_current()
		for p: Dictionary in pts:
			cam.position = Vector2(p["x"], p["y"])
			for i in 4:
				await get_tree().process_frame
			var f := "%s/s%02d_%s_%d.png" % [out_dir, sid, p["tag"], int(p["x"])]
			get_viewport().get_texture().get_image().save_png(f)
			print("SWEEP_SHOT %02d %s x=%d y=%d -> %s" % [
				sid, p["tag"], int(p["x"]), int(p["y"]), f.get_file()])
		cam.queue_free()
		stage.queue_free()
		await get_tree().process_frame
	print("SWEEP_DONE")
	get_tree().quit(0)

## Pontos de interesse: juntas primeiro, depois amostras pela extensão do terreno.
func _points(stage: Node) -> Array:
	var pts: Array = []
	if stage.has_method("terrain_link_report"):
		var rep: Dictionary = stage.terrain_link_report()
		var sides: Dictionary = rep["sides"]
		var xs: Array = []
		for k: Vector2i in sides.keys():
			if not xs.has(k.x):
				xs.append(k.x)
		xs.sort()
		var step := maxi(1, xs.size() / MAX_JOINTS)
		var taken := 0
		for i in range(0, xs.size(), step):
			if taken >= MAX_JOINTS:
				break
			pts.append({"x": float(xs[i]) + 32.0, "y": 760.0, "tag": "junta"})
			taken += 1
	var lo := INF
	var hi := -INF
	var ylo := INF
	for child in stage.get_children():
		if not child is StaticBody2D:
			continue
		for sc in child.get_children():
			if sc is CollisionShape2D and sc.shape is RectangleShape2D:
				var sz: Vector2 = (sc.shape as RectangleShape2D).size
				var c: Vector2 = (child as Node2D).position + (sc as Node2D).position
				lo = minf(lo, c.x - sz.x * 0.5)
				hi = maxf(hi, c.x + sz.x * 0.5)
				ylo = minf(ylo, c.y)
	if lo == INF:
		return pts
	for i in SAMPLES:
		var t := (float(i) + 0.5) / float(SAMPLES)
		pts.append({"x": lo + (hi - lo) * t, "y": 760.0, "tag": "amostra"})
	return pts
