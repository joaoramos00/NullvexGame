# tests/bot/paths/stage_08.gd — segmentos do caminho da fase 08 (Terragor, terra).
# Geometria medida com `stage_geom.tscn -- --geom=08`. Piso contínuo em y800 (em pé =
# 718) fora as três saliências que desmoronam da Z1. O que a fase tem de perigo já sai
# neutralizado no bot: os dois esmagadores ficam estacionados em y300..396 (400px acima
# da cabeça) e a Z3_RubbleWall se apaga sozinha (`queue_free` em _ready — o bot não tem
# input de attack pra quebrar, e ela fica no caminho obrigatório).
#
# As três Z1_Crumble cobrem o vão 1600-2080 (160px cada, topo rente ao piso) e caem
# 0,5s depois do primeiro passo. Andar não serve: a 200 px/s são 0,8s em cada uma, ou
# seja ela cai com o player em cima e embaixo não tem nada. O caminho atravessa de
# DASH (720 px/s → ~0,22s por saliência, bem dentro dos 0,5s).
#
# As saliências de prêmio (Z2_ArmorLedge 6520-6680, Z3_ExtraLedge 8800-9000, em
# y702..734) cruzam a passagem na altura da cabeça, como nas fases 06/07: sobe e desce.
extends RefCounted

func path() -> Array:
	return [
		{"t": "zone", "n": 1},
		{"t": "screenshot", "label": "00_spawn"},
		{"t": "walk_to", "x": 1540.0, "land": true, "no_hop": true},         # beirada do piso (1600)
		{"t": "dash_to", "x": 2240.0, "patience": 20.0},                     # dash pelas 3 saliências
		{"t": "screenshot", "label": "01_z1_desmorona"},
		{"t": "walk_to", "x": 3950.0, "patience": 25.0},                     # corredor do CP1
		{"t": "zone", "n": 2},
		{"t": "walk_to", "x": 6380.0, "patience": 30.0},                     # sob os 2 esmagadores
		{"t": "screenshot", "label": "02_z2_esmagadores"},
		{"t": "walk_to", "x": 6460.0, "land": true, "no_hop": true},
		{"t": "jump_to", "x": 6600.0, "jump_x": 6460.0, "patience": 15.0},   # topo da Z2_ArmorLedge
		{"t": "walk_to", "x": 6760.0, "land": true, "patience": 15.0},
		{"t": "walk_to", "x": 7200.0, "patience": 20.0},
		{"t": "zone", "n": 3},
		{"t": "walk_to", "x": 8740.0, "patience": 30.0},                     # passa onde era o entulho
		{"t": "screenshot", "label": "03_z3_entulho"},
		{"t": "jump_to", "x": 8900.0, "jump_x": 8740.0, "patience": 15.0},   # topo da Z3_ExtraLedge
		{"t": "walk_to", "x": 9080.0, "land": true, "patience": 15.0},
		{"t": "walk_to", "x": 10400.0, "patience": 25.0},
		{"t": "zone", "n": 4},
		{"t": "walk_to", "x": 12480.0, "patience": 30.0},                    # CP2 → Z4 → porta da arena
		{"t": "zone", "n": 5},
		{"t": "walk_to", "x": 12900.0, "patience": 20.0},
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "04_boss"},
	]
