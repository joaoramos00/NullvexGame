extends Node

# Harness de captura: carrega uma fase, põe a Nyxal num ponto e salva um PNG.
#   godot4 --path . res://tests/shot.tscn -- --shot=01 --at=600,200 --out=/tmp/a.png
# Sem --at, usa o spawn da fase. --zoom ajusta o enquadramento.
# Precisa de display real (não roda sob --headless, que não rasteriza).

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.lstrip("-").split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var sid := int(args.get("shot", "1"))
	var out: String = args.get("out", "/tmp/shot_%02d.png" % sid)
	StageManager.current_stage_id = sid
	GameManager.reset()
	var path := "res://stages/stage_%02d/stage_%02d.tscn" % [sid, sid]
	# Nada de change_scene_to_file: ela libera a cena atual, que é ESTE nó, e o
	# await seguinte cai num get_tree() nulo. Instancia como filha da raiz.
	await get_tree().process_frame
	var stage: Node = load(path).instantiate()
	get_tree().root.add_child(stage)
	for i in 10:
		await get_tree().process_frame
	var player := _find_player(stage)
	if player != null and args.has("at"):
		var p: PackedStringArray = String(args["at"]).split(",")
		player.global_position = Vector2(float(p[0]), float(p[1]))
		player.velocity = Vector2.ZERO
	# deixa assentar no chão e a animação estabilizar
	for i in 90:
		await get_tree().process_frame
	if player != null:
		print("SHOT_PLAYER=%d,%d  on_floor=%s" % [
			int(player.global_position.x), int(player.global_position.y),
			str(player.is_on_floor())])
	# Câmera própria: a da fase fica sob controle do corredor (camera_lock,
	# cam_zoom), então enquadrar pela posição do player não diz onde a tela
	# realmente está. Com --cam o enquadramento é meu e é determinístico.
	if args.has("cam"):
		var cp: PackedStringArray = String(args["cam"]).split(",")
		var cam := Camera2D.new()
		cam.position = Vector2(float(cp[0]), float(cp[1]))
		cam.zoom = Vector2.ONE * float(args.get("zoom", "1.0"))
		get_tree().root.add_child(cam)
		cam.make_current()
		for i in 4:
			await get_tree().process_frame
	if args.get("nolinks", "0") == "1":
		if not stage.has_method("set_terrain_links_enabled"):
			push_error("--nolinks pedido mas a fase nao expoe o toggle")
			get_tree().quit(2)
			return
		stage.set_terrain_links_enabled(false)
		for i in 6:
			await get_tree().process_frame
	if stage.has_method("terrain_link_report"):
		var rep: Dictionary = stage.terrain_link_report()
		print("SHOT_LINKS juntas=%d variantes_desenhadas=%d ligado=%s" % [
			int(rep["cells_with_link"]), int(rep["hits"]),
			str(stage.terrain_links_enabled())])
	var img := get_viewport().get_texture().get_image()
	img.save_png(out)
	print("SHOT_SAVED=%s %dx%d" % [out, img.get_width(), img.get_height()])
	get_tree().quit(0)

func _find_player(n: Node) -> CharacterBase:
	if n == null:
		return null
	for c in n.get_children():
		if c is CharacterBase:
			return c
		var r := _find_player(c)
		if r != null:
			return r
	return null
