# tests/bot/stage_geom.gd — despeja a geometria real de uma fase (retângulos de colisão
# ordenados por x), que é como se calibra um caminho de bot sem adivinhar.
#
#   godot4 --headless --path . res://tests/bot/stage_geom.tscn -- --geom=05 --x=2900,5200
#
# --geom=NN   fase a carregar (default 01). Não é "--stage=": esse o DebugBoot também lê e
# carregaria a fase por conta própria.. --x=A,B  janela em x (default: tudo).
# Imprime uma linha por CollisionShape2D retangular de StaticBody2D/AnimatableBody2D/
# Area2D: "x a..b  y c..d  SOLID|AREA  <nome>". Serve pra responder as perguntas que
# matam caminho de bot: tem piso aqui? a parede tapa a porta? qual o vão real entre
# duas plataformas (ponta a ponta, não de centro a centro)? a laje passa na altura da
# cabeça? Achou na fase 05 um shaft sem piso e uma saliência dentro do corredor de pulo.
extends Node

func _ready() -> void:
	var stage := "01"
	var x0 := -INF
	var x1 := INF
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--geom="):
			stage = a.substr(7).pad_zeros(2)
		elif a.begins_with("--x="):
			var parts := a.substr(4).split(",")
			if parts.size() == 2:
				x0 = float(parts[0])
				x1 = float(parts[1])
	var scn := "res://stages/stage_%s/stage_%s.tscn" % [stage, stage]
	if not ResourceLoader.exists(scn):
		print("sem cena: ", scn)
		get_tree().quit()
		return
	var st: Node = (load(scn) as PackedScene).instantiate()
	add_child(st)
	await get_tree().process_frame
	await get_tree().process_frame
	var rows: Array = []
	_walk(st, rows, x0, x1)
	rows.sort_custom(func(a, b): return a[0] < b[0])
	print("=== geometria stage_%s (x %s..%s): %d formas" % [stage, str(x0), str(x1), rows.size()])
	for r in rows:
		print(r[1])
	get_tree().quit()

func _walk(n: Node, rows: Array, x0: float, x1: float) -> void:
	for c in n.get_children():
		if c is StaticBody2D or c is AnimatableBody2D or c is Area2D:
			for gc in c.get_children():
				if gc is CollisionShape2D and gc.shape is RectangleShape2D:
					var sz: Vector2 = (gc.shape as RectangleShape2D).size
					var ctr: Vector2 = (c as Node2D).global_position + gc.position
					var a := ctr.x - sz.x * 0.5
					var b := ctr.x + sz.x * 0.5
					if b < x0 or a > x1:
						continue
					rows.append([a, "x %d..%d  y %d..%d  %s %s" % [
						int(a), int(b), int(ctr.y - sz.y * 0.5), int(ctr.y + sz.y * 0.5),
						"AREA " if c is Area2D else "SOLID", c.name]])
		_walk(c, rows, x0, x1)
