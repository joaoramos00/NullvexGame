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
