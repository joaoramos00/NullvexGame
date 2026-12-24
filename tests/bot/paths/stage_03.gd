# tests/bot/paths/stage_03.gd — segmentos do caminho da fase 03 (Voltrix, raio).
# Fase horizontal: piso em y800 (em pé = 718) de x0 a x21400, 4 zonas ligadas por
# corredores (CP1 9600–10400, CP2 15200–16000, CP3 19200–20000) e arena do boss
# 20000–21400. Z1 trilhos elétricos + poço · Z2 plataformas móveis sobre abismo
# mortal · Z3 tempestade de raios + poços-refúgio · Z4 capacitores + vão pulável.
# Perigos aqui DOEM, não matam (trilho 3, raio 6, com i-frames) — o caminho não
# cronometra trilho; o que mata é cair em abismo (vidro no_wall_grab nas faces).
# Marcadores {"t":"zone","n":N} permitem ?zone=N começar no trecho.
extends RefCounted

func path() -> Array:
	return [
		{"t": "zone", "n": 1},
		{"t": "screenshot", "label": "00_spawn"},
		# Ilha Z1_FP1 (1200–1904, plat 1392–1712 topo 736): degrau de 64px, o auto-hop
		# do walk_to sobe sozinho ao esbarrar na face.
		{"t": "walk_to", "x": 1550.0},
		{"t": "screenshot", "label": "01_z1_ilha"},
		{"t": "walk_to", "x": 2050.0},
		{"t": "walk_to", "x": 2700.0},                 # atravessa o Z1_Rail1 (2100–2420)
		# Poço recuperável 2900–3100 (fundo 896): cai e sobe pelo auto-hop (96px < 117).
		{"t": "walk_to", "x": 3300.0, "land": true, "patience": 15.0},
		{"t": "screenshot", "label": "02_z1_poco"},
		{"t": "walk_to", "x": 4700.0, "patience": 20.0},  # Rail2 (3600–3920) + Rail3 (4200–4520)
		{"t": "screenshot", "label": "03_z1_fim"},
		{"t": "zone", "n": 2},
		# Abismo mortal 5800–6600 (800px): travessia pelas Z2_Mov1 (centro varre
		# 5920–6180, 90 px/s) e Z2_Mov2 (6220–6480, 70 px/s), topo 752 — 48px acima do
		# piso. max_dx faz o bot esperar a plataforma CHEGAR perto antes de lançar; sem
		# isso ele pula com ela no extremo oposto do trilho e cai no vão.
		# Janelas pelo mesmo cálculo da Mov3 (ver abaixo): o pulo pousa 196px à frente e a
		# plataforma anda ~88px (Mov1, 90 px/s) ou ~69px (Mov2, 70 px/s) durante o voo.
		# Com ela indo EMBORA não há janela (o extremo próximo já fica fora), então as
		# três embarcadas exigem `toward`. Sem isso o bot passa por acaso — medido: zona
		# 2 isolada passava, mas vindo do início da fase as plataformas estão em outra
		# fase e o salto Mov1→Mov2 morreu (died@6239,1737).
		{"t": "walk_to", "x": 5700.0, "land": true, "no_hop": true},
		{"t": "board", "plat": "Z2_Mov1", "from_x": 5760.0,
			"min_dx": 230.0, "max_dx": 330.0, "toward": true, "patience": 40.0},
		{"t": "screenshot", "label": "04_z2_mov1"},
		{"t": "board", "plat": "Z2_Mov2", "ride": true,
			"min_dx": 210.0, "max_dx": 320.0, "toward": true, "patience": 40.0},
		{"t": "screenshot", "label": "05_z2_mov2"},
		# Desembarque com dash-jump (450px de alcance contra 196px do pulo simples), e
		# min_x pra esperar PARADO a plataforma levar o player até lá — andar rumo ao
		# alvo antes disso o derrubaria pela beirada dos 160px dela.
		{"t": "dash_to", "x": 6900.0, "leap": true, "min_x": 6300.0, "jump_x": 6300.0, "patience": 25.0},
		{"t": "screenshot", "label": "06_z2_terra"},
		{"t": "walk_to", "x": 7350.0, "patience": 20.0},  # ilha Z2_FP1 (plat 6928–7184)
		# Abismo 7400–8400 (1000px) com UMA plataforma: Z2_Mov3 (centro varre 7620–8180,
		# 110 px/s). Embarca no extremo esquerdo e desembarca no direito — o piso só
		# volta em 8400, então o desembarque PRECISA do dash-jump.
		# Janela calculada: o player espera em ~7346 e o pulo pousa 196px à frente
		# (7542). Pra ele cair EM CIMA, o centro da plataforma no pouso tem que estar em
		# [7482, 7602]; como ela anda 108px durante o voo, o lançamento sai com ela
		# VINDO (toward) e o centro em [7620, 7710] — ou seja dx entre 280 e 360. Com
		# ela indo embora não existe janela: o extremo próximo é 7620 e faltariam 108px.
		{"t": "board", "plat": "Z2_Mov3", "from_x": 7370.0,
			"min_dx": 280.0, "max_dx": 360.0, "toward": true, "patience": 40.0},
		{"t": "screenshot", "label": "07_z2_mov3"},
		# min_x 7990 e não 8100: o player pousa à ESQUERDA do centro da plataforma, então
		# no extremo direito (centro 8180) ele chega em ~8100 e não além. Daqui o
		# dash-jump (450px) cobre os 410px até o piso 8400.
		{"t": "dash_to", "x": 8600.0, "leap": true, "min_x": 7990.0, "jump_x": 7990.0, "patience": 30.0},
		{"t": "walk_to", "x": 9500.0, "patience": 20.0},  # Z2_Rail1 (8600–8920)
		{"t": "screenshot", "label": "08_z2_fim"},
		{"t": "zone", "n": 3},
		{"t": "walk_to", "x": 11500.0, "patience": 20.0},   # Bolt1 11000 · Bolt2 11350
		{"t": "walk_to", "x": 12300.0, "land": true, "patience": 15.0},  # poço 11900–12100
		{"t": "screenshot", "label": "09_z3_poco1"},
		{"t": "walk_to", "x": 13000.0, "patience": 20.0},   # degrau 12800–13300 (topo 736)
		{"t": "screenshot", "label": "10_z3_degrau"},
		{"t": "walk_to", "x": 13550.0, "patience": 15.0},
		{"t": "walk_to", "x": 14300.0, "land": true, "patience": 15.0},  # poço 13900–14100
		{"t": "walk_to", "x": 15100.0, "patience": 20.0},   # Bolt6 14750
		{"t": "screenshot", "label": "11_z3_fim"},
		{"t": "zone", "n": 4},
		{"t": "walk_to", "x": 16900.0, "patience": 20.0},   # ilha Z4_FP1 (plat 16328–16584)
		# Vão 17000–17280 com a Z4_ShockPlat no meio (17076–17204, topo 800 = altura do
		# piso): dois saltos de 76px. A plataforma pulsa (3 de dano), não mata.
		{"t": "jump_to", "x": 17140.0, "jump_x": 16980.0},
		{"t": "screenshot", "label": "12_z4_shockplat"},
		{"t": "jump_to", "x": 17340.0, "jump_x": 17190.0},
		{"t": "walk_to", "x": 18350.0, "patience": 20.0},   # Z4_Rail1 (18000–18320)
		# Abismo mortal 18510–18690 (180px): lança da beirada.
		{"t": "jump_to", "x": 18800.0, "jump_x": 18480.0},
		{"t": "screenshot", "label": "13_z4_vao"},
		{"t": "walk_to", "x": 19150.0, "patience": 15.0},
		{"t": "walk_to", "x": 20100.0, "patience": 25.0},   # corredor do CP3
		{"t": "zone", "n": 5},
		{"t": "walk_to", "x": 20700.0, "patience": 15.0},
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "14_boss"},
	]
