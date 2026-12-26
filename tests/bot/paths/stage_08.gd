# tests/bot/paths/stage_08.gd — segmentos do caminho da fase 08 (Terragor, terra).
# Geometria medida com `stage_geom.tscn -- --geom=08`. Piso contínuo em y800 (em pé =
# 718) fora as três saliências que desmoronam da Z1. O que a fase tem de perigo já sai
# neutralizado no bot: os dois esmagadores ficam estacionados em y300..396 (400px acima
# da cabeça), a Z3_RubbleWall se apaga sozinha (`queue_free` em _ready — o bot não tem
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
		# ── SUBIDA OBRIGATÓRIA DA Z3 (shaft 7616-8128, parede 8128-8192) ────────
		# O trecho 7296-8668 deixou de ser plano: a parede x8128-8192 vai do piso (y992)
		# ao topo da boca (y-992) e veda o caminho — passa-se POR CIMA. É EXATAMENTE o
		# envelope da fase 06 (que é o da fase 03) deslocado +512 em x com os y INTACTOS
		# (piso 800, fundo do shaft 448, Plat1 em 352), então TODO y deste trecho é o do
		# caminho da fase 06 e todo x é o dele + 512 — a escada de agarres medida lá
		# vale aqui sem conversão.
		#   baffles  Plat1 L topo 352 (7616-7936) · Plat2 R topo 32 (7808-8128)
		#            Plat3 L topo -288 (7616-7936) -> projetam 320 => vão livre 192
		#   saliências Foot1 L 7616-7680 (160..224) · Foot2 R 8064-8128 (-160..-96)
		#            Foot3 R 8064-8128 (-416..-352)
		#   crumbles 7808-7936 topo 224 · 7808-7936 topo -96
		#   boca     8032-8128, de -992 a -576; tampa Shaft_TopCap1 7616-8032
		#   calha    8192-8384, fechada à direita pela Z3_ShaftChuteR (fundo 448)
		# A Z3_RubbleWall (x8668-8732) SOME sob o bot (`queue_free` em _ready): de
		# propósito ela fica a 220px da face da calha, fora do envelope, para a subida ter
		# a mesma geometria com e sem ela.
		# Encosta na face x8128; o alvo 10px além fecha pela TOL de 24.
		{"t": "walk_to", "x": 8118.0, "patience": 30.0},
		{"t": "screenshot", "label": "03a_z3_pe_do_shaft"},
		# Face DIREITA (livre do piso 992 até a base da Plat2, 96) -> Plat1 (L, topo 352).
		{"t": "wall_cross", "kick_on": 3, "to": "left", "land_y": 280.0, "patience": 25.0},
		{"t": "screenshot", "label": "03b_z3_plat1"},
		# Plat1 -> Plat2 (R, topo 32): sobe pelo lado ESQUERDO e chuta pra direita.
		{"t": "wall_cross", "kick_on": 3, "to": "right", "land_y": -40.0, "patience": 25.0},
		{"t": "screenshot", "label": "03c_z3_plat2"},
		# Plat2 -> Foot3 (R, topo -416 -> em pé -498). Armadilha herdada da fase 03: a
		# Plat2 vai ATÉ a parede e a Foot2 fica 48px acima da cabeça de quem está em pé
		# nela; a saída é parar ANTES da sombra da Foot2 e lançar do chão (`leap`): de
		# 8018 a coluna 7936-8032 é vazia de 32 a -576.
		{"t": "walk_to", "x": 8018.0, "land": true, "no_hop": true},
		{"t": "climb_to", "y": -498.0, "side": "right", "dash": true, "leap": true, "patience": 30.0},
		{"t": "screenshot", "label": "03d_z3_foot3"},
		# Foot3 -> topo da parede obrigatória (Mouth_Wall_R, 8128-8192, topo -992 -> em pé
		# -1074). Chaminé de 96px (boca 8032-8128). SEM dash: o chute com dash afasta
		# 120px, mais que o canal de 96. `exit_x` é OBRIGATÓRIO; 8160 = centro do topo.
		{"t": "climb_to", "y": -1074.0, "side": "right", "exit_x": 8160.0, "patience": 30.0},
		{"t": "screenshot", "label": "03e_z3_topo"},
		# Descida pela calha 8192-8384 de volta ao piso y800; 8288 é o meio e o pickup.
		{"t": "walk_to", "x": 8288.0, "land": true, "patience": 20.0},
		{"t": "screenshot", "label": "03f_z3_calha"},
		{"t": "walk_to", "x": 8740.0, "patience": 30.0},                     # passa onde era o entulho
		{"t": "screenshot", "label": "03g_z3_entulho"},
		{"t": "jump_to", "x": 8900.0, "jump_x": 8740.0, "patience": 15.0},   # topo da Z3_ExtraLedge
		{"t": "walk_to", "x": 9080.0, "land": true, "patience": 15.0},
		# Poço 9984-10112 com catch em 864 = entrada da alcova do portão do Cryovex
		# (Plano 17), que guarda o sub-tank. O portão some sob o bot, abrindo a coluna
		# 10112-10176 (chão 928): pula de 10092 por cima dela e pousa na laje de teto da
		# alcova (10176-10400, topo 800). Mesmo gabarito das fases 04, 06 e 07.
		{"t": "walk_to", "x": 10060.0, "land": true, "patience": 25.0},
		{"t": "jump_to", "x": 10300.0, "jump_x": 10092.0, "patience": 15.0},
		{"t": "screenshot", "label": "03h_z3_alcova"},
		{"t": "walk_to", "x": 10440.0, "land": true, "patience": 15.0},
		{"t": "zone", "n": 4},
		{"t": "walk_to", "x": 12480.0, "patience": 30.0},                    # CP2 → Z4 → porta da arena
		{"t": "zone", "n": 5},
		{"t": "walk_to", "x": 12900.0, "patience": 20.0},
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "04_boss"},
	]
