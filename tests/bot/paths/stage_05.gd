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
		{"t": "walk_to", "x": 2800.0, "patience": 25.0},
		{"t": "screenshot", "label": "01_z1_fim"},
		{"t": "walk_to", "x": 3900.0, "patience": 25.0},                  # corredor do CP1
		{"t": "zone", "n": 2},
		{"t": "walk_to", "x": 4256.0, "land": true, "patience": 20.0},    # fundo do shaft
		{"t": "screenshot", "label": "02_z2_base"},
		# Subida do shaft (1600px, de y800 até o piso de chegada em y-800). Dentro do
		# updraft o empuxo vence o wall slide: agarrado na parede o player SOBE em vez de
		# escorregar (medido na torre da fase 04), então o climb_to vira um elevador.
		# exit_x leva ele pra direita no topo, onde o piso de chegada começa (x4480) — a
		# Z2_WallR para em y-672 justamente pra abrir essa saída.
		# side=right e não left: pela esquerda o player SOBE igual (medido: chute de -817
		# leva ao apex -1036, 236px acima do piso de chegada), mas o piso só começa em
		# x4480 e o controle aéreo a 200px/s só avança ~138px na queda — ele nunca cruza.
		# E ao cair de volta abaixo do alvo o climb_to volta a apertar a direção da
		# parede, então oscila pra sempre (BOT_STUCK:climb_to@4305,-661). Pela direita o
		# topo da parede (-672) já fica a ~50px do piso, e apertar "direita" na queda
		# empurra PRA CIMA do piso em vez de pra longe dele.
		{"t": "climb_to", "y": -860.0, "side": "right", "exit_x": 4600.0, "patience": 45.0},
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
