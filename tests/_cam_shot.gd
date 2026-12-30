extends Node

# Captura uma fase numa posicao de camera, SEM player e com a entrada
# desligada (os `_unhandled_input` das fases quebram com movimento de mouse).
#   godot4 --path . res://tests/_cam_shot.tscn -- --sid=08 --at=2336,760 --out=/tmp/a.png
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.lstrip("-").split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var sid := int(args.get("sid", "8"))
	StageManager.current_stage_id = sid
	GameManager.reset()
	await get_tree().process_frame
	var stage: Node = load("res://stages/stage_%02d/stage_%02d.tscn" % [sid, sid]).instantiate()
	get_tree().root.add_child(stage)
	for i in 14:
		await get_tree().process_frame
	stage.set_process_unhandled_input(false)
	stage.set_process_input(false)
	for n in _all(stage):
		if n is Node:
			(n as Node).set_process_input(false)
			(n as Node).set_process_unhandled_input(false)
	var cam := Camera2D.new()
	var p: PackedStringArray = String(args.get("at", "0,0")).split(",")
	cam.position = Vector2(float(p[0]), float(p[1]))
	cam.zoom = Vector2.ONE * float(args.get("zoom", "1.0"))
	get_tree().root.add_child(cam)
	cam.make_current()
	# --box=x,y,w,h desenha o contorno de uma caixa de colisao por cima, que e a
	# unica forma de ver "ate onde vai a arte" contra "ate onde vai a colisao".
	if args.has("box"):
		var b: PackedStringArray = String(args["box"]).split(",")
		var ov := _Box.new()
		ov.rect = Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))
		ov.z_index = 400
		get_tree().root.add_child(ov)
	for i in 6:
		await get_tree().process_frame
	var out: String = args.get("out", "/tmp/cam.png")
	get_viewport().get_texture().get_image().save_png(out)
	print("CAM_SAVED=%s" % out)
	get_tree().quit(0)

class _Box extends Node2D:
	var rect := Rect2()
	func _draw() -> void:
		draw_rect(rect, Color(0.0, 1.0, 0.4, 1.0), false, 2.0)

func _all(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out
