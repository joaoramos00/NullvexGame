# tests/bot/paths/stage_06.gd — segmentos do caminho da fase 06 (Umbraex, sombra).
# Fase plana: tudo no piso y800 (em pé = 718). Geometria medida com
# `res://tests/bot/stage_geom.tscn -- --geom=06`, não deduzida do _build_zoneN.
#
# SEM o marcador "rides": as plataformas que PISCAM (phase_platform.gd) ficam sólidas
# no bot de propósito — elas são perigo de timing, não mecânica de montar, e com elas
# sólidas os vãos (116-172px) ficam todos dentro do pulo simples (196px). Os portais de
# sombra não têm guard nenhum: funcionam no bot e são a única travessia dos vãos de
# 460px da Z3.
#
# As duas saliências de prêmio (Z2_ArmorLedge 6720-6880 e Z3_ExtraLedge 8910-9070, ambas
# em y702..734) ficam 14px DENTRO da altura da cabeça de quem anda no piso (720), então
# não dá pra passar por baixo: o caminho sobe nelas e desce do outro lado. Diferente da
# laje da fase 05, aqui isso é obstáculo e não armadilha — nada empurra o player pra
# dentro dela, e pular em cima resolve (do piso o pé sobe até 682, 20px acima do topo).
extends RefCounted

func path() -> Array:
	return [
		{"t": "zone", "n": 1},
		{"t": "screenshot", "label": "00_spawn"},
		# Z1 — duas piscantes sobre o vão 1400-2100.
		{"t": "walk_to", "x": 1340.0, "land": true, "no_hop": true},
		{"t": "jump_to", "x": 1600.0, "jump_x": 1380.0, "patience": 15.0},   # Z1_Phase1 [1536,1664]
		{"t": "jump_to", "x": 1900.0, "jump_x": 1644.0, "patience": 15.0},   # Z1_Phase2 [1836,1964]
		{"t": "jump_to", "x": 2200.0, "jump_x": 1944.0, "patience": 15.0},   # piso 2100+
		{"t": "screenshot", "label": "01_z1_piscantes"},
		{"t": "walk_to", "x": 3900.0, "patience": 25.0},                     # corredor do CP1
		{"t": "zone", "n": 2},
		# Z2 — quatro piscantes em sequência (vãos de 136/152/152/152/116px).
		{"t": "walk_to", "x": 4440.0, "land": true, "no_hop": true},
		{"t": "jump_to", "x": 4700.0, "jump_x": 4480.0, "patience": 15.0},   # Z2_Phase1 [4636,4764]
		{"t": "jump_to", "x": 4980.0, "jump_x": 4744.0, "patience": 15.0},   # Z2_Phase2 [4916,5044]
		{"t": "jump_to", "x": 5260.0, "jump_x": 5024.0, "patience": 15.0},   # Z2_Phase3 [5196,5324]
		{"t": "jump_to", "x": 5540.0, "jump_x": 5304.0, "patience": 15.0},   # Z2_Phase4 [5476,5604]
		{"t": "jump_to", "x": 5800.0, "jump_x": 5584.0, "patience": 15.0},   # piso 5720+
		{"t": "screenshot", "label": "02_z2_piscantes"},
		# Saliência do 1UP: sobe nela e desce do outro lado.
		{"t": "walk_to", "x": 6660.0, "land": true, "no_hop": true},
		{"t": "jump_to", "x": 6800.0, "jump_x": 6660.0, "patience": 15.0},   # topo da Z2_ArmorLedge (702)
		{"t": "screenshot", "label": "03_z2_saliencia"},
		{"t": "walk_to", "x": 6960.0, "land": true, "patience": 15.0},       # desce pelo lado direito
		{"t": "walk_to", "x": 7900.0, "patience": 20.0},
		{"t": "zone", "n": 3},
		# Z3 — portais. O alvo do walk fica DEPOIS da área de saída do portal: parando
		# dentro dela o bot andaria de volta pro alvo, sairia e entraria de novo na área,
		# e o teleporte voltaria (o cooldown de 0.3s só evita o rebote imediato).
		{"t": "walk_to", "x": 8900.0, "land": true, "patience": 25.0},       # PortalA_In 8228 → sai em 8800
		{"t": "screenshot", "label": "04_z3_portalA"},
		{"t": "walk_to", "x": 8850.0, "land": true, "no_hop": true},
		{"t": "jump_to", "x": 8990.0, "jump_x": 8850.0, "patience": 15.0},   # topo da Z3_ExtraLedge
		{"t": "walk_to", "x": 9100.0, "land": true, "patience": 15.0},
		{"t": "walk_to", "x": 9800.0, "land": true, "patience": 25.0},       # PortalB_In 9128 → sai em 9700
		{"t": "screenshot", "label": "05_z3_portalB"},
		{"t": "walk_to", "x": 10300.0, "patience": 20.0},
		{"t": "zone", "n": 4},
		{"t": "walk_to", "x": 12600.0, "patience": 30.0},                    # CP2 → Z4 → porta da arena
		{"t": "zone", "n": 5},
		{"t": "walk_to", "x": 13000.0, "patience": 20.0},
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "06_boss"},
	]
