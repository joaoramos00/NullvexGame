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
		# Poço recuperável 2900–3100 (fundo 864): cai e sobe pelo auto-hop (64px < 117).
		# O portao some sob o bot, abrindo a coluna 3100-3164 (chao 928): pula de 3080 por cima dela.
		{"t": "walk_to", "x": 2980.0, "land": true},
		{"t": "jump_to", "x": 3300.0, "jump_x": 3080.0},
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
		# A subida não tem espinho instant-kill: na fase 03 os perigos DOEM e não matam, e o
		# elemento letal aqui é a queda. Os trilhos presos aos baffles (Rail1 10816-11008,
		# Rail2 10880-11072) tiram 3 e cobrem só a metade EXTERNA do baffle; o canto junto à
		# parede é pouso seguro. (Sob `--bot=1` os raios e os trilhos ficam congelados —
		# `bolt_strike.gd:45` e `shock_rail.gd:45` saem do _physics_process —, então nada
		# disso interrompe o bot; são perigo pro jogador, não pro caminho.)
		#
		# LEITURA DAS COORDENADAS deste bloco, pra quem for copiar: todo x de GEOMETRIA
		# (paredes, baffles, saliências, boca) é FACE, lido do `--geom=03`; todo x que vem
		# de um log do bot (DBG_GRAB/DBG_CLIMB/DBG_SEG) é CENTRO DO PLAYER. A cápsula tem
		# raio 20 (`characters/ranged/zael.tscn`), então centro e face vizinha diferem por
		# ~20-21px (20 do raio + a margem de segurança do motor). Os pares deste trecho:
		#   centro 11179 ↔ face 11200 (parede obrigatória, pelo lado de dentro do shaft)
		#   centro 11124 ↔ face 11104 (Mouth_Wall_L, face direita)
		#   centro 11116 / 11115 ↔ face 11136 (face esquerda da Foot2 / da Foot3)
		#   centro 10708 ↔ face 10688 (parede esquerda do shaft)
		#   centro 10772 ↔ face 10752 (face direita da Foot1)
		#   centro 10860 ↔ face 10880 (face esquerda da Plat2)
		#   centro 11027 ↔ face 11008 (borda direita da Plat3)
		# Os `x` dentro dos dicionários de segmento (walk_to, exit_x…) também são CENTRO:
		# é pra onde o bot leva o player, não onde fica a parede.
		#
		# Vocabulário usado neste trecho (ver tests/bot/stage_bot.gd):
		#   no_hop   — desliga o auto-hop do walk_to (que pula ao mesmo tempo encostado na
		#              parede e no chão). Sem ele, encostar na face da parede vira pulo
		#              infinito e o player escorrega de onde precisa ficar parado.
		#   leap     — no climb_to: autoriza o pulo a sair DO CHÃO mesmo sem estar
		#              encostado na parede (o padrão só pula quando já está colado nela).
		#              É o que lança o player de um ponto afastado rumo a uma face solta.
		#   patience — segundos PARADO antes de declarar BOT_STUCK (default STUCK_TIMEOUT,
		#              4.0s). NÃO é um orçamento de tempo do segmento: `_check_stuck`
		#              (stage_bot.gd:475-490) zera o cronômetro toda vez que a distância ao
		#              alvo cai mais que STUCK_EPS, então um trecho LONGO não consome
		#              patience nenhum — só consome quem fica sem progredir. Subir patience
		#              porque "o trecho é longo" é errado e perigoso: é assim que um passo
		#              fisicamente impossível passa a parecer intermitente. Aqui os valores
		#              altos (25/30) estão nos segmentos de parede, onde o progresso em y
		#              realmente para enquanto o player espera o agarre certo.
		# IMPORTANTE pro gabarito das outras seis fases: o dash-kick NÃO cruza os 512px do
		# interior. Medido aqui, cada travessia anda ~190px e GANHA ~80px de altura
		# (centros: 11179,344 → 10990,269 · 10708,30 → 10897,-50) — ou seja monta a BORDA do
		# baffle oposto, que fica a 192px da parede. É por isso que o vão livre de 192 é a
		# medida que faz a subida fechar.
		# Encosta na face x11200. O alvo 11190 fica 10px ALÉM da face de propósito: a cápsula
		# trava o player com o CENTRO em 11179, 11px aquém do alvo, e o walk_to fecha pela
		# TOL de 24px. SEM patience (fica no default de 4.0s) e é de propósito: a caminhada
		# são ~790px mas o progresso é monótono, então o cronômetro de stall zera a cada
		# frame e a distância do trecho não pede folga nenhuma; e os raios do caminho estão
		# congelados sob `--bot=1`, então não há o que interromper. Um `patience: 20` aqui
		# (era o que o caminho antigo tinha) não guardava nada.
		# Face DIREITA (livre do piso 992 até a base da Plat2, 96) → Plat1 (L, topo 352).
		# Subir colado além da Plat2 é impossível: ela projeta 320px e nenhum chute limpa
		# isso. Escada de agarres medida nesta face: 709 · 475 · 344; o agarre #3 (344) é o
		# único acima do topo 352 do alvo com folga pro arco — daí kick_on 3.
		{"t": "wall_cross", "kick_on": 3, "to": "left", "land_y": 280.0, "patience": 25.0},
		{"t": "screenshot", "label": "09_z3_plat1"},
		# Plat1 → Plat2 (R, topo 32): sobe pelo lado ESQUERDO e chuta pra direita. Os
		# agarres aqui não são só a parede — o shaft é trepa-trepa. Centros medidos, com a
		# face correspondente: 10772,170 (face da Foot1, 10752) · 10860,77 (face esquerda da
		# Plat2, 10880) · 10708,30 (parede esquerda, 10688). O #3 é o que sai de 30 e pousa
		# em -50, em cima da Plat2.
		{"t": "wall_cross", "kick_on": 3, "to": "right", "land_y": -40.0, "patience": 25.0},
		{"t": "screenshot", "label": "10_z3_plat2"},
		# Plat2 → Foot3 (R, topo -416 → em pé -498). Aqui está a armadilha da subida: a
		# Plat2 vai ATÉ a parede (11200) e a Foot2 (11136-11200, -160..-96) fica pendurada
		# 48px acima da cabeça de quem está em pé nela (-50, topo do corpo -48). Um climb_to
		# comum anda até encostar na parede (centro 11179) e bate de cabeça na base da Foot2 —
		# medido: estola em y-97, zero progresso. E o topo da Foot2 não se vence por pulo:
		# são 192px de desnível (32 → -160) contra 117.6px de altura de pulo.
		# A saída é parar ANTES da sombra da Foot2 e lançar do chão (`leap`): de 11090 o
		# pulo sobe livre (a coluna 11008-11104 é vazia de 32 a -576) e, segurando direita,
		# o player agarra a FACE esquerda da Foot2 (face em 11136) com o centro em 11116,-111.
		# Daí pra cima é trepa-trepa com dash (o chute afasta 120px e limpa os 64px de
		# projeção das saliências).
		# Sequência medida frame a frame, porque um dos contatos NÃO é degrau:
		#   -111 face esquerda da Foot2 → chute com dash (sai em -167, 460 px/s pra ESQUERDA)
		#   -241 RASPÃO, não degrau: 2 frames tocando o canto inferior direito da Plat3
		#        (ela tem 64px de espessura, -288..-224; a cápsula do player ocupa
		#        -239..-159, então só os 15px de cima dela encostam, e de raspão). Nenhum
		#        wall jump sai daí — vy segue caindo por gravidade (-320 → -303 → -287).
		#        O que o toque faz é MATAR a deriva pra esquerda; o air-control então
		#        reaplica os 460 px/s do dash na direção segurada (direita) e devolve o
		#        player aos 172px até a parede. Mexer na espessura da Plat3 muda isto.
		#   -287 parede direita — AQUI sai o wall jump de verdade (vy vai a -500)
		#   -412 face esquerda da Foot3 · -530 parede direita
		#   e o wall slide deposita o player no topo da Foot3 (-498), onde o alvo fecha.
		# O `no_hop` do walk_to é o que impede ele de pular e escorregar pra sombra da
		# Foot2 antes do lançamento.
		{"t": "walk_to", "x": 11090.0, "land": true, "no_hop": true},
		{"t": "climb_to", "y": -498.0, "side": "right", "dash": true, "leap": true, "patience": 30.0},
		{"t": "screenshot", "label": "11_z3_foot3"},
		# Foot3 → topo da parede obrigatória (Mouth_Wall_R, 11200-11264, topo -992 → em pé
		# -1074). Chaminé de 96px (boca 11104-11200), subida alternando as duas faces.
		# SEM dash de propósito: o chute com dash afasta 120px, mais que o canal de 96, e
		# bate na tampa do shaft (Shaft_TopCap1, 10688-11104, base -576).
		# Escada COMPLETA, medida frame a frame — nenhum degrau passa dos 160px do
		# WALL_GRAB_MAX_RISE, e os dois lados se intercalam (y = centro do player; as faces
		# são 11200 e 11104):
		#   -506 → -657  um único CONTATO contínuo com a face direita (151px). Saindo do
		#                topo da Foot3 o player nunca solta a parede: o bot repete o pulo
		#                durante a subida (vy volta a -463 em -562) e no fim ele fica preso
		#                em -657 com vy=0 por 5 frames. É o teto do wall grab, e ele se
		#                conta A PARTIR DO AGARRE/APOIO EM QUE A SUBIDA COMEÇOU, não do
		#                chão da fase: o player saiu em pé no topo da Foot3 (y -498), e
		#                -498 - 160 = -658 — exatamente onde o contato trava, em -657.
		#                Para aplicar numa fase nova: pegue o y em pé do apoio de partida,
		#                subtraia 160, e é até aí que um contato só leva o player.
		#   -665         chute (vy -500) que finalmente solta a parede, 50px pra esquerda
		#   -739  face direita da Mouth_Wall_L, face 11104 (centro 11124)  (+74 desde o chute)
		#   -788  parede obrigatória, face 11200 (centro 11179)  (+49)  ·  -870  Mouth_Wall_L (+82)
		#   -920  face direita           (+50)   ·  -1002 Mouth_Wall_L  (+82)
		#   -1052 face direita           (+50)
		# Ou seja: 132px por PAR esquerda+direita, não por degrau. Listar só os agarres da
		# face direita (-788 · -920 · -1052) dá a impressão falsa de um salto de 258px.
		# O último chute sai de -1052 e passa de -992, onde as duas paredes acabam, e o
		# player voa por cima da parede obrigatória — é a travessia.
		# `exit_x` É OBRIGATÓRIO AQUI, e é a parte do gabarito mais fácil de copiar errado:
		# passando de -992 o player está mais alto que o topo da parede e ainda indo pra
		# direita, então sem exit_x ele passa batido pelos 64px do topo, cai na calha e só
		# fecha o alvo porque a face esquerda da Z3_ShaftChuteR (11456) por acaso é
		# agarrável e tem o topo na mesma altura -992 (medido: fechava em 11500,-1074).
		# Isso é coincidência da geometria desta fase, não posição garantida. Com
		# exit_x = 11232 (centro do topo da parede, 11200-11264) o climb_to larga a parede
		# assim que cruza o alvo e anda para lá: fecha em 11231,-1074, EM CIMA da parede.
		# Numa fase nova sem calha logo à direita não existe nem a coincidência — o player
		# cairia até o piso e o segmento estolaria. Copie o exit_x junto, apontando para o
		# centro do topo da parede obrigatória daquela fase.
		{"t": "climb_to", "y": -1074.0, "side": "right", "exit_x": 11232.0, "patience": 30.0},
		{"t": "screenshot", "label": "12_z3_topo"},
		# Descida pela calha 11264-11456 (fechada à direita pela Z3_ShaftChuteR) de volta ao
		# piso y800: 1874px de queda, sem dano — é a única saída do topo pro lado de avanço.
		# Do topo da parede (11231) andar pra direita já larga a borda em 11264 e despenca
		# na calha; o alvo 11360 é o meio dela, longe das duas faces.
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
