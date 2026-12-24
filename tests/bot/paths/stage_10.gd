# tests/bot/paths/stage_10.gd — caminho da fase 10 (Nullvex, forma humanoide).
# Geometria medida com `stage_geom.tscn -- --geom=10`. Piso em y800 (em pé = 718) com
# degraus de 64px e plataformas penduradas 128px acima do piso.
extends RefCounted

func path() -> Array:
	return [
		{"t": "zone", "n": 1},
		{"t": "screenshot", "label": "00_spawn"},
		{"t": "walk_to", "x": 1300.0, "land": true, "no_hop": true},        # beirada do piso (1344)
		{"t": "jump_to", "x": 1500.0, "jump_x": 1320.0, "patience": 15.0},  # degrau de 64px → piso topo 736
		{"t": "walk_to", "x": 2400.0, "land": true, "patience": 20.0},      # desce o degrau
		{"t": "screenshot", "label": "01_z1"},
		{"t": "walk_to", "x": 3900.0, "patience": 25.0},                    # corredor do CP1
		{"t": "zone", "n": 2},                                              # ?zone=2 = x4224
		{"t": "walk_to", "x": 5340.0, "land": true, "no_hop": true},        # beirada do vão (5376)
		{"t": "screenshot", "label": "02_z2_vao"},
		# Cada abismo de 128px se cruza em dois saltos, pisando na laje que fica sobre ele
		# (topo 704, 96px acima do piso): piso → laje → piso do outro lado. Pular o vão
		# direto não dá — o pulo sobe 118px e bate na face de baixo da laje.
		{"t": "jump_to", "x": 5440.0, "jump_x": 5350.0, "patience": 15.0},  # → Z2_Plat1
		{"t": "jump_to", "x": 5620.0, "jump_x": 5470.0, "patience": 15.0},  # → piso 5504+
		{"t": "screenshot", "label": "03_z2_pos_vao"},
		{"t": "walk_to", "x": 6360.0, "land": true, "no_hop": true},        # beirada do 2º vão (6400)
		{"t": "jump_to", "x": 6464.0, "jump_x": 6374.0, "patience": 15.0},  # → Z2_Plat2
		{"t": "jump_to", "x": 6640.0, "jump_x": 6494.0, "patience": 15.0},  # → piso 6528+
		{"t": "walk_to", "x": 8100.0, "patience": 25.0},
		{"t": "screenshot", "label": "04_z2_fim"},
		{"t": "zone", "n": 3},                                              # ?zone=3 = x9216
		{"t": "walk_to", "x": 9500.0, "patience": 30.0},                    # corredor do CP2
		{"t": "walk_to", "x": 10000.0, "patience": 20.0},                   # arena
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "05_boss"},
	]
