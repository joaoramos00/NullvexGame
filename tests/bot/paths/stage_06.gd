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
# As duas saliências de prêmio (Z2_ArmorLedge 6720-6880 e Z3_ExtraLedge 8896-9088 (topo 704, a lasca da fresta do segredo), ambas
# em y702..736) ficam 14px DENTRO da altura da cabeça de quem anda no piso (720), então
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
		# ── SUBIDA OBRIGATÓRIA DA Z2 (shaft 7104-7616, parede 7616-7680) ────────
		# O trecho 7000-8000 deixou de ser plano: a parede x7616-7680 vai do piso
		# (y992) ao topo da boca (y-992) e veda o caminho — passa-se POR CIMA.
		# Arranjo medido com `--geom=06`. É o envelope da fase 03 deslocado -3584 em
		# x, com os y INTACTOS (piso 800, fundo do shaft 448, Plat1 em 352): por isso
		# TODOS os y deste trecho são os da fase 03 sem conversão, e todo x é o dela
		# menos 3584. Deslocar os y teria invalidado a escada de agarres que lá foi
		# medida frame a frame.
		#   baffles  Plat1 L topo 352 (7104-7424) · Plat2 R topo 32 (7296-7616)
		#            Plat3 L topo -288 (7104-7424) → projetam 320 ⇒ vão livre 192
		#   saliências Foot1 L 7104-7168 (160..224) · Foot2 R 7552-7616 (-160..-96)
		#            Foot3 R 7552-7616 (-416..-352)
		#   crumbles 7296-7424 topo 224 · 7296-7424 topo -96
		#   piscantes PhaseLow 7424-7552 (608..640, na câmara de entrada) e
		#            PhaseHigh 7232-7360 (-416..-384). SEMPRE SÓLIDAS no bot
		#            (phase_platform.gd:38 sai cedo com `bot_enabled`), e de propósito
		#            fora das colunas usadas aqui: a coluna de agarre da face direita
		#            é 7575-7615 e a do `leap` é 7424-7520 — nenhuma das duas as toca.
		#   boca     7520-7616, de -992 a -576; tampa Shaft_TopCap1 7104-7520 (base -576)
		{"t": "zone", "n": 6},
		# Encosta na face x7616; o alvo 10px além fecha pela TOL de 24.
		{"t": "walk_to", "x": 7606.0},
		{"t": "screenshot", "label": "03b_z2_pe_do_shaft"},
		# Face DIREITA (livre do piso 992 até a base da Plat2, 96) → Plat1 (L, topo 352).
		{"t": "wall_cross", "kick_on": 3, "to": "left", "land_y": 280.0, "patience": 25.0},
		{"t": "screenshot", "label": "03c_z2_plat1"},
		# Plat1 → Plat2 (R, topo 32): sobe pelo lado ESQUERDO e chuta pra direita.
		{"t": "wall_cross", "kick_on": 3, "to": "right", "land_y": -40.0, "patience": 25.0},
		{"t": "screenshot", "label": "03d_z2_plat2"},
		# Plat2 → Foot3 (R, topo -416 → em pé -498). Armadilha herdada do gabarito da
		# fase 03: a Plat2 vai ATÉ a parede e a Foot2 (7552-7616, -160..-96) fica 48px
		# acima da cabeça de quem está em pé nela, então um climb_to comum bate de
		# cabeça. A saída é parar ANTES da sombra da Foot2 e lançar do chão (`leap`):
		# de 7506 a coluna 7424-7520 é vazia de 32 a -576.
		{"t": "walk_to", "x": 7506.0, "land": true, "no_hop": true},
		{"t": "climb_to", "y": -498.0, "side": "right", "dash": true, "leap": true, "patience": 30.0},
		{"t": "screenshot", "label": "03e_z2_foot3"},
		# Foot3 → topo da parede obrigatória (Mouth_Wall_R, 7616-7680, topo -992 → em
		# pé -1074). Chaminé de 96px (boca 7520-7616), alternando as duas faces. SEM
		# dash de propósito: o chute com dash afasta 120px, mais que o canal de 96, e
		# bateria na tampa. `exit_x` é OBRIGATÓRIO: passando de -992 o player está
		# acima do topo da parede e ainda indo pra direita; sem ele passa batido.
		# 7648 = centro do topo da parede.
		{"t": "climb_to", "y": -1074.0, "side": "right", "exit_x": 7648.0, "patience": 30.0},
		{"t": "screenshot", "label": "03f_z2_topo"},
		# Descida pela calha 7680-7872 (fechada à direita pela Z2_ShaftChuteR, cujo
		# fundo em 448 deixa o piso passável por baixo) de volta ao piso y800: única
		# saída do topo pro lado de avanço. 7776 é o meio dela e é onde fica o pickup
		# de munição de habilidade.
		{"t": "walk_to", "x": 7776.0, "land": true, "patience": 20.0},
		{"t": "screenshot", "label": "03g_z2_calha"},
		{"t": "walk_to", "x": 7960.0, "patience": 20.0},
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
		# Poço 9900–10100 com catch em 864 = entrada da alcova do portão do Voltrix
		# (Plano 17), que guarda o 1UP. O portão some sob o bot, abrindo a coluna
		# 10100–10164 (chão 928): pula de 10080 por cima dela e pousa no teto da
		# alcova (10164–10400, topo 800). Mesmo gabarito das alcovas da fase 04.
		{"t": "walk_to", "x": 9980.0, "land": true},
		{"t": "jump_to", "x": 10300.0, "jump_x": 10080.0},
		{"t": "screenshot", "label": "05b_z3_alcova"},
		{"t": "zone", "n": 4},
		{"t": "walk_to", "x": 12600.0, "patience": 30.0},                    # CP2 → Z4 → porta da arena
		{"t": "zone", "n": 5},
		{"t": "walk_to", "x": 13000.0, "patience": 20.0},
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "06_boss"},
	]
