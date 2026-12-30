extends Node

# Captura o painel imgdebug numa aba/modo, para conferir a arte (os testes do
# painel sao estruturais: passam com o tile recortado errado).
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.lstrip("-").split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	await get_tree().process_frame
	var panel: Node = load("res://ui/img_debug.tscn").instantiate()
	get_tree().root.add_child(panel)
	for i in 30:
		await get_tree().process_frame
	# clica no botao cujo texto foi pedido
	# sequencia: --btn=TILES|Plataformas — cada clique revela a proxima camada
	for want: String in String(args.get("btn", "")).split("|", false):
		var hit := false
		for b in _buttons(panel):
			if (b as Button).text == want:
				(b as Button).emit_signal("pressed")
				hit = true
				break
		if not hit:
			push_error("botao nao encontrado: %s" % want)
			get_tree().quit(2)
			return
		for i in 12:
			await get_tree().process_frame
	for i in 20:
		await get_tree().process_frame
	# Acha a view pela propriedade que so ela tem, e configura direto: clicar nos
	# botoes nao serve porque "Tileset" e "Tileset B" tem os MESMOS rotulos, e a
	# busca por texto sempre acha o primeiro (o A).
	var view: Node = _find_plat_view(panel)
	if view == null:
		push_error("nao achei a _PlatformView")
		get_tree().quit(2)
		return
	if args.has("texA"):
		view.set("tile_tex", load(String(args["texA"])) as Texture2D)
	if args.has("texB"):
		view.set("tile_tex2", load(String(args["texB"])) as Texture2D)
	view.set("show_links", args.get("links", "1") == "1")
	view.set("show_guides", args.get("guides", "1") == "1")
	view.call("set_dims", int(args.get("rows", "4")), int(args.get("cols", "6")))
	for i in 10:
		await get_tree().process_frame
	var out: String = args.get("out", "/tmp/ui.png")
	get_viewport().get_texture().get_image().save_png(out)
	print("UI_SAVED=%s" % out)
	get_tree().quit(0)

## A _PlatformView e a unica que expoe `show_links`.
func _find_plat_view(n: Node) -> Node:
	for prop in n.get_property_list():
		if String(prop.get("name", "")) == "show_links":
			return n
	for c in n.get_children():
		var r := _find_plat_view(c)
		if r != null:
			return r
	return null

func _buttons(n: Node) -> Array:
	var out: Array = []
	if n is Button:
		out.append(n)
	for c in n.get_children():
		out.append_array(_buttons(c))
	return out
