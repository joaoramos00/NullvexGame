# tests/test_stage_06_secret.gd
# Segredo do registro 1 da fase 06 (FRESTA NO TETO que guarda o Coração): o que a fase CONSTRUIU
# bate com `SecretChamber.geometry()` (a escapabilidade estática é do gate
# `tests/test_secret_escape.gd`), a fresta é visível de baixo e o interior está coberto com uma
# fresta de 64x64, o teto de colisão está ABERTO onde a câmara está, a rota da Z3 não perde vão
# livre nem muda, nada some sob o bot (a fresta é geometria permanente), e o corpo REAL sobe
# pela fresta (wall kick), desce por ela e volta à rota — medido com o player real.
#
# Nada de fase é redigitado: a entrada vem de `SECRETS`; a rota (piso da Z3 entre os portais e a
# saliência), do que `_build_zone3` constrói; os retângulos esperados, de `SecretChamber.geometry()`.
extends Node

const _STAGE_06 := preload("res://stages/stage_06/stage_06_scene.gd")
const _TSCN := "res://stages/stage_06/stage_06.tscn"
const JUMP_RISE := 117.6    # pulo simples, pés (medido)
const BODY_H := 80.0
const MIN_SPAN := 192.0     # vão livre mínimo sobre a rota
const _ROUTE_FLOOR := "z3_Floor_8760"   # o piso entre os portais A e B (o que `_build_zone3` constrói)

var _fails := 0
var _entry: Dictionary
var _model: Dictionary

func _ready() -> void:
	_entry = _STAGE_06.SECRETS[0]
	_model = SecretChamber.geometry(_entry)
	await _test_a_cena_real_constroi_o_segredo()
	_test_construido_bate_com_geometry()
	_test_saliencia_construida_da_geometria_e_ao_alcance_da_rota()
	_test_cobertura_com_fresta_e_revela_ao_entrar()
	_test_fresta_visivel_de_baixo()
	_test_teto_aberto_onde_a_camara_esta()
	_test_laje_tem_a_pista_visual()
	_test_coracao_dentro_do_interior_e_unico()
	_test_coracao_no_grupo_collectible()
	_test_cena_nao_traz_o_coracao_antigo_e_conserva_os_outros_premios()
	_test_rota_nao_perde_vao_livre()
	_test_rota_nao_precisa_da_fresta_nem_e_barrada_por_ela()
	_test_nada_some_sob_o_bot()
	await _test_sobe_pela_fresta_com_player_real()
	await _test_saliencia_baixa_demais_nao_sobe()
	await _test_o_piso_da_rota_nao_alcanca_a_fresta()
	await _test_ida_e_volta_entre_a_rota_e_a_saliencia()
	await _test_volta_do_interior_pela_fresta()
	await _test_borda_da_fresta_nao_e_piso()
	await _medida_da_entrada_da_cabeca()
	if _fails > 0:
		get_tree().quit(1)
		return
	print("ALL TESTS PASSED")
	get_tree().quit(0)

func _fail(msg: String) -> void:
	_fails += 1
	print("FAIL: %s" % msg)

# ─── Montagem ─────────────────────────────────────────────────────────────────

# A fase como script puro (sem a árvore): `_ready` não roda, mas as peças são as DE VERDADE — o
# terreno da Z3 (pisos, saliência, portais, alcova), o teto (com a abertura) e o segredo.
func _stage() -> Node2D:
	var stage: Node2D = _STAGE_06.new()
	stage.call("_build_zone3")
	stage.call("_build_zone_ceilings06")
	stage.call("_build_secrets")
	return stage

# Os nós da .tscn da fase, SEM entrar na árvore.
func _tscn() -> Node:
	return (load(_TSCN) as PackedScene).instantiate()

func _rect_of(node: Node) -> Rect2:
	for c in node.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape is RectangleShape2D:
			var sz: Vector2 = ((c as CollisionShape2D).shape as RectangleShape2D).size
			var ctr: Vector2 = (node as Node2D).position + (c as Node2D).position
			return Rect2(ctr - sz * 0.5, sz)
	return Rect2()

func _solids(stage: Node) -> Array:
	var out: Array = []
	for c in stage.get_children():
		if c is StaticBody2D and _rect_of(c).size != Vector2.ZERO:
			out.append({"name": c.name, "rect": _rect_of(c), "node": c})
	return out

## Segmentos de teto construídos: [{name, a, b}] em coordenadas de mundo.
func _segments(stage: Node) -> Array:
	var out: Array = []
	for c in stage.get_children():
		if not (c is StaticBody2D):
			continue
		for cc in c.get_children():
			if cc is CollisionShape2D and (cc as CollisionShape2D).shape is SegmentShape2D:
				var sh := (cc as CollisionShape2D).shape as SegmentShape2D
				var org: Vector2 = (c as Node2D).position + (cc as Node2D).position
				out.append({"name": c.name, "a": org + sh.a, "b": org + sh.b})
	return out

func _route_floor(stage: Node) -> Rect2:
	var n := stage.get_node_or_null(_ROUTE_FLOOR)
	if n == null:
		_fail("a fase não construiu o piso da rota %s" % _ROUTE_FLOOR)
		return Rect2()
	return _rect_of(n)

func _heart(stage: Node) -> Collectible:
	return stage.get_node_or_null("Heart") as Collectible

func _ledge(stage: Node) -> Rect2:
	var want: Rect2 = _model["ledge"]
	for s: Dictionary in _solids(stage):
		if (s["rect"] as Rect2).position.is_equal_approx(want.position) and (s["rect"] as Rect2).size.is_equal_approx(want.size):
			return s["rect"]
	return Rect2()

func ledge_name(stage: Node) -> String:
	var want: Rect2 = _model["ledge"]
	for s: Dictionary in _solids(stage):
		if (s["rect"] as Rect2).position.is_equal_approx(want.position):
			return s["name"]
	return ""

# ─── Testes de montagem ───────────────────────────────────────────────────────

# O que o JOGO monta: a cena inteira entrando na árvore (`_ready` real), não o script puro que os
# outros testes usam. É aqui que se acusa uma peça do segredo que `_ready` esqueceu de construir.
func _test_a_cena_real_constroi_o_segredo() -> void:
	var saved := DebugBoot.no_enemies
	DebugBoot.no_enemies = true
	var scene := (load(_TSCN) as PackedScene).instantiate()
	add_child(scene)
	await get_tree().physics_frame
	var names := SecretChamber.node_names(_entry)
	var want: Array = []
	for key: String in ["roof", "left", "right", "floor_l", "floor_r", "cover", "reveal"]:
		want.append(names[key])
	want.append("Heart")
	want.append("Z3_ExtraLedge")
	var ok := true
	for n: String in want:
		if scene.get_node_or_null(n) == null:
			_fail("a cena real não construiu %s" % n); ok = false
	var foot: Rect2 = _model["footprint"]
	for c in scene.get_children():
		if c is StaticBody2D and not c.is_queued_for_deletion():
			for cc in c.get_children():
				if cc is CollisionShape2D and (cc as CollisionShape2D).shape is SegmentShape2D:
					var sh := (cc as CollisionShape2D).shape as SegmentShape2D
					var a: Vector2 = (c as Node2D).position + (cc as Node2D).position + sh.a
					var b: Vector2 = (c as Node2D).position + (cc as Node2D).position + sh.b
					if minf(a.x, b.x) < foot.end.x - 0.001 and maxf(a.x, b.x) > foot.position.x + 0.001 \
							and minf(a.y, b.y) <= foot.end.y and maxf(a.y, b.y) >= foot.position.y:
						_fail("a cena real tem segmento de teto %s atravessando a câmara" % c.name); ok = false
	var ledges := 0
	for c in scene.get_children():
		if c.name.begins_with("Z3_ExtraLedge") and not c.is_queued_for_deletion():
			ledges += 1
	if ledges != 1:
		_fail("a cena real tem %d saliências Z3_ExtraLedge, devia ter exatamente 1" % ledges); ok = false
	if ok:
		print("PASS: a cena real (com _ready) constrói a câmara, a saliência, o Coração e o teto aberto")
	scene.queue_free()
	DebugBoot.no_enemies = saved
	await get_tree().physics_frame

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
	if stage.get_node_or_null(names["wall"]) != null:
		_fail("a fresta tem um nó (%s): é um vão, não pode ter colisão" % names["wall"]); ok = false
	if ok:
		print("PASS: roof/left/right/floor_l/floor_r construídos batem com SecretChamber.geometry(); a fresta é vão (sem nó)")
	stage.free()

# A saliência (piso de fora) é o retângulo de `geometry()`, a rota a alcança com um pulo (topo a <=
# JUMP_RISE-16 do piso da rota) e ELA É A MESMA saliência que a fase já tinha: o trecho antigo
# (x8910..9070, topo 702) está inteiro dentro da nova, que só ganhou largura e 2px de altura.
func _test_saliencia_construida_da_geometria_e_ao_alcance_da_rota() -> void:
	var stage := _stage()
	var ledge := _ledge(stage)
	if ledge.size == Vector2.ZERO:
		_fail("a saliência não foi construída com o retângulo de geometry()['ledge'] %s" % str(_model["ledge"]))
		stage.free()
		return
	var fl := _route_floor(stage)
	var rise := fl.position.y - ledge.position.y
	var ok := true
	if rise > JUMP_RISE - 16.0:
		_fail("a saliência fica %.0fpx acima do piso: pulo %.1f com margem de 16 não alcança" % [rise, JUMP_RISE]); ok = false
	if ledge.position.x < fl.position.x or ledge.end.x > fl.end.x:
		_fail("a saliência %s não está sobre o piso da rota %s" % [ledge, fl]); ok = false
	var old := Rect2(8910.0, 702.0, 160.0, 32.0)   # o que o jogo tinha (CLAUDE.md / caminho do bot)
	if not (ledge.position.x <= old.position.x and ledge.end.x >= old.end.x and absf(ledge.position.y - old.position.y) <= 2.0):
		_fail("a saliência %s não cobre a antiga %s: a rota mudou" % [ledge, old]); ok = false
	if ok:
		print("PASS: a saliência %s está %.0fpx acima do piso (pulo %.1f) e cobre a antiga %s (+%.0f/+%.0f de largura, %.0fpx de altura)"
			% [ledge, rise, JUMP_RISE, old, old.position.x - ledge.position.x, ledge.end.x - old.end.x, old.position.y - ledge.position.y])
	stage.free()

func _covered(rects: Array, p: Vector2) -> bool:
	for r: Rect2 in rects:
		if r.has_point(p):
			return true
	return false

func _test_cobertura_com_fresta_e_revela_ao_entrar() -> void:
	var stage := _stage()
	var names := SecretChamber.node_names(_entry)
	var cover := stage.get_node_or_null(names["cover"])
	var reveal := stage.get_node_or_null(names["reveal"]) as Area2D
	if cover == null or reveal == null:
		_fail("sem cobertura (%s) ou sem sensor de revelar (%s)" % [cover, reveal])
		stage.free()
		return
	var rects: Array = cover.get("rects")
	var inn: Rect2 = _model["interior"]
	var gap: Rect2 = _model["gap_rect"]
	var ok := true
	# a fresta de olhar é MEDIDA no construído: a caixa dos pontos que os `rects` da cobertura deixam à vista
	var open_lo := Vector2(INF, INF)
	var open_hi := Vector2(-INF, -INF)
	var x := inn.position.x + 8.0
	while x < inn.end.x:
		var y := inn.position.y + 8.0
		while y < inn.end.y:
			var p := Vector2(x, y)
			if not _covered(rects, p):
				open_lo = open_lo.min(p)
				open_hi = open_hi.max(p)
			if gap.has_point(p) == _covered(rects, p):
				_fail("ponto %s do interior: coberto=%s, mas gap_rect %s o %s" % [p, _covered(rects, p), gap, "deixa à vista" if gap.has_point(p) else "cobre"])
				ok = false
			y += 16.0
		x += 16.0
	var built_gap := Rect2(open_lo - Vector2(8.0, 8.0), open_hi - open_lo + Vector2(16.0, 16.0))
	if open_lo.x == INF or not built_gap.size.is_equal_approx(Vector2(SecretChamber.GAP, SecretChamber.GAP)):
		_fail("a fresta de olhar CONSTRUÍDA (o que a cobertura deixa à vista) é %s, esperava 64x64" % str(built_gap)); ok = false
	if reveal.collision_mask != SecretChamber.PLAYER_MASK:
		_fail("o sensor está na máscara %d, o player está na %d" % [reveal.collision_mask, SecretChamber.PLAYER_MASK]); ok = false
	var p := (load("res://characters/ranged/nyxal/nyxal.tscn") as PackedScene).instantiate() as CharacterBase
	reveal.body_entered.emit(p)
	if is_instance_valid(cover) and not cover.is_queued_for_deletion():
		_fail("entrar no interior não tirou a cobertura"); ok = false
	p.free()
	if ok:
		print("PASS: o interior está coberto exceto a fresta de 64x64 %s, e o sensor tira a cobertura ao entrar" % gap)
	stage.free()

# A PISTA: a fresta se vê de baixo. (a) nada sólido nem a cobertura a tampa; (b) de pé na saliência
# a linha de visão da cabeça até o interior atravessa a fresta sem sólido; (c) a abertura é clara.
func _test_fresta_visivel_de_baixo() -> void:
	var stage := _stage()
	var names := SecretChamber.node_names(_entry)
	var crack: Rect2 = _model["crack"]
	var ledge := _ledge(stage)
	var ok := true
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if r.position.x < crack.end.x and r.end.x > crack.position.x and r.end.y > _model["interior"].end.y - BODY_H \
				and r.position.y < ledge.position.y and s["name"] != names["roof"]:
			_fail("%s %s invade a coluna da fresta x[%.0f-%.0f]" % [s["name"], r, crack.position.x, crack.end.x]); ok = false
	for r: Rect2 in stage.get_node(names["cover"]).get("rects"):
		if r.intersects(crack):
			_fail("a cobertura %s tampa a fresta %s: de baixo não se veria" % [r, crack]); ok = false
	var eye := Vector2(crack.get_center().x, ledge.position.y - BODY_H * 0.75)
	var inn: Rect2 = _model["interior"]
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if r.position.x < eye.x and r.end.x > eye.x and r.end.y > inn.position.y and r.position.y < eye.y and s["name"] != ledge_name(stage):
			_fail("a linha de visão da saliência (%s) até o interior bate em %s %s" % [eye, s["name"], r]); ok = false
	for sg: Dictionary in _segments(stage):
		var a: Vector2 = sg["a"]
		var b: Vector2 = sg["b"]
		if is_equal_approx(a.y, b.y) and minf(a.x, b.x) < eye.x and maxf(a.x, b.x) > eye.x and a.y < eye.y and a.y > inn.position.y:
			_fail("a linha de visão da saliência bate no segmento de teto %s" % sg["name"]); ok = false
	if ok:
		print("PASS: a fresta x[%.0f-%.0f] está aberta de baixo, a cobertura não a tampa e a linha de visão da saliência %s chega ao interior" % [crack.position.x, crack.end.x, eye])
	stage.free()

# O teto de colisão da Z2/Z3 é aberto onde a câmara está: nenhum segmento atravessa o `footprint`;
# o trecho original (7936..10432 @268) vira dois (à esquerda e à direita), o resto é intocado.
func _test_teto_aberto_onde_a_camara_esta() -> void:
	var stage := _stage()
	var foot: Rect2 = _model["footprint"]
	var ok := true
	for sg: Dictionary in _segments(stage):
		var a: Vector2 = sg["a"]
		var b: Vector2 = sg["b"]
		if minf(a.x, b.x) < foot.end.x - 0.001 and maxf(a.x, b.x) > foot.position.x + 0.001 \
				and minf(a.y, b.y) <= foot.end.y and maxf(a.y, b.y) >= foot.position.y:
			_fail("o segmento de teto %s [%s → %s] atravessa a câmara %s" % [sg["name"], a, b, foot]); ok = false
	if stage.call("_crack_footprint") != foot:
		_fail("a fase abre o teto em %s e geometry() diz %s" % [stage.call("_crack_footprint"), foot]); ok = false
	var segs := _segments(stage)
	for zk: String in _STAGE_06._CEIL06_SEGS:
		for s: Array in _STAGE_06._CEIL06_SEGS[zk]:
			var y: float = (s[2] as float) - float(_STAGE_06._CEIL06_FACE_GAP)
			if y >= foot.position.y and y <= foot.end.y and (s[0] as float) < foot.end.x and (s[1] as float) > foot.position.x:
				continue   # este trecho é o que a câmara abriu
			var found := false
			for sg: Dictionary in segs:
				if is_equal_approx((sg["a"] as Vector2).y, y) and is_equal_approx((sg["a"] as Vector2).x, s[0]) and is_equal_approx((sg["b"] as Vector2).x, s[1]):
					found = true
			if not found:
				_fail("o trecho de teto %s %s sumiu" % [zk, str(s)]); ok = false
	# o trecho aberto deixa as DUAS pontas: a da esquerda termina na câmara e a da direita começa nela
	var left := false
	var right := false
	for sg: Dictionary in segs:
		if is_equal_approx((sg["b"] as Vector2).x, foot.position.x) and is_equal_approx((sg["a"] as Vector2).y, 268.0):
			left = true
		if is_equal_approx((sg["a"] as Vector2).x, foot.end.x) and is_equal_approx((sg["a"] as Vector2).y, 268.0):
			right = true
	if not (left and right):
		_fail("faltam as pontas de teto ao redor da câmara (esquerda=%s, direita=%s)" % [left, right]); ok = false
	if ok:
		print("PASS: o teto da Z3 está aberto em %s (nenhum segmento atravessa), com as duas pontas e o resto intocado" % foot)
	stage.free()

func _test_laje_tem_a_pista_visual() -> void:
	var stage := _stage()
	var names := SecretChamber.node_names(_entry)
	var rock: String = stage.call("_zone_tile_path", _entry["zone"])
	var face: String = stage.call("_zone_tile_path", SecretChamber.face_zone(_entry))
	var ok := true
	if rock == face:
		_fail("a laje e a rocha resolvem para o mesmo tile (%s): sem pista" % rock.get_file()); ok = false
	for key: String in ["floor_l", "floor_r"]:
		var got := String(stage.get_node(names[key]).get_meta("tileset_override", ""))
		if got != face:
			_fail("%s desenhada com %s, a pista pede %s" % [key, got.get_file(), face.get_file()]); ok = false
	for key: String in ["roof", "left", "right"]:
		var got := String(stage.get_node(names[key]).get_meta("tileset_override", ""))
		if got != rock:
			_fail("%s desenhada com %s, devia ser a rocha %s" % [key, got.get_file(), rock.get_file()]); ok = false
	# a rocha da câmara é a MESMA do teto ao redor (z2): só a laje destoa
	if rock != String(stage.call("_zone_tile_path", _STAGE_06._CEIL06_TEX["Z2"])):
		_fail("a rocha da câmara (%s) não é a do teto da zona (%s): a câmara não se funde ao teto" % [rock.get_file(), String(stage.call("_zone_tile_path", _STAGE_06._CEIL06_TEX["Z2"])).get_file()]); ok = false
	if ok:
		print("PASS: a laje de baixo é %s contra a rocha %s, a mesma do teto ao redor (a pista: cor que destoa)" % [face.get_file(), rock.get_file()])
	stage.free()

func _test_coracao_dentro_do_interior_e_unico() -> void:
	var stage := _stage()
	var hearts := 0
	for c in stage.get_children():
		if c is Collectible and (c as Collectible).collectible_type == Collectible.Type.HEART:
			hearts += 1
	var h := _heart(stage)
	var inn: Rect2 = _model["interior"]
	var gap: Rect2 = _model["gap_rect"]
	var ok := true
	if hearts != 1 or h == null:
		_fail("esperava exatamente 1 Coração construído, há %d" % hearts); ok = false
	else:
		var box := Rect2(h.position - Vector2(12.0, 12.0), Vector2(24.0, 24.0))
		if not inn.encloses(box):
			_fail("o Coração %s não está dentro do interior %s" % [h.position, inn]); ok = false
		if gap.intersects(box):
			_fail("o Coração %s aparece pela fresta de olhar %s" % [h.position, gap]); ok = false
		if h.collision_mask != 2:
			_fail("o Coração está na máscara %d, o player na 2" % h.collision_mask); ok = false
	if ok:
		print("PASS: um só Coração em %s, dentro do interior e fora da fresta de olhar" % h.position)
	stage.free()

# `_ready` do Collectible o põe no grupo: a seta-radar do Capacete (a rede de segurança do segredo)
# o enxerga. E o `stage_id` é o da fase (o save o lê).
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
	add_child(node)
	if node.is_in_group("collectible") and node.stage_id == 6:
		print("PASS: Heart (stage_id %d) entra no grupo 'collectible' — a seta-radar o enxerga" % node.stage_id)
	else:
		_fail("Heart stage_id %d, no grupo collectible = %s" % [node.stage_id, node.is_in_group("collectible")])
	node.free()
	GameManager.collected_hearts = saved
	stage.free()

# A migração: o Coração velho (à vista na saliência, (9020,662)) saiu da fase — o ÚNICO Coração é o da
# câmara — e o Laser, o sub-tank e o 1UP da Z3 continuam construídos.
func _test_cena_nao_traz_o_coracao_antigo_e_conserva_os_outros_premios() -> void:
	var scene := _tscn()
	var ok := true
	for c in scene.get_children():
		if c is Area2D and c.get("collectible_type") != null and int(c.get("collectible_type")) == Collectible.Type.HEART:
			_fail("a .tscn traz um Coração: %s" % c.name); ok = false
	scene.free()
	var stage := _stage()
	var kinds := {}
	for c in stage.get_children():
		if c is Collectible:
			var t := int((c as Collectible).collectible_type)
			kinds[t] = int(kinds.get(t, 0)) + 1
			if t == Collectible.Type.HEART and (c as Collectible).position.is_equal_approx(Vector2(9020.0, 662.0)):
				_fail("o Coração velho ainda está à vista em %s" % str((c as Collectible).position)); ok = false
	for t: int in [Collectible.Type.SHOT_ZAEL, Collectible.Type.SUBTANK, Collectible.Type.LIFE_UP, Collectible.Type.HEART]:
		if int(kinds.get(t, 0)) != 1:
			_fail("esperava exatamente 1 colectável do tipo %d na Z3, há %d" % [t, int(kinds.get(t, 0))]); ok = false
	stage.free()
	if ok:
		print("PASS: a .tscn não traz Coração, o da Z3 é só o da câmara, e Laser, sub-tank e 1UP seguem (1 cada)")

# ─── A rota ───────────────────────────────────────────────────────────────────

## Folga acima de `top` na coluna x: do topo do apoio até a face de baixo do que pende sobre ele.
func _headroom(stage: Node, x: float, top: float, ignore: String = "") -> float:
	var lowest := -INF
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if s["name"] == ignore:
			continue
		if r.position.x < x and r.end.x > x and r.end.y <= top + 0.001:
			lowest = maxf(lowest, r.end.y)
	for sg: Dictionary in _segments(stage):
		var a: Vector2 = sg["a"]
		var b: Vector2 = sg["b"]
		if is_equal_approx(a.y, b.y) and minf(a.x, b.x) <= x and maxf(a.x, b.x) > x and a.y <= top + 0.001:
			lowest = maxf(lowest, a.y)
	return top - lowest if lowest != -INF else INF

# Sobre o piso da rota o vão livre >= 192 e o pulo inteiro (117.6 + 80 de corpo) passa SOB a laje com
# folga. Sobre a saliência (que já era obstáculo da rota) o vão é MENOR que 192 de propósito: é medido
# e declarado aqui, não escondido — o corpo cabe e o pulo que a sobe (do piso) passa sob a laje.
func _test_rota_nao_perde_vao_livre() -> void:
	var stage := _stage()
	var fl := _route_floor(stage)
	var ledge := _ledge(stage)
	var crack: Rect2 = _model["crack"]
	var ok := true
	var worst := INF
	var x := fl.position.x + 8.0
	while x < fl.end.x:
		# a saliência é obstáculo DO CHÃO (a rota a sobe e desce): vão sobre o piso = o que pende acima
		worst = minf(worst, _headroom(stage, x, fl.position.y, ledge_name(stage)))
		x += 32.0
	if worst < MIN_SPAN - 0.001:
		_fail("piso da rota: vão livre %.0f < %.0f" % [worst, MIN_SPAN]); ok = false
	# o pulo inteiro a partir do piso (cabeça no apogeu) passa sob a base da laje, com folga
	var head_apex := fl.position.y - JUMP_RISE - 4.0 - BODY_H
	var slab_bottom: float = crack.end.y
	if head_apex < slab_bottom + 16.0:
		_fail("o pulo inteiro do piso (cabeça a y%.0f) passa a menos de 16px da laje (base %.0f)" % [head_apex, slab_bottom]); ok = false
	# sobre a saliência: o corpo cabe e sobra o pulo mínimo medido (a regra de 192 é declarada violada)
	var on_ledge := INF
	x = ledge.position.x + 8.0
	while x < ledge.end.x:
		on_ledge = minf(on_ledge, _headroom(stage, x, ledge.position.y))
		x += 32.0
	if on_ledge < BODY_H + 64.0:
		_fail("sobre a saliência o vão é %.0f: o corpo (%.0f) mal cabe" % [on_ledge, BODY_H]); ok = false
	if ok:
		print("PASS: vão livre sobre o piso da rota = %.0f (>= %.0f), pulo inteiro passa %.0fpx sob a laje; sobre a saliência o vão é %.0f (declarado < %.0f: é o que faz a cabeça entrar na fresta)"
			% [worst, MIN_SPAN, head_apex - slab_bottom, on_ledge, MIN_SPAN])
	stage.free()

# A fresta não é necessária e não barra: nenhum sólido da câmara entra na coluna de pulo (de pé até a
# cabeça do pulo inteiro) do piso da rota, e a saliência (que já era obstáculo) só se alarga.
func _test_rota_nao_precisa_da_fresta_nem_e_barrada_por_ela() -> void:
	var stage := _stage()
	var fl := _route_floor(stage)
	var names := SecretChamber.node_names(_entry)
	var ok := true
	var col := Rect2(fl.position.x, fl.position.y - (JUMP_RISE + 4.0 + BODY_H), fl.size.x, JUMP_RISE + 4.0 + BODY_H)
	for key: String in ["roof", "left", "right", "floor_l", "floor_r"]:
		var r: Rect2 = _rect_of(stage.get_node(names[key]))
		if r.intersects(col):
			_fail("%s %s invade a coluna do pulo sobre o piso da rota %s" % [key, r, col]); ok = false
	# nada da câmara pousa fora da pegada que `geometry()` declara (nenhum sólido extra na rota)
	var foot: Rect2 = _model["footprint"]
	var mine := {}
	for key: String in ["roof", "left", "right", "floor_l", "floor_r"]:
		mine[names[key]] = true
	mine[ledge_name(stage)] = true
	for s: Dictionary in _solids(stage):
		if mine.has(s["name"]) and not foot.merge(_model["ledge"]).encloses(s["rect"]):
			_fail("%s %s fora da pegada %s" % [s["name"], s["rect"], foot]); ok = false
	if ok:
		print("PASS: nada da câmara entra na coluna de pulo do piso da rota %s (a câmara não barra a rota)" % fl)
	stage.free()

# Sob o bot nada muda: a fresta é geometria PERMANENTE. O construído é IDÊNTICO com e sem `bot_enabled`.
func _test_nada_some_sob_o_bot() -> void:
	var saved := DebugBoot.bot_enabled
	var snaps: Array = []
	for flag: bool in [false, true]:
		DebugBoot.bot_enabled = flag
		var stage := _stage()
		var snap := []
		for s: Dictionary in _solids(stage):
			snap.append("%s %s" % [s["name"], s["rect"]])
		for sg: Dictionary in _segments(stage):
			snap.append("seg %s %s→%s" % [sg["name"], sg["a"], sg["b"]])
		snap.sort()
		snaps.append(snap)
		stage.free()
	DebugBoot.bot_enabled = saved
	if snaps[0] == snaps[1] and not (snaps[0] as Array).is_empty():
		print("PASS: o construído é idêntico com e sem bot_enabled (%d peças): a fresta não some nem muda sob o bot" % (snaps[0] as Array).size())
	else:
		_fail("o construído difere sob o bot: %s" % str(snaps))

# ─── O corpo REAL ─────────────────────────────────────────────────────────────

## Mundo de teste: os sólidos e os segmentos CONSTRUÍDOS (reparentados) + o player real.
func _world() -> Dictionary:
	var stage := _stage()
	var world := Node2D.new()
	add_child(world)
	for c in stage.get_children().duplicate():
		if c is StaticBody2D:
			stage.remove_child(c)
			world.add_child(c)
	var p := (load("res://characters/ranged/nyxal/nyxal.tscn") as PackedScene).instantiate() as CharacterBody2D
	world.add_child(p)
	stage.free()
	var fl := Rect2()
	for c in world.get_children():
		if c.name == _ROUTE_FLOOR:
			fl = _rect_of(c)
	return {"world": world, "p": p, "fo": _feet_offset(p), "floor": fl}

## Distância do centro do player até os pés.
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

func _settle(n: int = 40) -> void:
	for i in n:
		await get_tree().physics_frame

func _release_all() -> void:
	Input.action_release("jump")
	Input.action_release("move_left")
	Input.action_release("move_right")

# A SUBIDA, com o policy de um jogador (não de um bot de trajetória): pula UMA vez por contato com
# o chão (sem re-apertar durante o agachar, que dava um 2º impulso), só passa a pressionar em
# direção a uma face quando a cabeça já entrou na fresta, e a cada agarrão na parede troca de
# lado e pula. Parte da saliência; `pre_walk` anda até o vão antes de pular (partida pela margem).
func _drive_climb(frac: float, first_dir: float, pre_walk: bool, ledge_dy: float = 0.0) -> Dictionary:
	var w := await _world()
	var world: Node2D = w["world"]
	var p: CharacterBody2D = w["p"]
	var fo: float = w["fo"]
	var crack: Rect2 = _model["crack"]
	var inn: Rect2 = _model["interior"]
	var ledge: Rect2 = _model["ledge"]
	if ledge_dy != 0.0:
		# MUTAÇÃO do construído: a saliência (o nó que a fase construiu) mais baixa
		for c in world.get_children():
			if c is StaticBody2D and _rect_of(c).position.is_equal_approx(ledge.position) and _rect_of(c).size.is_equal_approx(ledge.size):
				(c as Node2D).position.y += ledge_dy
		ledge.position.y += ledge_dy
	var floor_top := inn.end.y
	var under := crack.end.y
	var start_x := crack.position.x - 40.0 if pre_walk else crack.get_center().x + frac * crack.size.x
	p.global_position = Vector2(start_x, ledge.position.y - fo - 2.0)
	await _settle()
	var res := {"out": false, "kicks": 0, "why": "tempo esgotado", "min": 1e9, "jumps": 0}
	var d := first_dir
	var last_jump := -100
	var release_next := false
	var walking := pre_walk
	if walking:
		Input.action_press("move_right")
	Input.action_press("jump") if not walking else null
	for i in 420:
		await get_tree().physics_frame
		var feet := p.global_position.y + fo
		res["min"] = minf(res["min"], feet)
		if walking:
			if p.global_position.x >= crack.position.x + 40.0:
				Input.action_release("move_right")
				walking = false
				Input.action_press("jump")
			continue
		var inside := feet - BODY_H < under - 2.0
		if inside:
			if not (Input.is_action_pressed("move_right") or Input.is_action_pressed("move_left")):
				Input.action_press("move_right" if d > 0.0 else "move_left")
		elif p.get("_is_wall_sliding") != true:
			Input.action_release("move_right")
			Input.action_release("move_left")
		if release_next:
			Input.action_release("jump")
			await get_tree().physics_frame
			Input.action_press("jump")
			release_next = false
			last_jump = i
			res["jumps"] += 1
			continue
		if p.is_on_floor() and i - last_jump > 40:
			release_next = true
			continue
		if p.get("_is_wall_sliding") == true:
			res["kicks"] += 1
			d = -d
			Input.action_release("move_left")
			Input.action_release("move_right")
			Input.action_press("move_right" if d > 0.0 else "move_left")
			release_next = true
			continue
		if p.is_on_floor() and absf(feet - floor_top) < 3.0 and p.global_position.x > crack.end.x + 22.0 and p.global_position.x < inn.end.x:
			res["out"] = true
			res["why"] = "ok"
			break
	_release_all()
	res["end"] = p.global_position
	world.free()
	return res

func _test_sobe_pela_fresta_com_player_real() -> void:
	var line := ""
	var ok := true
	var starts: Array = [[-0.3, 1.0, false], [-0.3, -1.0, false], [0.0, 1.0, false], [0.0, -1.0, false],
		[0.3, 1.0, false], [0.3, -1.0, false], [0.0, 1.0, true], [0.0, -1.0, true]]
	for st: Array in starts:
		var r := await _drive_climb(st[0], st[1], st[2])
		line += " [%s%.1f/%d:%s k%d j%d]" % ["margem " if st[2] else "", st[0], int(st[1]), "sobe" if r["out"] else r["why"], r["kicks"], r["jumps"]]
		if not r["out"]:
			ok = false
	if ok:
		print("PASS: o player REAL sobe da saliência ao piso do interior por wall kick nas %d partidas:%s" % [starts.size(), line])
	else:
		_fail("o player real não sobe a fresta em alguma partida:%s" % line)

# O limite do gate (a saliência a 192 da base da laje já acusa) não é aritmética solta: com a
# saliência 64px mais baixa (vão 224, a cabeça de um pulo nem chega à fresta) o player REAL não
# sobe em partida nenhuma. É o ramo "down" do gate, confirmado pela física, sobre a fase 06.
func _test_saliencia_baixa_demais_nao_sobe() -> void:
	var out_n := 0
	var line := ""
	for st: Array in [[-0.3, 1.0], [0.0, 1.0], [0.0, -1.0], [0.3, -1.0]]:
		var r := await _drive_climb(st[0], st[1], false, 64.0)
		line += " [%.1f/%d:%s]" % [st[0], int(st[1]), "sobe" if r["out"] else "não sobe (pés mais altos %.0f)" % r["min"]]
		if r["out"]:
			out_n += 1
	if out_n == 0:
		print("PASS: com a saliência 64px mais baixa (construída, vão 224) o player real não sobe em nenhuma das 4 partidas:%s" % line)
	else:
		_fail("com a saliência 64px mais baixa %d de 4 partidas subiram — o limite do gate está frouxo:%s" % [out_n, line])

# Que a saliência é o caminho (e a fresta não é achada a pulos da rota): de pé no piso da rota,
# sob a câmara, nenhum pulo (parado, andando para cada lado) põe a cabeça na fresta nem o corpo no
# interior. CONTROLE: o pulo acontece de fato (a cabeça sobe >100px).
func _test_o_piso_da_rota_nao_alcanca_a_fresta() -> void:
	var w := await _world()
	var world: Node2D = w["world"]
	var p: CharacterBody2D = w["p"]
	var fo: float = w["fo"]
	var fl: Rect2 = w["floor"]
	var crack: Rect2 = _model["crack"]
	var inn: Rect2 = _model["interior"]
	var min_head := 1e9
	var reached_inside := false
	var variants: Array = [[crack.get_center().x, 0], [crack.get_center().x, 1], [crack.get_center().x, -1],
		[crack.position.x - 80.0, 1], [crack.end.x + 90.0, -1]]
	for v: Array in variants:
		p.global_position = Vector2(v[0], fl.position.y - fo - 2.0)
		p.velocity = Vector2.ZERO
		await _settle(20)
		Input.action_press("jump")
		if v[1] > 0:
			Input.action_press("move_right")
		elif v[1] < 0:
			Input.action_press("move_left")
		for i in 90:
			await get_tree().physics_frame
			var feet := p.global_position.y + fo
			min_head = minf(min_head, feet - BODY_H)
			if feet - BODY_H < inn.end.y and p.global_position.x > inn.position.x and p.global_position.x < inn.end.x \
					and feet < inn.end.y + 8.0:
				reached_inside = true
		_release_all()
		await _settle(30)
	world.free()
	var jumped := min_head < fl.position.y - BODY_H - 100.0
	if not jumped:
		_fail("o controle falhou: nenhum pulo disparou do piso da rota (cabeça só chegou a y%.0f); o teste não provaria nada" % min_head)
	elif not reached_inside and min_head > crack.end.y - 2.0:
		print("PASS: pulando do piso da rota sob a câmara (%d partidas, parado e andando) a cabeça chega só a y%.0f, a base da laje é y%.0f: sem a saliência não se acha a fresta" % [variants.size(), min_head, crack.end.y])
	else:
		_fail("do piso da rota a cabeça chegou a y%.0f (laje base y%.0f), interior alcançado=%s" % [min_head, crack.end.y, reached_inside])

# A ida e a volta entre a rota e a saliência com o player real: do piso anda-se até ela e pula-se
# para cima; da saliência cai-se de volta ao piso. É isto que torna a fresta "voltável".
func _test_ida_e_volta_entre_a_rota_e_a_saliencia() -> void:
	var ledge: Rect2 = _model["ledge"]
	var ok := true
	var line := ""
	for off: float in [-120.0, -60.0, -20.0]:
		var w := await _world()
		var world: Node2D = w["world"]
		var p: CharacterBody2D = w["p"]
		var fo: float = w["fo"]
		var fl: Rect2 = w["floor"]
		p.global_position = Vector2(ledge.position.x + off, fl.position.y - fo - 2.0)
		await _settle()
		Input.action_press("move_right")
		var jumped := false
		var landed := false
		for i in 200:
			await get_tree().physics_frame
			var feet := p.global_position.y + fo
			if not jumped and p.is_on_wall():
				Input.action_press("jump")
				jumped = true
			if jumped and p.is_on_floor() and absf(feet - ledge.position.y) < 3.0 and p.global_position.x > ledge.position.x and p.global_position.x < ledge.end.x:
				landed = true
				break
		_release_all()
		var back := false
		if landed:
			await _settle(20)
			Input.action_press("move_right")
			for i in 200:
				await get_tree().physics_frame
				var feet := p.global_position.y + fo
				if p.is_on_floor() and absf(feet - fl.position.y) < 3.0 and p.global_position.x > ledge.end.x:
					back = true
					break
			_release_all()
		line += " [partida %+.0f: ida=%s volta=%s]" % [off, landed, back]
		if not (landed and back):
			ok = false
		world.free()
	if ok:
		print("PASS: ida (piso → saliência) e volta (saliência → piso) com o player real:%s" % line)
	else:
		_fail("ida/volta entre o piso da rota e a saliência falhou:%s" % line)

# A VOLTA do interior: de dentro da câmara o corpo desce pela fresta e pousa na saliência (não no
# abismo nem no piso, 96px mais abaixo): parado sobre a fresta, andando do piso e da ponta.
func _test_volta_do_interior_pela_fresta() -> void:
	var crack: Rect2 = _model["crack"]
	var inn: Rect2 = _model["interior"]
	var ledge: Rect2 = _model["ledge"]
	var ok := true
	var line := ""
	for variant: String in ["sobre a fresta", "andando do piso", "da ponta do piso"]:
		var w := await _world()
		var world: Node2D = w["world"]
		var p: CharacterBody2D = w["p"]
		var fo: float = w["fo"]
		var sx := crack.get_center().x
		if variant == "andando do piso":
			sx = crack.end.x + 90.0
		elif variant == "da ponta do piso":
			sx = inn.end.x - 40.0
		p.global_position = Vector2(sx, inn.end.y - fo - 2.0)
		await _settle(10)
		if variant != "sobre a fresta":
			Input.action_press("move_left")
		var landed := false
		var lowest := 0.0
		for i in 240:
			await get_tree().physics_frame
			var feet := p.global_position.y + fo
			lowest = maxf(lowest, feet)
			if p.is_on_floor() and absf(feet - ledge.position.y) < 3.0 and p.global_position.x > ledge.position.x and p.global_position.x < ledge.end.x:
				landed = true
				break
		_release_all()
		world.free()
		line += " [%s: %s]" % [variant, "pousa na saliência" if landed else "NÃO pousou (pés mais baixos %.0f)" % lowest]
		if not landed:
			ok = false
	if ok:
		print("PASS: do interior o corpo real desce pela fresta e pousa na saliência:%s" % line)
	else:
		_fail("a volta do interior pela fresta falhou:%s" % line)

# A BORDA: o teto de colisão (`SegmentShape2D`) é pisável por cima — defeito pré-existente, fora
# deste plano — e uma fresta nele podia deixar o jogador em pé "dentro da rocha desenhada" ao lado
# dela. Aqui: corpos reais postos na borda da fresta e ao longo do piso do interior NÃO repousam
# sobre nenhum segmento de teto. O teste prova que sabe ver: com o teto original devolvido (um
# segmento sobre a fresta) o MESMO corpo repousa nele e o teste acusa.
func _drop_collides_with_ceiling_segment(xs: Array, inject: bool) -> Dictionary:
	var crack: Rect2 = _model["crack"]
	var inn: Rect2 = _model["interior"]
	var res := {"hit": "", "rest": []}
	for x: float in xs:
		var w := await _world()
		var world: Node2D = w["world"]
		var p: CharacterBody2D = w["p"]
		var fo: float = w["fo"]
		if inject:
			var body: Node = world.get_node_or_null("Z2CeilSegs")
			if body == null:
				res["hit"] = "sem corpo de teto para injetar"
				world.free()
				return res
			var cs := CollisionShape2D.new()
			var sh := SegmentShape2D.new()
			sh.a = Vector2(crack.position.x - 64.0, inn.end.y)
			sh.b = Vector2(crack.end.x + 64.0, inn.end.y)
			cs.shape = sh
			body.add_child(cs)
		p.global_position = Vector2(x, inn.end.y - fo - 120.0)
		for i in 150:
			await get_tree().physics_frame
			for k in p.get_slide_collision_count():
				var col := p.get_slide_collision(k).get_collider()
				if col is StaticBody2D:
					for cc in (col as Node).get_children():
						if cc is CollisionShape2D and (cc as CollisionShape2D).shape is SegmentShape2D:
							res["hit"] = "x%.0f repousa em %s (pés %.0f)" % [x, (col as Node).name, p.global_position.y + fo]
		(res["rest"] as Array).append("x%.0f→pés%.0f" % [x, p.global_position.y + fo])
		world.free()
	return res

func _test_borda_da_fresta_nao_e_piso() -> void:
	var crack: Rect2 = _model["crack"]
	var inn: Rect2 = _model["interior"]
	# a borda esquerda e a direita da fresta (corpo de 40px inteiro sobre ela e sobre as lajes),
	# o piso do interior ao lado dela e a ponta do interior
	var xs: Array = [crack.position.x + 21.0, crack.get_center().x, crack.end.x - 21.0, crack.end.x + 21.0,
		crack.end.x + 90.0, inn.end.x - 40.0]
	var real := await _drop_collides_with_ceiling_segment(xs, false)
	var control := await _drop_collides_with_ceiling_segment([crack.get_center().x], true)
	if real["hit"] != "":
		_fail("a borda da fresta é piso de teto: %s" % real["hit"])
	elif control["hit"] == "":
		_fail("o teste não sabe ver: com um segmento de teto sobre a fresta o corpo não repousou nele (%s)" % str(control["rest"]))
	else:
		print("PASS: corpos reais postos na borda da fresta e no piso do interior (%s) não repousam em nenhum segmento de teto; controle: com o teto original devolvido, %s" % [str(real["rest"]), control["hit"]])

# MEDIDA (informativa, não é asserção): quanto a cabeça ENTRA na fresta num pulo parado da saliência,
# e a taxa de subida do player real a 160 (construído), 192 e 224 de vão, 8 partidas cada.
func _medida_da_entrada_da_cabeca() -> void:
	var crack: Rect2 = _model["crack"]
	var w := await _world()
	var world: Node2D = w["world"]
	var p: CharacterBody2D = w["p"]
	var fo: float = w["fo"]
	var ledge: Rect2 = _model["ledge"]
	p.global_position = Vector2(crack.get_center().x, ledge.position.y - fo - 2.0)
	await _settle()
	var head := 1e9
	Input.action_press("jump")
	for i in 60:
		await get_tree().physics_frame
		head = minf(head, p.global_position.y + fo - BODY_H)
		if i == 40:
			Input.action_release("jump")
	_release_all()
	world.free()
	print("MEDIDA: pulo parado da saliência, cabeça chega a y%.0f; base da laje y%.0f; entra %.1fpx na fresta (gate pede >= %.0f)" % [head, crack.end.y, crack.end.y - head, SecretChamber.CRACK_ENTER_MIN])
	var starts: Array = [[-0.3, 1.0, false], [-0.3, -1.0, false], [0.0, 1.0, false], [0.0, -1.0, false],
		[0.3, 1.0, false], [0.3, -1.0, false], [0.0, 1.0, true], [0.0, -1.0, true]]
	for dy: float in [0.0, 32.0, 64.0]:
		var n := 0
		for st: Array in starts:
			var r := await _drive_climb(st[0], st[1], st[2], dy)
			if r["out"]:
				n += 1
		print("MEDIDA: vão %.0f sob a laje (saliência +%.0f): sobe %d/%d" % [ledge.position.y - crack.end.y + dy, dy, n, starts.size()])
