# tests/bot/paths/stage_09.gd — caminho do gauntlet (fase 09): 8 salas de boss de
# 1408px separadas por corredores de 896px (passo 2304, primeira sala em x640).
# Piso contínuo em y800 (em pé = 718) do início ao fim, sem vão nenhum.
extends RefCounted

func path() -> Array:
	var segs: Array = [
		{"t": "zone", "n": 1},
		{"t": "screenshot", "label": "00_spawn"},
	]
	# Uma caminhada por sala+corredor. 2304px a 200 px/s = ~12s, daí a paciência alta.
	for i in 8:
		var room_left: float = 640.0 + float(i) * 2304.0
		segs.append({"t": "walk_to", "x": room_left + 1200.0, "patience": 30.0})
		segs.append({"t": "screenshot", "label": "%02d_sala_%d" % [i + 1, i + 1]})
		if i < 7:
			segs.append({"t": "walk_to", "x": room_left + 2200.0, "patience": 30.0})
	segs.append({"t": "wait", "seconds": 1.5})
	segs.append({"t": "screenshot", "label": "09_fim"})
	return segs
