# tests/test_stage_03_secret.gd
# Segredo do registro 1 da fase 03 (parede frágil que guarda o Coração): o que a
# fase CONSTRUIU bate com o modelo do gate (`tests/test_secret_escape.gd`), o
# interior está vazio, o Coração está lá dentro e só se chega a ele quebrando a
# parede, e a parede não pesa na rota obrigatória.
#
# Nada de fase é redigitado: a entrada vem de `SECRETS`, o Coração e o spawn vêm
# da própria `stage_03.tscn` (lidos do estado da cena, sem instanciá-la), os
# retângulos esperados vêm de `model()` do gate.
extends Node

const _STAGE_03 := preload("res://stages/stage_03/stage_03_scene.gd")
const _GATE := preload("res://tests/test_secret_escape.gd")
const _SCENE_PATH := "res://stages/stage_03/stage_03.tscn"

class _StubAttack extends Area2D:
	var breaks_rubble := false

var _fails := 0
var _gate: Node
var _entry: Dictionary
var _model: Dictionary

func _ready() -> void:
	_gate = _GATE.new()
	_entry = _STAGE_03.SECRETS[0]
	_model = _gate.model(_entry)
	_test_parede_fragil_existe_e_cobre_a_entrada()
	_test_parede_tem_a_pista_visual()
	_test_interior_vazio()
	_test_coracao_dentro_do_interior()
	_test_coracao_fora_da_rota_principal()
	_test_coracao_no_grupo_collectible()
	_test_parede_quebra_com_golpes()
	await _test_parede_some_sob_o_bot()
	_test_parede_nao_sustenta_nem_bloqueia_travessia()
	_gate.free()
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
# DE VERDADE (`_floor_seg`, `_build_secrets`...). Monta só o que o teste mede: o
# piso da Z1 (de onde o segredo sai) e os segredos.
func _stage() -> Node2D:
	var stage: Node2D = _STAGE_03.new()
	stage.call("_build_zone1")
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

# A pista é vinculante: a face da parede NÃO pode ser o mesmo tile da rocha em volta.
func _test_parede_tem_a_pista_visual() -> void:
	var stage := _stage()
	var wall := _piece(stage)
	var floor_body := stage.get_node_or_null("Z1_Floor_%d" % int(_rect_of(_piece(stage, "_Back")).position.x)) as StaticBody2D
	if wall == null or floor_body == null:
		_fail("sem parede ou sem o piso do interior para comparar a face")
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
	var heart := _scene_node("Heart")
	if heart.is_empty():
		_fail("a cena não tem o nó 'Heart'")
		return
	var inn: Rect2 = _model["interior"]
	var pos: Vector2 = heart["position"]
	# O coletável tem raio 12: o centro tem de estar a >= 12px de qualquer face.
	if inn.grow(-12.0).has_point(pos):
		print("PASS: Coração em %s está dentro do interior %s" % [pos, inn])
	else:
		_fail("Coração em %s fora do interior %s" % [pos, inn])
	# E nenhum OUTRO coletável da fase mora lá dentro (o segredo guarda só o Coração).
	for c: Dictionary in _scene_collectibles():
		if c["name"] != "Heart" and inn.has_point(c["position"]):
			_fail("coletável '%s' também está no interior" % c["name"])

# O Coração está DENTRO do interior e o interior só abre pela parede: as quatro
# faces são sólido (piso, laje, fundo, e a parede na entrada), SEM fresta, e o
# spawn/rota ficam fora da caixa. Segredo decorativo = Coração alcançável sem
# quebrar nada.
func _test_coracao_fora_da_rota_principal() -> void:
	var stage := _stage()
	var inn: Rect2 = _model["interior"]
	var solids := _solids(stage)
	var heart_pos: Vector2 = _scene_node("Heart").get("position", Vector2.INF)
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
	var heart := _scene_node("Heart")
	if heart.is_empty() or not String(heart["instance"]).ends_with("collectible.tscn"):
		_fail("o nó Heart não é uma instância de collectible.tscn (%s)" % str(heart.get("instance")))
		return
	var saved := GameManager.collected_hearts.duplicate()
	GameManager.collected_hearts.clear()
	var node := (load(String(heart["instance"])) as PackedScene).instantiate() as Collectible
	# Tipo e stage_id vêm da cena, não do default do prefab.
	var st := (load(_SCENE_PATH) as PackedScene).get_state()
	for i in st.get_node_count():
		if String(st.get_node_name(i)) == "Heart":
			for p in st.get_node_property_count(i):
				var pn := st.get_node_property_name(i, p)
				if pn == "stage_id" or pn == "collectible_type":
					node.set(pn, st.get_node_property_value(i, p))
	add_child(node)
	if node.collectible_type == Collectible.Type.HEART and node.is_in_group("collectible"):
		print("PASS: Heart (stage_id %d) entra no grupo 'collectible' — a seta-radar o enxerga" % node.stage_id)
	else:
		_fail("Heart tipo %d, no grupo collectible = %s" % [node.collectible_type, node.is_in_group("collectible")])
	node.free()
	GameManager.collected_hearts = saved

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
	var shots: Array = []
	for i in hits - 1:
		var s := _StubAttack.new()
		shots.append(s)
		det.area_entered.emit(s)
	var alive_before_last := not wall.is_queued_for_deletion()
	var last := _StubAttack.new()
	shots.append(last)
	det.area_entered.emit(last)
	if alive_before_last and broke[0] and wall.is_queued_for_deletion():
		print("PASS: a parede resiste a %d golpes e cai no %dº" % [hits - 1, hits])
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
	var others: Array = _solids(stage).filter(func(s: Dictionary) -> bool: return s["node"] != wall)
	var ok := true
	# 1) a parede está atrás do spawn, fora do corpo (20px de meia-largura).
	var behind := wr.end.x <= spawn.x - 20.0 if _model["dir"] < 0.0 else wr.position.x >= spawn.x + 20.0
	if _model["dir"] < 0.0 and not behind:
		_fail("a parede %s está no caminho do spawn %s" % [wr, spawn]); ok = false
	# 2) rota: corpo de 80px andando do spawn até o fim do piso de saída, na altura
	# do piso, não bate em NADA do que sobrou sem a parede (laje, fundo, interior).
	var route_floor_top: float = _model["outside_floor_top"]
	var route_end := spawn.x
	for s: Dictionary in others:
		var r: Rect2 = s["rect"]
		if is_equal_approx(r.position.y, route_floor_top) and r.position.x <= spawn.x and r.end.x > spawn.x:
			route_end = r.end.x
	if route_end <= spawn.x:
		_fail("não há piso de rota (topo %.0f) sob o spawn sem a parede" % route_floor_top); ok = false
	var route_box := Rect2(spawn.x - 20.0, route_floor_top - 80.0, route_end - spawn.x + 20.0, 79.0)
	for s: Dictionary in others:
		if (s["rect"] as Rect2).intersects(route_box):
			_fail("sem a parede, %s %s bate na rota %s" % [s["name"], s["rect"], route_box]); ok = false
	# 3) a parede não é o chão da rota: nenhum pé da rota (altura do piso) fica no topo dela.
	if absf(wr.position.y - route_floor_top) < 0.001:
		_fail("o topo da parede é a altura do piso da rota — ela serviria de chão"); ok = false
	if ok:
		print("PASS: sem a parede a rota do spawn (x%.0f→%.0f) segue livre; a parede não é chão nem obstáculo dela"
			% [spawn.x, route_end])
	stage.free()
