extends Node

# Diagnostico headless da cobertura de segredo: existe? esta visivel? que
# retangulos desenha, contra o interior que `SecretChamber.geometry()` declara?
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.lstrip("-").split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var sid := int(args.get("sid", "5"))
	StageManager.current_stage_id = sid
	GameManager.reset()
	await get_tree().process_frame
	var stage: Node = load("res://stages/stage_%02d/stage_%02d.tscn" % [sid, sid]).instantiate()
	get_tree().root.add_child(stage)
	for i in 14:
		await get_tree().process_frame
	var secrets: Array = stage.get("SECRETS") if stage.get("SECRETS") != null else []
	for e in secrets:
		var g: Dictionary = SecretChamber.geometry(e)
		print("SEC %02d %-18s kind=%s" % [sid, String(e.get("name", "?")), String(e.get("kind", "?"))])
		for k in g.keys():
			var v = g[k]
			if v is Rect2:
				print("    geo.%-14s %s" % [k, str(v)])
	var found := 0
	for n in _all(stage):
		if n is Node2D and String(n.name).to_lower().contains("cover"):
			found += 1
			var nd := n as Node2D
			var rs: Array = nd.get("rects") if nd.get("rects") != null else []
			print("COVER %-26s visible=%s z=%d tex=%s rects=%d"
				% [String(nd.name), str(nd.visible), nd.z_index,
				   "null" if nd.get("tex") == null else "ok", rs.size()])
			for r in rs:
				print("    rect %s" % str(r))
	print("COVER_TOTAL=%d" % found)
	get_tree().quit(0)

func _all(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out
