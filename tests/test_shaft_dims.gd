# tests/test_shaft_dims.gd
# Gate de dimensões de QUALQUER ShaftSection. Generaliza test_z4_shaft_dims.gd
# (que segue cobrindo o shaft da fase 01 lendo as constantes `_Z4_*` de lá).
#
# Este gate anda sobre uma LISTA DE SUJEITOS: cada fase que montar um
# ShaftSection acrescenta o seu em `_subjects()` e passa a ser coberta pelo mesmo
# gate — é isso que faz um ±32px futuro parar de quebrar uma subida em silêncio.
#
# Player limitante = Zael (caixa 40×80). Pulo: altura 118, alcance 196 (→192 no
# grid). O gate mede o vão livre horizontal nas faixas de y COM projeção, cada
# projeção com a própria profundidade, SEMPRE derivada das constantes de
# `ShaftSection`: saliências `FOOTHOLD_D`, espinhos `spike_depth(side)` (embeds
# assimétricos de playtest — o kill Area2D é mais largo, mas isso não bloqueia
# passagem), baffles e tiras de espinho sob baffle `plat_depth` (a tira conta da
# parede até a borda interna, pois o corredor de montaria junto à parede não é
# passagem).
# Na checagem de VÃO LIVRE (`_check_clearance`) crumbles e plataformas avulsas ficam
# de fora: são pousos transitórios no meio do vão (cai-se pelos dois lados; o modelo
# "vão a partir de uma parede" não os representa). Já a CADÊNCIA vertical
# (`_check_cadence`) CONTA os crumbles como apoios. A cadência ignora, por escolha,
# o dash jump (ver o cabeçalho dela): gate mais estrito, lado seguro. O chute de
# parede cruzando o shaft É modelado, sob o limite horizontal de 196 px.
extends Node

const MIN_CLEAR_H := 192.0   # vão livre onde há projeção (= alcance de pulo no grid)
const MIN_PASS_W  := 96.0    # largura de passagem (player 40 + folga)

# Cadência vertical (medida, não derivada): wall jump sobe 127 px, pulo simples
# 117.6. Atenção: `WALL_GRAB_MAX_RISE = 160` em character_base.gd é px/s de
# VELOCIDADE, não altura — não usar aqui.
const WALL_JUMP_RISE := 127.0
const JUMP_RISE := 117.6    # pulo simples, de um apoio
const MAX_JUMP_H := 196.0   # alcance horizontal do pulo simples (SPEED 200, ~0.98s no ar)
const _REACH_STEP := 4.0    # grade vertical dos pontos de parede (px)

const _SAMPLE_STEP := 32.0
# A fixture da fase 01 DECLARA espinhos, então tem de declarar a arte deles:
# `setup()` agora grita se há espinhos com `spike_tex` null (kill invisível).
const _SPIKES_TEX := preload("res://stages/spikes.png")
# NENHUMA dimensão de elemento é redigitada aqui: profundidades e faixas saem de
# `ShaftSection` (`spike_depth`, `strip_band`, `FOOTHOLD_D`, `PLAT_T`). O gate
# validando números que a peça não constrói mais é exatamente a falha a evitar.

# ─── Sujeitos ─────────────────────────────────────────────────────────────────
# Fases novas: acrescente `{"name": ..., "shaft": <ShaftSection montado>}` aqui.
# `expects_footholds` (default true) diz se AQUELA fase tem de ter saliência. É
# per-sujeito de propósito: relaxar o guarda para todo mundo porque UMA fase não
# tem saliência apagaria o detector de regressão das outras. As fases 01 e 03 têm
# saliência e crumble, e as duas têm vão livre de exatos 192 — o fixture de
# zigue-zague de parede nua deste gate mostra que a cadência FECHA com 192 e
# nenhum apoio, então uma regressão que esvaziasse `SHAFT_FOOTHOLDS` delas não
# seria pega nem pela cadência nem pelas projeções (os baffles bastam). O guarda
# por sujeito é o único lugar onde isso aparece.
func _subjects() -> Array:
	return [
		# EXCEÇÃO DECLARADA (Plano 17, Tarefa 5, decisão do coordenador do plano).
		# Z4Foot2 (topo -352, 64px de largura) tem os 4 de 4 pontos de pé mortais sob
		# a banda do Z4SpikeR4 (-636..-476): folga 124 contra os 197.6 exigidos, ou
		# seja o pulo simples dali mete a cabeça no espinho de qualquer ponto da
		# saliência. É NÍVEL A e está medido, não silenciado. Fica como exceção, e não
		# como conserto de geometria, porque: os espinhos ali são ARTE VISÍVEL, e a
		# rota obrigatória não pede aquele pulo — o próprio caminho de bot da fase 01
		# pivota na Z4Crumble2 em vez de subir reto da saliência. Perigo visível fora
		# da rota obrigatória é dificuldade, não defeito, e a dificuldade da fase 01
		# (conteúdo já publicado e playtestado) é decisão do dono do projeto, não
		# deste plano. Está sendo levada a ele como questão de desenho em separado.
		# Se o layout da fase 01 mudar e isto parar de disparar, `_stale_jump_traps`
		# reprova o sujeito até alguém remover a linha.
		{"name": "stage_01_z4", "shaft": _stage_01_shaft(), "expects_footholds": true,
		 "allowed_jump_traps": [_STAGE_01_ALLOWED_TRAPS[0]]},
		{"name": "stage_03_z3", "shaft": _stage_03_shaft(), "expects_footholds": true},
		# Fase 02 é a exceção declarada: interior 576 com baffle de 384 não deixa
		# faixa legal para saliência (vão livre, entalamento e sombra de via de
		# escalada não têm faixa em comum). Ver a nota em stage_02_scene.gd.
		{"name": "stage_02_z2", "shaft": _stage_02_shaft(), "expects_footholds": false},
		# Fase 04: mesma exceção declarada da 02 (interior 576 com baffle de 384
		# não deixa faixa legal para saliência) e mais uma razão só dela: as tiras
		# de espinho ocupam 8672–8800 em três alturas, e saliência sob uma tira é
		# morte invisível. Ver a nota em stage_04_scene.gd.
		{"name": "stage_04_z2", "shaft": _stage_04_shaft(), "expects_footholds": false},
		# Fase 06: envelope da fase 03 deslocado −3584 em x, com os y intactos —
		# interior 512 com baffle de 320 deixa faixa legal para saliência, então
		# `expects_footholds` fica no estrito (default) e ela DECLARA três.
		{"name": "stage_06_z2", "shaft": _stage_06_shaft(), "expects_footholds": true},
		# Fase 07: mesmo envelope (interior 512, baffle de 320, vão livre 192), com
		# a CADÊNCIA mais alta do rollout (384) e saliências LONGAS e POUCAS —
		# duas, de 128px de altura. Interior 512 deixa faixa legal para saliência,
		# então `expects_footholds` fica no estrito.
		{"name": "stage_07_z1", "shaft": _stage_07_shaft(), "expects_footholds": true},
		{"name": "stage_08_z3", "shaft": _stage_08_shaft(), "expects_footholds": true},
		# Fase 05: UM baffle (L, topo -608) em 416px de subida, sem saliência nem
		# crumble. ATENÇÃO: isto NÃO é "os descansos são os baffles" no sentido das
		# fases 02/04 — a subida de verdade é a escada de chutes pela face R, livre até
		# o topo, e este gate só a modela como alcance de parede. Um PASS aqui NÃO
		# prova que 416px de chutes sobem; quem prova é a corrida de bot da fase 05.
		# O gate também não tem limite inferior para o descanso: zerar o baffle é
		# pego, um baffle mal posicionado não.
		{"name": "stage_05_z2", "shaft": _stage_05_shaft(), "expects_footholds": false,
		 "rests_are_baffles": true},
	]

# Fixture sintética com as tabelas playtestadas do shaft Z4 da fase 01
# (stage_01_scene.gd:138-206). Sintética de propósito: o gate não depende da
# cena da fase, e os valores servem de referência para as fases novas.
func _stage_01_shaft() -> ShaftSection:
	var s := ShaftSection.new()
	s.spike_tex = _SPIKES_TEX
	s.shaft_rect = Rect2(17424.0, -636.0, 448.0, 2844.0)   # interior 448
	s.mouth_rect = Rect2(17424.0, -1026.0, 96.0, 390.0)     # boca de 96
	s.plat_depth = 256.0
	s.wall_plats = [
		["Z4WallPlat1", "L", 1760.0, true],
		["Z4WallPlat2", "R", 1312.0, true],
		["Z4WallPlat3", "L",  800.0, false],
		["Z4WallPlat4", "R",  352.0, true],
		["Z4WallPlat5", "L", -160.0, false],
	]
	s.footholds = [
		["Z4Foot1", 17872.0, 1984.0, "R", 64.0],
		["Z4Foot2", 17872.0, -320.0, "R", 64.0],
		["Z4Foot3", 17872.0, 1088.0, "R", 64.0],
		["Z4Foot4", 17424.0,  576.0, "L", 64.0],
		["Z4Foot5", 17872.0,  128.0, "R", 64.0],
	]
	s.spikes = [
		["Z4SpikeR2", 17872.0, 1152.0, "R", 64.0],
		["Z4SpikeL3", 17424.0,  640.0, "L", 64.0],
		["Z4SpikeR3", 17872.0,  192.0, "R", 64.0],
		["Z4SpikeL4", 17424.0, -380.0, "L", 200.0],
		["Z4SpikeR4", 17872.0, -556.0, "R", 160.0],
	]
	s.crumbles = [
		["Z4Crumble1", 17592.0,   76.0, 128.0],
		["Z4Crumble2", 17648.0, -420.0, 128.0],
	]
	s.crumble_delay = 0.35
	return s

## Exceção declarada da fase 01 (ver a justificativa medida em `_subjects()`).
## As fixtures negativas abaixo mutam as tabelas DA FASE 01 e contam violações,
## então têm de declarar a mesma exceção do sujeito — senão a armadilha conhecida
## do Z4Foot2 entra na conta e o fixture passa a medir outra coisa.
const _STAGE_01_ALLOWED_TRAPS := [
	{"support": "Z4Foot2", "kill": "Z4SpikeR4Hurt", "tier": "jump/A", "clear": 124.0},
]

# Fase 03: a subida nasce das constantes `SHAFT_*` da própria fase, lidas do
# script. Ao contrário da fixture da fase 01 (sintética, pois lá os valores vivem
# dentro do código de desenho da stage), aqui redigitar os números deixaria o gate
# aprovando um layout diferente do que a fase monta — exatamente o modo de falha
# que este gate existe para impedir.
const _STAGE_03 := preload("res://stages/stage_03/stage_03_scene.gd")

func _stage_03_shaft() -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = _STAGE_03.SHAFT_RECT
	s.mouth_rect = _STAGE_03.SHAFT_MOUTH
	s.plat_depth = _STAGE_03.SHAFT_PLAT_DEPTH
	s.wall_plats = _STAGE_03.SHAFT_WALL_PLATS
	s.footholds  = _STAGE_03.SHAFT_FOOTHOLDS
	s.spikes     = []
	s.crumbles   = _STAGE_03.SHAFT_CRUMBLES
	return s

# Fase 02: mesma leitura direta das constantes `SHAFT_*` da fase (ver a nota da
# fase 03 acima — redigitar os números aqui aprovaria um layout que a fase não
# monta). `spikes` é literal porque a fase não declara tabela: ela passa [].
const _STAGE_02 := preload("res://stages/stage_02/stage_02_scene.gd")

func _stage_02_shaft() -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = _STAGE_02.SHAFT_RECT
	s.mouth_rect = _STAGE_02.SHAFT_MOUTH
	s.plat_depth = _STAGE_02.SHAFT_PLAT_DEPTH
	s.wall_plats = _STAGE_02.SHAFT_WALL_PLATS
	s.footholds  = _STAGE_02.SHAFT_FOOTHOLDS
	s.spikes     = []
	s.crumbles   = _STAGE_02.SHAFT_CRUMBLES
	return s

# Fase 04: PRIMEIRA fase do jogo com `spikes_under` ligado (coluna 3 de
# `wall_plats`). `spike_tex` tem de vir junto — `setup()` grita sem ele, e o
# sujeito que declara espinho sem arte é exatamente a morte invisível que o gate
# existe para barrar.
const _STAGE_04 := preload("res://stages/stage_04/stage_04_scene.gd")

func _stage_04_shaft() -> ShaftSection:
	var s := ShaftSection.new()
	s.spike_tex  = _SPIKES_TEX
	s.shaft_rect = _STAGE_04.SHAFT_RECT
	s.mouth_rect = _STAGE_04.SHAFT_MOUTH
	s.plat_depth = _STAGE_04.SHAFT_PLAT_DEPTH
	s.wall_plats = _STAGE_04.SHAFT_WALL_PLATS
	s.footholds  = _STAGE_04.SHAFT_FOOTHOLDS
	s.spikes     = []
	s.crumbles   = _STAGE_04.SHAFT_CRUMBLES
	return s

# Fase 06: mesma leitura direta das constantes `SHAFT_*` da fase. Sem espinho de
# espécie alguma (nem de face, nem sob baffle), por isso sem `spike_tex`: o perigo
# daquela subida é o apoio que FASEIA, e as piscantes não entram aqui de propósito
# — elas não são apoio da rota obrigatória, e o gate modela todo apoio como
# permanente (ver a nota de caráter em stage_06_scene.gd).
const _STAGE_06 := preload("res://stages/stage_06/stage_06_scene.gd")

func _stage_06_shaft() -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = _STAGE_06.SHAFT_RECT
	s.mouth_rect = _STAGE_06.SHAFT_MOUTH
	s.plat_depth = _STAGE_06.SHAFT_PLAT_DEPTH
	s.wall_plats = _STAGE_06.SHAFT_WALL_PLATS
	s.footholds  = _STAGE_06.SHAFT_FOOTHOLDS
	s.spikes     = []
	s.crumbles   = _STAGE_06.SHAFT_CRUMBLES
	return s

# Fase 07: mesma leitura direta das constantes `SHAFT_*` da fase. Sem espinho de
# espécie alguma (nem de face, nem sob baffle), por isso sem `spike_tex`: o perigo
# desta subida é a precisão do agarre — duas saliências longas e um vão alto.
const _STAGE_07 := preload("res://stages/stage_07/stage_07_scene.gd")

func _stage_07_shaft() -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = _STAGE_07.SHAFT_RECT
	s.mouth_rect = _STAGE_07.SHAFT_MOUTH
	s.plat_depth = _STAGE_07.SHAFT_PLAT_DEPTH
	s.wall_plats = _STAGE_07.SHAFT_WALL_PLATS
	s.footholds  = _STAGE_07.SHAFT_FOOTHOLDS
	s.spikes     = []
	s.crumbles   = _STAGE_07.SHAFT_CRUMBLES
	return s

# Fase 08: mesma leitura direta das constantes `SHAFT_*` da fase. Sem espinho de
# espécie alguma, por isso sem `spike_tex`. O entulho (`brittle_wall.gd`) NÃO entra
# aqui, e de propósito: ele se apaga sob o bot e este gate não o modela, então a
# subida da fase 08 põe o entulho onde MEDIDO no motor ele não come nenhum chute da
# rota (parede esquerda, y-224..-160, sob a laje da Plat3): bot e gate medem sempre o
# caso sem entulho. Um sólido sem topo pisável nunca facilita — só é neutro ou obstrui.
const _STAGE_08 := preload("res://stages/stage_08/stage_08_scene.gd")

func _stage_08_shaft() -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = _STAGE_08.SHAFT_RECT
	s.mouth_rect = _STAGE_08.SHAFT_MOUTH
	s.plat_depth = _STAGE_08.SHAFT_PLAT_DEPTH
	s.wall_plats = _STAGE_08.SHAFT_WALL_PLATS
	s.footholds  = _STAGE_08.SHAFT_FOOTHOLDS
	s.spikes     = []
	s.crumbles   = _STAGE_08.SHAFT_CRUMBLES
	return s

# Fase 05 (Galerix): o TOPO da coluna de updraft, y-800..-384. Não é um shaft novo
# de ponta a ponta: o empuxo da Z2 leva o player até SHAFT_BOTTOM e dali são 416px de
# wall jump. Interior 384 com baffle de 192 (vão livre 192), sem boca (sai por cima
# da parede direita, rente ao piso de pouso) e SEM tampa (`ceiling_gap` = interior).
# O fundo do envelope não é piso, é onde o vento solta. HIPÓTESE DE MODELAGEM, não
# medida: tratamos a fonte "fundo" da cadência como o player chegando ali com o pulo
# do empuxo; quem confirma que ele chega é o bot.
const _STAGE_05 := preload("res://stages/stage_05/stage_05_scene.gd")

func _stage_05_shaft() -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = _STAGE_05.SHAFT_RECT
	s.mouth_rect = _STAGE_05.SHAFT_MOUTH
	s.ceiling_gap = _STAGE_05.SHAFT_CEIL_GAP
	s.plat_depth = _STAGE_05.SHAFT_PLAT_DEPTH
	s.wall_plats = _STAGE_05.SHAFT_WALL_PLATS
	s.footholds  = _STAGE_05.SHAFT_FOOTHOLDS
	s.spikes     = []
	s.crumbles   = _STAGE_05.SHAFT_CRUMBLES
	return s

# ─── API do gate ──────────────────────────────────────────────────────────────

## Devolve as violações de `shaft`; vazio = ok.
## `allowed_jump_traps` = exceções DECLARADAS da folga de pulo, pares
## [apoio, kill]; ver `_subjects()`, onde cada uma vem com a medição que a
## justifica. Default vazio: quem não declara nada é medido por inteiro.
func check(shaft: ShaftSection, allowed_jump_traps: Array = []) -> Array[String]:
	var out: Array[String] = []
	var gap_err := shaft.ceiling_gap_error()
	if gap_err != "":
		out.append("ceiling_gap: %s" % gap_err)
	out.append_array(_check_wall_x(shaft))
	out.append_array(_check_grid(shaft))
	out.append_array(_check_tile_multiples(shaft))
	out.append_array(_check_clearance(shaft))
	out.append_array(_check_cadence(shaft))
	out.append_array(_check_headroom(shaft))
	out.append_array(_check_jump_clearance(shaft, allowed_jump_traps))
	out.append_array(_stale_jump_traps(shaft, allowed_jump_traps))
	return out

# Cadência vertical = ALCANCE, não continuidade de face. O climber não precisa de
# parede contínua entre dois apoios; precisa ALCANÇAR um ponto agarrável (ou apoio)
# e dali a face o carrega ao próximo. Modelo (métricas medidas):
#  · de um APOIO (entrada/fundo, topo de baffle, topo de saliência, topo de crumble)
#    sobe JUMP_RISE (117.6);
#  · de um ponto de PAREDE agarrável (lado L ou R, sem espinho `no_wall_grab` nem
#    laje de baffle daquele lado) sobe WALL_JUMP_RISE (127) por chute;
#  · só se sobe (descer é sempre possível e nunca ajuda a chegar mais alto);
#  · uma laje de baffle de um lado barra a subida de quem está naquele lado através
#    dela (quem está abaixo bate na face de baixo); o baffle que é o apoio de onde se
#    parte não se barra, pois sua laje fica abaixo do topo.
# Crumbles contam como apoios: o pouso é real (o colapso é 0.35s, de sobra para
# pular de novo).
# HORIZONTAL (regra única, 196 = MAX_JUMP_H, o alcance do pulo simples — mantida
# conservadora mesmo para chute de parede): em QUALQUER movimento (apoio→apoio,
# apoio→parede, parede→parede) a folga entre as bordas internas é <= 196; mesma
# parede = 0. Saliência rasa (64) num interior de 512 deixa 448: fora. Zigue-zague
# de parede nua só passa em shaft estreito (vão livre <= 196).
# Os fixtures zeram `mouth_rect`: o default de `ShaftSection` tem boca e deslocaria
# a saída (end.y da boca) em silêncio.
# Chutes de parede cruzando o shaft SÃO modelados (sob o limite horizontal de 196).
# DE PROPÓSITO NÃO modelado: o dash jump. Existe no jogo; omiti-lo deixa o gate mais
# ESTRITO, que é o lado seguro — falso alarme se adjudica barato, subida
# intransponível que passa não.
# Parte da ENTRADA (fundo do shaft) e precisa alcançar a SAÍDA
# (borda inferior da boca, ou o teto se não há boca). Entrada e saída são o que cada
# fase monta à mão. Falha só se a cadeia não chega: um degrau alto SEM ponto
# agarrável alcançável.
func _check_cadence(shaft: ShaftSection) -> Array[String]:
	var exit_y: float = shaft.mouth_rect.end.y if shaft.mouth_rect.size.y > 0.0 \
		else shaft.shaft_rect.position.y
	var floor_y := shaft.shaft_rect.end.y
	if exit_y >= floor_y:
		# Sem isto o laço de grade fica vazio e o próprio fundo "alcança" a saída.
		return ["cadence: saída (y%.0f) não está acima do fundo (y%.0f) — shaft malformado"
			% [exit_y, floor_y]]
	var xl := shaft.shaft_rect.position.x
	var xr := shaft.shaft_rect.end.x
	# Nó: [lado "L"/"R"/"M", y, subida, x0, x1] — x0..x1 é a extensão HORIZONTAL do
	# apoio ou ponto de parede. Baffle/saliência colam na própria parede e avançam
	# `plat_depth`/`FOOTHOLD_D` para dentro; crumble é [cx±w/2]; o fundo é o shaft
	# inteiro; ponto de parede é a linha da face. Todos os movimentos (apoio→apoio,
	# apoio→parede, parede→parede) obedecem a MESMA regra: folga horizontal entre as
	# duas extensões <= MAX_JUMP_H (0 se sobrepõem ou na mesma parede).
	var nodes: Array = []
	for bf in shaft.wall_plats:
		nodes.append(_wall_node(shaft, bf[1], bf[2] as float, JUMP_RISE, shaft.plat_depth))
	for f in shaft.footholds:
		nodes.append(_wall_node(shaft, f[3], (f[2] as float) - (f[4] as float) * 0.5,
			JUMP_RISE, ShaftSection.FOOTHOLD_D))
	for c in shaft.crumbles:
		var half: float = (c[3] as float) * 0.5
		nodes.append(["M", c[2] as float, JUMP_RISE, (c[1] as float) - half, (c[1] as float) + half])
	var y := ceilf(exit_y / _REACH_STEP) * _REACH_STEP
	while y <= floor_y:
		for side in ["L", "R"]:
			if _face_grabbable(shaft, side, y):
				nodes.append(_wall_node(shaft, side, y, WALL_JUMP_RISE, 0.0))
		y += _REACH_STEP
	nodes.sort_custom(func(a, b): return a[1] > b[1])   # de baixo (y maior) p/ cima
	var srcs: Array = [["M", floor_y, JUMP_RISE, xl, xr]]   # o fundo cobre o shaft todo
	var top_reached := floor_y
	for b in nodes:
		for a in srcs:
			if _can_reach(shaft, a, b):
				srcs.append(b)
				top_reached = minf(top_reached, b[1])
				break
	for a in srcs:
		if (a[1] as float) - (a[2] as float) <= exit_y + 0.001 \
				and not _slab_blocks(shaft, a[0], exit_y, a[1]):
			return []
	return ["cadence: subida trava em y%.0f (ponto mais alto alcançável); saída em y%.0f fora de alcance (pulo %.1f, chute %.0f, folga horizontal %.0f)"
		% [top_reached, exit_y, JUMP_RISE, WALL_JUMP_RISE, MAX_JUMP_H]]

# Nó colado à parede `side` (profundidade 0 = ponto de parede, só a linha da face).
func _wall_node(shaft: ShaftSection, side: String, y: float, rise: float, depth: float) -> Array:
	if side == "L":
		return ["L", y, rise, shaft.shaft_rect.position.x, shaft.shaft_rect.position.x + depth]
	return ["R", y, rise, shaft.shaft_rect.end.x - depth, shaft.shaft_rect.end.x]

# `a` (já alcançado) alcança `b`? Só se sobe; b cabe na subida de a; a laje do lado
# de a não barra; e a folga horizontal entre as extensões é <= MAX_JUMP_H.
func _can_reach(shaft: ShaftSection, a: Array, b: Array) -> bool:
	var ay: float = a[1]
	var by: float = b[1]
	if by > ay or by < ay - (a[2] as float):
		return false
	if by < ay and _slab_blocks(shaft, a[0], by, ay):
		return false
	var gap := maxf(0.0, maxf((a[3] as float) - (b[4] as float), (b[3] as float) - (a[4] as float)))
	return gap <= MAX_JUMP_H + 0.001

# Parede `side` agarrável em `y`: sem espinho no_wall_grab e sem laje de baffle
# daquela parede cobrindo o ponto (intervalos abertos).
func _face_grabbable(shaft: ShaftSection, side: String, y: float) -> bool:
	for sp in shaft.spikes:
		if sp[3] == side and y > (sp[2] as float) - (sp[4] as float) * 0.5 \
				and y < (sp[2] as float) + (sp[4] as float) * 0.5:
			return false
	for bf in shaft.wall_plats:
		if bf[1] == side and y > (bf[2] as float) and y < (bf[2] as float) + ShaftSection.PLAT_T:
			return false
	return true

# Subir de `from_y` até `to_y` (to_y < from_y) pela parede `side` atravessa alguma
# laje de baffle daquele lado? Pontos "M" (fundo/crumbles) não têm lado.
func _slab_blocks(shaft: ShaftSection, side: String, to_y: float, from_y: float) -> bool:
	if side == "M":
		return false
	for bf in shaft.wall_plats:
		if bf[1] != side:
			continue
		var t: float = bf[2]
		if t < from_y and t + ShaftSection.PLAT_T > to_y:
			return true
	return false

# `wall_x` nas tabelas de saliências e espinhos é redundante com `shaft_rect` +
# `side`. A redundância é deliberada (deixa colar as linhas da fase 01 sem
# reescrever), mas um campo redundante que ninguém confere é PIOR que campo
# nenhum: um typo, ou um `shaft_rect` redimensionado sem atualizar as linhas,
# faria `_check_clearance` descartar a projeção em silêncio — e a peça ainda
# assim construiria a geometria a partir desse `wall_x` errado.
func _check_wall_x(shaft: ShaftSection) -> Array[String]:
	var out: Array[String] = []
	for table: Array in [shaft.footholds, shaft.spikes]:
		for row in table:
			var expected := shaft.wall_face_x(row[3])
			if not is_equal_approx(row[1], expected):
				out.append("wall_x: %s tem wall_x %.0f, mas a face %s do envelope é %.0f"
					% [row[0], row[1], row[3], expected])
	return out

# Topos SEMPRE ≡ 32 (mod 64): as células de junção caem exatas no grid da parede.
# Exceções deliberadas (herdadas da fase 01):
#  · espinho cujo topo é flush com o teto do shaft (não há junção a alinhar);
#  · crumbles — pousos transitórios, deslocados à mão por playtest.
func _check_grid(shaft: ShaftSection) -> Array[String]:
	var out: Array[String] = []
	var ceil_y := shaft.shaft_rect.position.y
	for bf in shaft.wall_plats:
		if not _on_grid(bf[2]):
			out.append("grid: baffle %s topo %.0f não ≡32 (mod 64)" % [bf[0], bf[2]])
	for f in shaft.footholds:
		var top: float = f[2] - (f[4] as float) * 0.5
		if not _on_grid(top):
			out.append("grid: saliência %s topo %.0f não ≡32 (mod 64)" % [f[0], top])
	for sp in shaft.spikes:
		var top: float = sp[2] - (sp[4] as float) * 0.5
		if is_equal_approx(top, ceil_y):
			continue   # flush no teto do shaft
		if not _on_grid(top):
			out.append("grid: espinho %s topo %.0f não ≡32 (mod 64)" % [sp[0], top])
	return out

# Os desenhos de tile escolhem células por divisão inteira do tamanho, e um
# tamanho fora do múltiplo some silenciosamente com a última fileira/coluna:
# `_draw_wall_plat` conta `plat_depth / 64`, `_draw_crumble_tiles` conta `w / 64`
# e `_draw_foothold_tiles` conta `h / 32` (grade de meia-célula).
func _check_tile_multiples(shaft: ShaftSection) -> Array[String]:
	var out: Array[String] = []
	if not is_zero_approx(fposmod(shaft.plat_depth, 64.0)):
		out.append("tile: plat_depth %.0f não é múltiplo de 64 (baffle perde coluna no desenho)"
			% shaft.plat_depth)
	for c in shaft.crumbles:
		if not is_zero_approx(fposmod(c[3] as float, 64.0)):
			out.append("tile: crumble %s tem w %.0f, não múltiplo de 64" % [c[0], c[3]])
	for f in shaft.footholds:
		if not is_zero_approx(fposmod(f[4] as float, 32.0)):
			out.append("tile: saliência %s tem h %.0f, não múltiplo de 32" % [f[0], f[4]])
	return out

func _on_grid(top: float) -> bool:
	return is_equal_approx(fposmod(top, 64.0), 32.0)

# Vão livre horizontal por faixa de y: varre em passos de 32px de y_top a y_bot
# (inclusive), calcula o vão livre em cada amostra COM projeção (largura do seg
# menos a profundidade de cada projeção que cobre aquele y) e usa o PIOR CASO.
# Falha se o mínimo < MIN_CLEAR_H. Amostras sem projeção não entram no pior caso —
# para elas vale só a largura de passagem do seg (≥ MIN_PASS_W).
func _check_clearance(shaft: ShaftSection) -> Array[String]:
	var out: Array[String] = []
	var projs := _projections(shaft)
	for rect: Rect2 in [shaft.shaft_rect, shaft.mouth_rect]:
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			continue
		var yt := rect.position.y
		var yb := rect.end.y
		var xl := rect.position.x
		var xr := rect.end.x
		if xr - xl < MIN_PASS_W:
			out.append("pass_w: largura %.0fpx < %.0f no seg y[%.0f-%.0f]"
				% [xr - xl, MIN_PASS_W, yt, yb])
		var worst_clear := INF
		var worst_y := yt
		var sample_y := yt
		while sample_y <= yb + 0.001:
			var left := xl
			var right := xr
			var covered := false
			for p in projs:
				var pcy: float = p[1]
				var ph: float  = p[2]
				if absf(pcy - sample_y) > ph * 0.5:
					continue   # projeção não cobre este y
				if p[0] < xl or p[0] > xr:
					continue   # projeção de outra parede (fora deste seg)
				covered = true
				if p[3] == "L":
					left = maxf(left, p[0] + (p[4] as float))
				else:
					right = minf(right, p[0] - (p[4] as float))
			var clear := right - left
			if covered and clear < worst_clear:
				worst_clear = clear
				worst_y = sample_y
			sample_y += _SAMPLE_STEP
		if worst_clear < MIN_CLEAR_H:
			out.append("clear: vão livre %.0fpx < %.0f no seg y[%.0f-%.0f] (pior em y=%.0f)"
				% [worst_clear, MIN_CLEAR_H, yt, yb, worst_y])
	return out

# Projeções: [wall_x, cy, h, side, depth, nó] — todas derivadas de `ShaftSection`.
# O índice 5 é o nome do nó que a peça constrói para aquela projeção: é por ele
# que `_test_projection_model_matches_built_geometry` confere o MODELO contra a
# geometria de verdade (ver nota lá).
func _projections(shaft: ShaftSection) -> Array:
	var projs: Array = []
	for f in shaft.footholds:
		projs.append([f[1], f[2], f[4], f[3], ShaftSection.FOOTHOLD_D, f[0]])
	for sp in shaft.spikes:
		projs.append([sp[1], sp[2], sp[4], sp[3], ShaftSection.spike_depth(sp[3]), sp[0]])
	for bf in shaft.wall_plats:
		var wall_x: float = shaft.wall_face_x(bf[1])
		# baffle: colisão [top, top + PLAT_T]
		projs.append([wall_x, bf[2] + ShaftSection.PLAT_T * 0.5, ShaftSection.PLAT_T,
			bf[1], shaft.plat_depth, bf[0]])
		if bf[3]:
			# Tira de espinhos sob a plat: kill em [top + STRIP_DROP, +STRIP_D]
			# (hoje top+57..top+89). Profundidade = plat_depth: a tira conta da
			# parede até a borda interna, pois o corredor de montaria junto à
			# parede não é passagem.
			var band := ShaftSection.strip_band(bf[2])
			projs.append([wall_x, band.x, band.y, bf[1], shaft.plat_depth,
				"%sSpikesHurt" % bf[0]])
	return projs

## "" = ok. Texto = as tabelas do sujeito denunciam layout que não carregou.
## Saliência vazia só passa no sujeito que DECLARA não ter (`expects_footholds`
## false); nos outros continua sendo falha, que é o detector de regressão.
func _subject_guard_error(subj: Dictionary) -> String:
	var shaft: ShaftSection = subj["shaft"]
	if shaft.wall_plats.is_empty():
		return "tabela de baffles vazia (layout não carregou?)"
	if shaft.footholds.is_empty() and bool(subj.get("expects_footholds", true)):
		return "tabela de saliências vazia, mas o sujeito declara ter saliência (layout não carregou?)"
	# `rests_are_baffles`: o sujeito DECLARA que os descansos são os próprios baffles
	# (fase 05: UM baffle em 416px, sem saliência nem crumble; a subida real é a face
	# R livre, validada só pelo bot). A tabela de baffles
	# vazia já foi barrada acima, então o detector de "layout não carregou" continua
	# de pé; só a exigência de um descanso EXTRA é dispensada, e só a quem declara.
	if shaft.footholds.is_empty() and shaft.crumbles.is_empty() \
			and not bool(subj.get("rests_are_baffles", false)):
		return "sem saliência E sem crumble: a subida não tem um único descanso (layout não carregou?)"
	return ""

# ─── Folga de pé (headroom) ───────────────────────────────────────────────────
# O que NENHUMA outra checagem deste gate via: `_check_clearance` mede vão livre
# HORIZONTAL e `_check_cadence` mede alcance; nenhuma das duas sabe se dá para
# FICAR EM PÉ num apoio. Um crumble ou uma saliência 64px acima de um baffle
# entala o player contra a base dela — subida injogável, zero teste vermelho.
# Regra: em todo apoio, a folga vertical até o sólido mais baixo ACIMA dele, na
# faixa x que a cápsula ocupa, é >= BODY_H.
# Tira de espinho sob baffle CONTA, embora não seja corpo sólido: ver a nota em
# `_solid_rects`. O kill pendura ~25px abaixo da rocha, então ele é o teto.
#
# LIMITES CONHECIDOS DESTE INSTRUMENTO (ditos aqui para quem for ler a seguir):
#  · O FUNDO do envelope fica DE FORA, de propósito. Ele não é piso — a entrada é
#    geometria que cada fase monta à mão (`shaft_rect.end.y` é só a boca de
#    baixo), e na fase 02, p.ex., o piso real está 352px abaixo dele. Medir dali
#    daria falha falsa. Consequência: **nada aqui mede a folga do piso de ENTRADA
#    até o baffle ou o crumble mais baixo** — essa conta é responsabilidade da
#    fase, e cada tarefa do rollout a carrega no seu próprio relatório.
#  · O TOPO de um espinho de face é sólido mas NÃO entra como apoio, então ficar
#    em pé sobre um espinho de face não é checado. Em princípio ninguém fica: o
#    bloco é `no_wall_grab` e tem 32px de largura, e encostar nele mata pela
#    Area2D. Se alguma fase vier a usar espinho de face como pouso, esta regra
#    precisa de um apoio novo em `_supports`.
const BODY_H         := 80.0   # altura do corpo do player (cápsula 40×80)
const CAPSULE_HALF_W := 20.0   # meia largura da cápsula
const _HEADROOM_STEP := 8.0    # grade de amostragem em x

## [nome, x0, x1, y_top, y_bot] de cada SÓLIDO que a peça constrói no envelope.
## Derivado das MESMAS constantes que `_build_collision` usa — nada redigitado.
## Tira de espinho sob baffle fica fora: `_add_spikes_under` só cria Area2D de
## kill e sprite, nenhum corpo sólido (matar quem passa por baixo é outro
## assunto, não entalamento).
func _solid_rects(shaft: ShaftSection) -> Array:
	var xl := shaft.shaft_rect.position.x
	var xr := shaft.shaft_rect.end.x
	var b_top := shaft.shaft_rect.position.y
	var out: Array = []
	var gap := shaft.effective_ceiling_gap()
	var i := 0
	for sp: Array in [[xl, minf(gap.x, xr)], [maxf(gap.y, xl), xr]]:
		if (sp[1] as float) - (sp[0] as float) > 0.0:
			i += 1
			out.append(["Shaft_TopCap%d" % i, sp[0], sp[1], b_top - ShaftSection.CAP_T, b_top])
	# Parede esquerda da boca: só existe quando a boca NÃO é alinhada à esquerda
	# (mesma condição de `_build_side_walls`). Desce até o topo do corpo, logo é o
	# "acima" de quem está no baffle mais alto do lado da boca.
	if shaft.mouth_rect.size.y > 0.0 and not is_equal_approx(shaft.mouth_rect.position.x, xl):
		out.append(["Mouth_Wall_L", shaft.mouth_rect.position.x - ShaftSection.WALL_T,
			shaft.mouth_rect.position.x, shaft.mouth_rect.position.y, b_top])
	for bf in shaft.wall_plats:
		var bx0: float = xl if bf[1] == "L" else xr - shaft.plat_depth
		out.append([bf[0], bx0, bx0 + shaft.plat_depth,
			bf[2], (bf[2] as float) + ShaftSection.PLAT_T])
		if bf[3]:
			# Tira de espinhos sob o baffle. NÃO é corpo sólido (`_add_spikes_under`
			# cria só Area2D de kill + sprite), mas para FOLGA DE PÉ ela é um teto
			# pior que a base do baffle: a faixa de kill vai de top+STRIP_DROP a
			# +STRIP_D (hoje top+57..top+89) e a base da laje está em top+PLAT_T
			# (top+64), ou seja o kill PENDURA ~25px ABAIXO da rocha. Sem esta
			# entrada, um apoio 80-104px sob um baffle espinhado passa na regra
			# com a cabeça do player DENTRO da zona de morte — layout de morte
			# invisível embarcando verde. O limite inferior da faixa é o teto
			# efetivo, e só na faixa x da tira: fora dela a base do baffle volta a
			# ser o teto de verdade.
			var band := ShaftSection.strip_band(bf[2])
			var sx: float = ShaftSection.strip_x0(bf[1], bx0, shaft.plat_depth)
			out.append(["%sSpikesHurt" % bf[0], sx, sx + ShaftSection.STRIP_W,
				band.x - band.y * 0.5, band.x + band.y * 0.5])
	for f in shaft.footholds:
		var fx0: float = (f[1] as float) if f[3] == "L" else (f[1] as float) - ShaftSection.FOOTHOLD_D
		out.append([f[0], fx0, fx0 + ShaftSection.FOOTHOLD_D,
			(f[2] as float) - (f[4] as float) * 0.5, (f[2] as float) + (f[4] as float) * 0.5])
	for sp2 in shaft.spikes:
		var scx: float = (sp2[1] as float) + (ShaftSection.SPIKE_EMBED_L if sp2[3] == "L" \
				else -ShaftSection.SPIKE_EMBED_R)
		out.append([sp2[0], scx - ShaftSection.SPIKE_W * 0.5, scx + ShaftSection.SPIKE_W * 0.5,
			(sp2[2] as float) - (sp2[4] as float) * 0.5, (sp2[2] as float) + (sp2[4] as float) * 0.5])
	for c in shaft.crumbles:
		var half: float = (c[3] as float) * 0.5
		out.append([c[0], (c[1] as float) - half, (c[1] as float) + half,
			c[2], (c[2] as float) + ShaftSection.CRUMBLE_T])
	return out

## [nome, x0, x1, topo] de cada APOIO em que o player pode ficar em pé.
func _supports(shaft: ShaftSection) -> Array:
	var xl := shaft.shaft_rect.position.x
	var xr := shaft.shaft_rect.end.x
	var out: Array = []
	for bf in shaft.wall_plats:
		var bx0: float = xl if bf[1] == "L" else xr - shaft.plat_depth
		out.append([bf[0], bx0, bx0 + shaft.plat_depth, bf[2]])
	for f in shaft.footholds:
		var fx0: float = (f[1] as float) if f[3] == "L" else (f[1] as float) - ShaftSection.FOOTHOLD_D
		out.append([f[0], fx0, fx0 + ShaftSection.FOOTHOLD_D,
			(f[2] as float) - (f[4] as float) * 0.5])
	for c in shaft.crumbles:
		var half: float = (c[3] as float) * 0.5
		out.append([c[0], (c[1] as float) - half, (c[1] as float) + half, c[2]])
	return out

func _check_headroom(shaft: ShaftSection) -> Array[String]:
	var out: Array[String] = []
	var solids := _solid_rects(shaft)
	for sup: Array in _supports(shaft):
		var sname: String = sup[0]
		var sx0: float = sup[1]
		var sx1: float = sup[2]
		var top: float = sup[3]
		if sx1 - sx0 < CAPSULE_HALF_W * 2.0:
			out.append("headroom: apoio %s tem %.0fpx de largura, menos que a cápsula (%.0f)"
				% [sname, sx1 - sx0, CAPSULE_HALF_W * 2.0])
			continue
		var worst := INF
		var worst_x := sx0
		var worst_by := ""
		var x := sx0 + CAPSULE_HALF_W
		while x <= sx1 - CAPSULE_HALF_W + 0.001:
			for sol: Array in solids:
				if sol[0] == sname:
					continue
				var y_bot: float = sol[4]
				if y_bot > top + 0.001:
					continue   # não está ACIMA do apoio
				# Sobreposição ESTRITA com a cápsula: encostar na borda não entala.
				if (sol[2] as float) <= x - CAPSULE_HALF_W + 0.001 \
						or (sol[1] as float) >= x + CAPSULE_HALF_W - 0.001:
					continue
				var clear := top - y_bot
				if clear < worst:
					worst = clear
					worst_x = x
					worst_by = sol[0]
			x += _HEADROOM_STEP
		if worst < BODY_H - 0.001:
			out.append("headroom: em pé no apoio %s sobram %.0fpx até %s (x%.0f); o corpo do player tem %.0f"
				% [sname, worst, worst_by, worst_x, BODY_H])
	return out

# ─── Folga de PULO sobre faixa de kill ────────────────────────────────────────
# `_check_headroom` mede quem está EM PÉ. Não basta quando o que pende acima é
# uma FAIXA DE KILL e não rocha: bater a cabeça em rocha custa o pulo, bater numa
# tira de espinhos custa a vida. Em pé num apoio de topo T a origem fica em T−80
# e o pulo simples sobe JUMP_RISE, logo a cabeça chega a T − BODY_H − JUMP_RISE;
# ela não pode entrar na faixa de kill que pende acima.
#
# ISTO FOI MEDIDO, NÃO DEDUZIDO: a fase 04 nasceu com a cadência de 256 da fase
# 02, que lá é legal porque a fase 02 não tem espinho nenhum. Com a tira ligada,
# porém, o bot da fase 04 morreu ao simplesmente PULAR em pé na Plat2, sob a tira
# da Plat3 (died@8784,−77), com a folga de pé marcando 167px e todo o gate verde.
#
# A conta, do topo T do apoio ao FUNDO da faixa de kill acima dele:
#     T − fundo_do_kill >= BODY_H + JUMP_RISE = 197.6px
# Para uma tira sob baffle de topo U o fundo do kill é U + STRIP_DROP + STRIP_D,
# então a cadência mínima entre os dois TOPOS vira
#     STRIP_DROP + STRIP_D + BODY_H + JUMP_RISE = 57 + 32 + 80 + 117.6 = 286.6px
# (⇒ 320 no grid de 64). Em pé, a origem MEDIDA no motor fica em T−82 e não
# T−BODY_H: 2px a mais de folga real. O gate usa a constante, que é o lado seguro.
# Só vale para faixa de KILL: rocha sólida acima segue medida por BODY_H — bater a
# cabeça em pedra custa o pulo, bater em espinho custa a vida.
#
# AS DUAS FORMAS DE KILL. `_kill_rects` cobre a tira sob baffle E o espinho de
# FACE (`shaft.spikes`). A primeira versão desta regra filtrava pelo sufixo do nó
# da tira e era CEGA para espinho de face; as fases 06/07/08 ainda vão nascer, e
# qualquer uma que puser um espinho de face acima de um apoio embarcaria
# exatamente a morte que o bot da fase 04 pagou para achar.
#
# ─── POR QUE A REGRA TEM DOIS NÍVEIS (não relitigar: foi medido) ──────────────
# Cobrir espinho de face obrigou a repensar o MODELO EM X, porque "inseguro se
# QUALQUER ponto de pé fica sob o kill" reprova a fase 01 inteira. A causa é
# geométrica: um espinho de face avança só `embed + SPIKE_HURT_W/2` (~28-33px) da
# parede, então ele SEMPRE raspa a borda encostada na parede de qualquer apoio
# preso àquela MESMA parede. Medido na fase 01, contando pontos de pé de 8 em 8:
#     Z4WallPlat2/3/4/5 (256px de largura): 4 a 5 pontos mortais de 28
#     Z4Foot2            (64px de largura): 4 pontos mortais de 4
# Três modelos foram pesados:
#  1. "só falha se NENHUM ponto de pé é seguro" — permissivo no lugar errado: NÃO
#     teria pego a morte da fase 04 (a Plat2 tinha 184px de faixa segura e o bot
#     morreu mesmo assim, porque pulou onde pousou). É o único caso que esta
#     regra existe para pegar.
#  2. modelo estrito + cinco exceções na fase 01 — cinco lugares onde um defeito
#     de verdade se esconde, e proíbe por construção a linguagem de desenho da
#     fase 01 (espinho de face acima de baffle da mesma parede).
#  3. DOIS NÍVEIS, adotado: é a distinção física que a medição expôs. Uma faixa de
#     kill no MEIO da área de pé (a tira de 128px no miolo de um baffle de 384, na
#     fase 04) é outra coisa que uma lasca de ~30px encostada na parede (o espinho
#     de face da fase 01).
# Níveis:
#  · NÍVEL A, falha dura: nenhum ponto de pé do apoio é seguro.
#  · NÍVEL B, falha: a faixa insegura não está confinada a uma LASCA DE BORDA —
#    ou ela não encosta em nenhuma das duas pontas da área de pé (está no meio),
#    ou é mais larga do que uma projeção colada à parede consegue produzir.
# A largura da lasca NÃO é um número escolhido: é o máximo que um kill colado na
# parede alcança em centros de cápsula, derivado de `ShaftSection`
# (`_edge_sliver_w`). Passar disso já não é "a borda junto à parede". Não há risco
# de ela ter sido ajustada para caber no conteúdo existente: as entradas são
# constantes da engine, e uma tira sob baffle tem STRIP_W = 128px de largura, ou
# seja quase o quádruplo — tira NENHUMA é absolvida como lasca, em fase alguma.
# Suas duas fronteiras estão pinadas em `_test_jump_clearance_sliver_boundary`.
#
# FALSOS ALARMES ACEITOS do nível B, para quem for montar a próxima fase: ele
# acusa (a) uma tira de 128px na ponta LIVRE de um baffle largo, mesmo com o lado
# da parede inteiro limpo, e (b) um espinho de face no meio da área de pé de um
# baffle largo. Os dois erram para o lado seguro, e o conserto NÃO é afrouxar a
# regra: é declarar a exceção no sujeito, em `_subjects()`, com a medição ao lado
# (apoio, kill, nível e folga). Uma exceção vale enquanto aquela medição for
# verdade — mudou o layout, `_stale_jump_traps` reprova o sujeito.

## [nome, x0, x1, y_top, y_bot] de cada ÁREA DE KILL que a peça constrói. São DUAS
## formas, e cobrir só uma era o buraco da primeira versão desta regra:
##  · tira sob baffle (`_add_spikes_under`) — nó "<baffle>SpikesHurt", faixa
##    `strip_band`, largura STRIP_W a partir de `strip_x0`;
##  · espinho de FACE (`_add_spike_face`) — nó "<espinho>Hurt", faixa = a própria
##    linha da tabela, e largura SPIKE_HURT_W (o kill é MAIS LARGO que o bloco
##    sólido de SPIKE_W; medir pelo sólido subestimaria o alcance do kill).
## Tudo derivado de `ShaftSection`: nenhum offset redigitado aqui.
func _kill_rects(shaft: ShaftSection) -> Array:
	var xl := shaft.shaft_rect.position.x
	var xr := shaft.shaft_rect.end.x
	var out: Array = []
	for bf in shaft.wall_plats:
		if not bf[3]:
			continue
		var bx0: float = xl if bf[1] == "L" else xr - shaft.plat_depth
		var band := ShaftSection.strip_band(bf[2])
		var sx: float = ShaftSection.strip_x0(bf[1], bx0, shaft.plat_depth)
		out.append(["%sSpikesHurt" % bf[0], sx, sx + ShaftSection.STRIP_W,
			band.x - band.y * 0.5, band.x + band.y * 0.5])
	for sp in shaft.spikes:
		var cx: float = (sp[1] as float) + (ShaftSection.SPIKE_EMBED_L if sp[3] == "L" \
				else -ShaftSection.SPIKE_EMBED_R)
		out.append(["%sHurt" % sp[0],
			cx - ShaftSection.SPIKE_HURT_W * 0.5, cx + ShaftSection.SPIKE_HURT_W * 0.5,
			(sp[2] as float) - (sp[4] as float) * 0.5,
			(sp[2] as float) + (sp[4] as float) * 0.5])
	return out

## Largura máxima, em CENTROS de cápsula, que um kill colado na parede consegue
## tornar insegura. É DERIVADA, não escolhida: o espinho de face alcança
## `embed + SPIKE_HURT_W/2` para dentro do shaft a partir da face, e o centro de
## cápsula mais externo da área de pé já está recuado CAPSULE_HALF_W da face (é o
## próprio `lo`/`hi`). O recorte na ponta cancela uma das meias cápsulas, então a
## conta NÃO leva `+ CAPSULE_HALF_W` outra vez: 13 + 20 = 33px, que é o pior caso
## medido na fase 01 (33 na parede R, 28 na L). Pinada pelas duas fixtures de
## fronteira em `_test_jump_clearance_sliver_boundary`.
func _edge_sliver_w() -> float:
	var embed: float = maxf(ShaftSection.SPIKE_EMBED_L, ShaftSection.SPIKE_EMBED_R)
	return embed + ShaftSection.SPIKE_HURT_W * 0.5

## Violações da folga de pulo em forma ESTRUTURADA
## ({support, kill, tier, clear, …}). Estruturado e não texto porque a exceção
## declarada precisa casar com NÍVEL e MEDIDA, não com um pedaço de frase.
func _jump_violations(shaft: ShaftSection) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var need := BODY_H + JUMP_RISE
	var sliver := _edge_sliver_w()
	var eps := 0.001
	for sup: Array in _supports(shaft):
		var sname: String = sup[0]
		var top: float = sup[3]
		var lo: float = (sup[1] as float) + CAPSULE_HALF_W   # centro de cápsula mais à esquerda
		var hi: float = (sup[2] as float) - CAPSULE_HALF_W   # idem à direita
		if hi < lo:
			continue   # apoio mais estreito que a cápsula: já acusado por _check_headroom
		for kill: Array in _kill_rects(shaft):
			var band_bot: float = kill[4]
			if band_bot > top + eps:
				continue   # não está ACIMA do apoio
			var clear := top - band_bot
			if clear >= need - eps:
				continue   # o pulo passa longe da faixa
			# Centros de cápsula inseguros: aqueles cujo corpo sobrepõe o kill.
			var u0: float = maxf(lo, (kill[1] as float) - CAPSULE_HALF_W)
			var u1: float = minf(hi, (kill[2] as float) + CAPSULE_HALF_W)
			if u1 <= u0 + eps:
				continue   # nenhum ponto de pé do apoio fica sob o kill
			var no_safe: bool = u0 <= lo + eps and u1 >= hi - eps
			var touches_edge: bool = u0 <= lo + eps or u1 >= hi - eps
			var width := u1 - u0
			if not no_safe and touches_edge and width <= sliver + eps:
				continue   # NÍVEL B absolvido: lasca estreita numa borda, meio limpo
			out.append({
				"support": sname, "kill": kill[0] as String,
				"tier": "jump/A" if no_safe else "jump/B",
				"clear": clear, "width": width, "stand": hi - lo,
				"top": top, "band_bot": band_bot, "need": need,
				"middle": not touches_edge,
			})
	return out

func _jump_msg(v: Dictionary) -> String:
	if v["tier"] == "jump/A":
		return "jump/A: nenhum ponto de pé do apoio %s (topo %.0f, %.0fpx de pé) escapa de %s (fundo %.0f): folga %.0f de %.1f" \
			% [v["support"], v["top"], v["stand"], v["kill"], v["band_bot"], v["clear"], v["need"]]
	return "jump/B: em %s (topo %.0f) a faixa de kill de %s (fundo %.0f) ocupa %.0fpx da área de pé (%.0fpx)%s: folga %.0f de %.1f" \
		% [v["support"], v["top"], v["kill"], v["band_bot"], v["width"], v["stand"],
		" NO MEIO" if v["middle"] else "", v["clear"], v["need"]]

## Tolerância, em px, ao casar a folga MEDIDA de uma exceção com a real. Aperta de
## propósito: a exceção registra UMA medição, e mudou de valor ⇒ mudou o caso.
const _TRAP_TOL := 0.5

## A exceção só cobre a violação se casar nos QUATRO campos. Casar só por nome
## (apoio+kill) silenciava qualquer severidade: uma geometria que piorasse de
## nível B para A, ou que dobrasse a folga, seguia calada sob a mesma linha.
func _trap_covers(allowed: Array, v: Dictionary) -> bool:
	for t: Dictionary in allowed:
		if t["support"] == v["support"] and t["kill"] == v["kill"] \
				and t["tier"] == v["tier"] \
				and absf((t["clear"] as float) - (v["clear"] as float)) <= _TRAP_TOL:
			return true
	return false

## `allowed` = exceções DECLARADAS, dicionários
## {support, kill, tier, clear}: apoio, kill, NÍVEL esperado e folga MEDIDA. Ver
## `_subjects()`, onde cada uma vem com a medição que a justifica.
func _check_jump_clearance(shaft: ShaftSection, allowed: Array = []) -> Array[String]:
	var out: Array[String] = []
	for v: Dictionary in _jump_violations(shaft):
		if _trap_covers(allowed, v):
			continue
		out.append(_jump_msg(v))
	return out

## Exceções declaradas que já não descrevem a realidade — sumiram, ou mudaram de
## nível ou de folga. Uma exceção é o registro de UMA medição e deve parar de
## valer no instante em que a medição deixa de ser verdade; senão apodrece em
## silenciador permanente. O sujeito falha até alguém remedir e reescrever.
func _stale_jump_traps(shaft: ShaftSection, allowed: Array) -> Array[String]:
	var out: Array[String] = []
	if allowed.is_empty():
		return out
	var raw := _jump_violations(shaft)
	for t: Dictionary in allowed:
		var real: Dictionary = {}
		for v: Dictionary in raw:
			if v["support"] == t["support"] and v["kill"] == t["kill"]:
				real = v
		if real.is_empty():
			out.append("jump: exceção declarada [%s, %s] não corresponde a nenhuma violação — retire-a"
				% [t["support"], t["kill"]])
		elif real["tier"] != t["tier"]:
			out.append("jump: exceção declarada [%s, %s] diz %s, mas a violação real é %s — remeça e reescreva a justificativa"
				% [t["support"], t["kill"], t["tier"], real["tier"]])
		elif absf((real["clear"] as float) - (t["clear"] as float)) > _TRAP_TOL:
			out.append("jump: exceção declarada [%s, %s] diz folga %.0f, mas a violação real é %.0f — remeça e reescreva a justificativa"
				% [t["support"], t["kill"], t["clear"], real["clear"]])
	return out

# ─── Testes ───────────────────────────────────────────────────────────────────

var _fails := 0

func _ready() -> void:
	_test_subjects_clean()
	_test_closed_gap_is_caught()
	_test_off_grid_top_is_caught()
	_test_wall_x_mismatch_is_caught()
	_test_sealed_ceiling_is_caught()
	_test_tile_multiple_is_caught()
	_test_cadence_rule()
	_test_setup_keeps_climb_walls_grabbable()
	_test_offset_mouth_and_explicit_ceiling_gap()
	_test_projection_model_matches_built_geometry()
	_test_subject_guard_requires_footholds()
	_test_headroom_rule()
	_test_headroom_counts_spikes_under()
	_test_jump_clearance_over_kill_band()
	_test_jump_clearance_over_face_spike()
	_test_jump_clearance_two_tiers()
	_test_jump_clearance_sliver_boundary()
	_test_stale_jump_trap_is_caught()
	_test_stage04_original_death_still_caught()
	_test_respawn_on_entry_side()
	if _fails > 0:
		get_tree().quit(1)
		return
	print("ALL TESTS PASSED")
	get_tree().quit(0)

func _fail(msg: String) -> void:
	_fails += 1
	print("FAIL: %s" % msg)

# Shaft mínimo e legal, para os fixtures que medem UMA regra de cada vez.
# Interior 448 com baffle de 256 = o envelope playtestado da fase 01.
func _plain_shaft() -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = Rect2(0.0, -576.0, 448.0, 1024.0)
	s.mouth_rect = Rect2(352.0, -960.0, 96.0, 384.0)
	s.plat_depth = 256.0
	s.wall_plats = [["Plat1", "L", 352.0, false], ["Plat2", "R", 32.0, false]]
	s.footholds = [["Foot1", 448.0, 224.0, "R", 64.0]]
	s.crumbles = []
	s.spikes = []
	return s

# O guarda de sujeito é um DETECTOR DE REGRESSÃO: esvaziar `SHAFT_FOOTHOLDS` de
# uma fase que tem saliência não é pego por mais nada (a cadência fecha só com
# parede + baffle num vão de 192, como o fixture de zigue-zague nu mostra, e as
# projeções seguem não-vazias por causa dos baffles). Este fixture prova que o
# relaxamento feito pela fase 02 NÃO apagou o detector das outras.
func _test_subject_guard_requires_footholds() -> void:
	var shaft := _plain_shaft()
	shaft.crumbles = [["C1", 224.0, 160.0, 128.0]]   # tem crumble: o outro ramo do guarda não dispara
	shaft.footholds = []
	var strict := _subject_guard_error({"name": "x", "shaft": shaft, "expects_footholds": true})
	if strict == "":
		_fail("guarda: saliência vazia num sujeito que DECLARA ter saliência passou")
	else:
		print("PASS: guarda — saliência vazia em sujeito com expects_footholds ⇒ falha (%s)" % strict)
	var lax := _subject_guard_error({"name": "x", "shaft": shaft, "expects_footholds": false})
	if lax != "":
		_fail("guarda: sujeito que declara NÃO ter saliência foi reprovado (%s)" % lax)
	else:
		print("PASS: guarda — expects_footholds=false aceita tabela de saliência vazia")
	# E o default continua ESTRITO: sujeito novo que esqueça a chave é tratado como
	# quem tem saliência, não como quem não tem.
	if _subject_guard_error({"name": "x", "shaft": shaft}) == "":
		_fail("guarda: default de expects_footholds não é estrito")
	else:
		print("PASS: guarda — default de expects_footholds é estrito")
	# Sem footholds E sem crumbles: só passa quem declara `rests_are_baffles`.
	shaft.crumbles = []
	if _subject_guard_error({"name": "x", "shaft": shaft, "expects_footholds": false}) == "":
		_fail("guarda: sem saliência e sem crumble passou sem declarar rests_are_baffles")
	elif _subject_guard_error({"name": "x", "shaft": shaft, "expects_footholds": false,
			"rests_are_baffles": true}) != "":
		_fail("guarda: rests_are_baffles não dispensou o descanso extra")
	else:
		print("PASS: guarda — sem saliência/crumble só passa com rests_are_baffles declarado")
	shaft.wall_plats = []
	if _subject_guard_error({"name": "x", "shaft": shaft, "expects_footholds": false,
			"rests_are_baffles": true}) == "":
		_fail("guarda: rests_are_baffles dispensou a tabela de baffles vazia")
	else:
		print("PASS: guarda — rests_are_baffles não dispensa a tabela de baffles")
	shaft.free()

# Folga de pé: 80px é a altura do corpo. 64 entala, 96 não. O crumble tem 32px de
# espessura, então o topo dele fica (folga + 32) acima do topo do baffle.
func _test_headroom_rule() -> void:
	for case: Array in [[64.0, true], [96.0, false]]:
		var want_clear: float = case[0]
		var must_fail: bool = case[1]
		var shaft := _plain_shaft()
		# Crumble sobre a FAIXA X da Plat1 (0..256), fora do alcance da cápsula
		# colada na parede: centro 160 ⇒ 96..224.
		shaft.crumbles = [["C1", 160.0, 352.0 - want_clear - ShaftSection.CRUMBLE_T, 128.0]]
		var v := _check_headroom(shaft)
		var caught := false
		for msg: String in v:
			if msg.contains("Plat1"):
				caught = true
		if caught != must_fail:
			_fail("headroom: folga de %.0fpx em cima da Plat1 %s" % [want_clear,
				"passou (devia falhar)" if must_fail else "falhou (devia passar)"])
		else:
			print("PASS: headroom — folga de %.0fpx sobre o apoio ⇒ %s"
				% [want_clear, "falha" if must_fail else "ok"])
		shaft.free()

# A tira de espinhos sob baffle NÃO é corpo sólido, e foi por isso que ela ficou
# fora da folga de pé na primeira versão desta regra. Errado: o kill vai de
# top+STRIP_DROP a +STRIP_D (top+57..top+89) enquanto a base da laje está em
# top+PLAT_T (top+64) — o kill PENDURA ~25px abaixo da rocha. Um apoio 96px sob a
# BASE de um baffle espinhado passava na regra nua com a cabeça do player dentro
# da zona de morte: morte invisível embarcando verde. A fase 04 é a primeira do
# jogo a usar `spikes_under`, e é por isso que isto fecha agora.
# Os três casos fixam a regra E o recorte em x dela.
func _test_headroom_counts_spikes_under() -> void:
	# Plat2 é R, topo 32 ⇒ base 96, corpo em x192..448; a tira cobre
	# [strip_x0, +STRIP_W] = [224, 352]. O apoio de teste tem topo 192 — 96px sob a
	# BASE do baffle, folga que passa na regra nua, mas só 71px até o fundo da
	# faixa de kill (121).
	# [rótulo, cx do apoio, w do apoio, baffle espinhado?, tem de falhar?]
	for case: Array in [
		["sob a tira, baffle COM espinhos",        288.0, 128.0, true,  true],
		["sob a tira, baffle SEM espinhos",        288.0, 128.0, false, false],
		["FORA da tira em x, baffle COM espinhos", 400.0,  64.0, true,  false],
	]:
		var shaft := _plain_shaft()
		shaft.spike_tex = _SPIKES_TEX
		shaft.wall_plats = [["Plat1", "L", 352.0, false], ["Plat2", "R", 32.0, case[3]]]
		shaft.crumbles = [["C1", case[1], 192.0, case[2]]]
		var caught := false
		for msg: String in _check_headroom(shaft):
			if msg.contains("apoio C1"):
				caught = true
		if caught != bool(case[4]):
			_fail("headroom/espinhos: %s %s" % [case[0],
				"passou (devia falhar)" if case[4] else "falhou (devia passar)"])
		else:
			print("PASS: headroom/espinhos — %s ⇒ %s" % [case[0],
				"falha" if case[4] else "ok"])
		shaft.free()

# Folga de PULO: os três casos que separam esta regra da folga de pé.
#  · 167px sob uma tira de espinhos passa na folga de pé (>=80) e MATA no pulo —
#    é exatamente o layout que a fase 04 embarcaria (cadência 256, kill em U+89).
#  · 231px (cadência 320) passa nas duas.
#  · a mesma folga de 167px sob ROCHA (baffle sem espinho) continua legal: bater
#    a cabeça em pedra custa o pulo, não a vida.
# Plat2 é R (x192..448); a tira dela cobre [224, 352]. O apoio de teste é um
# crumble largo embaixo, na faixa x da tira.
func _test_jump_clearance_over_kill_band() -> void:
	# [rótulo, topo do baffle de cima, espinhado?, tem de falhar?]
	for case: Array in [
		["cadência 256 sob tira de espinhos (folga 167)",  32.0, true,  true],
		["cadência 320 sob tira de espinhos (folga 231)", -32.0, true,  false],
		["cadência 256 sob ROCHA (baffle sem espinho)",     32.0, false, false],
	]:
		var shaft := _plain_shaft()
		shaft.spike_tex = _SPIKES_TEX
		# Baffle de cima em R, no topo do caso; o de baixo sai do caminho.
		shaft.wall_plats = [["PlatLow", "L", 352.0, false], ["Plat2", "R", case[1], case[2]]]
		shaft.footholds = []
		shaft.crumbles = [["C1", 288.0, 288.0, 128.0]]   # topo 288, x224..352 = faixa da tira
		var caught := false
		for msg: String in _check_jump_clearance(shaft):
			if msg.contains("apoio C1"):
				caught = true
		if caught != bool(case[3]):
			_fail("jump: %s %s" % [case[0],
				"passou (devia falhar)" if case[3] else "falhou (devia passar)"])
		else:
			print("PASS: folga de pulo — %s ⇒ %s" % [case[0], "falha" if case[3] else "ok"])
		# E a folga de PÉ segue aprovando o caso mortal: é o que torna esta regra
		# necessária em vez de redundante.
		if bool(case[3]):
			var standing_ok := true
			for msg: String in _check_headroom(shaft):
				if msg.contains("apoio C1"):
					standing_ok = false
			if not standing_ok:
				_fail("jump: o caso mortal já era pego pela folga de pé — regra redundante")
			else:
				print("PASS: folga de pulo — o caso mortal passa na folga de pé (regra não é redundante)")
		shaft.free()

# A MESMA regra na outra forma de kill: ESPINHO DE FACE (`shaft.spikes`), cujo nó
# se chama "<espinho>Hurt" e não "<baffle>SpikesHurt". A primeira versão da regra
# filtrava pelo sufixo da tira e era CEGA para ele.
# Fixture isolada: saliência na parede R (topo 192, x384..448 ⇒ 24px de área de
# pé, que o espinho cobre inteira ⇒ NÍVEL A) e o espinho na MESMA parede acima.
func _face_spike_fixture(spike_cy: float, spike_side: String) -> ShaftSection:
	var s := ShaftSection.new()
	s.spike_tex  = _SPIKES_TEX
	s.shaft_rect = Rect2(0.0, -576.0, 448.0, 1024.0)
	s.mouth_rect = Rect2()
	s.wall_plats = []
	s.footholds  = [["Foot1", 448.0, 224.0, "R", 64.0]]   # topo 192
	s.crumbles   = []
	s.spikes     = [["SpFace", s.wall_face_x(spike_side), spike_cy, spike_side, 64.0]]
	return s

func _test_jump_clearance_over_face_spike() -> void:
	# [rótulo, cy do espinho, parede, tem de falhar?]
	# cy 0   ⇒ banda −32..32,  fundo 32  ⇒ folga 160 < 197.6 e cobre os 4 pontos ⇒ MATA
	# cy −64 ⇒ banda −96..−32, fundo −32 ⇒ folga 224 >= 197.6 ⇒ ok
	# o terceiro põe a MESMA banda mortal na parede OPOSTA: fora da faixa x da
	# cápsula, então a regra não pode acusar (prova que ela não é cega em x).
	for case: Array in [
		["espinho de face na MESMA parede, folga 160",     0.0, "R", true],
		["espinho de face na MESMA parede, folga 224",   -64.0, "R", false],
		["mesma banda mortal na parede OPOSTA (fora em x)", 0.0, "L", false],
	]:
		var shaft := _face_spike_fixture(case[1], case[2])
		var hit := ""
		for msg: String in _check_jump_clearance(shaft):
			if msg.contains("Foot1"):
				hit = msg
		if (hit != "") != bool(case[3]):
			_fail("jump/face: %s %s" % [case[0],
				"passou (devia falhar)" if case[3] else "falhou (devia passar)"])
		elif bool(case[3]) and not hit.begins_with("jump/A"):
			# A saliência tem 24px de área de pé e o espinho cobre TODA ela: o nível
			# é A, e afirmar só "alguma mensagem cita Foot1" deixaria a regra trocar
			# de nível sem ninguém notar.
			_fail("jump/face: %s acusado como %s, esperado nível A" % [case[0], hit.substr(0, 7)])
		else:
			print("PASS: folga de pulo (face) — %s ⇒ %s" % [case[0],
				"falha de nível A" if case[3] else "ok"])
		# O caso mortal também tem de escapar da folga de PÉ, senão a regra nova
		# não acrescenta nada nesta forma de kill.
		if bool(case[3]):
			var standing_ok := true
			for msg: String in _check_headroom(shaft):
				if msg.contains("apoio Foot1"):
					standing_ok = false
			if not standing_ok:
				_fail("jump/face: o caso mortal já era pego pela folga de pé")
			else:
				print("PASS: folga de pulo (face) — o caso mortal passa na folga de pé")
		shaft.free()

# OS DOIS NÍVEIS, FIXADOS UM CONTRA O OUTRO. Sem estas duas a distinção do nível
# B não está testada e a regra volta a ser o modelo estrito de antes.
# Envelope 0..448 nos dois casos; o apoio é largo de propósito, para SOBRAR ponto
# de pé seguro — é isso que separa o nível B do nível A.
#  · MEIO: crumble de 384 (x32..416 ⇒ área de pé 52..396) sob a tira de um baffle
#    R espinhado (strip 224..352 ⇒ centros inseguros 204..372). Seguro nos DOIS
#    lados e mortal no meio: é a forma do defeito da fase 04. TEM de falhar.
#  · LASCA: baffle R (x192..448 ⇒ área de pé 212..428) sob um espinho de FACE na
#    mesma parede (kill 415..455 ⇒ centros inseguros 395..428). Encosta só na
#    ponta junto à parede, 33px de 216, meio limpo: é a forma da fase 01. TEM de
#    passar.
func _test_jump_clearance_two_tiers() -> void:
	# MEIO ⇒ falha (nível B), e com ponto de pé seguro nos dois lados (não é nível A)
	var mid := ShaftSection.new()
	mid.spike_tex  = _SPIKES_TEX
	mid.shaft_rect = Rect2(0.0, -576.0, 448.0, 1024.0)
	mid.mouth_rect = Rect2()
	mid.plat_depth = 256.0
	mid.wall_plats = [["PlatUp", "R", 32.0, true]]       # tira em 224..352, fundo 121
	mid.footholds  = []
	mid.spikes     = []
	mid.crumbles   = [["CWide", 224.0, 288.0, 384.0]]    # x32..416, topo 288 ⇒ folga 167
	var mid_msgs := _check_jump_clearance(mid)
	var mid_hit := ""
	for msg: String in mid_msgs:
		if msg.contains("CWide"):
			mid_hit = msg
	if mid_hit == "":
		_fail("dois níveis: faixa de kill NO MEIO da área de pé passou — nível B não existe")
	elif not mid_hit.begins_with("jump/B"):
		_fail("dois níveis: faixa no meio acusada como %s, esperado nível B" % mid_hit.substr(0, 7))
	else:
		print("PASS: dois níveis — kill no MEIO da área de pé (seguro nos dois lados) ⇒ falha de nível B")
	mid.free()
	# LASCA na borda junto à parede ⇒ passa
	var edge := ShaftSection.new()
	edge.spike_tex  = _SPIKES_TEX
	edge.shaft_rect = Rect2(0.0, -576.0, 448.0, 1024.0)
	edge.mouth_rect = Rect2()
	edge.plat_depth = 256.0
	edge.wall_plats = [["PlatLow", "R", 288.0, false]]   # área de pé 212..428
	edge.footholds  = []
	edge.crumbles   = []
	edge.spikes     = [["SpEdge", 448.0, 96.0, "R", 64.0]]   # banda 64..128, fundo 128 ⇒ folga 160
	var edge_hit := ""
	for msg: String in _check_jump_clearance(edge):
		if msg.contains("PlatLow"):
			edge_hit = msg
	if edge_hit != "":
		_fail("dois níveis: lasca de borda junto à parede acusada (%s)" % edge_hit)
	else:
		print("PASS: dois níveis — kill só na LASCA junto à parede (meio limpo) ⇒ ok")
	edge.free()

# A FRONTEIRA DA LASCA, PINADA DOS DOIS LADOS. A largura que absolve uma lasca de
# borda saiu errada em 20px na primeira versão (somava CAPSULE_HALF_W duas vezes:
# uma no `lo`/`hi`, outra na fórmula) e nada reprovou, porque nenhuma fixture
# media a fronteira — só havia casos bem de um lado e bem do outro.
#
# O VALOR ESPERADO É UM LITERAL, DE PROPÓSITO, E NÃO PODE VIRAR CHAMADA. A
# primeira versão desta fixture lia o limite de `_edge_sliver_w()` e punha os
# casos a 1px de cada lado DELE: isso afirma só que `sliver±1` se comporta
# coerentemente com `sliver`, o que vale para QUALQUER valor, inclusive o errado
# de 53px — repondo o bug, a suíte passava inteira. Um teste que lê o valor
# esperado da própria coisa que testa não é teste. O literal tem de vir de FORA da
# função para que mudar a fórmula quebre alguma coisa; "remover a duplicação"
# aqui reabre exatamente esse buraco.
# Montagem: tira sob baffle R (centros inseguros terminam em `s1`) com um crumble
# cuja PONTA ESQUERDA entra na tira e cuja direita sobra limpa — assim a faixa
# insegura encosta numa borda (candidata a lasca) e tem largura ajustável pelo x
# do crumble, o que nenhum kill sozinho permite (espinho e tira têm largura fixa).
func _test_jump_clearance_sliver_boundary() -> void:
	# max(SPIKE_EMBED_L, SPIKE_EMBED_R) + SPIKE_HURT_W / 2 = max(8, 13) + 40 / 2 = 33
	const SLIVER_EXPECTED := 33.0
	var sliver := _edge_sliver_w()
	if absf(sliver - SLIVER_EXPECTED) > 0.001:
		_fail("fronteira da lasca: _edge_sliver_w() = %.1f, esperado %.1f (embed + SPIKE_HURT_W/2 — somar CAPSULE_HALF_W aqui conta duas vezes o recuo de lo/hi)"
			% [sliver, SLIVER_EXPECTED])
	else:
		print("PASS: fronteira da lasca — _edge_sliver_w() = %.0fpx, o alcance do espinho de face" % sliver)
	var bx0 := 448.0 - 256.0                                        # baffle R x192..448
	var sx: float = ShaftSection.strip_x0("R", bx0, 256.0)          # tira x224..352
	var s1: float = sx + ShaftSection.STRIP_W + CAPSULE_HALF_W      # fim dos centros inseguros
	for case: Array in [
		["1px DENTRO da lasca", SLIVER_EXPECTED - 1.0, false],
		["1px FORA da lasca",   SLIVER_EXPECTED + 1.0, true],
	]:
		var w: float = case[1]
		var x0: float = s1 - w - CAPSULE_HALF_W
		var x1 := 416.0                   # 20px de centro seguro à direita de s1 ⇒ não é nível A
		var sh := ShaftSection.new()
		sh.spike_tex  = _SPIKES_TEX
		sh.shaft_rect = Rect2(0.0, -576.0, 448.0, 1024.0)
		sh.mouth_rect = Rect2()
		sh.plat_depth = 256.0
		sh.wall_plats = [["PlatUp", "R", 32.0, true]]
		sh.footholds  = []
		sh.spikes     = []
		sh.crumbles   = [["CEdge", (x0 + x1) * 0.5, 288.0, x1 - x0]]
		var hit := ""
		for msg: String in _check_jump_clearance(sh):
			if msg.contains("CEdge"):
				hit = msg
		if (hit != "") != bool(case[2]):
			_fail("fronteira da lasca (%.0fpx, limite %.0f): %s %s" % [w, SLIVER_EXPECTED, case[0],
				"passou (devia falhar)" if case[2] else "falhou (devia passar)"])
		elif bool(case[2]) and not hit.begins_with("jump/B"):
			_fail("fronteira da lasca: %s acusado como %s, esperado nível B" % [case[0], hit.substr(0, 7)])
		else:
			print("PASS: fronteira da lasca — %.0fpx (limite %.0f) ⇒ %s"
				% [w, SLIVER_EXPECTED, "falha de nível B" if case[2] else "ok"])
		sh.free()

# REGRESSÃO DA MORTE QUE ORIGINOU A REGRA, na forma EXATA em que ela nasceu: as
# tabelas da fase 04 com a cadência de 256 que ela tinha antes do bot morrer
# (Plat2 R topo 96 sob a tira da Plat3 L topo -160, died@8784,-77). Aqui SOBRA
# área de pé segura (184 de 344px), então é o nível B que tem de pegar — e é
# justamente por isso que o modelo "só falha se NENHUM ponto é seguro" foi
# recusado: ele deixaria passar isto, que é o único caso que a regra existe para
# impedir. Se alguém trocar os níveis, este teste fica vermelho.
func _test_stage04_original_death_still_caught() -> void:
	var s := ShaftSection.new()
	s.spike_tex  = _SPIKES_TEX
	s.shaft_rect = Rect2(8448.0, -576.0, 576.0, 1024.0)
	s.mouth_rect = Rect2(8928.0, -992.0, 96.0, 416.0)
	s.plat_depth = 384.0
	s.wall_plats = [
		["Plat1", "L",  352.0, false],
		["Plat2", "R",   96.0, true],
		["Plat3", "L", -160.0, true],
		["Plat4", "R", -416.0, true],
	]
	s.footholds = []
	s.spikes    = []
	s.crumbles  = []
	var hit := ""
	for msg: String in _check_jump_clearance(s):
		if msg.contains("Plat2") and msg.contains("Plat3SpikesHurt"):
			hit = msg
	if hit == "":
		_fail("regressão fase 04: a cadência de 256 sob tira voltou a passar — a morte do bot embarcaria de novo")
	elif not hit.begins_with("jump/B"):
		_fail("regressão fase 04: acusada como %s, esperado nível B" % hit.substr(0, 7))
	else:
		print("PASS: regressão — o layout original da fase 04 (cadência 256) falha no nível B (%s)"
			% hit.substr(hit.find("ocupa"), 40))
	# E a cadência de 320 que a fase 04 EMBARCOU continua limpa.
	var fixed: Array = s.wall_plats.duplicate(true)
	fixed[1][2] = 32.0
	fixed[2][2] = -288.0
	fixed[3][2] = -480.0
	fixed[3][3] = false
	s.wall_plats = fixed
	if _check_jump_clearance(s).is_empty():
		print("PASS: regressão — a cadência de 320 que a fase 04 embarcou passa limpa")
	else:
		_fail("regressão fase 04: a cadência de 320 embarcada acusa %s" % str(_check_jump_clearance(s)))
	s.free()

# Uma exceção declarada que parou de disparar tem de virar erro, senão ela deixa
# de ser decisão registrada e vira silenciador permanente.
func _test_stale_jump_trap_is_caught() -> void:
	var shaft := _stage_01_shaft()
	var bogus := _stale_jump_traps(shaft,
		[{"support": "NaoExiste", "kill": "TambemNao", "tier": "jump/A", "clear": 0.0}])
	if bogus.size() == 1:
		print("PASS: exceção de folga de pulo que não dispara mais ⇒ erro (%s)" % bogus[0])
	else:
		_fail("exceção morta: esperava 1 erro, veio %s" % str(bogus))
	var live := _stale_jump_traps(shaft, _STAGE_01_ALLOWED_TRAPS)
	if live.is_empty():
		print("PASS: a exceção declarada da fase 01 ainda corresponde a uma violação real")
	else:
		_fail("exceção viva da fase 01 acusada como morta: %s" % str(live))
	# A exceção é o registro de UMA medição: casar só o par de nomes silenciava a
	# violação em QUALQUER severidade. Nível errado e folga errada reprovam.
	for case: Array in [
		["nível", {"tier": "jump/B"}],
		["folga", {"clear": 160.0}],
	]:
		var wrong: Dictionary = (_STAGE_01_ALLOWED_TRAPS[0] as Dictionary).duplicate()
		wrong.merge(case[1] as Dictionary, true)
		var msgs := _stale_jump_traps(shaft, [wrong])
		if msgs.size() == 1:
			print("PASS: exceção com %s divergente ⇒ erro (%s)" % [case[0], msgs[0]])
		else:
			_fail("exceção com %s divergente não foi acusada: %s" % [case[0], str(msgs)])
		# E ela também não pode mais COBRIR a violação real.
		var still := _check_jump_clearance(shaft, [wrong])
		var covered := true
		for msg: String in still:
			if msg.contains("Z4Foot2"):
				covered = false
		if covered:
			_fail("exceção com %s divergente seguiu silenciando a violação real" % case[0])
		else:
			print("PASS: exceção com %s divergente deixa a violação real reaparecer" % case[0])
	shaft.free()

func _test_subjects_clean() -> void:
	var subjects := _subjects()
	if subjects.is_empty():
		_fail("lista de sujeitos vazia")
		return
	for subj in subjects:
		var shaft: ShaftSection = subj["shaft"]
		var guard := _subject_guard_error(subj)
		if guard != "":
			_fail("%s: %s" % [subj["name"], guard])
			continue
		# Sem isto o teste positivo passa à toa: zero projeções ⇒ nada a medir ⇒
		# `check()` vazio. Uma regressão que esvaziasse as tabelas leria como PASS.
		if _projections(shaft).is_empty():
			_fail("%s: nenhuma projeção medida (regressão de tabela?)" % subj["name"])
			continue
		var v := check(shaft, subj.get("allowed_jump_traps", []) as Array)
		if not v.is_empty():
			for msg: String in v:
				_fail("%s: %s" % [subj["name"], msg])
			continue
		print("PASS: %s — vão livre ≥%.0fpx, topos no grid, folga de pé ≥%.0fpx"
			% [subj["name"], MIN_CLEAR_H, BODY_H])
	for subj in subjects:
		(subj["shaft"] as ShaftSection).free()

# Baffle movido pra fechar o vão ⇒ exatamente uma violação de MIN_CLEAR_H.
# 192px (3 tiles) é o menor deslocamento que, nas tabelas da fase 01, põe um
# baffle na MESMA faixa de y de uma projeção da parede OPOSTA (aqui: WallPlat1
# desce até a banda do Z4Foot1) — 448 − 256 − 64 = 128px de vão.
func _test_closed_gap_is_caught() -> void:
	var shaft := _stage_01_shaft()
	var plats: Array = shaft.wall_plats.duplicate(true)
	plats[0][2] = (plats[0][2] as float) + 192.0
	shaft.wall_plats = plats
	var v := check(shaft, _STAGE_01_ALLOWED_TRAPS)
	var clear_hits := 0
	for msg: String in v:
		if msg.begins_with("clear:"):
			clear_hits += 1
	if v.size() == 1 and clear_hits == 1:
		print("PASS: baffle fechando o vão ⇒ 1 violação de MIN_CLEAR_H (%s)" % v[0])
	else:
		_fail("baffle fechando o vão: esperava 1 violação de MIN_CLEAR_H, veio %s" % str(v))
	shaft.free()

# Topo fora de ≡32 (mod 64) ⇒ violação de grade.
func _test_off_grid_top_is_caught() -> void:
	var shaft := _stage_01_shaft()
	var plats: Array = shaft.wall_plats.duplicate(true)
	plats[0][2] = (plats[0][2] as float) + 32.0   # 1760 → 1792 (≡0, não ≡32)
	shaft.wall_plats = plats
	var v := check(shaft, _STAGE_01_ALLOWED_TRAPS)
	var grid_hits := 0
	for msg: String in v:
		if msg.begins_with("grid:"):
			grid_hits += 1
	if v.size() == 1 and grid_hits == 1:
		print("PASS: topo fora do grid ⇒ 1 violação de grade (%s)" % v[0])
	else:
		_fail("topo fora do grid: esperava 1 violação de grade, veio %s" % str(v))
	shaft.free()

# wall_x que não bate com a face do envelope ⇒ violação (e não descarte silencioso).
func _test_wall_x_mismatch_is_caught() -> void:
	var shaft := _stage_01_shaft()
	var foots: Array = shaft.footholds.duplicate(true)
	foots[0][1] = (foots[0][1] as float) + 64.0   # face direita "errada"
	shaft.footholds = foots
	var v := check(shaft, _STAGE_01_ALLOWED_TRAPS)
	var hits := 0
	for msg: String in v:
		if msg.begins_with("wall_x:"):
			hits += 1
	if v.size() == 1 and hits == 1:
		print("PASS: wall_x fora da face ⇒ 1 violação de wall_x (%s)" % v[0])
	else:
		_fail("wall_x fora da face: esperava 1 violação de wall_x, veio %s" % str(v))
	shaft.free()

# Tamanho fora do múltiplo de tile ⇒ violação (a fileira/coluna que sumiria no
# desenho não aparece como erro em lugar nenhum em tempo de jogo).
func _test_tile_multiple_is_caught() -> void:
	var shaft := _stage_01_shaft()
	shaft.plat_depth = 224.0   # 3.5 tiles
	var v := check(shaft, _STAGE_01_ALLOWED_TRAPS)
	var hits := 0
	for msg: String in v:
		if msg.begins_with("tile:"):
			hits += 1
	if hits == 1:
		print("PASS: plat_depth fora do múltiplo de 64 ⇒ violação de tile")
	else:
		_fail("plat_depth 224: esperava 1 violação de tile, veio %s" % str(v))
	shaft.free()

# Cadência, provada nos dois sentidos. O fixture monta uma corrente de saliências
# em R (degraus de 96, sempre dentro do alcance) com UM degrau alto escolhido:
# na entrada (fundo→1º apoio), na saída (último apoio→teto) ou no meio. Espinhos
# nas duas paredes só dentro do intervalo alto cortam a face.
const _FIX_TOP := -576.0
const _FIX_BOT := 448.0

func _chain_fixture(entry_step: float, exit_step: float, spiked: bool) -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = Rect2(0.0, _FIX_TOP, 512.0, _FIX_BOT - _FIX_TOP)
	s.mouth_rect = Rect2()   # sem boca: saída = topo do shaft
	var first := _FIX_BOT - entry_step
	var last := _FIX_TOP + exit_step
	var foots: Array = []
	var t := first
	var n := 0
	while t >= last - 0.001:
		foots.append(["F%d" % n, 512.0, t + 32.0, "R", 64.0])
		n += 1
		t -= 96.0
	if foots.back()[2] - 32.0 > last + 0.001:
		foots.append(["Flast", 512.0, last + 32.0, "R", 64.0])
	s.footholds = foots
	s.wall_plats = []
	var sp: Array = []
	if spiked:
		# Espinhos nas DUAS paredes cobrindo o degrau alto inteiro: nenhum ponto
		# agarrável dentro dele.
		var hi := first if entry_step > 96.0 else _FIX_TOP
		var lo := _FIX_BOT if entry_step > 96.0 else last
		sp = [["SpL", 0.0, (lo + hi) * 0.5, "L", lo - hi], ["SpR", 512.0, (lo + hi) * 0.5, "R", lo - hi]]
	s.spikes = sp
	return s

# Modelado na saída da fase 01: degrau alto até a saída, um crumble no meio, e a
# face livre só na parte de cima. Espinhos nas duas paredes em (-400, -176).
func _stage01_exit_fixture(with_crumble: bool) -> ShaftSection:
	var s := _chain_fixture(96.0, 400.0, false)   # último apoio em -176
	s.spikes = [["SpL", 0.0, -288.0, "L", 224.0], ["SpR", 512.0, -288.0, "R", 224.0]]
	s.crumbles = [["Crumble", 256.0, -290.0, 128.0]] if with_crumble else []
	return s

# R inteira espinhada; L livre salvo pelo baffle. Isola a laje como causa.
func _slab_fixture(baffle_top: float, with_baffle: bool) -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = Rect2(0.0, _FIX_TOP, 512.0, _FIX_BOT - _FIX_TOP)
	s.mouth_rect = Rect2()   # sem boca: saída = topo do shaft
	s.footholds = []
	s.wall_plats = [["PlatL", "L", baffle_top, false]] if with_baffle else []
	s.spikes = [["SpR", 512.0, (_FIX_TOP + _FIX_BOT) * 0.5, "R", _FIX_BOT - _FIX_TOP]]
	return s

# Saliência rasa (64px) à ESQUERDA perto do fundo; L espinhada acima dela e R
# espinhada abaixo de y300 — a única face livre fica na parede OPOSTA, em cima.
# Alcançá-la do apoio exige cruzar `largura − FOOTHOLD_D`.
func _shallow_fixture(width: float) -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = Rect2(0.0, _FIX_TOP, width, _FIX_BOT - _FIX_TOP)
	s.mouth_rect = Rect2()
	s.footholds = [["FootL", 0.0, 384.0, "L", 64.0]]   # topo 352
	s.wall_plats = []
	s.spikes = [
		["SpL", 0.0, (_FIX_TOP + 352.0) * 0.5, "L", 352.0 - _FIX_TOP],
		["SpR", width, (300.0 + _FIX_BOT) * 0.5, "R", _FIX_BOT - 300.0],
	]
	return s

func _malformed_fixture() -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = Rect2(0.0, 448.0, 512.0, -1024.0)   # altura negativa: saída abaixo do fundo
	s.mouth_rect = Rect2()
	return s

# Apoio→apoio: saliência rasa L e corrente de saliências R, faces espinhadas (só
# os apoios contam). width 576 → folga 448; width 320 → folga 192.
func _support_pair_fixture(width: float) -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = Rect2(0.0, _FIX_TOP, width, _FIX_BOT - _FIX_TOP)
	s.mouth_rect = Rect2()
	var foots: Array = [["FootL", 0.0, 384.0, "L", 64.0]]   # topo 352
	var t := 256.0
	while t > _FIX_TOP:
		foots.append(["FootR%d" % foots.size(), width, t + 32.0, "R", 64.0])
		t -= 96.0
	s.footholds = foots
	s.wall_plats = []
	var cy := (_FIX_TOP + _FIX_BOT) * 0.5
	s.spikes = [["SpL", 0.0, cy, "L", _FIX_BOT - _FIX_TOP], ["SpR", width, cy, "R", _FIX_BOT - _FIX_TOP]]
	return s

# Zigue-zague de parede NUA, sem apoios: L livre só abaixo de y300, R livre só
# acima de y260 — para subir é preciso atravessar o shaft de L para R.
func _bare_zigzag_fixture(width: float) -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = Rect2(0.0, _FIX_TOP, width, _FIX_BOT - _FIX_TOP)
	s.mouth_rect = Rect2()
	s.footholds = []
	s.wall_plats = []
	s.spikes = [
		["SpL", 0.0, (_FIX_TOP + 300.0) * 0.5, "L", 300.0 - _FIX_TOP],
		["SpR", width, (260.0 + _FIX_BOT) * 0.5, "R", _FIX_BOT - 260.0],
	]
	return s

func _cadence_hits(shaft: ShaftSection) -> int:
	var n := 0
	for msg: String in _check_cadence(shaft):
		if msg.begins_with("cadence:"):
			n += 1
	return n

func _test_cadence_rule() -> void:
	# [descrição, shaft, violações esperadas]
	var cases := [
		["controle: corrente só de degraus de 96", _chain_fixture(96.0, 96.0, false), 0],
		["ENTRADA 400 + sem ponto agarrável no degrau", _chain_fixture(400.0, 96.0, true), 1],
		["ENTRADA 400 + face livre", _chain_fixture(400.0, 96.0, false), 0],
		["SAÍDA 400 + sem ponto agarrável no degrau", _chain_fixture(96.0, 400.0, true), 1],
		["SAÍDA 400 + face livre", _chain_fixture(96.0, 400.0, false), 0],
		["estilo fase 01: degrau alto + crumble no meio + face livre só em cima", _stage01_exit_fixture(true), 0],
		["mesmo, SEM o crumble (nada alcança a face livre)", _stage01_exit_fixture(false), 1],
		["controle da laje: R espinhada, L livre, sem baffle", _slab_fixture(160.0, false), 0],
		["saliência rasa, única face livre do outro lado, interior 512 (folga 448)", _shallow_fixture(512.0), 1],
		["mesma, interior 256 (folga 192 <= 196)", _shallow_fixture(256.0), 0],
		["shaft malformado (saída abaixo do fundo) falha alto", _malformed_fixture(), 1],
		["apoio→apoio a 448px (interior 576)", _support_pair_fixture(576.0), 1],
		["apoio→apoio a 192px (interior 320)", _support_pair_fixture(320.0), 0],
		["zigue-zague de parede nua, vão livre 192, sem apoios", _bare_zigzag_fixture(192.0), 0],
		["zigue-zague de parede nua, vão livre 512 (fora do alcance)", _bare_zigzag_fixture(512.0), 1],
		["laje de baffle L SUPERIOR (160) barra a única face livre", _slab_fixture(160.0, true), 1],
		["baffle L INFERIOR (352) é apoio de onde se parte, não barra", _slab_fixture(352.0, true), 0],
	]
	for c in cases:
		var got := _cadence_hits(c[1])
		if got == c[2]:
			print("PASS: cadência — %s ⇒ %d violação(ões)" % [c[0], got])
		else:
			_fail("cadência — %s: esperava %d violação(ões), veio %d (%s)"
				% [c[0], c[2], got, str(_check_cadence(c[1]))])
		(c[1] as ShaftSection).free()

# Sem boca e sem ceiling_gap explícito o teto tampa o shaft inteiro: subida sem
# saída, e antes sem um único erro. Uma fase que saia de LADO (não pela boca) cai
# exatamente nisso.
func _test_sealed_ceiling_is_caught() -> void:
	var shaft := _stage_01_shaft()
	shaft.mouth_rect  = Rect2()        # sem boca
	shaft.ceiling_gap = Vector2.ZERO   # e sem vão explícito
	var v := check(shaft, _STAGE_01_ALLOWED_TRAPS)
	var hits := 0
	for msg: String in v:
		if msg.begins_with("ceiling_gap:"):
			hits += 1
	if hits == 1:
		print("PASS: teto sem boca e sem ceiling_gap ⇒ violação de ceiling_gap")
	else:
		_fail("teto selado: esperava 1 violação de ceiling_gap, veio %s" % str(v))
	# Vão explícito estreito demais também não é saída.
	shaft.ceiling_gap = Vector2(17424.0, 17456.0)   # 32px
	var v2 := check(shaft, _STAGE_01_ALLOWED_TRAPS)
	var hits2 := 0
	for msg: String in v2:
		if msg.begins_with("ceiling_gap:"):
			hits2 += 1
	if hits2 == 1:
		print("PASS: vão de teto de 32px ⇒ violação de ceiling_gap")
	else:
		_fail("vão estreito: esperava 1 violação de ceiling_gap, veio %s" % str(v2))
	shaft.free()

# ─── Testes estruturais: o que setup() realmente monta ────────────────────────
# A INVARIANTE central da peça: as paredes de escalada NUNCA entram em
# "no_wall_grab" (isso desligaria wall grab/wall jump e cap de queda, matando a
# razão de ser do shaft). Só teto e blocos de espinho entram.

const _CLIMB_WALLS := ["Shaft_Wall_L", "Shaft_Wall_R", "Mouth_Wall_R"]

func _test_setup_keeps_climb_walls_grabbable() -> void:
	var shaft := _stage_01_shaft()
	add_child(shaft)
	shaft.setup(null)
	var ok := true
	for n: String in _CLIMB_WALLS:
		var body := shaft.get_node_or_null(n) as StaticBody2D
		if body == null:
			_fail("setup(): %s não foi montada" % n); ok = false; continue
		if body.is_in_group("no_wall_grab"):
			_fail("setup(): %s entrou em no_wall_grab — wall jump desligado" % n); ok = false
	# Geometria das paredes, conferida contra o shaft Z4 da fase 01.
	ok = _expect_body(shaft, "Shaft_Wall_R", Vector2(17904.0, 786.0), Vector2(64.0, 2844.0)) and ok
	ok = _expect_body(shaft, "Mouth_Wall_R", Vector2(17552.0, -831.0), Vector2(64.0, 390.0)) and ok
	# Parede esquerda alinhada à boca: uma peça só, de -1026 a 2208, sem degrau.
	ok = _expect_body(shaft, "Shaft_Wall_L", Vector2(17392.0, 591.0), Vector2(64.0, 3234.0)) and ok
	# Teto: boca alinhada à esquerda ⇒ UMA tampa, cobrindo [17520, 17872].
	ok = _expect_body(shaft, "Shaft_TopCap1", Vector2(17696.0, -652.0), Vector2(352.0, 32.0)) and ok
	if shaft.get_node_or_null("Shaft_TopCap2") != null:
		_fail("setup(): tampa extra com a boca alinhada à esquerda"); ok = false
	# O teto SIM entra em no_wall_grab (é teto, não superfície de escalada).
	var cap := shaft.get_node_or_null("Shaft_TopCap1") as StaticBody2D
	if cap != null and not cap.is_in_group("no_wall_grab"):
		_fail("setup(): Shaft_TopCap1 deveria estar em no_wall_grab"); ok = false
	# Blocos sólidos de espinho idem, e cada um com a sua Area2D de kill.
	for sp in shaft.spikes:
		var body := shaft.get_node_or_null(sp[0]) as StaticBody2D
		if body == null or not body.is_in_group("no_wall_grab"):
			_fail("setup(): espinho %s ausente ou fora de no_wall_grab" % sp[0]); ok = false
		if shaft.get_node_or_null("%sHurt" % sp[0]) == null:
			_fail("setup(): espinho %s sem Area2D de kill" % sp[0]); ok = false
		# Kill SEM arte = morte instantânea invisível (o defeito que `spike_tex`
		# morto causava). O desenho em si não é testável headless; a existência
		# do Sprite2D com textura é.
		ok = _expect_spike_vis(shaft, "%sVis" % sp[0], sp[4] as float) and ok
	for bf in shaft.wall_plats:
		if not bf[3]:
			continue
		if shaft.get_node_or_null("%sSpikesHurt" % bf[0]) == null:
			_fail("setup(): baffle %s sem Area2D da tira de espinhos" % bf[0]); ok = false
		ok = _expect_spike_vis(shaft, "%sSpikesVis" % bf[0], ShaftSection.STRIP_W) and ok
	if ok:
		print("PASS: setup() — paredes de escalada agarráveis, teto/espinhos em no_wall_grab")
	remove_child(shaft)
	shaft.free()

# Boca deslocada (não alinhada à esquerda) + ceiling_gap explícito: os dois ramos
# que a fase 01 nunca exercita.
func _test_offset_mouth_and_explicit_ceiling_gap() -> void:
	var shaft := _stage_01_shaft()
	shaft.mouth_rect  = Rect2(17600.0, -1026.0, 96.0, 390.0)   # boca no meio
	shaft.ceiling_gap = Vector2(17600.0, 17696.0)              # vão sob a boca
	add_child(shaft)
	shaft.setup(null)
	var ok := true
	# Boca não alinhada ⇒ parede esquerda PRÓPRIA da boca, e a do corpo para no topo.
	ok = _expect_body(shaft, "Mouth_Wall_L", Vector2(17568.0, -831.0), Vector2(64.0, 390.0)) and ok
	ok = _expect_body(shaft, "Mouth_Wall_R", Vector2(17728.0, -831.0), Vector2(64.0, 390.0)) and ok
	ok = _expect_body(shaft, "Shaft_Wall_L", Vector2(17392.0, 786.0), Vector2(64.0, 2844.0)) and ok
	# Vão no meio do teto ⇒ DUAS tampas: [17424,17600] e [17696,17872].
	ok = _expect_body(shaft, "Shaft_TopCap1", Vector2(17512.0, -652.0), Vector2(176.0, 32.0)) and ok
	ok = _expect_body(shaft, "Shaft_TopCap2", Vector2(17784.0, -652.0), Vector2(176.0, 32.0)) and ok
	for n: String in ["Mouth_Wall_L", "Mouth_Wall_R", "Shaft_Wall_L"]:
		var body := shaft.get_node_or_null(n) as StaticBody2D
		if body != null and body.is_in_group("no_wall_grab"):
			_fail("boca deslocada: %s entrou em no_wall_grab" % n); ok = false
	if ok:
		print("PASS: boca deslocada + ceiling_gap explícito ⇒ 2 paredes de boca e 2 tampas")
	remove_child(shaft)
	shaft.free()

# Sprite2D do espinho: existe, tem textura e cobre o comprimento esperado ao
# longo da parede (a profundidade é sempre STRIP_D, escala nativa do PNG).
func _expect_spike_vis(shaft: ShaftSection, n: String, length: float) -> bool:
	var spr := shaft.get_node_or_null(n) as Sprite2D
	if spr == null:
		_fail("setup(): %s não foi desenhado (kill sem arte = morte invisível)" % n)
		return false
	if spr.texture == null:
		_fail("setup(): %s sem textura" % n)
		return false
	if not is_equal_approx(spr.region_rect.size.x, length) \
			or not is_equal_approx(spr.region_rect.size.y, ShaftSection.STRIP_D):
		_fail("setup(): %s cobre %s, esperado %sx%.0f"
			% [n, spr.region_rect.size, length, ShaftSection.STRIP_D])
		return false
	return true

func _expect_body(shaft: ShaftSection, n: String, pos: Vector2, size: Vector2) -> bool:
	var body := shaft.get_node_or_null(n) as StaticBody2D
	if body == null:
		_fail("setup(): %s não foi montada" % n)
		return false
	var cs := body.get_child(0) as CollisionShape2D
	var got: Vector2 = (cs.shape as RectangleShape2D).size
	if not body.position.is_equal_approx(pos) or not got.is_equal_approx(size):
		_fail("setup(): %s em %s tam %s, esperado %s tam %s" % [n, body.position, got, pos, size])
		return false
	return true

# Derivar as profundidades das constantes de `ShaftSection` impede que o gate e a
# peça divirjam quando uma constante muda — mas por si só não prova que o MODELO
# do gate descreve a geometria que `setup()` constrói. Este teste fecha isso:
# para cada projeção, mede o nó real (avanço a partir da face da parede e faixa de
# y ocupada) e exige que bata com o que `_projections` afirma. Se alguém voltar a
# cravar números no gate — ou mudar como a peça monta um elemento — isto quebra.
# A tira sob o baffle é a única medida só em y: ela é estreita em x de propósito
# (recuo externo + zona de montaria), e o gate a modela conservadoramente com a
# profundidade do baffle.
func _test_projection_model_matches_built_geometry() -> void:
	var shaft := _stage_01_shaft()
	add_child(shaft)
	shaft.setup(null)
	var ok := true
	var checked := 0
	for p in _projections(shaft):
		var node_name: String = p[5]
		var node := shaft.get_node_or_null(node_name) as CollisionObject2D
		if node == null:
			_fail("modelo: projeção de %s não tem nó construído" % node_name); ok = false; continue
		var size: Vector2 = ((node.get_child(0) as CollisionShape2D).shape as RectangleShape2D).size
		# Faixa de y: a mesma dos dois lados.
		var want_lo: float = (p[1] as float) - (p[2] as float) * 0.5
		var want_hi: float = (p[1] as float) + (p[2] as float) * 0.5
		var got_lo := node.position.y - size.y * 0.5
		var got_hi := node.position.y + size.y * 0.5
		if not (is_equal_approx(want_lo, got_lo) and is_equal_approx(want_hi, got_hi)):
			_fail("modelo: %s ocupa y[%.0f..%.0f], gate modela y[%.0f..%.0f]"
				% [node_name, got_lo, got_hi, want_lo, want_hi]); ok = false
		# Avanço real a partir da face da parede (a tira é exceção declarada).
		if not node_name.ends_with("SpikesHurt"):
			var face: float = p[0]
			var got_depth: float = (node.position.x + size.x * 0.5) - face if p[3] == "L" \
					else face - (node.position.x - size.x * 0.5)
			if not is_equal_approx(got_depth, p[4] as float):
				_fail("modelo: %s avança %.0fpx da face, gate modela %.0fpx"
					% [node_name, got_depth, p[4]]); ok = false
		checked += 1
	if checked != _projections(shaft).size():
		_fail("modelo: só %d de %d projeções conferidas" % [checked, _projections(shaft).size()])
		ok = false
	if ok:
		print("PASS: modelo do gate bate com a geometria construída (%d projeções)" % checked)
	remove_child(shaft)
	shaft.free()


# ─── Armadilha do respawn (Review Focus 1) ────────────────────────────────────
# A parede da subida é OBRIGATÓRIA: renascer do lado de SAÍDA deixaria o player
# sem como avançar nem como morrer de novo. Num rollout de sete fases isto vale
# mais que a checagem de vão — é a única invariante da subida que hoje só se
# conferia na mão, e um corredor que ande 1000px à direita a quebra em silêncio.
#
# O lado de ENTRADA sai da geometria do sujeito, NUNCA cravado: antes o teste
# assumia entrada pela esquerda (`respawn_x >= wall_x` ⇒ falha), então uma fase
# com shaft entrado pela DIREITA passava violando a própria invariante — metade
# das sete fases do rollout passaria à toa.
# [nome, respawn_x, wall_x (face da parede obrigatória), climb_x (um x DENTRO da
#  subida; o lado de entrada é o lado da parede em que ele cai)]
func _respawn_subjects() -> Array:
	var sr: Rect2 = _STAGE_03.SHAFT_RECT
	# Offset do respawn de checkpoint lido da CENA (`CP_RESPAWN_DX`), não
	# redigitado: mudar o deslocamento lá tem de ser visto aqui.
	var cp1_x: float = (_STAGE_03._CP1_EXIT_X as float) + (_STAGE_03.CP_RESPAWN_DX as float)
	return [
		["stage_03 CP1", cp1_x, _STAGE_03.SHAFT_WALL_X, sr.get_center().x],
		["stage_03 topo do shaft", (_STAGE_03.SHAFT_RESPAWN as Vector2).x,
			_STAGE_03.SHAFT_WALL_X, sr.get_center().x],
		# Fase 02: só o respawn DO SHAFT. O CP1 dela fica em x11400, muito depois
		# da parede (x6592) — do lado de saída de propósito, porque a essa altura o
		# player já atravessou a subida. A invariante é sobre o respawn que o topo
		# do shaft grava, não sobre todo checkpoint da fase.
		["stage_02 topo do shaft", (_STAGE_02.SHAFT_RESPAWN as Vector2).x,
			_STAGE_02.SHAFT_WALL_X, (_STAGE_02.SHAFT_RECT as Rect2).get_center().x],
		# Fase 04: mesma leitura. O CP1 dela (corredor 9600–10400) também fica do
		# lado de SAÍDA de propósito — a essa altura a subida já foi atravessada.
		["stage_04 topo do shaft", (_STAGE_04.SHAFT_RESPAWN as Vector2).x,
			_STAGE_04.SHAFT_WALL_X, (_STAGE_04.SHAFT_RECT as Rect2).get_center().x],
		# Fase 06: idem. O CP1 dela (corredor 3136–4032) fica muito antes da parede
		# (x7616); é o `_on_shaft_topped` que troca a posição dele pela do pé da
		# subida ao chegar no topo, e é esse respawn que a invariante mede.
		["stage_06 topo do shaft", (_STAGE_06.SHAFT_RESPAWN as Vector2).x,
			_STAGE_06.SHAFT_WALL_X, (_STAGE_06.SHAFT_RECT as Rect2).get_center().x],
		# Fase 07: ÚNICA do rollout em que a subida vem ANTES do CP1 — a parede fica
		# em x1984 e o corredor do CP1 só começa em 3136. Então aqui o
		# `_on_shaft_topped` não troca a posição de um checkpoint que já exista: ele
		# GRAVA o índice 1 pela primeira vez, no pé da subida, e o corredor do CP1
		# depois o sobrescreve (mesmo índice, mais à frente). É esse respawn do topo
		# que a invariante mede.
		["stage_07 topo do shaft", (_STAGE_07.SHAFT_RESPAWN as Vector2).x,
			_STAGE_07.SHAFT_WALL_X, (_STAGE_07.SHAFT_RECT as Rect2).get_center().x],
		# Fase 08: shaft entrado pela ESQUERDA (a rota é monótona, e o vão de 1600–2080
		# da Z1 é queda, não rota inferior). Fica DEPOIS do CP1 (corredor 3200–4096) e
		# antes do CP2, como as fases 02/04/06: o topo troca a posição do CP1 pela do pé
		# da subida.
		["stage_08 topo do shaft", (_STAGE_08.SHAFT_RESPAWN as Vector2).x,
			_STAGE_08.SHAFT_WALL_X, (_STAGE_08.SHAFT_RECT as Rect2).get_center().x],
		_synthetic_mirrored_subject(),
	]

## SUJEITO SINTÉTICO — não é fase. Existe porque NENHUMA fase entregue entra pela
## DIREITA: todas as seis (02, 04, 05, 06, 07, 08) e as pilotos (01, 03) chegam à
## parede obrigatória vindo da esquerda, e o desenho que deixaria o player
## encontrá-la pela direita é level design, não rollout. Sem este sujeito o ramo
## `respawn_x < wall_x` de `_respawn_on_exit_side` (subida à direita da parede)
## não teria NENHUM caso real. `ShaftSection` suporta o espelho (boca alinhada à
## esquerda ⇒ `Shaft_Wall_L` em altura cheia, `Mouth_Wall_R` sempre).
## Construído ESPELHANDO em x=0 os números da fase 03 (parede, centro da subida,
## respawn): o lado de entrada vira a direita, a distância ao muro se conserva.
func _synthetic_mirrored_subject() -> Array:
	var sr: Rect2 = _STAGE_03.SHAFT_RECT
	return ["SINTÉTICO espelhado (entrada pela direita)",
		-(_STAGE_03.SHAFT_RESPAWN as Vector2).x,
		-(_STAGE_03.SHAFT_WALL_X as float),
		-sr.get_center().x]

## true se `respawn_x` cai do lado de SAÍDA da parede `wall_x`, dado que a subida
## fica do lado de `climb_x`.
func _respawn_on_exit_side(respawn_x: float, wall_x: float, climb_x: float) -> bool:
	return respawn_x > wall_x if climb_x < wall_x else respawn_x < wall_x

func _test_respawn_on_entry_side() -> void:
	var subjects := _respawn_subjects()
	if subjects.is_empty():
		_fail("respawn: lista de sujeitos vazia — a checagem passaria à toa")
		return
	var ok := true
	for subj: Array in subjects:
		var respawn_x: float = subj[1]
		var wall_x: float = subj[2]
		var climb_x: float = subj[3]
		if is_equal_approx(climb_x, wall_x):
			_fail("respawn: %s não define de que lado da parede x%.0f fica a subida"
				% [subj[0], wall_x])
			ok = false
			continue
		var side := "esquerda" if climb_x < wall_x else "direita"
		if _respawn_on_exit_side(respawn_x, wall_x, climb_x):
			_fail("respawn: %s renasce em x%.0f, do lado de SAÍDA da parede x%.0f (entrada pela %s)"
				% [subj[0], respawn_x, wall_x, side])
			ok = false
		else:
			print("PASS: %s renasce em x%.0f, %.0fpx à ENTRADA (%s) da parede x%.0f"
				% [subj[0], respawn_x, absf(wall_x - respawn_x), side, wall_x])
	# A derivação do lado tem de PEGAR o caso espelhado, senão ela própria passa à
	# toa: mesmo respawn, subida do outro lado da parede ⇒ lado de saída.
	for subj: Array in subjects:
		var mirrored: float = 2.0 * (subj[2] as float) - (subj[3] as float)
		if not _respawn_on_exit_side(subj[1], subj[2], mirrored):
			_fail("respawn: espelhar a subida de %s não acusou lado de saída — a derivação do lado passa à toa"
				% subj[0])
			ok = false
	# Controle negativo do sujeito sintético: o MESMO fixture com o respawn do lado
	# de SAÍDA tem de ser acusado. Sem isto o sujeito só passaria quando o código
	# está certo e continuaria passando com o ramo cego (respawn certo + ramo
	# morto = verde igual). É este controle que fica vermelho se o ramo da direita
	# for cegado.
	var syn := _synthetic_mirrored_subject()
	var syn_wall: float = syn[2]
	var syn_climb: float = syn[3]
	if syn_climb <= syn_wall:
		_fail("respawn: o sujeito sintético deveria entrar pela DIREITA (subida à direita da parede)")
		ok = false
	else:
		var bad_respawn := 2.0 * syn_wall - (syn[1] as float)   # reflexo pela parede ⇒ lado de saída
		if not _respawn_on_exit_side(bad_respawn, syn_wall, syn_climb):
			_fail("respawn: sintético entrado pela direita com respawn x%.0f (lado de SAÍDA, parede x%.0f) NÃO foi acusado — o ramo da direita está cego"
				% [bad_respawn, syn_wall])
			ok = false
		else:
			print("PASS: sintético (entrada pela direita) — respawn do lado de saída x%.0f é acusado" % bad_respawn)
	if ok:
		print("PASS: todo respawn cai do lado de entrada da parede obrigatória")
