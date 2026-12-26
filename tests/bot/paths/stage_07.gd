# tests/bot/paths/stage_07.gd — segmentos do caminho da fase 07 (Luxar, luz).
# Piso CONTÍNUO de ponta a ponta (medido com `stage_geom.tscn -- --geom=07`), com DUAS
# exceções abertas pelo Plano 17: a parede obrigatória da subida da Z1 (x1984–2048, do
# piso ao topo da boca) e o poço/alcova do portão do Umbraex no fim da Z3.
# O resto do que a fase tem é perigo e gate, e tudo isso fica inerte no bot —
# feixes de luz (light_beam), zona de visão reduzida (vision_limit_zone), interruptores
# (light_switch) — e o Z3_Gate [9668,9732] nasce ABERTO nesse modo (o stage_07_scene só
# ativa a colisão dele fora do bot). Então o caminho é andar, subindo nas duas
# saliências de prêmio que cruzam a passagem.
#
# As saliências (Z2_ArmorLedge 5020-5180 e Z3_ExtraLedge 9820-9980, ambas em y702..734)
# ficam 14px dentro da altura da cabeça de quem anda no piso (720) — não dá pra passar
# por baixo. Do piso o pé sobe até 682, 20px acima do topo delas, então pular em cima e
# descer do outro lado resolve. Mesmo caso da fase 06.
extends RefCounted

func path() -> Array:
	return [
		{"t": "zone", "n": 1},
		{"t": "screenshot", "label": "00_spawn"},
		{"t": "walk_to", "x": 1600.0, "patience": 20.0},                     # passa sob o Z1_Beam1
		# ── SUBIDA OBRIGATÓRIA DA Z1 (shaft 1472-1984, parede 1984-2048) ────────
		# O vão entre os dois feixes retos deixou de ser plano: a parede x1984-2048
		# vai do piso (y992) ao topo da boca (y-992) e veda o caminho — passa-se POR
		# CIMA. Arranjo medido com `--geom=07`; é o envelope das fases 03/06 (interior
		# 512, baffle 320, fundo 448 sobre piso 800) com o CARÁTER da 07: cadência 384
		# (a mais alta do rollout) e só DUAS saliências, de 128px.
		#   baffles    Plat1 L topo 352 (1472-1792) · Plat2 R topo -32 (1664-1984)
		#   saliências Foot1 L 1472-1536 (96..224) · Foot2 R 1920-1984 (-288..-160)
		#   crumble    1664-1792 topo 160
		#   boca       1888-1984, de -992 a -576; tampa Shaft_TopCap1 1472-1888
		#   calha      2048-2240, fechada à direita pela Z1_ShaftChuteR (fundo 448,
		#              então o piso segue passável por baixo dela)
		# A subida fica ANTES da armadura de pernas (Z2_ArmorLedge, x5100) de
		# propósito: com ela no bolso o `wall_cross` DESTE BOT desaba, porque ele toca
		# pulo a cada frame e gasta a caminhada no ar (ver a nota em
		# stage_07_scene.gd). Não é bypass de jogador — é navegação de bot.
		{"t": "zone", "n": 6},
		# Encosta na face x1984; o alvo 10px além fecha pela TOL de 24.
		{"t": "walk_to", "x": 1974.0},
		{"t": "screenshot", "label": "00b_z1_pe_do_shaft"},
		# Face DIREITA (livre do piso 992 até a base da Plat2, 32) → Plat1 (L, topo 352).
		{"t": "wall_cross", "kick_on": 3, "to": "left", "land_y": 280.0, "patience": 25.0},
		{"t": "screenshot", "label": "00c_z1_plat1"},
		# Plat1 → Foot1 e Foot1 → Plat2. Os dois `walk_to` NÃO são cosméticos: as duas
		# saliências ficam 48px acima da cabeça de quem está em pé no baffle de baixo
		# COLADO na parede (armadilha da sombra, mesma das fases 03/06), então o agarre
		# tem de cair na FACE DA SALIÊNCIA, não na face da parede debaixo dela. A janela
		# de lançamento é estreita e foi derivada, não chutada: do apoio, o pulo simples
		# sobe 117.6px em 0.49s (y = y0 − (480t − 490t²), 200px/s na horizontal), e a
		# cabeça só passa da base da saliência entre t=0.113 e t=0.866 — ou seja o x de
		# contato com a face (face ∓ 20) tem de cair entre 22 e 173px de pista. Daí
		# 1625 (contato em 1556, face da Foot1 em 1536) e 1832 (contato em 1900, face da
		# Foot2 em 1920). Lançar de 1762 (46px da sombra, a receita da fase 06) põe o
		# ÁPICE debaixo da saliência e o player bate de cabeça — medido.
		{"t": "walk_to", "x": 1625.0, "land": true, "no_hop": true},
		{"t": "climb_to", "y": 14.0, "side": "left", "dash": true, "leap": true, "patience": 30.0},
		{"t": "wall_cross", "kick_on": 2, "to": "right", "land_y": -104.0, "patience": 25.0},
		{"t": "screenshot", "label": "00d_z1_plat2"},
		# Plat2 → Foot2 (R, topo -288 → em pé -370).
		{"t": "walk_to", "x": 1832.0, "land": true, "no_hop": true},
		{"t": "climb_to", "y": -370.0, "side": "right", "dash": true, "leap": true, "patience": 30.0},
		{"t": "screenshot", "label": "00e_z1_foot2"},
		# Foot2 → topo da parede obrigatória (Mouth_Wall_R, 1984-2048, topo -992 → em
		# pé -1074). Chaminé de 96px (boca 1888-1984), alternando as duas faces. SEM
		# dash de propósito: o chute com dash afasta 120px, mais que o canal de 96.
		# `exit_x` é OBRIGATÓRIO; 2016 = centro do topo da parede obrigatória.
		{"t": "climb_to", "y": -1074.0, "side": "right", "exit_x": 2016.0, "patience": 30.0},
		{"t": "screenshot", "label": "00f_z1_topo"},
		# Descida pela calha 2048-2240 de volta ao piso y800: única saída do topo pro
		# lado de avanço. 2144 é o meio dela e é onde fica o pickup de munição.
		{"t": "walk_to", "x": 2144.0, "land": true, "patience": 20.0},
		{"t": "screenshot", "label": "00g_z1_calha"},
		{"t": "walk_to", "x": 2900.0, "patience": 25.0},                     # e sob o Z1_Beam2
		{"t": "screenshot", "label": "01_z1_feixes"},
		{"t": "walk_to", "x": 3900.0, "patience": 25.0},                     # corredor do CP1
		{"t": "zone", "n": 2},
		{"t": "walk_to", "x": 4960.0, "land": true, "no_hop": true},
		{"t": "jump_to", "x": 5100.0, "jump_x": 4960.0, "patience": 15.0},   # topo da Z2_ArmorLedge (702)
		{"t": "screenshot", "label": "02_z2_armadura"},
		{"t": "walk_to", "x": 5260.0, "land": true, "patience": 15.0},       # desce pelo lado direito
		{"t": "walk_to", "x": 7900.0, "patience": 30.0},
		{"t": "zone", "n": 3},
		{"t": "walk_to", "x": 9600.0, "patience": 30.0},                     # zona escura + interruptor
		{"t": "screenshot", "label": "03_z3_escuro"},
		{"t": "walk_to", "x": 9760.0, "land": true, "no_hop": true},         # passa pelo Z3_Gate aberto
		{"t": "jump_to", "x": 9900.0, "jump_x": 9760.0, "patience": 15.0},   # topo da Z3_ExtraLedge
		{"t": "walk_to", "x": 10060.0, "land": true, "patience": 15.0},
		{"t": "screenshot", "label": "04_z3_fim"},
		# Poço 9984-10112 com catch em 864 = entrada da alcova do portão do Umbraex
		# (Plano 17), que guarda o 1UP. O portão some sob o bot, abrindo a coluna
		# 10112-10176 (chão 928): pula de 10092 por cima dela e pousa na laje de teto
		# da alcova (10176-10400, topo 800). Mesmo gabarito das fases 04 e 06.
		{"t": "jump_to", "x": 10300.0, "jump_x": 10092.0, "patience": 15.0},
		{"t": "screenshot", "label": "04b_z3_alcova"},
		{"t": "zone", "n": 4},
		{"t": "walk_to", "x": 12600.0, "patience": 30.0},                    # CP2 → Z4 → porta da arena
		{"t": "zone", "n": 5},
		{"t": "walk_to", "x": 13000.0, "patience": 20.0},
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "05_boss"},
	]
