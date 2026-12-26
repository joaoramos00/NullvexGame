# tests/bot/paths/stage_04.gd — segmentos do caminho da fase 04 (Gravitus, gravidade).
# Fase horizontal: piso em y800 (em pé = 718) de x0 a x21400, 4 zonas ligadas por
# corredores (CP1 9600–10400, CP2 15200–16000, CP3 19200–20000) e arena do boss
# 20000–21400. Z1 poço de gravidade + vão pulável · Z2 câmaras de empuxo sobre dois
# abismos de 560px e a torre do SubTank · Z3 esmagadores + poços-refúgio · Z4
# singularidade com pouso central, ilha e vão final.
# O marcador {"t":"rides"} mantém as câmaras de empuxo VIVAS no run (sem elas os vãos
# da Z2 não têm travessia: 560px contra ~450px de dash-jump). Esmagador e poço de
# gravidade seguem parados — perigo não entra na conta da travessia.
# Marcadores {"t":"zone","n":N} permitem ?zone=N começar no trecho.
extends RefCounted

func path() -> Array:
	return [
		{"t": "rides"},
		{"t": "zone", "n": 1},
		{"t": "screenshot", "label": "00_spawn"},
		# Ilha Z1_FP1 (1200–1904, plat 1392–1712 topo 736): degrau de 64px, auto-hop.
		{"t": "walk_to", "x": 1550.0},
		{"t": "screenshot", "label": "01_z1_ilha"},
		{"t": "walk_to", "x": 2050.0},
		# Poço 2900–3100 com catch em 864 (entrada da alcova secreta, gate do Voltrix —
		# o bot não tem habilidade, então só atravessa por cima do teto da alcova, que é
		# piso normal em 3164–3400).
		# O portao some sob o bot, abrindo a coluna 3100-3164 (chao 928): pula de 3080 por cima dela.
		{"t": "walk_to", "x": 2980.0, "land": true},
		{"t": "jump_to", "x": 3300.0, "jump_x": 3080.0},
		{"t": "screenshot", "label": "02_z1_alcova"},
		# Vão mortal 4200–4380 (180px) com o Z1_Well1 por cima (parado no bot).
		{"t": "walk_to", "x": 4150.0, "land": true},
		{"t": "jump_to", "x": 4500.0, "jump_x": 4170.0},
		{"t": "screenshot", "label": "03_z1_vao"},
		{"t": "walk_to", "x": 4700.0},
		{"t": "zone", "n": 2},
		# Abismo mortal 5600–6160 (560px): só se cruza DENTRO da Z2_Lift1 (x5500–6260,
		# y300–800), e com DASH. O empuxo 700 contra a gravidade 980 deixa a queda em
		# 280 px/s², mas o teto da Z2 (face em 416) corta a subida em 302px e o voo rende
		# só ~480px na horizontal a 200 px/s — menos que o vão (medido: apex em y416,
		# queda no vão em x6075, died@6201,1858). Com dash-jump (460 px/s) o mesmo tempo
		# de ar vira ~1100px e o pouso cai em ~6540, no meio do piso 6160–7800.
		{"t": "walk_to", "x": 5560.0, "land": true, "no_hop": true},
		{"t": "dash_to", "x": 6600.0, "leap": true, "jump_x": 5570.0, "patience": 25.0},
		{"t": "screenshot", "label": "04_z2_flutua1"},
		# Torre do SubTank (x7100–7228, topo 480) BLOQUEIA o piso. Por cima no empuxo não
		# dá: o teto baixo (416) só abre em 7040, deixando 40px de faixa pra ganhar os
		# 320px de altura — o arco passa 7px abaixo do topo. Mas a torre é StaticBody2D
		# agarrável (sem no_wall_grab), então sobe por wall-jump, e o teto ali é 320
		# (face 288), de sobra. O empuxo da Z2_Lift2 ainda ajuda a subida.
		{"t": "zone", "n": 6},                                            # ?zone=6 = pé da torre
		{"t": "walk_to", "x": 7060.0, "land": true},
		# 420 e não 398 (a altura exata em pé no topo): o climb_to fecha com `y <= alvo`,
		# e em pé lá o player fica em 398.0001 — sem folga ele nunca fecha, segue andando
		# pra direita, desce da torre e cai no abismo seguinte (medido: died@8270,1860).
		# exit_x = meio da torre: sem ele o player sobe agarrado (o empuxo o faz SUBIR na
		# parede, não escorregar) e limpa o topo, mas o controle aéreo segue empurrando
		# pra direita e ele passa por cima da torre inteira, pousa do outro lado e sai
		# andando até cair no abismo seguinte (medido: apex em x7177/y329, pouso em 7357,
		# died@8270,1860). Com exit_x ele volta pro centro e pousa em cima.
		# Alvo 420 e não 398 (a altura exata em pé no topo): o climb_to fecha com
		# `y <= alvo` e em pé lá o player fica em 398.0001.
		{"t": "climb_to", "y": 420.0, "side": "right", "exit_x": 7164.0, "patience": 25.0},
		{"t": "screenshot", "label": "05_z2_torre"},
		{"t": "walk_to", "x": 7700.0, "land": true, "patience": 20.0},
		# Segundo abismo 7800–8360 (560px), Z2_Lift3 (x7700–8460) — mesmo dash-jump.
		{"t": "walk_to", "x": 7760.0, "land": true, "no_hop": true},
		{"t": "dash_to", "x": 8800.0, "leap": true, "jump_x": 7770.0, "patience": 25.0},
		{"t": "screenshot", "label": "06_z2_flutua2"},
		# ── SUBIDA OBRIGATÓRIA DA Z2 (shaft 8448-9024, parede 9024-9088) ─────────
		# O trecho 8360-9600 deixou de ser plano: a parede x9024-9088 vai do piso
		# (y992) ao topo da boca (y-992) e veda o caminho — passa-se POR CIMA.
		# Arranjo medido com `--geom=04` (todo x aqui é FACE de geometria; os x dos
		# dicionários de segmento são CENTRO DO PLAYER, ~21px da face pelo raio 20
		# da cápsula). É o envelope da fase 02 deslocado +2432:
		#   baffles  Plat1 L topo 352 (8448-8832) · Plat2 R topo   32 (8640-9024)
		#            Plat3 L topo -288 (8448-8832) · Plat4 R topo -480 (8640-9024)
		#            → projetam 384 ⇒ vão livre 192 = o alcance que fecha a travessia
		#   espinhos tiras de kill sob Plat2 e Plat3, em x8672-8800 (y89-121 e
		#            -231..-199). NÃO congelam sob o bot: `shaft_hazard` é Area2D de
		#            kill e não olha `bot_enabled`. A cadência de 320 entre os baffles
		#            espinhados existe justamente para o PULO em pé no baffle de baixo
		#            não encostar nelas (ver a nota em stage_04_scene.gd).
		#   crumbles 8544-8608 topo 192 · 8880-8944 topo -128
		#   boca     8928-9024, de -992 a -576; tampa Shaft_TopCap1 8448-8928 (base -576)
		# Gabarito das fases 02/03: cada `wall_cross` com dash anda ~190px e ganha
		# ~80px de altura — monta a BORDA do baffle oposto, a 192px da parede.
		# Alvo 9014 = 10px aquém da face 9024: a cápsula trava o centro em ~9003 e o
		# walk_to fecha pela TOL de 24.
		{"t": "walk_to", "x": 9014.0},
		{"t": "screenshot", "label": "06b_z2_pe_do_shaft"},
		# Face DIREITA (livre do piso 992 até a base da Plat2, 160) → Plat1 (L, topo 352).
		{"t": "wall_cross", "kick_on": 3, "to": "left", "land_y": 280.0, "patience": 25.0},
		{"t": "screenshot", "label": "06c_z2_plat1"},
		# Plat1 → Plat2 (R, topo 32): sobe pela face ESQUERDA (livre de 352 até a base
		# da Plat3, -224) e chuta pra direita, montando a borda esquerda da Plat2 (8640).
		# kick_on 2, e NÃO 3: a escada da face esquerda acima da Plat1 é 269 / -7 / -138
		# (medida com DBG_GRABS), e chutar de -138 faz o apex passar pela tira da Plat3
		# (x8672-8800, y-231..-199) — morreu ali em died@8667,-204. De -7 o arco inteiro
		# fica abaixo da tira e pousa na Plat2.
		{"t": "wall_cross", "kick_on": 2, "to": "right", "land_y": -40.0, "patience": 25.0},
		{"t": "screenshot", "label": "06d_z2_plat2"},
		# Plat2 → Plat3 (L, topo -288): face DIREITA, livre de 32 até a base da Plat4 (-416).
		{"t": "wall_cross", "kick_on": 3, "to": "left", "land_y": -360.0, "patience": 25.0},
		{"t": "screenshot", "label": "06e_z2_plat3"},
		# Plat3 → Plat4 (R, topo -480): face ESQUERDA, livre de -288 até a tampa (-576).
		{"t": "wall_cross", "kick_on": 3, "to": "right", "land_y": -552.0, "patience": 25.0},
		{"t": "screenshot", "label": "06f_z2_plat4"},
		# Plat4 → topo da parede obrigatória (Mouth_Wall_R, 9024-9088, topo -992 → em pé
		# -1074). Chaminé de 96px (boca 8928-9024), alternando as duas faces. SEM dash de
		# propósito: o chute com dash afasta 120px, mais que o canal de 96, e bateria na
		# tampa. `exit_x` é OBRIGATÓRIO: passando de -992 o player está acima do topo da
		# parede e ainda indo pra direita; sem ele passa batido e cai na calha.
		# 9056 = centro do topo da parede.
		{"t": "climb_to", "y": -1074.0, "side": "right", "exit_x": 9056.0, "patience": 30.0},
		{"t": "screenshot", "label": "06g_z2_topo"},
		# Descida pela calha 9088-9280 de volta ao piso y800: única saída do topo pro
		# lado de avanço. 9184 é o meio dela, longe das duas faces, e é onde fica o
		# pickup de munição de habilidade.
		{"t": "walk_to", "x": 9184.0, "land": true, "patience": 20.0},
		{"t": "screenshot", "label": "06h_z2_calha"},
		# Esmagador da Z2 em 9344-9472 (repouso 448-544, embutido no teto; parado no
		# bot, logo passa-se por baixo).
		{"t": "walk_to", "x": 9500.0, "patience": 20.0},
		{"t": "screenshot", "label": "07_z2_fim"},
		{"t": "zone", "n": 3},
		# Esmagadores parados no teto (y448–544, embutidos) — não obstruem.
		{"t": "walk_to", "x": 11300.0, "patience": 20.0},
		{"t": "walk_to", "x": 12100.0, "land": true, "patience": 15.0},   # poço 11700–11900
		{"t": "screenshot", "label": "08_z3_poco1"},
		{"t": "walk_to", "x": 13500.0, "patience": 20.0},
		{"t": "walk_to", "x": 14300.0, "land": true, "patience": 15.0},   # poço 13900–14100
		{"t": "walk_to", "x": 15100.0, "patience": 20.0},
		{"t": "screenshot", "label": "09_z3_fim"},
		{"t": "zone", "n": 4},
		# Poço 16200–16400 com catch em 864 = entrada da alcova do portão do Luxar
		# (Plano 17), que agora guarda o 1UP. O portão some sob o bot, abrindo a
		# coluna 16400–16464 (chão 928): pula de 16380 por cima dela e pousa no teto
		# da alcova (16464–16700, topo 800). Mesmo gabarito da alcova da Z1.
		{"t": "walk_to", "x": 16280.0, "land": true},
		{"t": "jump_to", "x": 16600.0, "jump_x": 16380.0},
		{"t": "screenshot", "label": "09b_z4_alcova"},
		# Vão 16800–17160 (360px) com a Z4_MidPlat no meio (16916–17044, topo 800 = nível
		# do piso): dois saltos de 116px, com o Z4_Well1 por cima (parado).
		{"t": "walk_to", "x": 16760.0, "land": true, "no_hop": true},
		{"t": "jump_to", "x": 16980.0, "jump_x": 16770.0},
		{"t": "screenshot", "label": "10_z4_midplat"},
		{"t": "jump_to", "x": 17250.0, "jump_x": 17020.0},
		{"t": "walk_to", "x": 17900.0, "patience": 20.0},                 # ilha Z4_FP1
		{"t": "screenshot", "label": "11_z4_ilha"},
		{"t": "walk_to", "x": 18450.0, "land": true, "patience": 15.0},
		# Vão mortal 18510–18690 (180px).
		{"t": "jump_to", "x": 18800.0, "jump_x": 18480.0},
		{"t": "screenshot", "label": "12_z4_vao"},
		{"t": "walk_to", "x": 19150.0, "patience": 15.0},
		{"t": "walk_to", "x": 20100.0, "patience": 25.0},                 # corredor do CP3
		{"t": "zone", "n": 5},
		{"t": "walk_to", "x": 20700.0, "patience": 15.0},
		{"t": "wait", "seconds": 1.5},
		{"t": "screenshot", "label": "13_boss"},
	]
