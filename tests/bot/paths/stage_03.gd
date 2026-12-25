# tests/bot/paths/stage_03.gd — segmentos do caminho da fase 03 (Voltrix, raio).
# Piso em y800 (em pé = 718) de x0 a x21400, 4 zonas ligadas por corredores
# (CP1 9600–10400, CP2 15200–16000, CP3 19200–20000) e arena do boss 20000–21400.
# Z1 trilhos elétricos + poço · Z2 plataformas móveis sobre abismo mortal ·
# Z3 tempestade de raios + poços-refúgio + SUBIDA OBRIGATÓRIA (shaft em 10688–11200,
# o único trecho não-horizontal da fase) · Z4 capacitores + vão pulável.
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
		# ── SUBIDA OBRIGATÓRIA DA Z3 (shaft 10688-11200, parede 11200-11264) ─────
		# A Z3 não é mais horizontal: a parede x11200-11264 vai do piso (y992) ao topo da
		# boca (y-992) e veda o caminho — não há como passar andando, passa-se POR CIMA.
		# Arranjo medido com `--geom=03` (interior de 512px, cadência de 320 — a da fase 01
		# é ~448):
		#   baffles  Plat1 L topo 352 (10688-11008) · Plat2 R topo 32 (10880-11200)
		#            Plat3 L topo -288 (10688-11008)      → projetam 320 ⇒ vão livre 192
		#   saliências Foot1 L topo 160 · Foot2 R topo -160 · Foot3 R topo -416 (64px)
		#   crumbles 10880-11008 topos 224 e -96 (sólidos sob o bot)
		#   boca     11104-11200, de -992 a -576; tampa Shaft_TopCap1 10688-11104 (base -576)
		# Sem espinho (decisão 7): o que mata aqui é a queda. Os trilhos presos aos baffles
		# (Rail1 10816-11008, Rail2 10880-11072) doem 3 e cobrem só a metade EXTERNA.
		# IMPORTANTE pro gabarito das outras seis fases: o dash-kick NÃO cruza os 512px do
		# interior. Medido aqui, cada travessia anda ~190px e GANHA ~80px de altura
		# (11179,344 → 10990,269 · 10708,30 → 10897,-50) — ou seja ela monta a BORDA do
		# baffle oposto, que fica a 192px da parede. É por isso que o vão livre de 192 é a
		# medida que faz a subida fechar.
		{"t": "walk_to", "x": 11190.0, "land": true, "no_hop": true},   # encosta na face x11200
		# Face DIREITA (livre do piso 992 até a base da Plat2, 96) → Plat1 (L, topo 352).
		# Subir colado além da Plat2 é impossível: ela projeta 320px e nenhum chute limpa
		# isso. Escada de agarres medida nesta face: 709 · 475 · 344; o agarre #3 (344) é o
		# único acima do topo 352 do alvo com folga pro arco — daí kick_on 3.
		{"t": "wall_cross", "kick_on": 3, "to": "left", "land_y": 280.0, "patience": 25.0},
		{"t": "screenshot", "label": "09_z3_plat1"},
		# Plat1 → Plat2 (R, topo 32): sobe pelo lado ESQUERDO e chuta pra direita. Os
		# agarres aqui não são só a parede — o shaft é trepa-trepa: medido 10772,170 (face
		# da Foot1) · 10860,77 (face esquerda da Plat2) · 10708,30 (parede esquerda). O #3
		# é o que sai de 30 e pousa em -50, em cima da Plat2.
		{"t": "wall_cross", "kick_on": 3, "to": "right", "land_y": -40.0, "patience": 25.0},
		{"t": "screenshot", "label": "10_z3_plat2"},
		# Plat2 → Foot3 (R, topo -416 → em pé -498). Aqui está a armadilha da subida: a
		# Plat2 vai ATÉ a parede (11200) e a Foot2 (11136-11200, -160..-96) fica pendurada
		# 48px acima da cabeça de quem está em pé nela (-50, topo do corpo -48). Um climb_to
		# comum anda até encostar em 11179 e bate de cabeça na base da Foot2 a cada pulo —
		# medido: estola em y-97, zero progresso. E o topo da Foot2 não se vence por pulo:
		# são 192px de desnível (32 → -160) contra 117.6px de altura de pulo.
		# A saída é parar ANTES da sombra da Foot2 e lançar do chão (`leap`): de 11090 o
		# pulo sobe livre (a coluna 11008-11104 é vazia de 32 a -576) e, segurando direita,
		# o player agarra a FACE esquerda da Foot2 em 11116,-111. Daí pra cima é trepa-trepa
		# com dash (o chute afasta 120px e limpa os 64 das saliências): -241 face direita da
		# Plat3 · -287 parede · -412 face da Foot3 · -530 parede, e o wall slide deposita o
		# player no topo da Foot3. O `no_hop` do walk_to é o que impede ele de pular e
		# escorregar pra sombra da Foot2 antes do lançamento.
		{"t": "walk_to", "x": 11090.0, "land": true, "no_hop": true},
		{"t": "climb_to", "y": -498.0, "side": "right", "dash": true, "leap": true, "patience": 30.0},
		{"t": "screenshot", "label": "11_z3_foot3"},
		# Foot3 → topo (y-992 em ambas as paredes de lá → em pé -1074). Chaminé de 96px: a
		# subida alterna a face direita (11179) e a face direita da Mouth_Wall_L (11124) em
		# degraus de 132 — -788 · -920 · -1052. SEM dash de propósito: o chute com dash
		# afasta 120px, maior que o canal, e bate na tampa do shaft (base -576).
		# O último chute sai de -1052 e passa de -992, onde as duas paredes acabam: o player
		# voa por cima da parede obrigatória (é a travessia) e cai na calha do outro lado,
		# onde agarra a face esquerda da Z3_ShaftChuteR (11456) e sobe por ela até o topo
		# dela — mesma altura -992 da parede, e é lá que o alvo fecha (medido: 11500,-1074).
		{"t": "climb_to", "y": -1074.0, "side": "right", "patience": 30.0},
		{"t": "screenshot", "label": "12_z3_topo"},
		# Descida pela calha 11264-11456 de volta ao piso y800 (1874px de queda, sem dano):
		# é a única saída do topo pro lado de avanço. Andando pra esquerda o player larga a
		# borda da ChuteR e despenca ali dentro.
		{"t": "walk_to", "x": 11360.0, "land": true, "patience": 20.0},
		{"t": "screenshot", "label": "13_z3_calha"},
		{"t": "walk_to", "x": 12300.0, "land": true, "patience": 15.0},  # poço 11900–12100
		{"t": "screenshot", "label": "14_z3_poco1"},
		{"t": "walk_to", "x": 13000.0, "patience": 20.0},   # degrau 12800–13300 (topo 736)
		{"t": "screenshot", "label": "15_z3_degrau"},
		{"t": "walk_to", "x": 13550.0, "patience": 15.0},
		{"t": "walk_to", "x": 14300.0, "land": true, "patience": 15.0},  # poço 13900–14100
		{"t": "walk_to", "x": 15100.0, "patience": 20.0},   # Bolt6 14750
		{"t": "screenshot", "label": "16_z3_fim"},
		{"t": "zone", "n": 4},
		{"t": "walk_to", "x": 16900.0, "patience": 20.0},   # ilha Z4_FP1 (plat 16328–16584)
		# Vão 17000–17280 com a Z4_ShockPlat no meio (17076–17204, topo 800 = altura do
		# piso): dois saltos de 76px. A plataforma pulsa (3 de dano), não mata.
		{"t": "jump_to", "x": 17140.0, "jump_x": 16980.0},
		{"t": "screenshot", "label": "17_z4_shockplat"},
		{"t": "jump_to", "x": 17340.0, "jump_x": 17190.0},
		{"t": "walk_to", "x": 18350.0, "patience": 20.0},   # Z4_Rail1 (18000–18320)
		# Abismo mortal 18510–18690 (180px): lança da beirada.
		{"t": "jump_to", "x": 18800.0, "jump_x": 18480.0},
		{"t": "screenshot", "label": "18_z4_vao"},
		{"t": "walk_to", "x": 19150.0, "patience": 15.0},
		{"t": "walk_to", "x": 20100.0, "patience": 25.0},   # corredor do CP3
		{"t": "zone", "n": 5},
		{"t": "walk_to", "x": 20700.0, "patience": 15.0},
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "19_boss"},
	]
