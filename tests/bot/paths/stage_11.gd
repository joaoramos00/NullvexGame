# tests/bot/paths/stage_11.gd — caminho da fase 11 (Nullvex, forma verdadeira).
# Fase curta: piso 0-640, abismo de 128px com laje por cima (degrau, topo 704), piso
# 768-1536, corredor do CP1 e a arena 2432-4352 com duas lajes altas (topo 608, 192px
# acima do piso → 128px de passagem livre, passa por baixo andando).
# Geometria medida com `stage_geom.tscn -- --geom=11`.
extends RefCounted

func path() -> Array:
	return [
		{"t": "zone", "n": 1},
		{"t": "screenshot", "label": "00_spawn"},
		{"t": "walk_to", "x": 580.0, "land": true, "no_hop": true},         # beirada do abismo (640)
		{"t": "jump_to", "x": 704.0, "jump_x": 590.0, "patience": 15.0},    # → Z1_Plat (topo 704)
		{"t": "jump_to", "x": 880.0, "jump_x": 734.0, "patience": 15.0},    # → piso 768+
		{"t": "screenshot", "label": "01_z1_abismo"},
		{"t": "walk_to", "x": 1400.0, "patience": 20.0},
		{"t": "zone", "n": 2},                                              # ?zone=2 = saída do CP1
		{"t": "walk_to", "x": 2600.0, "patience": 25.0},                    # corredor → arena
		{"t": "walk_to", "x": 3200.0, "patience": 20.0},                    # sob a Arena_PlatL
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "02_boss"},
	]
