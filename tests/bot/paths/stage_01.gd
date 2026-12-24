# tests/bot/paths/stage_01.gd — segmentos do caminho da fase 01
# Fase grande: zona1 (plats sobre lava instant-kill) → shaft ↓ → zona2 (plats sobre
# lava) → Corr1 → zona3 (plats + gêiseres) → shaft ↑ → zona4 (plats sobre lava) →
# Corr2 → boss. Marcadores {"t":"zone","n":N} permitem ?zone=N começar no trecho.
extends RefCounted

func path() -> Array:
	return [
		# ── Zona 1: sobe degraus (Plat + MovPlat alternados) sobre lava instant-kill.
		# No debug do bot as móveis ficam PARADAS (nas posições do .tscn), então são
		# pulos fixos: gaps ~96px subindo ~50px cada → jump_to comum. ──
		{"t": "zone", "n": 1},
		{"t": "screenshot", "label": "00_spawn"},
		{"t": "jump_to", "x": 1120.0, "jump_x": 948.0},   # → Z1MovPlat1 (beirada Plat1)
		{"t": "jump_to", "x": 1408.0, "jump_x": 1176.0},  # → Z1Plat2 (beirada MovPlat1)
		{"t": "screenshot", "label": "01_z1_plat2"},
		{"t": "jump_to", "x": 1728.0, "jump_x": 1532.0},  # → Z1MovPlat2 (beirada Plat2, gap 128)
		{"t": "jump_to", "x": 2048.0, "jump_x": 1788.0},  # → Z1Plat3 (beirada MovPlat2, gap 128)
		{"t": "jump_to", "x": 2368.0, "jump_x": 2172.0},  # → Z1MovPlat3 (lança na beirada+coyote, gap 128)
		{"t": "jump_to", "x": 2688.0, "jump_x": 2424.0},  # → Z1Plat4 (gap 128)
		{"t": "screenshot", "label": "02_z1_plat4"},
		# ── Shaft de descida (Plat4 → zona 2). Paredes top y640; o apex do pulo (~519)
		# passa por cima da ShaftWallL. ShaftP1-4 alternam x 3072/3200 descendo (zig-zag).
		# ?zone=6 spawna na Plat4 e começa aqui (debug rápido do shaft). ──
		{"t": "zone", "n": 6},
		{"t": "jump_to", "x": 3072.0, "jump_x": 2800.0},  # pula sobre ShaftWallL → ShaftP1 (934)
		{"t": "screenshot", "label": "03_shaft_p1"},
		# Descida zig-zag: mira na metade INTERNA de cada plataforma (longe das paredes,
		# senão o player encosta e o walk_to fica pulando) e no_hop desliga o hop-na-parede.
		# Alvo PASSADO da beirada (3136 +/- TOL 24) p/ o player andar até cair de fato.
		{"t": "walk_to", "x": 3185.0, "no_hop": true},    # anda além da beirada dir → cai na ShaftP2
		{"t": "wait",    "seconds": 3.0},                 # ESPERA pousar antes de trocar de direção
		{"t": "walk_to", "x": 3088.0, "no_hop": true},    # anda além da beirada esq → cai na ShaftP3
		{"t": "wait",    "seconds": 3.0},
		{"t": "walk_to", "x": 3230.0, "no_hop": true},    # → ShaftP4 (aceita pouso na parede dir ~3243)
		{"t": "wait",    "seconds": 3.0},
		{"t": "walk_to", "x": 3050.0, "no_hop": true},    # anda LEFT além da beirada 3136 → cai no Z2Floor
		{"t": "wait",    "seconds": 3.0},
		{"t": "walk_to", "x": 3500.0, "no_hop": true},    # Z2Floor (antes da Z2Plat1) — shaft validado
		{"t": "screenshot", "label": "04_shaft_bottom"},

		# ── Zona 2 "Rio de Lava": entrada → rafts → elev → ledge(2 gêis) → elev →
		# ledge(3 gêis) → raft → saída. Plats em 2560 (rafts/elev) e 2624 (ledges);
		# rafts/elev congelam no bot. Gêiseres dão dano (bot tanka). ──
		{"t": "zone", "n": 2},
		{"t": "screenshot", "label": "03_z2_spawn"},
		{"t": "jump_to", "x": 3940.0, "jump_x": 3690.0},  # Z2Entry → Raft1
		{"t": "jump_to", "x": 4280.0, "jump_x": 4030.0},  # → Raft2
		{"t": "jump_to", "x": 4632.0, "jump_x": 4370.0},  # → Elev1 (base)
		{"t": "jump_to", "x": 4900.0, "jump_x": 4700.0},  # → LedgeMed
		{"t": "screenshot", "label": "04_z2_med"},
		{"t": "walk_to", "x": 5420.0},                    # atravessa ledge médio (2 gêiseres)
		{"t": "jump_to", "x": 5740.0, "jump_x": 5500.0},  # → Elev2 (base)
		{"t": "jump_to", "x": 6050.0, "jump_x": 5810.0},  # → LedgeHard
		{"t": "screenshot", "label": "05_z2_hard"},
		{"t": "walk_to", "x": 6800.0},                    # atravessa ledge difícil (3 gêiseres)
		{"t": "jump_to", "x": 7100.0, "jump_x": 6850.0},  # → Raft3
		{"t": "jump_to", "x": 7480.0, "jump_x": 7190.0},  # → Z2Exit
		{"t": "walk_to", "x": 9800.0},                    # saída → Corredor1
		{"t": "screenshot", "label": "06_z2_exit"},

		# ── Zona 3 "Maré de Lava": piso+plataforma+buraco (entrada) → pula as passagens
		# sobre a maré (congelada baixa no bot) → piso+plataforma+buraco (saída) → shaft.
		# Entrada: piso 10560–11072 (2624) → plataforma 11072–11328 (topo 2560) → penhasco.
		# Passagens (topo 2624): 11600/12080/12560/13040/13520/14000/14480/14960 (vãos ~160).
		# Saída: plataforma 15240–15496 (topo 2560) → piso 15496–16392 (2624). Spawn 10800. ──
		{"t": "zone", "n": 3},
		{"t": "screenshot", "label": "05_z3_spawn"},
		{"t": "jump_to", "x": 11200.0, "jump_x": 10980.0},  # piso → plataforma de entrada (sobe 64)
		{"t": "jump_to", "x": 11600.0, "jump_x": 11300.0},  # plataforma → passagem 1 (penhasco)
		{"t": "jump_to", "x": 12080.0, "jump_x": 11740.0},  # → passagem 2
		{"t": "jump_to", "x": 12560.0, "jump_x": 12220.0},  # → passagem 3
		{"t": "jump_to", "x": 13040.0, "jump_x": 12700.0},  # → passagem 4
		{"t": "screenshot", "label": "06_z3_mid"},
		{"t": "jump_to", "x": 13520.0, "jump_x": 13180.0},  # → passagem 5
		{"t": "jump_to", "x": 14000.0, "jump_x": 13660.0},  # → passagem 6
		{"t": "jump_to", "x": 14480.0, "jump_x": 14140.0},  # → passagem 7
		{"t": "jump_to", "x": 14960.0, "jump_x": 14620.0},  # → passagem 8
		{"t": "jump_to", "x": 15368.0, "jump_x": 15100.0},  # → plataforma de saída (sobe 64)
		{"t": "walk_to", "x": 16150.0},                      # desce p/ piso da saída (para antes do shaft ↑)
		{"t": "screenshot", "label": "07_z3_exit"},

		# ── Zona 4 "Ascensão do Vulcão": base → escada-chase → patamar → escada-coupled
		# → topo(checkpoint) → cratera → cai no boss. Lavas congelam baixo no bot. ──
		{"t": "zone", "n": 4},
		{"t": "screenshot", "label": "07_z4_base"},
		# Escada-chase: degraus topo0 2520, dx192/dy104, largura256. Centro i=16608+i*192,
		# muro do próximo degrau = 16672+i*192 → jump_x dispara antes do muro.
		{"t": "jump_to", "x": 16544.0, "jump_x": 16440.0},   # base → degrau 0
		{"t": "jump_to", "x": 16736.0, "jump_x": 16578.0},   # → degrau 1 (pula o buraco)
		{"t": "jump_to", "x": 16928.0, "jump_x": 16770.0},   # → degrau 2
		{"t": "jump_to", "x": 17120.0, "jump_x": 16962.0},   # → degrau 3
		# ── SHAFT VERTICAL (x17424-17872, interior 448px, ~2900px de subida) ────
		# A escada-chase tem 3 degraus; o jump_to acima já pousa no Z4ShaftEntry
		# (x17000-17872, topo 2272). O caminho antigo seguia daqui por duas escadas
		# horizontais de 10 e 13 degraus até x22700 — geometria de um layout anterior,
		# que não existe mais. A zona 4 real sobe por wall-jump: paredes+plats
		# alternando lado (L1760 · R1312 · L800 · R352 · L-160), saliências de regrab
		# e espinhos instant-kill nas faces (sem gate de bot; a lava fica parada e os
		# crumbles sólidos sob o bot, esses sim têm gate).
		#
		# A subida usa `dash: true` no climb_to: o wall-jump COM dash afasta 120px da
		# parede (460 px/s por 0.26s) em vez de 60px, o que limpa a projeção de 64px
		# das saliências/plats — sem ele o player sobe colado e trava na base da
		# Z4Foot1 (medido: y2014, base em 2016). Ver _do_climb_to em stage_bot.gd.
		{"t": "zone", "n": 11},                                            # ?zone=11 = base do shaft (calibragem)
		{"t": "walk_to", "x": 17840.0, "land": true, "no_hop": true},      # encosta na parede direita
		# Entrada → WallPlat1: sobe a face DIREITA (livre de 2208 a 1376, só a Foot1
		# projetando) e chuta pra esquerda. O `at_y` só é testado quando o player
		# ENCOSTA na parede, e entre dois toques ele ganha ~127px, então precisa de
		# margem: com 1550 o overshoot entrava na tira de espinhos da WallPlat2
		# (1369-1401) e matava. 1700 fica acima do topo 1760 da plat (dá pra pousar
		# nela) e deixa 170px de folga até a tira.
		{"t": "wall_cross", "kick_on": 5, "to": "left", "land_y": 1678.0, "patience": 25.0},
		{"t": "screenshot", "label": "09_z4_plat1"},
		# WallPlat1 → WallPlat2: face ESQUERDA livre de 1760 a 864 (plat3), sem espinho
		# nessa faixa (L3 fica em 608-672).
		# `at_y` NÃO é uma altura livre: o chute sai no primeiro AGARRE igual ou acima
		# dele, e os agarres caem numa escada de ~131px — medidos nesta face, saindo da
		# plat1: 1567 · 1435 · 1304 · 1173. Pra descer EM CIMA da plat2 (topo 1312) o
		# chute precisa sair de ~1304; de 1173 o arco sobe por cima da plat e bate na
		# face direita bem na banda do Z4SpikeR2 (1120-1184), que mata — foi o que
		# aconteceu com 1200 E com 1300, que selecionam o mesmo agarre de 1173.
		# Daí 1310: logo acima do agarre certo. Ao mexer aqui, escolha um AGARRE.
		{"t": "wall_cross", "kick_on": 3, "to": "right", "land_y": 1230.0, "patience": 25.0},
		{"t": "screenshot", "label": "10_z4_plat2"},
		# ── DAQUI PRA CIMA: NÃO VALIDADO ───────────────────────────────────────
		# A WallPlat2 é até onde a subida foi exercitada. O trecho seguinte é o mais
		# difícil do shaft: a face DIREITA acima da plat2 tem a banda instant-kill do
		# Z4SpikeR2 (1120-1184) bem na altura do primeiro agarre saindo da plat
		# (~1113), então subir por ela mata. O desenho da fase manda chutar da plat2 e
		# REAGARRAR na Z4Foot3 (x17808-17872, topo 1056), logo ACIMA do espinho — é pra
		# isso que ela existe; só depois a face direita fica limpa (até a base da plat4,
		# em 416) e dá pra chutar pra esquerda e descer na plat3.
		# Os `at_y` abaixo são ESTIMATIVA: o chute sai no primeiro AGARRE igual ou
		# acima do limiar, e os agarres sobem em degraus de ~131px cuja altura depende
		# de onde a subida começou. Calibrar um por vez com
		# `--stage=01 --bot=1 --noenemies=1 --zone=11`, lendo onde o bot morre/trava.
		# 17660 NÃO é arbitrário: o walk_to completa com |dx| < TOL (24), então andando
		# pra ESQUERDA ele para em ~alvo+24 = 17684 — e é o ponto de lançamento que
		# define a FASE da escada de agarres da face esquerda (ver abaixo).
		{"t": "walk_to", "x": 17660.0, "land": true},                      # beirada esquerda da plat2
		# plat2 → Z4Foot3: a face DIREITA acima da plat2 tem a banda instant-kill do
		# Z4SpikeR2 (1120-1184) na altura do primeiro agarre (~1113) — subir colado nela
		# mata. Então cruza: pula da beirada esquerda da plat2 (192px até a parede L,
		# dentro do alcance de 196px do pulo simples), sobe a face ESQUERDA (livre de
		# 1312 até a base da plat3, em 864) e chuta de volta pra DIREITA já ACIMA do
		# espinho, pousando na Z4Foot3 (x17808-17872, topo 1056 → y 974).
		# Errar PRA CIMA aqui é seguro: o player desce colado na parede e a saliência
		# para a queda. Errar pra baixo cai na banda de espinho e mata.
		{"t": "wall_cross", "kick_on": 3, "to": "right", "land_y": 1000.0, "patience": 25.0},
		{"t": "screenshot", "label": "11_z4_foot3"},
		# Z4Foot3 → WallPlat3: sobe a face DIREITA (limpa de 1056 até a base da plat4,
		# 416) e chuta pra ESQUERDA em cima da plat3 (topo 800 → y 718). É o trecho mais
		# apertado do shaft: a janela de agarre de lançamento é (749, 830] — abaixo de 749
		# o arco entra na banda do Z4SpikeL3 (608-672) na hora em que o player encosta na
		# faixa x do espinho (centro 17472), e acima de 830 ele chega baixo demais e bate
		# na FACE da plat3 em vez de pousar em cima. A escada natural medida saindo da
		# Foot3 é 965 · 731 · 600 · 469: 731 passa 18px abaixo da janela (morre no L3),
		# 600 bate na face da Foot4 e escorrega pro L3, e 469 morre na tira de espinhos
		# da plat4 (409-441, x17648-17776) ainda na subida. Daí o `regrab_y`: o bot solta
		# o direcional depois do 2º chute e deixa o player cair até 660, voltando pra
		# parede só então — o agarre #3 sai a ~780, no meio da janela.
		{"t": "wall_cross", "kick_on": 3, "regrab_y": 660.0, "to": "left", "land_y": 740.0, "patience": 25.0},
		{"t": "screenshot", "label": "12_z4_plat3"},
		# plat3 → Z4Foot4: a face ESQUERDA acima da plat3 é intransitável (a própria
		# Foot4 em 544-608 e a banda do Z4SpikeL3 em 608-672 ficam na altura do primeiro
		# agarre), então de novo cruza: pula pra DIREITA, sobe aquela face e chuta pra
		# ESQUERDA. Aqui NÃO dá pra pousar em cima da Foot4: pousar exigiria um agarre
		# ≤562, e todo arco saindo de ≤566 passa no apex dentro da tira de espinhos da
		# plat4 (409-441, x17648-17776) — as duas faixas não se cruzam. Por isso o cross
		# termina AGARRADO na face da saliência (`face_y`) e o climb_to seguinte monta o
		# topo com um pulo de parede simples (sem dash: 60px de afastamento mantêm o
		# player fora da faixa x da tira, e da face o pulo já sobe acima do topo 544).
		{"t": "walk_to", "x": 17660.0, "land": true},                      # anda pra direita na plat3 (para em ~17636)
		{"t": "wall_cross", "kick_on": 2, "to": "left", "land_y": 480.0, "face_y": 560.0, "patience": 25.0},
		# Foot4 (agarrado na face) → Z4Foot5: NÃO precisa pousar no topo da Foot4 — a face
		# ESQUERDA acima dela está limpa até a base da plat5 (-96) (medido: um climb_to
		# solto aqui subiu até estolar em y-73, sob a plat5), então o mesmo wall_cross que
		# sobe por essa face já atravessa pra Foot5 (topo 96 → y 14). Pula a plat4 e a
		# plat5 de propósito: o bot verifica travessia, não visita toda plataforma.
		# Janela do agarre de lançamento: (29, 114] — acima de 29 pra não bater na base da
		# plat5 (o apex sobe 127px e bater lá joga o player na face da Foot5 → Z4SpikeR3)
		# e abaixo de 114 pra chegar na beirada da Foot5 com os pés acima do topo 96.
		# O agarre #1 é a própria face da Foot4 (o player já começa o segmento agarrado).
		{"t": "climb_to", "y": 462.0, "side": "left", "patience": 15.0},   # face da Foot4 → topo 544
		{"t": "screenshot", "label": "13_z4_foot4"},
		# Foot4 (topo) → Z4Foot5: o pouso em cima da saliência de 64px exige chegar na
		# parede com os pés acima do topo 96, o que pede um agarre em (29, 72] — acima de
		# 29 pra não bater na base da plat5 e abaixo de 72 pra não raspar. Montar o topo da
		# Foot4 antes é justamente o que põe a escada em fase: saindo de 462 ela dá
		# 462 · 331 · 200 · 69, e 69 cai dentro. Saindo da FACE (472) a escada vira
		# 472 · 380 · 248 · 117 e nenhum degrau serve: com 117 o player pousa raspando a
		# beirada esquerda da Foot5 (x~17781) e escorrega pra plat4 no segmento seguinte
		# (medido 2x). Desviar pela plat4 também não serve — chegar na parede entre o topo
		# dela (352) e o da Foot5 cruza a banda do Z4SpikeR3 (160-224) e mata
		# (medido: died@17822,172).
		# climb_plain: com dash o chute entra 120px no shaft e bate na Z4Crumble1
		# (x17528-17656, y76-108); com 60px passa 4px livre dela.
		{"t": "wall_cross", "kick_on": 4, "climb_plain": true, "to": "right", "land_y": 30.0, "patience": 25.0},
		{"t": "screenshot", "label": "14_z4_foot5"},
		# Reta final: a face L acima da plat5 tem a banda de 200px do Z4SpikeL4
		# (-480..-280) e a face R acima da Foot2 tem a do Z4SpikeR4 (-636..-476) ⇒ colar
		# numa parede só, até o fim, morre. Sobe pela R até a Z4Foot2 (topo -352, logo
		# ABAIXO da banda R4), pivota na Z4Crumble2 (x17584-17712, topo -420, sólida sob o
		# bot) e sai pela L já ACIMA da banda L4, pela boca (vão x17424-17520).
		# A plat5 fica de fora: dela não dá pra subir — a face E acima dela é justamente a
		# banda do L4, na altura do primeiro agarre.
		{"t": "zone", "n": 12},                                            # ?zone=12 = topo da Foot5 (calibragem da reta final)
		# Foot5 → Foot2: a face DIREITA acima da Foot5 está limpa (o Z4SpikeR3, 160-224,
		# fica ABAIXO do topo 96 da Foot5), então aqui sobe colado mesmo — com dash, pra
		# limpar a projeção de 64px das saliências (mesma mecânica da Z4Foot1).
		# Encosta na parede ANTES de subir: chegando da travessia o player pousa na
		# beirada ESQUERDA da Foot5 (x~17788, 44px longe da parede), e dali o climb_to não
		# tem parede pra chutar — do ?zone=12 (spawn já colado) o mesmo segmento passa.
		{"t": "walk_to", "x": 17860.0, "land": true, "no_hop": true},
		{"t": "climb_to", "y": -434.0, "side": "right", "dash": true, "plain_above": -300.0, "patience": 25.0},
		{"t": "screenshot", "label": "15_z4_foot2"},
		# Foot2 → Crumble2: pulo simples pra esquerda, 68px de subida. jump_x 17820 porque
		# a saliência tem só 64px — andando pra esquerda o player perde o apoio em x17788,
		# então o lançamento tem que sair ANTES disso (com 17760 o pulo dependia de 4px de
		# coyote time).
		{"t": "jump_to", "x": 17648.0, "jump_x": 17820.0},                 # → Z4Crumble2 (topo -420)
		{"t": "screenshot", "label": "16_z4_crumble2"},
		# Crumble2 → topo: `dash_launch` (ver _do_climb_to) — o pulo simples pra esquerda
		# chegaria na parede na mesma altura (-502), dentro da banda L4. Depois é subida
		# em chaminé no canal de 96px da boca até o piso do topo (-1074 → y -1156).
		{"t": "climb_to", "y": -1156.0, "side": "left", "dash": true, "dash_launch": true, "exit_x": 17700.0, "patience": 30.0},
		{"t": "screenshot", "label": "17_z4_top"},
		{"t": "walk_to", "x": 17800.0, "land": true},                      # Z4PreR (x17520-17968)
		{"t": "walk_to", "x": 19300.0, "land": true, "patience": 20.0},    # corredor → arena do boss
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "18_boss"},
	]
