# tests/test_stage_03_secret.gd
# Segredo do registro 1 da fase 03 (parede frágil que guarda o Coração): o que a
# fase CONSTRUIU bate com `SecretChamber.geometry()` (a mesma função de que ela
# constrói; a escapabilidade em si é do gate `tests/test_secret_escape.gd`), o
# interior está vazio, o Coração está lá dentro e só se chega a ele quebrando a
# parede, e a parede não pesa na rota obrigatória.
#
# Nada de fase é redigitado: a entrada vem de `SECRETS`, o spawn vem da própria
# `stage_03.tscn` (lido do estado da cena, sem instanciá-la), o Coração é o que a
# fase CONSTRUIU (posição derivada de `SecretChamber.geometry()`), os retângulos
# esperados vêm de `SecretChamber.geometry()`.
extends Node

const _STAGE_03 := preload("res://stages/stage_03/stage_03_scene.gd")
const _SCENE_PATH := "res://stages/stage_03/stage_03.tscn"

class _StubAttack extends Area2D:
	var breaks_rubble := false

var _fails := 0
var _entry: Dictionary
var _model: Dictionary

func _ready() -> void:
	_entry = _STAGE_03.SECRETS[0]
	_model = SecretChamber.geometry(_entry)
	_test_parede_fragil_existe_e_cobre_a_entrada()
	_test_construido_bate_com_geometry()
	_test_cobertura_com_fresta()
	_test_parede_tem_a_pista_visual()
	_test_interior_vazio()
	_test_coracao_dentro_do_interior()
	_test_cena_nao_traz_o_coracao_antigo()
	_test_coracao_fora_da_rota_principal()
	_test_coracao_no_grupo_collectible()
	_test_parede_quebra_com_golpes()
	await _test_parede_some_sob_o_bot()
	_test_parede_nao_sustenta_nem_bloqueia_travessia()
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
# DE VERDADE. Monta o terreno do segredo (`SECRET_CONTEXT`), os segredos e os
# TETOS (um sólido do teto dentro do interior também vale).
func _stage() -> Node2D:
	var stage: Node2D = _STAGE_03.new()
	for m: String in _STAGE_03.SECRET_CONTEXT:
		stage.call(m)
	stage.call("_build_secrets")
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

# Lê da cena (sem instanciar) a posição de um nó e o caminho da cena que ele instancia.
func _scene_node(node_name: String) -> Dictionary:
	var st := (load(_SCENE_PATH) as PackedScene).get_state()
	for i in st.get_node_count():
		if String(st.get_node_name(i)) != node_name:
			continue
		var pos := Vector2.INF
		for p in st.get_node_property_count(i):
			if st.get_node_property_name(i, p) == "position":
				pos = st.get_node_property_value(i, p)
		var inst := st.get_node_instance(i)
		return {"position": pos, "instance": inst.resource_path if inst != null else ""}
	return {}

func _scene_collectibles() -> Array:
	var out: Array = []
	var st := (load(_SCENE_PATH) as PackedScene).get_state()
	for i in st.get_node_count():
		var inst := st.get_node_instance(i)
		if inst != null and inst.resource_path.ends_with("collectible.tscn"):
			var pos := Vector2.INF
			for p in st.get_node_property_count(i):
				if st.get_node_property_name(i, p) == "position":
					pos = st.get_node_property_value(i, p)
			out.append({"name": String(st.get_node_name(i)), "position": pos})
	return out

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
		if c is Area2D and _rect_of(c).intersects(inn):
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
	for table in [_STAGE_03.Z1_ENEMIES, _STAGE_03.Z2_ENEMIES, _STAGE_03.Z3_ENEMIES, _STAGE_03.Z4_ENEMIES]:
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
	# E nenhum OUTRO coletável construído mora lá dentro (o segredo guarda só o Coração), e há
	# exatamente UM Coração construído.
	var hearts := 0
	for c in stage.get_children():
		if c is Collectible:
			if (c as Collectible).collectible_type == Collectible.Type.HEART:
				hearts += 1
			elif inn.has_point((c as Node2D).position):
				_fail("coletável '%s' também está no interior" % c.name)
	if hearts != 1:
		_fail("a fase tem %d Corações construídos, esperado 1" % hearts)
	else:
		print("PASS: exatamente 1 Coração construído, dentro do interior")
	# E nenhum outro, na cena, mora lá dentro.
	for c: Dictionary in _scene_collectibles():
		if inn.has_point(c["position"]):
			_fail("coletável '%s' da .tscn também está no interior" % c["name"])
	stage.free()

# O Coração antigo era um número digitado na `.tscn`: a cena não pode mais trazer nenhum (haveria dois,
# e o antigo não acompanharia `SECRETS`).
func _test_cena_nao_traz_o_coracao_antigo() -> void:
	var st := (load(_SCENE_PATH) as PackedScene).get_state()
	var n := 0
	for i in st.get_node_count():
		var inst := st.get_node_instance(i)
		if inst == null or not inst.resource_path.ends_with("collectible.tscn"):
			continue
		var t := int(Collectible.Type.HEART)   # o default do prefab
		for p in st.get_node_property_count(i):
			if st.get_node_property_name(i, p) == "collectible_type":
				t = int(st.get_node_property_value(i, p))
		if t == int(Collectible.Type.HEART):
			n += 1
	if n == 0:
		print("PASS: a .tscn não traz mais o Coração (ele é construído no interior, de geometry())")
	else:
		_fail("a .tscn ainda traz %d Coração(ões) digitado(s) à mão" % n)

# O Coração está DENTRO do interior e o interior só abre pela parede: as quatro
# faces são sólido (piso, laje, fundo, e a parede na entrada), SEM fresta, e o
# spawn/rota ficam fora da caixa. Segredo decorativo = Coração alcançável sem
# quebrar nada.
func _test_coracao_fora_da_rota_principal() -> void:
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
	# Spawn (rota) fora da caixa do segredo e em y de piso.
	var spawn: Vector2 = _scene_node("PlayerSpawn").get("position", Vector2.INF)
	var enclosure := inn.grow(64.0)
	if enclosure.has_point(spawn):
		_fail("o spawn %s está dentro do segredo" % spawn); ok = false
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
	if node.is_in_group("collectible") and node.stage_id == 3:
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

# Com a parede AUSENTE (é o que o bot vê) a rota segue livre, e a parede nunca é o
# chão de nada da rota nem fica no caminho dela. (O defeito da fase 08: a
# parede sustentava a travessia, e sob o bot a travessia sumia junto.)
func _test_parede_nao_sustenta_nem_bloqueia_travessia() -> void:
	var stage := _stage()
	var wall := _piece(stage)
	var wr := _rect_of(wall)
	var spawn: Vector2 = _scene_node("PlayerSpawn").get("position", Vector2.INF)
	var names := SecretChamber.node_names(_entry)
	var others: Array = _solids(stage).filter(func(s: Dictionary) -> bool: return s["node"] != wall)
	var ok := true
	# Piso da rota LIDO DA FASE: o sólido construído (que não é peça do segredo) sob
	# o spawn, o de topo mais alto abaixo dos pés dele.
	var route_floor_top := INF
	var route_end := spawn.x
	for s: Dictionary in others:
		var r: Rect2 = s["rect"]
		if s["name"] in [names["roof"], names["back"], names["floor"]]:
			continue
		if r.position.x <= spawn.x and r.end.x > spawn.x and r.position.y >= spawn.y - 80.0 \
				and r.position.y < route_floor_top:
			route_floor_top = r.position.y
			route_end = r.end.x
	if route_floor_top == INF:
		_fail("a fase não tem piso de rota sob o spawn %s" % spawn)
		stage.free()
		return
	# 1) a parede não está na rota (nos dois sentidos do segredo): o corpo de 80px
	# andando do spawn ao fim do piso não a toca.
	var route_box := Rect2(spawn.x - 20.0, route_floor_top - 80.0, route_end - spawn.x + 20.0, 79.0)
	if wr.intersects(route_box):
		_fail("a parede %s está no caminho da rota %s" % [wr, route_box]); ok = false
	# 2) rota: sem a parede NADA do que sobrou (laje, fundo, interior) bate nela.
	for s: Dictionary in others:
		var r: Rect2 = s["rect"]
		if (s["rect"] as Rect2).intersects(route_box) and not (is_equal_approx(r.position.y, route_floor_top)):
			_fail("sem a parede, %s %s bate na rota %s" % [s["name"], s["rect"], route_box]); ok = false
	# 3) a parede não é o chão da rota: o topo dela não é a altura do piso da rota.
	if absf(wr.position.y - route_floor_top) < 0.001:
		_fail("o topo da parede é a altura do piso da rota — ela serviria de chão"); ok = false
	if ok:
		print("PASS: sem a parede a rota do spawn (x%.0f→%.0f) segue livre; a parede não é chão nem obstáculo dela"
			% [spawn.x, route_end])
	stage.free()
