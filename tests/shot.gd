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
