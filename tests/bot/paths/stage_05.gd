# tests/bot/paths/stage_05.gd — segmentos do caminho da fase 05 (Galerix, vento).
# Diferente das 03/04: a fase sobe de nível no meio. Z1 corre no piso baixo (y800),
# o shaft da Z2 sobe 1600px num corredor de 448px e as zonas 3/4 ficam no piso alto
# (y-800, em pé = -882). Corredores: CP1 3136–4032, CP2 8000–8896; arena 10240–11648.
# O marcador {"t":"rides"} mantém vivos o updraft da Z2 e as plataformas deslizantes
# da Z3 — sem o updraft o shaft não sobe, e as deslizantes paradas deixam vãos de
# 354px e 412px no lugar dos 134px/152px do projeto.
# Marcadores {"t":"zone","n":N} permitem ?zone=N começar no trecho.
extends RefCounted

func path() -> Array:
	return [
		{"t": "rides"},
		{"t": "zone", "n": 1},
		{"t": "screenshot", "label": "00_spawn"},
		# Correntes de vento: Z1Wind_A empurra a favor (+140), Z1Wind_B contra (-160).
		# Piso contínuo de 0 a 3136, então é só andar — o vento só muda o ritmo.
		{"t": "walk_to", "x": 1500.0, "patience": 20.0},
		{"t": "walk_to", "x": 2796.0, "patience": 25.0},
		# Poço 2688-2816 com catch em 864 = entrada da alcova do portão do Gravitus
		# (Plano 17), que guarda o 1UP. O portão some sob o bot, abrindo a coluna
		# 2816-2880 (chão 928): pula de 2796 por cima dela e pousa na laje de teto da
		# alcova (2880-3104, topo 800). Mesmo gabarito das fases 04, 06, 07 e 08.
		{"t": "jump_to", "x": 3000.0, "jump_x": 2796.0, "patience": 15.0},
		{"t": "screenshot", "label": "01_z1_fim"},
		{"t": "walk_to", "x": 3900.0, "patience": 25.0},                  # corredor do CP1
		{"t": "zone", "n": 2},
		{"t": "walk_to", "x": 4256.0, "land": true, "patience": 20.0},    # fundo do shaft
		{"t": "screenshot", "label": "02_z2_base"},
		# Subida em DOIS regimes. De y800 a -384 é a câmara de empuxo: agarrado na parede
		# o empuxo vence o wall slide e o player SOBE (medido na torre da fase 04). Acima
		# de -384 ela acaba (Plano 17) e são 416px de ESCADA DE CHUTES pela mesma face:
		# cada chute de parede sobe ~131px e o regrab segura o resto. A face R fica livre
		# até o topo da parede (-800); o baffle da Z2ShaftPlat1 (L, topo -608) é só
		# descanso e fica do outro lado.
		# side=right e não left, como antes: a saída é pela direita, onde o piso de pouso
		# começa (x4480) e a parede acaba rente a ele. Pela esquerda o player nunca cruza
		# os 384px do interior. exit_x leva ele pra direita quando já está acima do alvo.
		# Alvo -870 = em pé sobre o topo da parede (-800, origem -882) com folga de 12px.
		{"t": "climb_to", "y": -870.0, "side": "right", "exit_x": 4600.0, "patience": 60.0},
		{"t": "screenshot", "label": "03_z2_topo"},
		{"t": "zone", "n": 3},
		# Z3 — deslizantes sobre o abismo. Elas só deslizam COM alguém em cima (140 px/s,
		# voltam devagar quando vazias), então o caminho é: pousa, espera deslizar, salta.
		# Repouso: Slide1 [5552,5648] · Slide2 [6002,6098] · Slide3 [6252,6348].
		{"t": "walk_to", "x": 5370.0, "land": true, "no_hop": true},      # beirada do piso1 (5400)
		{"t": "jump_to", "x": 5600.0, "jump_x": 5380.0, "patience": 15.0},
		{"t": "screenshot", "label": "04_z3_slide1"},
		{"t": "wait", "seconds": 2.0},                                    # desliza +220 → [5772,5868]
		# Pula a Slide2 de propósito: ela desliza pra ESQUERDA com o player em cima, e
		# andar até a beirada dela custa mais tempo do que ela leva pra fugir — o player
		# cairia pela borda. Da extensão da Slide1 o dash-jump (450px) cai no meio da
		# Slide3, com ~25px de folga de cada lado.
		# Alvo 6300 e não 6400: o dash-jump pousa em 6326 (medido), e um alvo DEPOIS da
		# borda direita da Slide3 (6348) faz o bot continuar dashando e sair pela beirada.
		{"t": "dash_to", "x": 6300.0, "leap": true, "jump_x": 5840.0, "patience": 20.0},
		{"t": "screenshot", "label": "05_z3_slide3"},
		{"t": "wait", "seconds": 2.2},                                    # desliza +260 → [6512,6608]
		{"t": "jump_to", "x": 6850.0, "jump_x": 6580.0, "patience": 20.0},
		{"t": "screenshot", "label": "06_z3_fim"},
		{"t": "walk_to", "x": 7900.0, "patience": 25.0},
		{"t": "zone", "n": 4},
		{"t": "walk_to", "x": 10300.0, "patience": 30.0},                 # CP2 → Z4 → arena
		{"t": "zone", "n": 5},
		{"t": "walk_to", "x": 10900.0, "patience": 20.0},
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "07_boss"},
	]
