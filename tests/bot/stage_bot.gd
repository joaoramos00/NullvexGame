# tests/bot/stage_bot.gd — autopilot que atravessa a fase (Approach A)
extends Node

const TOL := 24.0
const JUMP_X_TOL := 48.0   # jump_to completa ao aterrissar perto do x-alvo (altura implícita pela plataforma)
const STUCK_EPS := 2.0
const STUCK_TIMEOUT := 4.0
const JUMP_HOLD := 0.12
const DASH_HOLD := 0.08
# DBG_GRABS=true: imprime "DBG_GRAB x,y" a cada novo agarre durante um wall_cross e
# "DBG_CROSS x,y" no agarre em que o chute de travessia sai. É assim que se calibra um
# `kick_on` novo: põe um kick_on alto de propósito (a subida estola sob a plat de cima,
# que projeta 256px e não dá pra passar), lê a escada de agarres impressa e escolhe o
# índice. Ver docs/stage_01/shaft_z4.md.
const DBG_GRABS := false
const DBG_SEGS := false        # imprime cada troca de segmento (ver _advance)

var _player: CharacterBody2D = null
var _path: Array = []
var _idx: int = 0
var _seg_time: float = 0.0
var _last_dist: float = INF
var _stuck_timer: float = 0.0
var _jump_hold: float = 0.0
var _dash_hold: float = 0.0
var _seg_jumped: bool = false   # leap one-shot por segmento (dash-jump)
var _on_wall_prev: bool = false   # wall_cross: detecção de borda do agarre
var _grab_n: int = 0             # wall_cross: nº do agarre atual (1-based)
var _cross_airborne: bool = false  # wall_cross: já soltou da parede de lançamento
var _cross_kicked: bool = false  # wall_cross: o dash-kick de travessia já saiu
var _board_px: float = INF       # board: x da plataforma no frame anterior (direção dela)
var _node_cache: Dictionary = {}  # nós da cena (plataformas móveis) por nome
var _done: bool = false

func _ready() -> void:
	if _player == null:
		_player = _find_player()
	_path = _load_path()
	if _path.is_empty():
		print("BOT_STUCK:no_path@0,0")
		_done = true
		return
	# Debug ?zone=N: começa o caminho no marcador {"t":"zone","n":N} (calibração rápida
	# de uma zona, pareado com o spawn por zona da cena).
	if DebugBoot.zone > 0:
		for i in _path.size():
			var s: Dictionary = _path[i]
			if str(s.get("t", "")) == "zone" and int(s.get("n", -1)) == DebugBoot.zone:
				_idx = i
				break
	print("BOT_START")

func _find_player() -> CharacterBody2D:
	var nodes := get_tree().get_nodes_in_group("player")
	return nodes[0] if nodes.size() > 0 else null

func _load_path() -> Array:
	var path := "res://tests/bot/paths/stage_%02d.gd" % StageManager.current_stage_id
	if not ResourceLoader.exists(path):
		return []
	var inst: Object = (load(path) as GDScript).new()
	var segs: Array = inst.path() if inst.has_method("path") else []
	# "board" (plataforma móvel) ou "rides" (marcador explícito, p/ câmara de empuxo e
	# afins) = a fase se atravessa MONTADO em algo, então essas mecânicas precisam ficar
	# vivas durante o run — o padrão é congelá-las (ver moving_platform.gd, lift_zone.gd).
	for s: Dictionary in segs:
		var st := str(s.get("t", ""))
		if st == "board" or st == "rides":
			DebugBoot.bot_rides = true
			break
	return segs

func _physics_process(delta: float) -> void:
	if _done or _player == null:
		return
	# Detecção de morte: queda/dano que mata o player desincroniza o caminho.
	if _player.is_dead:
		var dp := _player.global_position
		print("BOT_STUCK:died@%d,%d" % [int(dp.x), int(dp.y)])
		_done = true
		_release_all()
		return
	if _jump_hold > 0.0:
		_jump_hold -= delta
		if _jump_hold <= 0.0:
			Input.action_release("jump")
	if _dash_hold > 0.0:
		_dash_hold -= delta
		if _dash_hold <= 0.0:
			Input.action_release("dash")
	if _idx >= _path.size():
		_finish()
		return
	var seg: Dictionary = _path[_idx]
	var t := str(seg.get("t", ""))
	var complete := false
	match t:
		"walk_to":    complete = _do_walk_to(seg)
		"dash_to":    complete = _do_dash_to(seg)
		"jump_to":    complete = _do_jump_to(seg)
		"climb_to":   complete = _do_climb_to(seg)
		"wall_cross": complete = _do_wall_cross(seg)
		"drop":       complete = _do_drop(seg)
		"wait":       complete = _do_wait(seg, delta)
		"screenshot": complete = _do_screenshot(seg)
		"board":      complete = _do_board(seg)
		"zone":       complete = true   # marcador (no-op) p/ ?zone=N começar aqui
		_:            complete = true
	if not complete and (t == "walk_to" or t == "dash_to" or t == "jump_to" or t == "climb_to" or t == "wall_cross" or t == "board"):
		if _check_stuck(seg, delta):
			return
	if complete:
		_release_dirs()
		_advance()

func _advance() -> void:
	# DBG_SEGS=true: imprime cada troca de segmento com a posição em que o anterior
	# fechou. É o primeiro lugar pra olhar quando o bot "pula" um trecho do caminho —
	# foi assim que apareceu o climb_to da torre da fase 04 que nunca fechava.
	if DBG_SEGS and _idx < _path.size() and _player != null:
		var sg: Dictionary = _path[_idx]
		print("DBG_SEG #%d %s -> p=%d,%d" % [_idx, str(sg.get("t","")), int(_player.global_position.x), int(_player.global_position.y)])
	_idx += 1
	_seg_time = 0.0
	_stuck_timer = 0.0
	_last_dist = INF
	_seg_jumped = false
	_cross_kicked = false
	_board_px = INF
	_on_wall_prev = false
	_grab_n = 0
	_cross_airborne = false

func _finish() -> void:
	_done = true
	_release_dirs()
	print("BOT_DONE")
	# Sai sozinho: sem isto o processo fica vivo para sempre depois do caminho e só
	# morre quando algo o mata, o que torna o exit code inútil e deixa godot zumbi.
	get_tree().quit(0)

# ── Segmentos ───────────────────────────────────────────────────────────────

func _do_walk_to(seg: Dictionary) -> bool:
	var tx := float(seg.get("x", _player.global_position.x))
	var dx := tx - _player.global_position.x
	# land=true: só completa POUSADO no x-alvo (não no ar). Essencial p/ descidas em que
	# o player cai de plataforma em plataforma — senão o walk_to completa no meio da queda
	# e os segmentos dessincronizam do pouso real.
	if absf(dx) < TOL and (not bool(seg.get("land", false)) or _player.is_on_floor()):
		return true
	_press_dir(signf(dx))
	# Hop sobre degraus pequenos ao esbarrar numa parede. no_hop desliga isso (ex.:
	# descida do shaft, onde encostar na parede da plataforma geraria pulo infinito).
	if not bool(seg.get("no_hop", false)) and _player.is_on_wall() and _player.is_on_floor():
		_tap_jump()
	return false

func _do_dash_to(seg: Dictionary) -> bool:
	# Avança com dash (burst de 720 px/s, gravidade off) — cobre chão rápido e
	# atravessa vãos curtos dando dash na beirada. Completa ao parar perto do x.
	var tx := float(seg.get("x", _player.global_position.x))
	var dx := tx - _player.global_position.x
	if _player.is_on_floor() and absf(dx) < TOL:
		return true
	# min_x: ao sair de uma plataforma móvel HORIZONTAL rumo a uma estática, só age
	# quando ela já levou o player até esse x — antes disso ESPERA PARADO, porque andar
	# rumo ao alvo o faria cair pela beirada da móvel (160px de largura). É o análogo do
	# max_y no eixo x.
	var mnx_v: Variant = seg.get("min_x", null)
	if _player.is_on_floor() and mnx_v != null and _player.global_position.x < float(mnx_v):
		_release_dirs()
		return false
	_press_dir(signf(dx))
	if _player.is_on_floor():
		_tap_dash()
	# leap=true: dash-jump uma vez p/ cruzar vãos largos. Sem jump_x, dispara assim
	# que o dash pega velocidade (>400). Com jump_x, espera chegar na beirada (p/
	# fossos largos, o lançamento precisa ser no fim da pista pra alcançar o outro lado).
	# NÃO exige on_floor (mesma razão do jump_x no _do_jump_to): o dash desliga a
	# gravidade, e dentro de uma câmara de empuxo isso basta pra TIRAR o player do chão —
	# com a checagem presa ao on_floor o pulo nunca saía e ele cruzava o vão só com o
	# dash, caindo (medido na fase 04: vx=720, jumped=false, died@6205,1851). O coyote
	# time de 0.12s cobre o pulo fora do chão.
	if bool(seg.get("leap", false)) and not _seg_jumped and absf(_player.velocity.x) > 300.0:
		var jx: Variant = seg.get("jump_x", null)
		var ready: bool = (jx == null and absf(_player.velocity.x) > 400.0) \
			or (jx != null and _player.global_position.x >= float(jx))
		if ready:
			_tap_jump()
			_seg_jumped = true
	return false

func _do_jump_to(seg: Dictionary) -> bool:
	# Pula proativamente rumo a uma plataforma à frente. Completa ao aterrissar
	# perto do x-alvo (a altura é implícita — qual plataforma está naquele x).
	var tx := float(seg.get("x", _player.global_position.x))
	if _player.is_on_floor() and absf(tx - _player.global_position.x) < JUMP_X_TOL:
		return true
	# max_y: ao sair de uma plataforma móvel rumo a uma estática, só pula quando o player
	# está alto o suficiente (móvel perto do apex). Enquanto baixo, espera (não anda p/
	# não cair da móvel estreita).
	var my_v: Variant = seg.get("max_y", null)
	if _player.is_on_floor() and my_v != null and _player.global_position.y > float(my_v):
		_release_dirs()
		return false
	# min_x: ao sair de uma plataforma móvel HORIZONTAL rumo a uma estática, só age
	# quando ela já levou o player até esse x — antes disso ESPERA PARADO, porque andar
	# rumo ao alvo o faria cair pela beirada da móvel (160px de largura). É o análogo do
	# max_y no eixo x.
	var mnx_v: Variant = seg.get("min_x", null)
	if _player.is_on_floor() and mnx_v != null and _player.global_position.x < float(mnx_v):
		_release_dirs()
		return false
	# No ar e já perto do x-alvo: cai RETO (sem ficar trocando de lado / oscilando ao
	# cruzar o alvo). Evita o "trocando de lado" na queda em poços.
	if not _player.is_on_floor() and absf(tx - _player.global_position.x) < 40.0:
		_release_dirs()
	else:
		_press_dir(signf(tx - _player.global_position.x))
	var jx: Variant = seg.get("jump_x", null)
	if jx == null:
		if _player.is_on_floor():
			_tap_jump()   # sem jump_x: hop repetido rumo ao alvo (comportamento antigo)
	else:
		# jump_x: corre até a beirada e lança UMA vez. NÃO exige on_floor — o coyote time
		# (0.12s) do personagem cobre o caso de já ter saído da plataforma 1-2 frames antes.
		# Sem isso, em alta velocidade o player atravessa a janela de 1 frame na beirada e
		# cai no vão SEM pular (bug Plat3→MovPlat3).
		var fwd := signf(tx - _player.global_position.x)
		var past: bool = (fwd >= 0.0 and _player.global_position.x >= float(jx)) \
			or (fwd < 0.0 and _player.global_position.x <= float(jx))
		if past and not _seg_jumped:
			_tap_jump()
			_seg_jumped = true
	return false

func _stage_node(n: String) -> Node2D:
	if not _node_cache.has(n):
		_node_cache[n] = get_parent().get_node_or_null(n)
	return _node_cache[n] as Node2D

func _do_board(seg: Dictionary) -> bool:
	# Embarca numa plataforma móvel: corre até PERTO da beirada, PARA e espera a
	# plataforma chegar numa altura alcançável (topo perto/abaixo dos pés), e só então
	# avança+pula. Sem isso o player corre pra fora da plataforma e cai no lava.
	var plat := _stage_node(str(seg.get("plat", "")))
	if plat == null:
		return true  # sem plataforma — pula o segmento
	var px := plat.global_position.x
	var py := plat.global_position.y
	var dx := px - _player.global_position.x
	# Completa ao estar em pé sobre a plataforma (perto em x, acima do centro dela).
	if _player.is_on_floor() and absf(dx) < 100.0 and _player.global_position.y < py - 8.0:
		return true
	var plat_top := py - 16.0          # ShapeShaftPlat tem 32 de altura
	var feet := _player.global_position.y + 44.0
	var catchable := plat_top >= feet - 28.0 and plat_top <= feet + 110.0
	# max_dx: plataforma que anda na HORIZONTAL (fase 03) fica sempre na altura certa,
	# então a janela não é de altura e sim de distância — sem isso o bot pula assim que
	# tem velocidade, mesmo com a plataforma no extremo oposto do trilho, e cai no vão.
	# Espera ela chegar a no máximo max_dx px do player.
	# max_dx/min_dx/toward: janela de LANÇAMENTO pra plataforma que anda na horizontal.
	# A altura está sempre certa (o topo dela fica no nível do piso), então o que decide
	# é onde ela vai ESTAR quando o player pousar — o pulo simples cobre ~196px em
	# 0,98s e a plataforma anda 108px nesse tempo. Daí:
	#   max_dx — perto o bastante pro arco alcançar (lançar com ela longe = cai no vão:
	#            medido, died@7778,1726 saindo com dx 221 da Z2_Mov3);
	#   min_dx — longe o bastante pra não pousar ANTES da beirada dela;
	#   toward — só lança com ela VINDO na direção do player; vindo ao contrário, ela
	#            foge 108px durante o voo e o pouso erra a beirada esquerda.
	var mdx: Variant = seg.get("max_dx", null)
	if mdx != null and absf(dx) > float(mdx):
		catchable = false
	var mndx: Variant = seg.get("min_dx", null)
	if mndx != null and absf(dx) < float(mndx):
		catchable = false
	if bool(seg.get("toward", false)):
		var moving_toward: bool = _board_px != INF \
				and signf(dx) * (px - _board_px) < 0.0
		if not moving_toward:
			catchable = false
	_board_px = px
	# from_x: x onde esperar (beirada da plataforma atual). Sem ele, usa 180px do alvo.
	var fx_v: Variant = seg.get("from_x", null)
	var wait_x: float = float(fx_v) if fx_v != null else (px - signf(dx) * 180.0)
	var at_edge: bool = absf(_player.global_position.x - wait_x) < 24.0 \
		or (signf(dx) > 0.0 and _player.global_position.x >= wait_x) \
		or (signf(dx) < 0.0 and _player.global_position.x <= wait_x)
	# ride=true: o segmento começa com o player JÁ EM CIMA de outra plataforma móvel
	# (pulo de uma pra outra). Aí não existe "pista": sem isso o bot corre atrás do
	# wait_x — que acompanha a plataforma-alvo — e anda pra fora da que o carrega.
	# Medido: died@6256,1736, a beirada direita da Z2_Mov1.
	if bool(seg.get("ride", false)):
		at_edge = true
	if not _player.is_on_floor():
		_press_dir(signf(dx))          # no ar: segue rumo à plataforma
	elif not at_edge:
		_press_dir(signf(dx))          # ainda longe: corre até a pista (wait_x)
	elif catchable:
		# plataforma na altura certa: corre da pista e pula COM IMPULSO (parado o hop
		# é fraco e cai no gap). from_x deve dar ~80px de pista antes da beirada real.
		_press_dir(signf(dx))
		if absf(_player.velocity.x) > 180.0:
			_tap_jump()
	else:
		_release_dirs()                # na pista, plataforma fora de alcance: espera
	return false

func _do_climb_to(seg: Dictionary) -> bool:
	var ty := float(seg.get("y", _player.global_position.y))
	# Completa só ao POUSAR em cima (não no pico do pulo) — segura a direção contra
	# a parede o tempo todo, que carrega o player por cima da borda quando a parede acaba.
	if _player.is_on_floor() and _player.global_position.y <= ty:
		return true
	var dir := -1.0 if str(seg.get("side", "left")) == "left" else 1.0
	# exit_x: chegando ACIMA do alvo, anda rumo a esse x em vez de seguir colado na
	# parede. É a saída da chaminé da boca do shaft: o chute bate no teto (-1202) com o
	# player já 47px acima do piso do topo (-1074) e por cima do Z4PreR (medido:
	# x17536→17566 no apex), mas segurando a direção da parede ele volta pro canal e
	# oscila pra sempre. Indo pro exit_x ele pousa no piso.
	var ex: Variant = seg.get("exit_x", null)
	if ex != null and _player.global_position.y <= ty:
		_press_dir(signf(float(ex) - _player.global_position.x))
	else:
		_press_dir(dir)
	# leap=true: pula do chão pra alcançar uma plataforma flutuante num vão e dá
	# wall-jump na face dela (parede fina). Sem leap: só wall-jump em parede adjacente.
	var leap := bool(seg.get("leap", false))
	# dash=true: segura o dash no wall-jump. O character_base usa WALL_JUMP_H_DASH
	# (460 px/s, lock 0.26s) no lugar de WALL_JUMP_H (300 px/s, lock 0.20s) e o
	# air-control PRESERVA essa velocidade até pousar ou agarrar
	# (_apply_horizontal_movement). É o que vence as projeções pra dentro do shaft:
	# o kick normal afasta 300*0.20 = 60px, e a Z4Foot1 projeta 64px da parede —
	# faltam 4px pra limpar a borda, então o player sobe colado, bate na base da
	# saliência e para (medido: trava em y2014, base da Foot1 em 2016). Com dash o
	# kick afasta 120px, limpa a borda, e os mesmos 460 px/s trazem o player de
	# volta pra agarrar a FACE da saliência — o regrab que o level design pede.
	# Só na parede: no chão, com `dash` sozinho, o dash vira dash de solo e engole o
	# pulo — pra sair do chão com velocidade é o `dash_launch` abaixo.
	var dash := bool(seg.get("dash", false))
	if DBG_SEGS and Engine.get_physics_frames() % 6 == 0:
		print("DBG_CL p=%d,%d vy=%d w=%s f=%s" % [int(_player.global_position.x), int(_player.global_position.y), int(_player.velocity.y), str(_player.is_on_wall()), str(_player.is_on_floor())])
	if DBG_GRABS:
		var ow: bool = _player.is_on_wall() and not _player.is_on_floor()
		if ow != _on_wall_prev:
			print("DBG_CLIMB %s %d,%d" % ["grab" if ow else "off ", int(_player.global_position.x), int(_player.global_position.y)])
		_on_wall_prev = ow
	# dash_launch=true: o pulo que sai DO CHÃO é dash-jump (dash+jump no mesmo frame →
	# zael._dash_jump: cancela o squat e dá 460 px/s horizontais em vez de 200). É o que
	# atravessa um vão largo saindo de uma saliência solta: da Z4Crumble2 o pulo simples
	# chega na parede esquerda na mesma altura (-502), dentro da banda de 200px do
	# Z4SpikeL4 (-480..-280) — morte; o dash-jump chega em 0.44s, já em -628, acima dela.
	var dash_launch := bool(seg.get("dash_launch", false))
	if _player.is_on_floor():
		# No chão o pulo sai se: o player já está encostado na parede (subida normal —
		# é o caso de quem começa o segmento em pé numa saliência colada na parede),
		# `leap` (lançar num vão rumo a uma plataforma solta) ou `dash_launch`.
		if leap or dash_launch or _player.is_on_wall():
			if dash_launch:
				_tap_dash()
			_tap_jump()
	elif _player.is_on_wall():
		# plain_above: acima desta altura os chutes saem SEM dash. Serve pra subir com
		# dash (limpando a projeção de 64px das saliências) e MONTAR o topo da última
		# sem dash: agarrado na face da Z4Foot2 (-353), o chute com dash joga o player
		# 120px pra dentro do shaft, onde ele agarra a face da Z4Crumble2 (x17584-17712)
		# e o chute seguinte o devolve na parede dentro da banda do Z4SpikeR4
		# (-636..-476) — medido: morte em -477, 1px dentro. Com chute simples (60px) ele
		# sobe acima do topo -352, volta por cima da saliência e pousa nela.
		# Agarrado JÁ acima do alvo: para de chutar e só segura contra a parede — o
		# wall slide desce 60px/s e a saliência segura a queda. Sem isso o climb_to
		# chuta de novo de qualquer agarre e passa batido do alvo: agarrado em -441 com
		# o topo da Z4Foot2 7px abaixo dos pés, o chute seguinte subiu direto pra banda
		# do Z4SpikeR4 (medido: morte em -566).
		if _player.global_position.y > ty:
			var pa: Variant = seg.get("plain_above", null)
			if dash and (pa == null or _player.global_position.y > float(pa)):
				_tap_dash()
			_tap_jump()
	return false

# Travessia do vão por dash wall-jump: sobe a face `side` até `at_y` e então chuta
# PARA o lado `to`, pousando em cima da plataforma presa à parede oposta (`land_y`).
# É o movimento que monta as parede+plats do shaft da Z4 (stage 01): elas projetam
# _Z4_WALL_PLAT_DEPTH (256px) pra dentro, então NÃO dá pra passar por elas subindo
# colado — nenhum kick limpa 256px, e a tira de espinhos pendurada na base pune
# quem tenta (medido: morte em x17782 na tira da WallPlat2, x17648-17776). A plat
# se monta pelo topo, vindo da parede oposta de uma altura ACIMA dela: o dash-kick
# mantém 460 px/s até pousar/agarrar, o que cobre os 448px de interior.
func _do_wall_cross(seg: Dictionary) -> bool:
	var to_dir := -1.0 if str(seg.get("to", "left")) == "left" else 1.0
	var land_y := float(seg.get("land_y", _player.global_position.y))
	if _cross_kicked:
		# Pós-kick: segura a direção do alvo — o air-control preserva os 460 px/s
		# (_wall_jump_dash_speed) até pousar. Completa ao pousar no alvo.
		_press_dir(to_dir)
		if not _player.is_on_wall():
			_cross_airborne = true   # já soltou da parede de lançamento
		if _player.is_on_floor() and _player.global_position.y <= land_y:
			return true
		# face_y: alvo que NÃO dá pra pousar em cima vindo da parede oposta. Pra montar
		# a Z4Foot4 o arco teria que sair de um agarre ≤562, e qualquer arco saindo de
		# ≤566 passa no apex por baixo da tira de espinhos da plat4 (409-441) e morre —
		# as duas faixas não se cruzam. Então o cross termina AGARRADO na face do alvo
		# (o arco chega 20-60px baixo demais) e um climb_to curto monta o topo depois:
		# da face, o pulo de parede SIMPLES já sobe acima do topo da saliência, então
		# não precisa do dash (que jogaria o player na faixa x da tira).
		var face_v: Variant = seg.get("face_y", null)
		return face_v != null and _cross_airborne and _player.is_on_wall() \
				and not _player.is_on_floor() \
				and _player.global_position.y <= float(face_v)
	# Pré-kick: sobe a face `side` (= oposta a `to`) com wall-jump + dash.
	var on_wall: bool = _player.is_on_wall() and not _player.is_on_floor()
	if on_wall and not _on_wall_prev:
		_grab_n += 1
		if DBG_GRABS:
			print("DBG_GRAB #%d %d,%d" % [_grab_n, int(_player.global_position.x), int(_player.global_position.y)])
	_on_wall_prev = on_wall
	var kick_on: Variant = seg.get("kick_on", null)
	# regrab_y: agarre FORA da escada. Segurando sempre contra a parede, o player
	# reagarra no apex do chute anterior — os agarres sobem de 131 em 131px
	# (WALL_JUMP_V 500²/1960) e nada entre eles é alcançável. Algumas janelas do shaft
	# são mais estreitas que 131px (a da plat3, vindo da Foot3, tem 81px e a escada
	# natural passa 18px abaixo dela), então aqui o bot SOLTA o direcional depois do
	# chute que precede a travessia: sem direção o air-control derruba a velocidade
	# horizontal, o player fica pendurado a ~120px da parede caindo reto, e só quando
	# passa de `regrab_y` o bot volta a encostar na parede (os 460 px/s do dash-kick
	# ainda valem: cobre os 120px em 0.26s, caindo mais ~100-150px no caminho).
	var regrab_v: Variant = seg.get("regrab_y", null)
	var drifting: bool = regrab_v != null and kick_on != null and not on_wall \
			and _grab_n == int(kick_on) - 1 \
			and _player.global_position.y < float(regrab_v)
	if drifting:
		_release_dirs()
	else:
		_press_dir(-to_dir)
	if on_wall:
		# kick_on=N: chuta no N-ésimo agarre. É o critério PREFERIDO — a escada de
		# agarres é determinística, enquanto `at_y` é uma peneira grosseira (dois
		# limiares diferentes caem no mesmo agarre). `at_y` continua aceito pros
		# segmentos calibrados antes de kick_on existir.
		var fire: bool = (_grab_n >= int(kick_on)) if kick_on != null \
				else (_player.global_position.y <= float(seg.get("at_y", land_y)))
		# climb_plain: os chutes da SUBIDA saem SEM dash (afastam 60px da parede em vez
		# de 120px). O chute da travessia continua com dash — sem ele não cruza os 448px.
		# É o que salva a subida da face acima da Foot4: com dash o player entra 120px
		# no shaft e bate na base da Z4Crumble1 (x17528-17656, y76-108), o que corta a
		# escada em 138 (medido) e deixa a janela da Foot5 — (29, 114] — inalcançável.
		if fire or not bool(seg.get("climb_plain", false)):
			_tap_dash()
		_tap_jump()
		if fire:
			if DBG_GRABS:
				print("DBG_CROSS #%d %d,%d" % [_grab_n, int(_player.global_position.x), int(_player.global_position.y)])
			_cross_kicked = true   # este kick é o de travessia: a direção inverte já
	elif _player.is_on_floor():
		# Do chão o pulo é SIMPLES: segurar dash aqui vira dash de solo e o pulo é
		# engolido (_handle_jump sai cedo enquanto _is_dashing). O dash entra a
		# partir do primeiro contato com a parede.
		_tap_jump()
	return false

func _do_drop(seg: Dictionary) -> bool:
	_press_dir(float(seg.get("dir", 1.0)))
	return (not _player.is_on_floor()) and _player.velocity.y > 0.0

func _do_wait(seg: Dictionary, delta: float) -> bool:
	_seg_time += delta
	return _seg_time >= float(seg.get("seconds", 0.5))

func _do_screenshot(seg: Dictionary) -> bool:
	print("BOT_SHOT:%02d:%s" % [StageManager.current_stage_id, str(seg.get("label", "shot"))])
	return true

# ── Travamento ──────────────────────────────────────────────────────────────

func _check_stuck(seg: Dictionary, delta: float) -> bool:
	var d := _dist_to_goal(seg)
	if d < _last_dist - STUCK_EPS:
		_last_dist = d
		_stuck_timer = 0.0
	else:
		_stuck_timer += delta
		# patience: segmentos que esperam um gatilho (ex.: porta do boss que abre por
		# proximidade e leva alguns segundos) toleram mais tempo parado antes de desistir.
		if _stuck_timer >= float(seg.get("patience", STUCK_TIMEOUT)):
			var p := _player.global_position
			print("BOT_STUCK:%s@%d,%d" % [str(seg.get("label", seg.get("t", "?"))), int(p.x), int(p.y)])
			_done = true
			_release_dirs()
			return true
	return false

func _dist_to_goal(seg: Dictionary) -> float:
	var p := _player.global_position
	match str(seg.get("t", "")):
		"walk_to":  return absf(float(seg.get("x", p.x)) - p.x)
		"dash_to":  return absf(float(seg.get("x", p.x)) - p.x)
		"jump_to":  return absf(float(seg.get("x", p.x)) - p.x)
		"climb_to": return absf(p.y - float(seg.get("y", p.y)))
		"wall_cross":
			if _cross_kicked:
				return absf(p.y - float(seg.get("land_y", p.y)))
			# Pré-kick com kick_on: o progresso é o Nº DO AGARRE, não a altura — durante
			# o drift do regrab_y o player cai (y piora) sem estar travado.
			var kick_on: Variant = seg.get("kick_on", null)
			if kick_on != null:
				return float(maxi(0, int(kick_on) - _grab_n)) * 100.0
			return absf(p.y - float(seg.get("at_y", p.y)))
		"board":
			var plat := _stage_node(str(seg.get("plat", "")))
			return absf(plat.global_position.x - p.x) if plat else 0.0
		_:          return 0.0

# ── Input ─────────────────────────────────────────────────────────────────────

func _press_dir(dir: float) -> void:
	if dir < 0.0:
		Input.action_press("move_left")
		Input.action_release("move_right")
	elif dir > 0.0:
		Input.action_press("move_right")
		Input.action_release("move_left")

func _release_dirs() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")

func _release_all() -> void:
	_release_dirs()
	Input.action_release("jump")
	Input.action_release("dash")

func _tap_jump() -> void:
	if _jump_hold <= 0.0 and not Input.is_action_pressed("jump"):
		Input.action_press("jump")
		_jump_hold = JUMP_HOLD

func _tap_dash() -> void:
	if _dash_hold <= 0.0 and not Input.is_action_pressed("dash"):
		Input.action_press("dash")
		_dash_hold = DASH_HOLD
