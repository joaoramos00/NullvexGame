# tests/test_stage_07_secret.gd
# Segredo do registro 1 da fase 07 (parede frágil que guarda o Coração): o que a
# fase CONSTRUIU bate com `SecretChamber.geometry()` (a escapabilidade é do gate
# `tests/test_secret_escape.gd`), o interior está vazio, o Coração está lá dentro e
# só se chega a ele quebrando a parede, a câmara SUSPENSA é alcançável de um pulo
# a partir da `Z2_ArmorLedge`, e nem ela nem a prateleira pesam na rota do piso.
#
# Nada de fase é redigitado: a entrada vem de `SECRETS`; o Coração, o piso da rota,
# a saliência e a prateleira são lidos do que a fase CONSTRUIU; os retângulos
# esperados vêm de `SecretChamber.geometry()`.
extends Node

const _STAGE_07 := preload("res://stages/stage_07/stage_07_scene.gd")
const JUMP_RISE := 117.6    # pulo simples, pés (medido)
const JUMP_REACH := 196.0   # alcance horizontal do pulo (medido)
const BODY_H := 80.0
const MIN_SPAN := 192.0   # vão livre mínimo sobre a rota

class _StubAttack extends Area2D:
	var breaks_rubble := false

var _fails := 0
var _entry: Dictionary
var _model: Dictionary

func _ready() -> void:
	_entry = _STAGE_07.SECRETS[0]
	_model = SecretChamber.geometry(_entry)
	_test_parede_fragil_existe_e_cobre_a_entrada()
	_test_construido_bate_com_geometry()
	_test_cobertura_com_fresta()
	_test_parede_tem_a_pista_visual()
	_test_interior_vazio()
	_test_coracao_dentro_do_interior()
	_test_coracao_selado_so_alcancavel_pela_parede()
	_test_coracao_no_grupo_collectible()
	_test_parede_quebra_com_golpes()
	await _test_parede_some_sob_o_bot()
	_test_parede_nao_sustenta_nem_bloqueia_travessia()
	await _test_prateleira_alcancavel_por_wall_kick_com_player_real()
	if _fails > 0:
		get_tree().quit(1)
		return
	print("ALL TESTS PASSED")
	get_tree().quit(0)

func _fail(msg: String) -> void:
	_fails += 1
	print("FAIL: %s" % msg)

# ─── Montagem ─────────────────────────────────────────────────────────────────

# A fase como script puro (sem a árvore): `_ready` não roda, mas as peças são as
# DE VERDADE. Monta o terreno do segredo (`SECRET_CONTEXT`), os segredos, a Z2
# (piso da rota + saliência da armadura) e os TETOS (um sólido do teto dentro do interior também vale).
func _stage() -> Node2D:
	var stage: Node2D = _STAGE_07.new()
	for m: String in _STAGE_07.SECRET_CONTEXT:
		stage.call(m)
	stage.call("_build_secrets")
	stage.call("_build_zone2")   # o piso da rota e a Z2_ArmorLedge de onde se chega à prateleira
	stage.call("_build_zone3")   # onde o Coração antigo morava: sem ele a contagem de Corações não prova nada
	stage.call("_build_zone_ceilings07")
	return stage

# Retângulo de uma peça com CollisionShape2D retangular (corpo ou área).
func _rect_of(node: Node) -> Rect2:
	for c in node.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape is RectangleShape2D:
			var sz: Vector2 = ((c as CollisionShape2D).shape as RectangleShape2D).size
			var ctr: Vector2 = (node as Node2D).position + (c as Node2D).position
			return Rect2(ctr - sz * 0.5, sz)
	return Rect2()

# Sólidos da fase (StaticBody2D) → [{name, rect, node}].
func _solids(stage: Node) -> Array:
	var out: Array = []
	for c in stage.get_children():
		if c is StaticBody2D:
			out.append({"name": c.name, "rect": _rect_of(c), "node": c})
	return out

func _piece(stage: Node, suffix: String = "") -> StaticBody2D:
	return stage.get_node_or_null("%s%s" % [_entry["piece"], suffix]) as StaticBody2D

# O Coração CONSTRUÍDO pela fase (nó "Heart").
func _heart(stage: Node) -> Collectible:
	return stage.get_node_or_null("Heart") as Collectible

func _heart_pos(stage: Node) -> Vector2:
	var h := _heart(stage)
	return h.position if h != null else Vector2.INF

# ─── Testes ───────────────────────────────────────────────────────────────────

func _test_parede_fragil_existe_e_cobre_a_entrada() -> void:
	var stage := _stage()
	var wall := _piece(stage)
	if wall == null or not (wall is BrittleWall):
		_fail("a peça '%s' não é uma BrittleWall construída (%s)" % [_entry["piece"], str(wall)])
		stage.free()
		return
	var want: Rect2 = _model["wall_rect"]
	var got := _rect_of(wall)
	if not got.position.is_equal_approx(want.position) or not got.size.is_equal_approx(want.size):
		_fail("parede em %s, modelo do gate diz %s" % [got, want])
	else:
		print("PASS: parede frágil construída bate com o modelo (%s)" % got)
	# Cobre a entrada de cima a baixo: da base do interior ao topo do interior, e
	# encosta no interior (sem fresta de 1 tile por onde o corpo passe).
	var inn: Rect2 = _model["interior"]
	if got.position.y > inn.position.y + 0.001 or got.end.y < inn.end.y - 0.001:
		_fail("parede %s não cobre o vão do interior %s de cima a baixo" % [got, inn])
	elif not (is_equal_approx(got.position.x, inn.end.x) or is_equal_approx(got.end.x, inn.position.x)):
		_fail("parede %s não encosta no interior %s" % [got, inn])
	else:
		print("PASS: a parede cobre a entrada do interior de cima a baixo e encosta nele")
	if (wall as BrittleWall).hits_required < 1:
		_fail("hits_required %d: a parede nunca quebraria" % (wall as BrittleWall).hits_required)
	var det := wall.get_node_or_null("HitDetector") as Area2D
	if det == null or det.collision_mask != 8:
		_fail("parede sem HitDetector na máscara 8 (ataques do player) — indestrutível")
	elif wall.collision_layer != 1:
		_fail("parede na layer %d, não bloqueia o player (layer 1)" % wall.collision_layer)
	else:
		print("PASS: HitDetector na máscara 8, parede sólida na layer 1")
	stage.free()

# Roof, back e floor construídos têm EXATAMENTE os retângulos de `geometry()`.
func _test_construido_bate_com_geometry() -> void:
	var stage := _stage()
	var names := SecretChamber.node_names(_entry)
	var by_name := {}
	for s: Dictionary in _solids(stage):
		by_name[s["name"]] = s["rect"]
	var ok := true
	for sol: Dictionary in _model["solids"]:
		var nm: String = names[sol["name"]]
		var want: Rect2 = sol["rect"]
		if not by_name.has(nm):
			_fail("%s não foi construído" % nm); ok = false
		elif not (by_name[nm] as Rect2).position.is_equal_approx(want.position) \
				or not (by_name[nm] as Rect2).size.is_equal_approx(want.size):
			_fail("%s construído em %s, geometry() diz %s" % [nm, by_name[nm], want]); ok = false
	if ok:
		print("PASS: laje, fundo e piso construídos batem com SecretChamber.geometry()")
	stage.free()

# A cobertura existe, deixa UMA fresta deliberada (a pista) e esconde o Coração.
func _test_cobertura_com_fresta() -> void:
	var stage := _stage()
	var cover := stage.get_node_or_null(SecretChamber.node_names(_entry)["cover"])
	if cover == null:
		_fail("segredo sem cobertura (o interior e o Coração ficariam à vista do spawn)")
		stage.free()
		return
	var rects: Array = cover.get("rects")
	var inn: Rect2 = _model["interior"]
	var gap: Rect2 = _model["gap_rect"]
	var area := 0.0
	var ok := true
	for r: Rect2 in rects:
		area += r.get_area()
		if not inn.encloses(r):
			_fail("cobertura %s sai do interior %s" % [r, inn]); ok = false
		if r.intersects(gap):
			_fail("cobertura %s tapa a fresta %s" % [r, gap]); ok = false
	if not is_equal_approx(area, inn.get_area() - gap.get_area()):
		_fail("a cobertura (%.0f) não é o interior (%.0f) menos a fresta (%.0f)" % [area, inn.get_area(), gap.get_area()]); ok = false
	var heart: Vector2 = _heart_pos(stage)
	if gap.grow(12.0).has_point(heart):
		_fail("o Coração %s aparece pela fresta %s" % [heart, gap]); ok = false
	var covered := false
	for r: Rect2 in rects:
		covered = covered or r.has_point(heart)
	if not covered:
		_fail("o Coração %s não está sob a cobertura" % heart); ok = false
	# a fresta é visível do corredor: encosta na parede frágil
	var wr: Rect2 = _model["wall_rect"]
	if not (is_equal_approx(gap.end.x, wr.position.x) or is_equal_approx(gap.position.x, wr.end.x)):
		_fail("a fresta %s não encosta na parede %s" % [gap, wr]); ok = false
	if ok:
		print("PASS: cobertura = interior menos a fresta %s; o Coração fica coberto" % gap)
	stage.free()

# A pista é vinculante: a face da parede NÃO pode ser o mesmo tile da rocha em volta.
func _test_parede_tem_a_pista_visual() -> void:
	var stage := _stage()
	var wall := _piece(stage)
	if wall == null:
		_fail("sem parede para comparar a face")
		stage.free()
		return
	var wall_tex := String(wall.get_meta("tileset_override", ""))
	var around := String(_piece(stage, "_Roof").get_meta("tileset_override", ""))
	if wall_tex == "":
		_fail("a parede não tem tile próprio (tileset_override ausente) — sem pista")
	elif wall_tex == around:
		_fail("a face da parede usa o mesmo tile da rocha em volta (%s) — sem pista" % wall_tex)
	else:
		print("PASS: a face da parede destoa da rocha em volta (%s vs %s)" % [wall_tex.get_file(), around.get_file()])
	stage.free()

func _test_interior_vazio() -> void:
	var stage := _stage()
	var inn: Rect2 = _model["interior"]
	var wall := _piece(stage)
	var ok := true
	for s: Dictionary in _solids(stage):
		if s["node"] == wall:
			continue   # a parede está do lado de FORA (já medido acima)
		if (s["rect"] as Rect2).intersects(inn):
			_fail("sólido %s %s invade o interior %s" % [s["name"], s["rect"], inn]); ok = false
	for c in stage.get_children():
		if c is Area2D and c.name != "Heart" and _rect_of(c).intersects(inn):
			_fail("área %s dentro do interior (hazard/trigger)" % c.name); ok = false
		# tetos (SegmentShape2D): uma linha de colisão atravessando o interior também vale
		if c is StaticBody2D:
			for cc in c.get_children():
				if cc is CollisionShape2D and (cc as CollisionShape2D).shape is SegmentShape2D:
					var seg := (cc as CollisionShape2D).shape as SegmentShape2D
					var a: Vector2 = (c as Node2D).position + seg.a
					var b: Vector2 = (c as Node2D).position + seg.b
					if inn.intersects(Rect2(minf(a.x, b.x), minf(a.y, b.y), absf(b.x - a.x), absf(b.y - a.y)), true):
						_fail("teto %s (%s→%s) atravessa o interior" % [c.name, a, b]); ok = false
	# Inimigos da fase (tabelas de posições) fora do interior.
	for table in [_STAGE_07.Z1_ENEMIES, _STAGE_07.Z2_ENEMIES, _STAGE_07.Z3_ENEMIES, _STAGE_07.Z4_ENEMIES]:
		for kind: String in table:
			for pos: Vector2 in table[kind]:
				if inn.grow(40.0).has_point(pos):
					_fail("inimigo '%s' em %s nasce no interior" % [kind, pos]); ok = false
	if ok:
		print("PASS: interior vazio (sem sólido, área nem inimigo dentro de %s)" % inn)
	stage.free()

func _test_coracao_dentro_do_interior() -> void:
	var stage := _stage()
	var heart := _heart(stage)
	if heart == null:
		_fail("a fase não construiu o nó 'Heart'")
		stage.free()
		return
	var inn: Rect2 = _model["interior"]
	var pos := heart.position
	# O coletável tem raio 12: o centro tem de estar a >= 12px de qualquer face.
	if inn.grow(-12.0).has_point(pos):
		print("PASS: Coração em %s está dentro do interior %s" % [pos, inn])
	else:
		_fail("Coração em %s fora do interior %s" % [pos, inn])
	# E nenhum OUTRO coletável da fase mora lá dentro (o segredo guarda só o Coração),
	# nem o Coração antigo ficou para trás na Z3 (haveria dois).
	var hearts := 0
	for c in stage.get_children():
		if c is Collectible:
			if (c as Collectible).collectible_type == Collectible.Type.HEART:
				hearts += 1
			elif inn.has_point((c as Node2D).position):
				_fail("coletável '%s' também está no interior" % c.name)
	if hearts != 1:
		_fail("a fase tem %d Corações construídos, esperado 1" % hearts)
	stage.free()

# O Coração está DENTRO do interior e o interior só abre pela parede: as quatro
# faces são sólido (piso, laje, fundo, e a parede na entrada), SEM fresta, e o
# Segredo decorativo = Coração alcançável sem quebrar nada.
func _test_coracao_selado_so_alcancavel_pela_parede() -> void:
	var stage := _stage()
	var inn: Rect2 = _model["interior"]
	var solids := _solids(stage)
	var heart_pos: Vector2 = _heart_pos(stage)
	var ok := true
	# Cada face do interior, amostrada de 32 em 32, encostada em sólido (a parede conta).
	var step := 32.0
	var x := inn.position.x
	while x < inn.end.x - 0.001:
		var cx := x + step * 0.5
		if not _point_solid(solids, Vector2(cx, inn.position.y - 4.0)):
			_fail("fresta no teto do interior em x=%.0f" % cx); ok = false
		if not _point_solid(solids, Vector2(cx, inn.end.y + 4.0)):
			_fail("fresta no piso do interior em x=%.0f" % cx); ok = false
		x += step
	var y := inn.position.y
	while y < inn.end.y - 0.001:
		var cy := y + step * 0.5
		if not _point_solid(solids, Vector2(inn.position.x - 4.0, cy)):
			_fail("fresta na face esquerda do interior em y=%.0f" % cy); ok = false
		if not _point_solid(solids, Vector2(inn.end.x + 4.0, cy)):
			_fail("fresta na face direita do interior em y=%.0f" % cy); ok = false
		y += step
	# A única peça que some quando o jogador quer é a parede: sem ela a entrada abre.
	var wall := _piece(stage)
	var without_wall: Array = solids.filter(func(s: Dictionary) -> bool: return s["node"] != wall)
	var entrance_x: float = _model["x_in"]
	var probe := Vector2(entrance_x + 4.0 * signf(entrance_x - inn.get_center().x), inn.get_center().y)
	if _point_solid(without_wall, probe):
		_fail("com a parede fora ainda há sólido na entrada %s — o jogador não entraria" % probe); ok = false
	if not _point_solid(solids, probe):
		_fail("com a parede presente a entrada %s está livre — Coração alcançável sem quebrar" % probe); ok = false
	if not inn.has_point(heart_pos):
		ok = false   # já reportado em test_coracao_dentro_do_interior
	if ok:
		print("PASS: Coração só alcançável por dentro (faces seladas; a entrada só abre sem a parede)")
	stage.free()

func _point_solid(solids: Array, p: Vector2) -> bool:
	for s: Dictionary in solids:
		if (s["rect"] as Rect2).has_point(p):
			return true
	return false

# A seta-radar do Capacete (zael.gd) procura o grupo "collectible" — é a rede de
# segurança do segredo. O Coração reposicionado tem de continuar sendo um
# `collectible.tscn` do tipo CORAÇÃO que entra no grupo ao nascer.
func _test_coracao_no_grupo_collectible() -> void:
	var stage := _stage()
	var node := _heart(stage)
	if node == null or node.collectible_type != Collectible.Type.HEART:
		_fail("o nó Heart construído não é um Collectible do tipo CORAÇÃO (%s)" % str(node))
		stage.free()
		return
	var saved := GameManager.collected_hearts.duplicate()
	GameManager.collected_hearts.clear()
	stage.remove_child(node)
	add_child(node)   # entra na árvore: `_ready` o põe no grupo
	if node.is_in_group("collectible") and node.stage_id == 7:
		print("PASS: Heart (stage_id %d) entra no grupo 'collectible' — a seta-radar o enxerga" % node.stage_id)
	else:
		_fail("Heart stage_id %d, no grupo collectible = %s" % [node.stage_id, node.is_in_group("collectible")])
	node.free()
	GameManager.collected_hearts = saved
	stage.free()

# Ponta a ponta: golpes de ataque no HitDetector derrubam a parede (fora do bot).
func _test_parede_quebra_com_golpes() -> void:
	var stage := _stage()
	var wall := _piece(stage) as BrittleWall
	stage.remove_child(wall)
	add_child(wall)   # entra na árvore: `_ready` liga o detector
	var det := wall.get_node("HitDetector") as Area2D
	var hits := wall.hits_required
	var broke := [false]
	wall.wall_destroyed.connect(func() -> void: broke[0] = true)
	var cover := stage.get_node(SecretChamber.node_names(_entry)["cover"])
	var shots: Array = []
	for i in hits - 1:
		var s := _StubAttack.new()
		shots.append(s)
		det.area_entered.emit(s)
	var alive_before_last := not wall.is_queued_for_deletion()
	var last := _StubAttack.new()
	shots.append(last)
	det.area_entered.emit(last)
	if alive_before_last and broke[0] and wall.is_queued_for_deletion() and cover.is_queued_for_deletion():
		print("PASS: a parede resiste a %d golpes, cai no %dº e leva a cobertura junto" % [hits - 1, hits])
	else:
		_fail("golpes: viva antes do último=%s, emitiu=%s, caiu=%s" % [alive_before_last, broke[0], wall.is_queued_for_deletion()])
	for s: Node in shots:
		s.free()
	wall.free()
	stage.free()

# Sob o bot a parede some (o bot não ataca): o teste só vale com o `_ready` real,
# e `_ready` usa `call_deferred("queue_free")` — daí o frame de espera.
func _test_parede_some_sob_o_bot() -> void:
	var stage := _stage()
	var wall := _piece(stage) as BrittleWall
	stage.remove_child(wall)
	var saved := DebugBoot.bot_enabled
	DebugBoot.bot_enabled = true
	add_child(wall)
	var gone_right_away := _is_gone(wall)
	await get_tree().process_frame
	var gone := _is_gone(wall)
	DebugBoot.bot_enabled = saved
	if not gone_right_away and gone:
		print("PASS: sob o bot a parede se remove (deferred, 1 frame)")
	else:
		_fail("sob o bot: removida no ato=%s, removida após 1 frame=%s" % [gone_right_away, gone])
	# Contraprova: fora do bot ela NÃO some.
	var stage2 := _stage()
	var wall2 := _piece(stage2) as BrittleWall
	stage2.remove_child(wall2)
	add_child(wall2)
	await get_tree().process_frame
	if _is_gone(wall2):
		_fail("fora do bot a parede também se removeu — o segredo não existiria para o jogador")
	else:
		print("PASS: fora do bot a parede permanece")
	if is_instance_valid(wall):
		wall.free()
	wall2.free()
	stage2.free()
	stage.free()

# `queue_free` agendado OU já executado (o frame de espera pode ter chegado ao fim do
# quadro e destruído o nó): em ambos a parede "sumiu".
func _is_gone(n: Variant) -> bool:
	return not is_instance_valid(n) or n.is_queued_for_deletion()

# Com a parede AUSENTE (é o que o bot vê) a rota do piso segue livre, e nada do
# segredo (parede, laje, fundo, piso da câmara, prateleira) invade o corpo de quem a
# anda. A câmara é SUSPENSA sobre o piso: o que se mede é a folga entre a cabeça de
# quem anda e o sólido mais baixo dela. (O defeito da fase 08: a parede sustentava a
# travessia, e sob o bot a travessia sumia junto.)
func _test_parede_nao_sustenta_nem_bloqueia_travessia() -> void:
	var stage := _stage()
	var wall := _piece(stage)
	var wr := _rect_of(wall)
	var names := SecretChamber.node_names(_entry)
	var cx := wr.get_center().x
	var secret_names := [names["roof"], names["back"], names["floor"], _entry["piece"], "Z2_SecretShelf"]
	# Piso da rota LIDO DA FASE: o sólido construído, grosso (>= 1 tile) e que não é
	# peça do segredo, sob a parede — o de topo mais baixo na tela (maior y) é o piso.
	var route: Rect2 = Rect2()
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if s["name"] in secret_names or r.size.y < 64.0:
			continue
		if r.position.x <= cx and r.end.x > cx and r.position.y > route.position.y:
			route = r
	if route.size == Vector2.ZERO:
		_fail("a fase não tem piso de rota sob a parede (x=%.0f)" % cx)
		stage.free()
		return
	var ok := true
	# o corpo de 80px andando por TODO o piso da rota, de ponta a ponta
	var route_box := Rect2(route.position.x, route.position.y - BODY_H, route.size.x, BODY_H - 1.0)
	var lowest := -INF
	for s: Dictionary in _solids(stage):
		if s["name"] in secret_names:
			var r: Rect2 = s["rect"]
			lowest = maxf(lowest, r.end.y)
			if r.intersects(route_box):
				_fail("%s %s invade o corpo de quem anda no piso da rota %s" % [s["name"], r, route_box]); ok = false
	# VÃO LIVRE sobre a rota: sob CADA peça do segredo (e o degrau) o piso da rota
	# mantém >= 192px entre ele e a base do sólido — senão o pulo (117.6) é cortado
	# no meio da rota OBRIGATÓRIA. Mede-se sobre todo o x de cada peça.
	var seen := {}
	for s: Dictionary in _solids(stage):
		if s["name"] in secret_names:
			seen[s["name"]] = true
			var r: Rect2 = s["rect"]
			var span := route.position.y - r.end.y
			if r.end.x > route.position.x and r.position.x < route.end.x and span < MIN_SPAN - 0.001:
				_fail("%s x[%.0f-%.0f] deixa %.0fpx livres sobre a rota (mínimo %.0f)" % [s["name"], r.position.x, r.end.x, span, MIN_SPAN]); ok = false
	# um nome de peça que não existe no construído sairia da checagem em silêncio
	for n: String in secret_names:
		if not seen.has(n):
			_fail("peça '%s' não foi construída — ficou fora da checagem de vão livre" % n); ok = false
	# a parede não é o chão da rota
	if absf(wr.position.y - route.position.y) < 0.001:
		_fail("o topo da parede é a altura do piso da rota — ela serviria de chão"); ok = false
	if ok:
		print("PASS: a câmara fica %.0fpx acima da cabeça de quem anda o piso (x%.0f→%.0f); a rota é livre com ou sem a parede"
			% [route_box.position.y - lowest, route.position.x, route.end.x])
	stage.free()

# A câmara está num ponto que o jogador ALCANÇA — medido com o PLAYER REAL (Nyxal,
# fisica e input de verdade), não inferido: da `Z2_ArmorLedge` um pulo simples agarra
# a face esquerda VERTICAL da prateleira (fora do grupo `no_wall_grab`), o wall kick
# passa o lábio dela e o corpo pousa em cima. Varre as decolagens dos últimos 64px da
# saliência (a 0 da borda e a 64 dela) e exige que TODAS cheguem; a sobreposição do
# corpo com a face no agarre tem de ter a margem do idioma da fase (>= 18px).
const GRAB_MARGIN := 18.0
const _TAKEOFF_BACKOFFS := [0.0, 8.0, 16.0, 24.0, 32.0, 40.0, 48.0, 56.0, 64.0]

func _test_prateleira_alcancavel_por_wall_kick_com_player_real() -> void:
	var probe := _stage()
	var shelf_node := probe.get_node_or_null("Z2_SecretShelf") as StaticBody2D
	var ledge_node := probe.get_node_or_null("Z2_ArmorLedge") as StaticBody2D
	if shelf_node == null or ledge_node == null:
		_fail("faltam nós construídos: Z2_SecretShelf=%s Z2_ArmorLedge=%s" % [str(shelf_node), str(ledge_node)])
		probe.free()
		return
	var shelf := _rect_of(shelf_node)
	var ledge := _rect_of(ledge_node)
	var inn: Rect2 = _model["interior"]
	# a face do kick é grudável e a prateleira dá piso até a parede, na altura do interior
	if shelf_node.is_in_group("no_wall_grab"):
		_fail("a face da prateleira está em no_wall_grab: o wall kick não engata")
	if not is_equal_approx(shelf.position.y, inn.end.y) or shelf.end.x < (_model["wall_rect"] as Rect2).end.x - 0.001:
		_fail("a prateleira %s não dá piso na altura %.0f até a parede" % [shelf, inn.end.y])
	probe.free()
	var results: Array = []
	for back: float in _TAKEOFF_BACKOFFS:
		results.append(await _drive_kick(ledge.end.x - back, ledge, shelf))
	var ok := true
	var min_overlap := INF
	var line := ""
	for i in results.size():
		var r: Dictionary = results[i]
		line += " [-%d: %s]" % [int(_TAKEOFF_BACKOFFS[i]), ("ok sobrepõe %.0f" % r["overlap"]) if r["landed"] else "FALHOU (%s)" % r["why"]]
		if not r["landed"]:
			ok = false
		else:
			min_overlap = minf(min_overlap, r["overlap"])
	if not ok:
		_fail("o player real não chega à prateleira em todas as decolagens:%s" % line)
	elif min_overlap < GRAB_MARGIN:
		_fail("sobreposição corpo/face no agarre = %.1fpx < %.0f (margem do idioma):%s" % [min_overlap, GRAB_MARGIN, line])
	else:
		print("PASS: player real alcança a prateleira por wall kick de %d decolagens; menor sobreposição no agarre %.1fpx (>= %.0f):%s"
			% [results.size(), min_overlap, GRAB_MARGIN, line])

## Um percurso com o player real. Devolve {landed, overlap (pés − topo da prateleira
## no instante do agarre), why}.
func _drive_kick(takeoff_x: float, ledge: Rect2, shelf: Rect2) -> Dictionary:
	var stage := _stage()
	var world := Node2D.new()
	add_child(world)
	for c in stage.get_children().duplicate():
		if c is StaticBody2D:
			stage.remove_child(c)
			world.add_child(c)
	var p := (load("res://characters/ranged/nyxal/nyxal.tscn") as PackedScene).instantiate() as CharacterBody2D
	world.add_child(p)
	var feet_off := _feet_offset(p)
	p.global_position = Vector2(takeoff_x, ledge.position.y - feet_off - 2.0)
	var res := {"landed": false, "overlap": 0.0, "why": "tempo esgotado"}
	var kicked := false
	var release_next := false
	for i in 40:   # assenta na saliência
		await get_tree().physics_frame
	Input.action_press("move_right")
	Input.action_press("jump")
	var jumped_frames := 0
	for i in 300:
		await get_tree().physics_frame
		var feet := p.global_position.y + feet_off
		if release_next:
			Input.action_release("jump")
			release_next = false
			await get_tree().physics_frame
			Input.action_press("jump")   # novo apertar: o `just_pressed` do kick
			continue
		if not kicked and p.get("_is_wall_sliding") == true:
			kicked = true
			res["overlap"] = feet - shelf.position.y
			release_next = true
			continue
		if not kicked and p.velocity.y > 0.0 and jumped_frames == 0:
			Input.action_release("jump")   # só o primeiro pulo é segurado
			jumped_frames = 1
		if kicked and p.is_on_floor() and i > 20:
			var onto := absf(feet - shelf.position.y) < 3.0 and p.global_position.x > shelf.position.x and p.global_position.x < shelf.end.x
			res["landed"] = onto
			res["why"] = "pousou em x%.0f pés %.0f" % [p.global_position.x, feet]
			break
		if not kicked and p.is_on_floor() and i > 20:
			res["why"] = "voltou ao chão sem agarrar (x%.0f)" % p.global_position.x
			break
	Input.action_release("move_right")
	Input.action_release("jump")
	world.free()
	stage.free()
	return res

## Distância do centro do player até os pés (cápsula/retângulo da colisão).
func _feet_offset(p: CharacterBody2D) -> float:
	for c in p.get_children():
		if c is CollisionShape2D:
			var sh := (c as CollisionShape2D).shape
			var half := 0.0
			if sh is CapsuleShape2D:
				half = (sh as CapsuleShape2D).height * 0.5
			elif sh is RectangleShape2D:
				half = (sh as RectangleShape2D).size.y * 0.5
			return (c as Node2D).position.y + half
	return 0.0
