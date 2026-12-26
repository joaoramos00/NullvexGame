# tests/bot/paths/stage_02.gd — segmentos do caminho da fase 02 (gelo, expandida).
# Z1 escorregadio (derrapante OFF no bot) → Z2 espinhos → CP1 → miniboss (noenemies)
# → CP2 → Z3 nevasca → Z4 abismos mortais → CP3 → boss. Poços Z1–Z3 são recuperáveis
# (cai no fundo e sobe via auto-hop do walk_to); abismos Z4 são jump_to precisos.
# Marcadores {"t":"zone","n":N} permitem ?zone=N começar no trecho.
extends RefCounted

func path() -> Array:
	return [
		{"t": "zone", "n": 1},
		{"t": "screenshot", "label": "00_spawn"},
		{"t": "walk_to", "x": 1750.0},
		{"t": "walk_to", "x": 2800.0},
		{"t": "screenshot", "label": "01_z1_pit1"},
		{"t": "walk_to", "x": 3950.0},
		{"t": "walk_to", "x": 5450.0},
		{"t": "screenshot", "label": "02_z1_end"},
		{"t": "zone", "n": 2},
		# ── SUBIDA OBRIGATÓRIA DA Z2 (shaft 6016-6592, parede 6592-6656) ─────────
		# A Z2 deixou de ser plana: a parede x6592-6656 vai do piso (y992) ao topo da
		# boca (y-992) e veda o caminho — passa-se POR CIMA. Arranjo medido com
		# `--geom=02` (todo x aqui é FACE de geometria; os x dos dicionários de
		# segmento são CENTRO DO PLAYER, que fica ~21px da face por causa do raio 20
		# da cápsula):
		#   baffles  Plat1 L topo 352 (6016-6400) · Plat2 R topo  96 (6208-6592)
		#            Plat3 L topo -160 (6016-6400) · Plat4 R topo -416 (6208-6592)
		#            → projetam 384 ⇒ vão livre 192 = o alcance que fecha a travessia
		#   crumbles 6112-6176 topos 224 e -288 · 6448-6512 topo -32 (sólidos sob o bot)
		#   boca     6496-6592, de -992 a -576; tampa Shaft_TopCap1 6016-6496 (base -576)
		#   SEM saliência e SEM espinho (ver as notas de SHAFT_FOOTHOLDS no stage).
		# Gabarito seguido da fase 03: cada `wall_cross` com dash anda ~190px e ganha
		# ~80px de altura — monta a BORDA do baffle oposto, a 192px da parede.
		# Encosta na face x6592 pela esquerda. O alvo 6582 fica 10px ALÉM da face de
		# propósito: a cápsula trava o centro em ~6571 e o walk_to fecha pela TOL de 24.
		{"t": "walk_to", "x": 6582.0},
		{"t": "screenshot", "label": "02b_z2_pe_do_shaft"},
		# Face DIREITA (livre do piso 992 até a base da Plat2, 160) → Plat1 (L, topo 352).
		{"t": "wall_cross", "kick_on": 3, "to": "left", "land_y": 280.0, "patience": 25.0},
		{"t": "screenshot", "label": "02c_z2_plat1"},
		# Plat1 → Plat2 (R, topo 96): sobe pela face ESQUERDA (livre de 352 até a base da
		# Plat3, -96) e chuta pra direita, montando a borda esquerda da Plat2 (6208).
		{"t": "wall_cross", "kick_on": 3, "to": "right", "land_y": 20.0, "patience": 25.0},
		{"t": "screenshot", "label": "02d_z2_plat2"},
		# Plat2 → Plat3 (L, topo -160): face DIREITA, livre de 96 até a base da Plat4 (-352).
		{"t": "wall_cross", "kick_on": 3, "to": "left", "land_y": -230.0, "patience": 25.0},
		{"t": "screenshot", "label": "02e_z2_plat3"},
		# Plat3 → Plat4 (R, topo -416): face ESQUERDA, livre de -160 até a tampa (-576).
		{"t": "wall_cross", "kick_on": 3, "to": "right", "land_y": -480.0, "patience": 25.0},
		{"t": "screenshot", "label": "02f_z2_plat4"},
		# Plat4 → topo da parede obrigatória (Mouth_Wall_R, 6592-6656, topo -992 → em pé
		# -1074). Chaminé de 96px (boca 6496-6592), alternando as duas faces. SEM dash de
		# propósito: o chute com dash afasta 120px, mais que o canal de 96, e bateria na
		# tampa do shaft. `exit_x` é OBRIGATÓRIO (gabarito da fase 03): passando de -992 o
		# player está acima do topo da parede e ainda indo pra direita; sem exit_x ele
		# passa batido pelos 64px do topo e cai na calha. 6624 = centro do topo da parede.
		{"t": "climb_to", "y": -1074.0, "side": "right", "exit_x": 6624.0, "patience": 30.0},
		{"t": "screenshot", "label": "02g_z2_topo"},
		# Descida pela calha 6656-6848 (fechada à direita pela Z2_ShaftChuteR) de volta ao
		# piso y800: é a única saída do topo pro lado de avanço. O alvo 6752 é o meio dela,
		# longe das duas faces, e é onde fica o pickup de munição de habilidade.
		{"t": "walk_to", "x": 6752.0, "land": true, "patience": 20.0},
		{"t": "screenshot", "label": "02h_z2_calha"},
		# Poço recuperável 7050–7300 (catch 896) = entrada da alcova do 1UP. O portão
		# some sob o bot, abrindo a coluna 7300–7364 (chão 928): pula de 7280 por cima
		# dela e pousa no teto da alcova (piso normal, topo 800, em 7364–7800).
		{"t": "walk_to", "x": 7180.0, "land": true},
		{"t": "jump_to", "x": 7500.0, "jump_x": 7280.0},
		{"t": "screenshot", "label": "03_z2_mid"},
		# Campos de espinhos de gelo (instant kill, ice_spikes.gd): Z2_SpikesA 8416–8864
		# e Z2_SpikesB 9024–9344, ambos numa faixa y776–808 colada na superfície do piso
		# (topo 800). Parado no piso o capsule do player ocupa y720–800 ⇒ pisar em
		# QUALQUER x dos campos mata. A travessia é por cima, pelas plataformas de gelo
		# (topo 704): IcePlat1 8460–8620, IcePlat2 8680–8840, IcePlat3 9120–9248.
		{"t": "walk_to", "x": 8240.0, "land": true},                    # sobe o degrau 7800–8300 (topo 736)
		{"t": "screenshot", "label": "03b_z2_degrau"},
		# Do degrau, dash-jump (460 px/s no ar) passando por cima da IcePlat1 → IcePlat2.
		# Pulo normal (200 px/s) não alcança: do degrau chega só a ~8481, na borda.
		{"t": "dash_to", "x": 8760.0, "leap": true, "jump_x": 8290.0},
		{"t": "screenshot", "label": "03c_z2_iceplat"},
		# Desce ANDANDO para a faixa segura 8864–9024 (160px). Pular daqui passaria de
		# 9024 e cairia dentro do SpikesB; andando, a queda de 96px cobre ~88px e pousa ~8928.
		{"t": "walk_to", "x": 8930.0, "land": true, "no_hop": true},
		# Dash-jump de novo: o pulo normal tem squat de 0.1s (zael.gd `_SQUAT_DURATION`)
		# em que o player segue NO CHÃO — 20px a 200 px/s — e só então sobe. Da faixa
		# segura isso não limpa a borda do SpikesB a tempo (morria em 9007). O dash-jump
		# cancela o squat e aplica JUMP_VELOCITY no mesmo frame, a 460 px/s.
		{"t": "dash_to", "x": 9184.0, "leap": true, "jump_x": 8950.0},  # → IcePlat3
		{"t": "jump_to", "x": 9460.0, "jump_x": 9210.0},                # → piso 9400+, fora do SpikesB
		{"t": "screenshot", "label": "04_z2_end"},
		{"t": "walk_to", "x": 13000.0},
		{"t": "screenshot", "label": "05_post_mb"},
		{"t": "zone", "n": 3},
		{"t": "walk_to", "x": 15000.0},
		{"t": "walk_to", "x": 17380.0, "land": true},   # beirada da boca do Poço de Gelo
		{"t": "screenshot", "label": "06_z3_end"},
		# POÇO DE GELO (set-piece vertical entre Z3 e Z4, x17400–18728, 1280px de
		# profundidade): desce pelas 4 plataformas alternadas do shaft esquerdo (quedas
		# de 256px), pega o checkpoint da base (índice 3) e sobe pelo updraft do shaft
		# direito. As paredes são `no_wall_grab` (gelo liso) — não há wall-jump de
		# recuperação aqui, por isso cada queda é um walk_to com `land` e `no_hop`.
		# WellPlat1 17400–17560 topo 1056 · WellPlat2 17560–17720 topo 1312 (espinhos
		# instant-kill EMBAIXO) · WellPlat3 17400–17560 topo 1568 · WellPlat4 17560–17720
		# topo 1824. Platôs adjacentes em x: sair da beirada já deixa o player sobre o
		# próximo, e a queda de 256px cobre ~145px na horizontal.
		{"t": "walk_to", "x": 17480.0, "land": true, "no_hop": true},   # → WellPlat1
		{"t": "screenshot", "label": "06b_well_p1"},
		{"t": "walk_to", "x": 17700.0, "land": true, "no_hop": true},   # → WellPlat2
		{"t": "walk_to", "x": 17420.0, "land": true, "no_hop": true},   # → WellPlat3
		{"t": "walk_to", "x": 17700.0, "land": true, "no_hop": true},   # → WellPlat4
		# Sai da WellPlat4 PELA ESQUERDA: o bloco central desce até y1888, abaixo do topo
		# 1824 da plataforma, então a direita continua emparedada (o bot travava em 17699).
		{"t": "walk_to", "x": 17420.0, "land": true, "no_hop": true},   # → piso da base (2080)
		{"t": "screenshot", "label": "06c_well_base"},
		# Base → checkpoint (18032) → updraft (x18360–18648, força -1300 contra 980 de
		# gravidade ⇒ ~320 px/s² líquidos). A parede direita do poço vai de y800 a 2080,
		# então segurar "direita" prende o player dentro da coluna enquanto ele sobe, e
		# ele só escapa pra direita ao passar do topo da parede, já no piso da Z4 (18664+).
		# Paciência estendida: a subida leva ~2.8s e o stuck-timer só olha a distância em x.
		{"t": "walk_to", "x": 18800.0, "land": true, "no_hop": true, "patience": 14.0},
		{"t": "screenshot", "label": "06d_well_top"},
		{"t": "zone", "n": 4},
		{"t": "walk_to", "x": 19050.0},
		{"t": "jump_to", "x": 19600.0, "jump_x": 19180.0},
		{"t": "screenshot", "label": "07_z4_jump1"},
		{"t": "walk_to", "x": 20950.0},
		{"t": "jump_to", "x": 21500.0, "jump_x": 21080.0},
		# Catch 22400–22600 (896) = entrada da alcova do Spread; a coluna 22600–22664
		# fica aberta sob o bot (chão 928): pula de 22580 e pousa no teto (topo 800).
		{"t": "walk_to", "x": 22480.0, "land": true},
		{"t": "jump_to", "x": 22800.0, "jump_x": 22580.0},
		{"t": "walk_to", "x": 22950.0},
		{"t": "jump_to", "x": 23500.0, "jump_x": 23080.0},
		{"t": "screenshot", "label": "08_z4_end"},
		{"t": "walk_to", "x": 24500.0},
		{"t": "screenshot", "label": "09_boss"},
	]
