# tests/bot/paths/stage_07.gd — segmentos do caminho da fase 07 (Luxar, luz).
# Piso CONTÍNUO de ponta a ponta (medido com `stage_geom.tscn -- --geom=07`): não há um
# vão sequer. O que a fase tem é perigo e gate, e tudo isso fica inerte no bot —
# feixes de luz (light_beam), zona de visão reduzida (vision_limit_zone), interruptores
# (light_switch) — e o Z3_Gate [9668,9732] nasce ABERTO nesse modo (o stage_07_scene só
# ativa a colisão dele fora do bot). Então o caminho é andar, subindo nas duas
# saliências de prêmio que cruzam a passagem.
#
# As saliências (Z2_ArmorLedge 5020-5180 e Z3_ExtraLedge 9820-9980, ambas em y702..734)
# ficam 14px dentro da altura da cabeça de quem anda no piso (720) — não dá pra passar
# por baixo. Do piso o pé sobe até 682, 20px acima do topo delas, então pular em cima e
# descer do outro lado resolve. Mesmo caso da fase 06.
extends RefCounted

func path() -> Array:
	return [
		{"t": "zone", "n": 1},
		{"t": "screenshot", "label": "00_spawn"},
		{"t": "walk_to", "x": 1600.0, "patience": 20.0},                     # passa sob o Z1_Beam1
		{"t": "walk_to", "x": 2900.0, "patience": 25.0},                     # e sob o Z1_Beam2
		{"t": "screenshot", "label": "01_z1_feixes"},
		{"t": "walk_to", "x": 3900.0, "patience": 25.0},                     # corredor do CP1
		{"t": "zone", "n": 2},
		{"t": "walk_to", "x": 4960.0, "land": true, "no_hop": true},
		{"t": "jump_to", "x": 5100.0, "jump_x": 4960.0, "patience": 15.0},   # topo da Z2_ArmorLedge (702)
		{"t": "screenshot", "label": "02_z2_armadura"},
		{"t": "walk_to", "x": 5260.0, "land": true, "patience": 15.0},       # desce pelo lado direito
		{"t": "walk_to", "x": 7900.0, "patience": 30.0},
		{"t": "zone", "n": 3},
		{"t": "walk_to", "x": 9600.0, "patience": 30.0},                     # zona escura + interruptor
		{"t": "screenshot", "label": "03_z3_escuro"},
		{"t": "walk_to", "x": 9760.0, "land": true, "no_hop": true},         # passa pelo Z3_Gate aberto
		{"t": "jump_to", "x": 9900.0, "jump_x": 9760.0, "patience": 15.0},   # topo da Z3_ExtraLedge
		{"t": "walk_to", "x": 10060.0, "land": true, "patience": 15.0},
		{"t": "screenshot", "label": "04_z3_fim"},
		{"t": "walk_to", "x": 10300.0, "patience": 20.0},
		{"t": "zone", "n": 4},
		{"t": "walk_to", "x": 12600.0, "patience": 30.0},                    # CP2 → Z4 → porta da arena
		{"t": "zone", "n": 5},
		{"t": "walk_to", "x": 13000.0, "patience": 20.0},
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "05_boss"},
	]
