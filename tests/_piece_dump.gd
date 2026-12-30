extends Node

# Dumpa as pecas de terreno de uma fase numa faixa de x, com a altura, quantas
# linhas o desenhista emite e se ha vizinha colada no MESMO topo (o que separa
# "piso numa corrida" de "plataforma solta").
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.lstrip("-").split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var sid := int(args.get("sid", "8"))
	var x0 := float(args.get("x0", "0"))
	var x1 := float(args.get("x1", "99999"))
	StageManager.current_stage_id = sid
	GameManager.reset()
	await get_tree().process_frame
	var stage: Node = load("res://stages/stage_%02d/stage_%02d.tscn" % [sid, sid]).instantiate()
	get_tree().root.add_child(stage)
	for i in 14:
		await get_tree().process_frame
	var pieces: Array = stage.call("_terrain_pieces")
	for p: Dictionary in pieces:
		var r: Rect2 = p["rect"]
		if r.position.x + r.size.x < x0 or r.position.x > x1:
			continue
		var phys := ceili(r.size.y / 64.0)
		var sh: bool = bool(p["shifted"])
		var rows: int = (maxi(phys, int(p["min_rows"])) if (sh and phys >= 2) else phys)
		var nb := false
		for q: Dictionary in pieces:
			var qr: Rect2 = q["rect"]
			if qr == r:
				continue
			if absf(qr.position.y - r.position.y) < 1.0 and (
					absf(qr.position.x + qr.size.x - r.position.x) < 1.0
					or absf(r.position.x + r.size.x - qr.position.x) < 1.0):
				nb = true
				break
		print("P %02d %-22s x=%5d..%5d y=%4d alt=%4d linhas=%d vizinha_mesmo_topo=%s" %
			[sid, String(p["name"]), int(r.position.x), int(r.position.x + r.size.x),
			 int(r.position.y), int(r.size.y), rows, str(nb)])
	print("P_DONE")
	get_tree().quit(0)
