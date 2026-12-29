# tests/test_stage_05_secret.gd
# Segredo do registro 1 da fase 05 (PISO FALSO de nuvem que guarda o Coração): o que a fase
# CONSTRUIU bate com `SecretChamber.geometry()` (a escapabilidade estática é do gate
# `tests/test_secret_escape.gd`), o poço está vazio com o Coração dentro, a laje cede e
# VOLTA, fica SÓLIDA sob o bot (a convenção INVERSA da parede frágil, que some), a rota
# não depende dela nem perde vão livre, e o corpo REAL sai do poço — caindo nele ou
# preso nele com a laje recomposta — por wall kick, medido com o player real.
#
# Nada de fase é redigitado: a entrada vem de `SECRETS`; o Coração, o piso da rota e o
# teto são lidos do que a fase CONSTRUIU; os retângulos esperados, de `SecretChamber.geometry()`.
extends Node

const _STAGE_05 := preload("res://stages/stage_05/stage_05_scene.gd")
const _CRUMBLE_PATH := "res://stages/crumbling_ledge.gd"
const JUMP_RISE := 117.6    # pulo simples, pés (medido)
const JUMP_REACH := 196.0   # alcance horizontal do pulo (medido)
const BODY_H := 80.0
const MIN_SPAN := 192.0     # vão livre mínimo sobre a rota
# percurso com o player real: partidas ao longo do poço (frações da largura, a partir do centro)
# (±0.3 mantém o corpo de 40px inteiro sobre a laje de 128: nenhuma partida se apoia no piso ao lado)
const _STARTS := [-0.3, 0.0, 0.3]

var _fails := 0
var _entry: Dictionary
var _model: Dictionary

func _ready() -> void:
	_entry = _STAGE_05.SECRETS[0]
	_model = SecretChamber.geometry(_entry)
	_test_laje_e_crumbling_ledge_rente_a_rota()
	_test_construido_bate_com_geometry()
	_test_cobertura_com_fresta_e_revela_ao_entrar()
	_test_laje_tem_a_pista_visual()
	_test_poco_vazio()
	_test_coracao_dentro_do_poco_e_unico()
	_test_coracao_no_grupo_collectible()
	_test_cena_nao_traz_o_coracao_antigo()
	_test_segredo_longe_da_coluna_da_armadura()
	_test_poco_nao_se_sobe_com_um_pulo()
	_test_rota_nao_precisa_da_laje_nem_perde_vao_livre()
	await _test_laje_cede_e_volta()
	await _test_piso_falso_fica_solido_sob_o_bot()
	await _test_player_real_cruza_o_trecho()
	await _test_poco_sai_por_wall_kick_com_player_real()
	await _test_laje_recompoe_com_o_corpo_dentro()
	if _fails > 0:
		get_tree().quit(1)
		return
	print("ALL TESTS PASSED")
	get_tree().quit(0)

func _fail(msg: String) -> void:
	_fails += 1
	print("FAIL: %s" % msg)

# ─── Montagem ─────────────────────────────────────────────────────────────────

# A fase como script puro (sem a árvore): `_ready` não roda, mas as peças são as DE
# VERDADE — a Z1 inteira (piso da rota com a laje e a alcova do portão),
# o segredo e os TETOS.
func _stage() -> Node2D:
	var stage: Node2D = _STAGE_05.new()
	stage.call("_build_zone1")
	stage.call("_build_secrets")
	stage.call("_build_zone_ceilings05")
	return stage

# Retângulo de uma peça com CollisionShape2D retangular (corpo ou área).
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

func _slab(stage: Node) -> StaticBody2D:
	return stage.get_node_or_null(String(_entry["piece"])) as StaticBody2D

func _heart(stage: Node) -> Collectible:
	return stage.get_node_or_null("Heart") as Collectible

# ─── Testes de montagem ───────────────────────────────────────────────────────

# A laje é uma CrumblingLedge (o script genérico do projeto) exatamente no vão do
# modelo, rente ao topo do piso de cada lado.
func _test_laje_e_crumbling_ledge_rente_a_rota() -> void:
	var stage := _stage()
	var slab := _slab(stage)
	if slab == null:
		_fail("a peça '%s' não foi construída" % _entry["piece"])
		stage.free()
		return
	var ok := true
	var script := slab.get_script() as Script
	if script == null or script.resource_path != _CRUMBLE_PATH:
		_fail("a laje não usa %s (usa %s)" % [_CRUMBLE_PATH, str(script.resource_path if script else null)]); ok = false
	var want: Rect2 = _model["wall_rect"]
	var got := _rect_of(slab)
	if not got.position.is_equal_approx(want.position) or not got.size.is_equal_approx(want.size):
		_fail("laje em %s, o modelo do gate diz %s" % [got, want]); ok = false
	if slab.collision_layer != 1:
		_fail("a laje está na layer %d: não sustenta o player (layer 1)" % slab.collision_layer); ok = false
	# rente ao piso de cada lado: o piso da rota (construído pela fase) termina/começa nela
	var left := false
	var right := false
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if s["node"] == slab or not is_equal_approx(r.position.y, got.position.y):
			continue
		left = left or is_equal_approx(r.end.x, got.position.x)
		right = right or is_equal_approx(r.position.x, got.end.x)
	if not (left and right):
		_fail("a laje (topo %.0f) não é rente ao piso da rota dos dois lados (esq=%s dir=%s)" % [got.position.y, left, right]); ok = false
	if ok:
		print("PASS: a laje é uma CrumblingLedge em %s, rente ao piso da rota dos dois lados" % got)
	stage.free()

# left, right e floor construídos têm EXATAMENTE os retângulos de `geometry()`.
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
		print("PASS: faces e piso do poço construídos batem com SecretChamber.geometry()")
	stage.free()

# A cobertura existe, deixa UMA fresta (a pista) logo abaixo da laje e esconde o
# Coração; e SOME quando o jogador entra (senão o jogador ficaria sob a rocha).
func _test_cobertura_com_fresta_e_revela_ao_entrar() -> void:
	var stage := _stage()
	var names := SecretChamber.node_names(_entry)
	var cover := stage.get_node_or_null(names["cover"])
	if cover == null:
		_fail("segredo sem cobertura (o poço e o Coração ficariam à vista)")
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
	var heart := _heart(stage)
	if heart == null:
		_fail("a fase não construiu o Coração")
		stage.free()
		return
	if gap.grow(12.0).has_point(heart.position):
		_fail("o Coração %s aparece pela fresta %s" % [heart.position, gap]); ok = false
	var covered := false
	for r: Rect2 in rects:
		covered = covered or r.has_point(heart.position)
	if not covered:
		_fail("o Coração %s não está sob a cobertura" % heart.position); ok = false
	# a fresta é visível do piso: encosta na face de baixo da laje
	var sr: Rect2 = _model["wall_rect"]
	if not (is_equal_approx(gap.position.y, sr.end.y) and is_equal_approx(gap.position.x, sr.position.x)):
		_fail("a fresta %s não encosta na laje %s" % [gap, sr]); ok = false
	# revela ao entrar: o player entra → a cobertura sai; um corpo qualquer não a tira
	var reveal := stage.get_node_or_null(names["reveal"]) as Area2D
	if reveal == null:
		_fail("sem %s" % names["reveal"])
	else:
		var stub := Node2D.new()
		reveal.body_entered.emit(stub)
		if cover.is_queued_for_deletion():
			_fail("um corpo que não é o player tirou a cobertura"); ok = false
		stub.free()
		var who := CharacterBase.new()
		reveal.body_entered.emit(who)
		if not cover.is_queued_for_deletion():
			_fail("o player entrou no poço e a cobertura ficou (ele ficaria sob a rocha)"); ok = false
		who.free()
	if ok:
		print("PASS: cobertura = poço menos a fresta %s (sob a laje); o Coração fica coberto; entrar no poço a remove" % gap)
	stage.free()

# A pista é vinculante: a laje NÃO é do mesmo tile do piso em volta. Lido dos NÓS
# construídos (o piso da rota ao lado e a laje), não da tabela.
func _test_laje_tem_a_pista_visual() -> void:
	var stage := _stage()
	var slab := _slab(stage)
	var sr: Rect2 = _model["wall_rect"]
	var neighbour: StaticBody2D = null
	for s: Dictionary in _solids(stage):
		if s["node"] != slab and is_equal_approx((s["rect"] as Rect2).end.x, sr.position.x) \
				and is_equal_approx((s["rect"] as Rect2).position.y, sr.position.y):
			neighbour = s["node"]
	if slab == null or neighbour == null:
		_fail("faltam nós para comparar (laje=%s vizinho=%s)" % [str(slab), str(neighbour)])
		stage.free()
		return
	var slab_tex := String(slab.get_meta("lava_override", ""))
	var floor_tex := String(neighbour.get_meta("lava_override", ""))
	if slab_tex == "" or floor_tex == "":
		_fail("falta tile desenhado (laje '%s', piso '%s'): o desenho cairia no tileset da zona" % [slab_tex, floor_tex])
	elif slab_tex == floor_tex:
		_fail("a laje usa o mesmo tile do piso em volta (%s) — sem pista" % slab_tex)
	else:
		print("PASS: a laje é de outro tile que o piso em volta (%s vs %s)" % [slab_tex.get_file(), floor_tex.get_file()])
	stage.free()

func _test_poco_vazio() -> void:
	var stage := _stage()
	var inn: Rect2 = _model["interior"]
	var slab := _slab(stage)
	var ok := true
	for s: Dictionary in _solids(stage):
		if s["node"] == slab:
			continue   # a laje está do lado de FORA (acima do interior)
		if (s["rect"] as Rect2).intersects(inn):
			_fail("sólido %s %s invade o poço %s" % [s["name"], s["rect"], inn]); ok = false
	var names := SecretChamber.node_names(_entry)
	for c in stage.get_children():
		if c is Area2D and c.name != "Heart" and c.name != names["reveal"] and _rect_of(c).intersects(inn):
			_fail("área %s dentro do poço (hazard/trigger)" % c.name); ok = false
	for kind: String in _STAGE_05.Z1_ENEMIES:
		for pos: Vector2 in _STAGE_05.Z1_ENEMIES[kind]:
			if inn.grow(40.0).has_point(pos):
				_fail("inimigo em %s nasce no poço" % pos); ok = false
	if ok:
		print("PASS: poço vazio (sem sólido, área nem inimigo dentro de %s)" % inn)
	stage.free()

func _test_coracao_dentro_do_poco_e_unico() -> void:
	var stage := _stage()
	var heart := _heart(stage)
	if heart == null:
		_fail("a fase não construiu o nó 'Heart'")
		stage.free()
		return
	var inn: Rect2 = _model["interior"]
	if inn.grow(-12.0).has_point(heart.position):
		print("PASS: Coração em %s está dentro do poço %s" % [heart.position, inn])
	else:
		_fail("Coração em %s fora do poço %s" % [heart.position, inn])
	var hearts := 0
	for c in stage.get_children():
		if c is Collectible and (c as Collectible).collectible_type == Collectible.Type.HEART:
			hearts += 1
	if hearts != 1:
		_fail("a fase tem %d Corações construídos, esperado 1" % hearts)
	stage.free()

# A seta-radar do Capacete procura o grupo "collectible": é a rede de segurança.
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
	if node.is_in_group("collectible") and node.stage_id == 5:
		print("PASS: Heart (stage_id %d) entra no grupo 'collectible' — a seta-radar o enxerga" % node.stage_id)
	else:
		_fail("Heart stage_id %d, no grupo collectible = %s" % [node.stage_id, node.is_in_group("collectible")])
	node.free()
	GameManager.collected_hearts = saved
	stage.free()

# O Coração antigo (Z3, sobre a Z3_ExtraLedge) morava no SCRIPT da fase: ele NÃO pode ter
# ficado lá, senão há dois e o do segredo não é o único. Conta o que a Z3 constrói e o que a
# .tscn traz, além do poço.
func _test_cena_nao_traz_o_coracao_antigo() -> void:
	var inst := (load("res://stages/stage_05/stage_05.tscn") as PackedScene).instantiate()
	var n := 0
	for c in inst.get_children():
		if c is Collectible and (c as Collectible).collectible_type == Collectible.Type.HEART:
			n += 1
	inst.free()
	var z3: Node2D = _STAGE_05.new()
	z3.call("_build_zone3")
	for c in z3.get_children():
		if c is Collectible and (c as Collectible).collectible_type == Collectible.Type.HEART:
			n += 1
	z3.free()
	if n == 0:
		print("PASS: nem a .tscn nem a Z3 constroem mais o Coração (ele é construído no poço)")
	else:
		_fail("a .tscn/Z3 ainda trazem %d Coração(ões) à vista" % n)

# A volta NÃO é um pulo: da laje ao piso do poço são >= 256px, o pulo sobe 117.6. É por
# isso que a saída do gate é por wall kick (provada com o player real abaixo).
func _test_poco_nao_se_sobe_com_um_pulo() -> void:
	var inn: Rect2 = _model["interior"]
	var lift: float = inn.end.y - float(_model["out_top"])
	if lift > JUMP_RISE:
		print("PASS: a subida do poço é %.0fpx (> pulo %.1f): só sai por wall kick, não por pulo" % [lift, JUMP_RISE])
	else:
		_fail("a subida do poço é %.0fpx <= pulo: então a saída por 'pulo' valeria e o teste de wall kick está errado" % lift)

# A rota (o piso da Z1, de x0 ao poço da alcova) não precisa da laje: sem ela sobra UM vão
# e ele é do tamanho da laje, saltável (< alcance de um pulo); e o segredo não rouba vão
# livre da rota — nada dele sobe acima do topo da rota, e o teto fica a >= 192px dela.
func _test_rota_nao_precisa_da_laje_nem_perde_vao_livre() -> void:
	var stage := _stage()
	var slab := _slab(stage)
	var names := SecretChamber.node_names(_entry)
	var top: float = _model["out_top"]
	var route_end: float = _STAGE_05._ALCOVE_WELL_X
	var ok := true
	# cobertura do piso por sólidos de topo = topo da rota, SEM a laje
	var spans: Array = []
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if s["node"] != slab and is_equal_approx(r.position.y, top) and r.end.x > 0.0 and r.position.x < route_end:
			spans.append([r.position.x, r.end.x])
	spans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var gaps: Array = []
	var reach := 0.0
	for sp: Array in spans:
		if sp[0] > reach + 0.001:
			gaps.append(sp[0] - reach)
		reach = maxf(reach, sp[1])
	if reach < route_end - 0.001:
		_fail("o piso da rota não chega a x%.0f sem a laje (termina em %.0f)" % [route_end, reach]); ok = false
	if gaps.size() != 1 or absf(gaps[0] - (_model["wall_rect"] as Rect2).size.x) > 0.001 or gaps[0] > JUMP_REACH:
		_fail("sem a laje o piso devia ter exatamente 1 vão do tamanho dela e saltável (<= %.0f): %s" % [JUMP_REACH, str(gaps)]); ok = false
	# nada do segredo acima do topo da rota (no corpo de quem anda)
	var secret_names := [names["left"], names["right"], names["floor"], _entry["piece"]]
	var seen := {}
	for s: Dictionary in _solids(stage):
		if s["name"] in secret_names:
			seen[s["name"]] = true
			if (s["rect"] as Rect2).position.y < top - 0.001:
				_fail("%s %s sobe acima do topo da rota (%.0f)" % [s["name"], s["rect"], top]); ok = false
	for nm: String in secret_names:
		if not seen.has(nm):
			_fail("peça '%s' não foi construída — ficou fora da checagem" % nm); ok = false
	# vão livre: o teto (SegmentShape2D da fase) sobre todo o trecho do segredo
	var inn: Rect2 = _model["interior"]
	var ceil_y := INF
	for c in stage.get_children():
		if c is StaticBody2D:
			for cc in c.get_children():
				if cc is CollisionShape2D and (cc as CollisionShape2D).shape is SegmentShape2D:
					var seg := (cc as CollisionShape2D).shape as SegmentShape2D
					var a: Vector2 = (c as Node2D).position + seg.a
					var b: Vector2 = (c as Node2D).position + seg.b
					if minf(a.x, b.x) < inn.end.x and maxf(a.x, b.x) > inn.position.x:
						ceil_y = minf(ceil_y, a.y)   # a.y == b.y SEMPRE: `_build_zone_ceilings05` monta a e b do mesmo `s[2]`; não há ponta mais baixa a escolher
	if ceil_y == INF:
		_fail("nenhum teto construído sobre o segredo: o vão livre não foi medido"); ok = false
	elif top - ceil_y < MIN_SPAN - 0.001:
		_fail("vão livre sobre a rota %.0f < %.0f" % [top - ceil_y, MIN_SPAN]); ok = false
	if ok:
		print("PASS: sem a laje a rota tem 1 vão de %.0fpx (saltável); nada do segredo sobe da rota; vão livre %.0f >= %.0f"
			% [gaps[0], top - ceil_y, MIN_SPAN])
	stage.free()

# O segredo não toca a coluna da armadura de Braços (Plano 18, medida três vezes no motor; o
# atalho do super pulo fecha por 41px). Lê do que a fase CONSTRUIU: a alcova (`Z2_ArmorLedge` a
# `Z2_ArmorFoot`, com a janela entre elas) e a `Z2_WallL_Upper` — nenhuma peça do segredo
# (poço, laje, cobertura, Coração) pode cruzar o x deles.
func _test_segredo_longe_da_coluna_da_armadura() -> void:
	var z2: Node2D = _STAGE_05.new()
	z2.set("_player", null)
	z2.call("_build_zone2")
	var lo := INF
	var hi := -INF
	for nm: String in ["Z2_ArmorLedge", "Z2_ArmorFoot", "Z2_WallL", "Z2_WallL_Upper"]:
		var n := z2.get_node_or_null(nm)
		if n == null:
			_fail("a fase não construiu '%s': a coluna da armadura não foi medida" % nm)
			z2.free()
			return
		var r := _rect_of(n)
		lo = minf(lo, r.position.x)
		hi = maxf(hi, r.end.x)
	var stage := _stage()
	var names := SecretChamber.node_names(_entry)
	var ok := true
	var mine: Array = []
	for key: String in ["left", "right", "floor", "wall"]:
		mine.append(stage.get_node(String(names[key])))
	for n in mine:
		var r := _rect_of(n)
		if r.position.x < hi and r.end.x > lo:
			_fail("%s %s cruza a coluna da armadura x[%.0f-%.0f]" % [n.name, r, lo, hi]); ok = false
	var inn: Rect2 = _model["interior"]
	var heart := _heart(stage)
	if heart != null and heart.position.x > lo - 64.0:
		_fail("o Coração %s fica a menos de 64px da coluna da armadura" % heart.position); ok = false
	if inn.end.x > lo - 64.0:
		_fail("o poço %s fica a menos de 64px da coluna da armadura (x%.0f)" % [inn, lo]); ok = false
	if ok:
		print("PASS: o segredo (poço x[%.0f-%.0f]) fica a %.0fpx da coluna da armadura x[%.0f-%.0f], sem tocá-la" % [inn.position.x, inn.end.x, lo - inn.end.x, lo, hi])
	stage.free()
	z2.free()

# ─── Comportamento da laje (com a árvore e a física de verdade) ───────────────

func _in_tree(stage: Node) -> Dictionary:
	var world := Node2D.new()
	add_child(world)
	for c in stage.get_children().duplicate():
		if c is StaticBody2D:
			stage.remove_child(c)
			world.add_child(c)
	return {"world": world, "slab": world.get_node(String(_entry["piece"]))}

func _slab_solid(slab: Variant) -> bool:
	if not is_instance_valid(slab):
		return false   # removida (é o que a parede frágil faz sob o bot)
	for c in (slab as Node).get_children():
		if c is CollisionShape2D:
			return not (c as CollisionShape2D).disabled
	return false

# Cede ~0.5s depois do toque e VOLTA 1.2s depois de ceder: é o que impede o piso falso
# de ser um poço sem volta. Física real: 45 quadros (0.75s) → cedeu; 120 (2.0s) → voltou.
func _test_laje_cede_e_volta() -> void:
	var stage := _stage()
	var t := _in_tree(stage)
	var slab: Node = t["slab"]
	await get_tree().physics_frame
	var before := _slab_solid(slab)
	slab.call("touched")
	for i in 45:
		await get_tree().physics_frame
	var gone := not _slab_solid(slab)
	for i in 75:
		await get_tree().physics_frame
	var back := _slab_solid(slab)
	if before and gone and back:
		print("PASS: a laje é sólida, cede ~0.5s depois do toque (45 quadros) e volta (2.0s)")
	else:
		_fail("ciclo da laje: sólida=%s cedeu em 0.75s=%s voltou em 2.0s=%s" % [before, gone, back])
	t["world"].free()
	stage.free()

# A convenção INVERSA da parede frágil: sob `DebugBoot.bot_enabled` a `BrittleWall`
# SOME (o bot não ataca); o piso falso fica SÓLIDO e NÃO some (o bot caminha por cima
# dele). Copiar a convenção da parede aqui seria o defeito: este teste o acusa.
func _test_piso_falso_fica_solido_sob_o_bot() -> void:
	var saved := DebugBoot.bot_enabled
	DebugBoot.bot_enabled = true
	var stage := _stage()
	var t := _in_tree(stage)
	var slab: Variant = t["slab"]
	if is_instance_valid(slab):
		slab.call("touched")   # o bot pisa nela
	for i in 120:           # 2.0s: bem mais que 0.5s + 1.2s
		await get_tree().physics_frame
	var solid := _slab_solid(slab)
	var removed: bool = not is_instance_valid(slab) or (slab as Node).is_queued_for_deletion()
	var drawn: bool = not removed and not (slab as Node).has_meta("skip_base_draw")
	DebugBoot.bot_enabled = saved
	if solid and not removed and drawn:
		print("PASS: sob o bot a laje fica sólida, presente e desenhada após o toque (convenção inversa da parede)")
	else:
		_fail("sob o bot: sólida=%s removida=%s desenhada=%s — o piso falso devia ficar SÓLIDO" % [solid, removed, drawn])
	t["world"].free()
	stage.free()
	# contraprova: sem bot, a mesma laje cede (senão o teste acima passaria à toa)
	var stage2 := _stage()
	var t2 := _in_tree(stage2)
	var slab2: Node = t2["slab"]
	slab2.call("touched")
	for i in 45:
		await get_tree().physics_frame
	var gone := not _slab_solid(slab2)
	t2["world"].free()
	stage2.free()
	if gone:
		print("PASS: contraprova — fora do bot a mesma laje cede")
	else:
		_fail("fora do bot a laje NÃO cedeu: o teste sob o bot não provaria nada")

# O bot NÃO é bloqueado pelo segredo: sob `bot_enabled` a laje fica sólida, e o player REAL
# (física e input de verdade) cruza o trecho andando e não cai. Sem o
# bot, o mesmo percurso é a descoberta: o player pisa na laje e ela cede sob ele. Os dois lados
# são medidos aqui (um só deles passaria à toa).
func _test_player_real_cruza_o_trecho() -> void:
	var saved := DebugBoot.bot_enabled
	DebugBoot.bot_enabled = true
	var bot := await _drive_walk()
	DebugBoot.bot_enabled = false
	var free := await _drive_walk()
	DebugBoot.bot_enabled = saved
	if bot["crossed"] and not bot["fell"]:
		print("PASS: sob o bot o player real cruza o trecho andando, sem cair (%dq, pés %.0f..%.0f)" % [bot["frames"], bot["feet_min"], bot["feet_max"]])
	else:
		_fail("sob o bot o player não cruzou o piso falso: cruzou=%s caiu=%s (pés %.0f..%.0f)" % [bot["crossed"], bot["fell"], bot["feet_min"], bot["feet_max"]])
	print("INFO: sem o bot o player real andando a toda no trecho: cruzou=%s caiu=%s (%dq, pés %.0f..%.0f)" % [free["crossed"], free["fell"], free["frames"], free["feet_min"], free["feet_max"]])

func _drive_walk() -> Dictionary:
	var stage := _stage()
	var world: Node2D = _in_tree(stage)["world"]
	var p := (load("res://characters/ranged/nyxal/nyxal.tscn") as PackedScene).instantiate() as CharacterBody2D
	world.add_child(p)
	var fo := _feet_offset(p)
	var inn: Rect2 = _model["interior"]
	var out_top: float = _model["out_top"]
	p.global_position = Vector2(inn.position.x - 240.0, out_top - fo - 2.0)
	for i in 30:
		await get_tree().physics_frame
	var res := {"crossed": false, "fell": false, "frames": 0, "feet_min": INF, "feet_max": -INF}
	Input.action_press("move_right")
	for i in 400:
		await get_tree().physics_frame
		var feet := p.global_position.y + fo
		res["frames"] = i
		res["feet_min"] = minf(res["feet_min"], feet)
		res["feet_max"] = maxf(res["feet_max"], feet)
		if feet > out_top + 40.0:
			res["fell"] = true
			break
		if p.global_position.x > inn.end.x + 60.0:
			res["crossed"] = true
			break
	Input.action_release("move_right")
	world.free()
	stage.free()
	return res

# ─── A saída, com o player real ───────────────────────────────────────────────

# O corpo REAL sai do poço por wall kick (física e input de verdade), de várias
# partidas e nos DOIS estados: CAINDO pela laje (cede e o jogador cai) e PRESO no poço
# com a laje já recomposta (ele a reabre tocando-a por baixo). Sai = em pé no topo da
# rota, fora do vão da laje. É a prova que o gate estático não dá.
func _test_poco_sai_por_wall_kick_com_player_real() -> void:
	var line := ""
	var ok := true
	for mode: String in ["fall", "closed"]:
		for frac: float in _STARTS:
			var r := await _drive_climb(mode, frac)
			line += " [%s %+.1f: %s]" % [mode, frac, ("ok %dq %dk" % [r["frames"], r["kicks"]]) if r["out"] else "FALHOU (%s)" % r["why"]]
			if not r["out"]:
				ok = false
				ok = false
	if ok:
		print("PASS: o player real sai do poço por wall kick, caindo e preso com a laje fechada, de %d partidas:%s" % [_STARTS.size() * 2, line])
	else:
		_fail("o player real não sai do poço em todas as partidas:%s" % line)

## Uma partida. `mode` "fall": o player parte sobre a laje e cai quando ela cede.
## "closed": parte no piso do poço com a laje SÓLIDA. Policy de wall kick: segura o
## pulo rumo a uma face, ao agarrar (`_is_wall_sliding`) solta e reaperta o pulo (o kick)
## e inverte o lado, e no chão renova o aperto. Devolve {out, frames, kicks, why}.
func _drive_climb(mode: String, frac: float) -> Dictionary:
	var stage := _stage()
	var world: Node2D = _in_tree(stage)["world"]
	var p := (load("res://characters/ranged/nyxal/nyxal.tscn") as PackedScene).instantiate() as CharacterBody2D
	world.add_child(p)
	var fo := _feet_offset(p)
	var inn: Rect2 = _model["interior"]
	var out_top: float = _model["out_top"]
	var cx := inn.get_center().x + frac * inn.size.x
	p.global_position = Vector2(cx, (out_top if mode == "fall" else inn.end.y) - fo - 2.0)
	var res := {"out": false, "frames": 0, "kicks": 0, "why": "tempo esgotado"}
	for i in 40:   # assenta
		await get_tree().physics_frame
	if mode == "fall":
		# o player só PISA: a laje cede sozinha (0.5s depois do pouso) e ele cai nela
		var fell := false
		for i in 200:
			await get_tree().physics_frame
			if p.global_position.y + fo > inn.position.y + 40.0:
				fell = true
				break
		if not fell:
			res["why"] = "a laje não cedeu sob o player (pés %.0f)" % (p.global_position.y + fo)
			world.free()
			stage.free()
			return res
	var d := 1.0
	var release_next := false
	var last_jump := 0   # quadro do último aperto de pulo (o inicial vale: 1 por contato)
	Input.action_press("jump")
	Input.action_press("move_right")
	for i in 420:
		await get_tree().physics_frame
		res["frames"] = i
		var feet := p.global_position.y + fo
		if release_next:
			Input.action_release("jump")
			await get_tree().physics_frame
			Input.action_press("jump")
			release_next = false
			last_jump = i
			continue
		# UM pulo por contato com o chão: `is_on_floor()` segue true por um quadro depois do
		# impulso, e re-apertar a cada 6 quadros empilhava um 2º impulso. Medido com o player
		# real do chão plano: re-aperto = pico de 181.4px; um por contato = 121.6px (o pulo
		# medido do projeto é 117.6). Não "otimize" o re-aperto de volta: a prova passaria
		# com um player que pula 50% mais alto que o real.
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
		if p.is_on_floor() and absf(feet - out_top) < 3.0 \
				and (p.global_position.x < inn.position.x - 22.0 or p.global_position.x > inn.end.x + 22.0):
			res["out"] = true
			res["why"] = "ok"
			break
	Input.action_release("jump")
	Input.action_release("move_right")
	Input.action_release("move_left")
	if not res["out"]:
		res["why"] = "em %s, pés %.0f, %d kicks" % [str(p.global_position), p.global_position.y + fo, res["kicks"]]
	world.free()
	stage.free()
	return res

# A laje volta (`CrumblingLedge` re-habilita a colisão sem checar sobreposição) COM o corpo
# dentro de y800..864. Segura-se o player no vão (posição fixa, sem velocidade) até a
# laje recompor, solta-se, e observa-se o que acontece: ejetado para fora do sólido e,
# depois, sai do poço com a policy de kick? Três alturas: corpo todo na laje, meio, e
# só a cabeça nela.
func _test_laje_recompoe_com_o_corpo_dentro() -> void:
	var line := ""
	var ok := true
	var sr: Rect2 = _model["wall_rect"]
	for feet: float in [sr.end.y, sr.end.y - 24.0, sr.end.y + 40.0]:
		var r := await _drive_inside(feet)
		line += " [pés %.0f: %s]" % [feet, r["why"]]
		if not r["ok"]:
			ok = false
	if ok:
		print("PASS: laje recompondo com o corpo dentro ejeta sem prender e o player sai do poço:%s" % line)
	else:
		_fail("laje recomposta sobre o corpo prende/empurra mal:%s" % line)

func _drive_inside(feet_y: float) -> Dictionary:
	var stage := _stage()
	var t := _in_tree(stage)
	var world: Node2D = t["world"]
	var slab: Node = t["slab"]
	var p := (load("res://characters/ranged/nyxal/nyxal.tscn") as PackedScene).instantiate() as CharacterBody2D
	world.add_child(p)
	var fo := _feet_offset(p)
	var inn: Rect2 = _model["interior"]
	var out_top: float = _model["out_top"]
	var pos := Vector2(inn.get_center().x, feet_y - fo)
	p.global_position = Vector2(pos.x, out_top - fo - 2.0)
	for i in 30:
		await get_tree().physics_frame
	slab.call("touched")
	# espera ceder, então segura o corpo dentro do vão da laje até ela recompor
	var gone := false
	for i in 120:
		await get_tree().physics_frame
		if not _slab_solid(slab):
			gone = true
			break
	var res := {"ok": false, "why": "a laje não cedeu"}
	if not gone:
		world.free()
		stage.free()
		return res
	var held := 0
	var back := false
	for i in 200:
		p.global_position = pos
		p.velocity = Vector2.ZERO
		await get_tree().physics_frame
		held += 1
		if _slab_solid(slab):
			back = true
			break
	if not back:
		res["why"] = "a laje não recompôs em %d quadros" % held
		world.free()
		stage.free()
		return res
	# solta e observa
	for i in 3:
		await get_tree().physics_frame
	var settle := p.global_position
	for i in 60:
		await get_tree().physics_frame
	var after := p.global_position
	var inside_solid := false
	var body_rect := Rect2(after.x - 20.0, after.y + fo - BODY_H, 40.0, BODY_H)
	for s: Dictionary in _solids_of(world):
		if (s["rect"] as Rect2).grow(-1.0).intersects(body_rect) and s["node"] != slab:
			inside_solid = true
	if _slab_solid(slab) and (slab as StaticBody2D) != null and _rect_of(slab).grow(-1.0).intersects(body_rect):
		inside_solid = true
	# sai do poço (policy de kick) a partir de onde ficou
	var d := 1.0
	var release_next := false
	var last_jump := 0   # quadro do último aperto de pulo (o inicial vale: 1 por contato)
	var kicks := 0
	var out := false
	Input.action_press("jump")
	Input.action_press("move_right")
	for i in 420:
		await get_tree().physics_frame
		var feet := p.global_position.y + fo
		if release_next:
			Input.action_release("jump")
			await get_tree().physics_frame
			Input.action_press("jump")
			release_next = false
			last_jump = i
			continue
		# UM pulo por contato com o chão: `is_on_floor()` segue true por um quadro depois do
		# impulso, e re-apertar a cada 6 quadros empilhava um 2º impulso. Medido com o player
		# real do chão plano: re-aperto = pico de 181.4px; um por contato = 121.6px (o pulo
		# medido do projeto é 117.6). Não "otimize" o re-aperto de volta: a prova passaria
		# com um player que pula 50% mais alto que o real.
		if p.is_on_floor() and i - last_jump > 40:
			release_next = true
			continue
		if p.get("_is_wall_sliding") == true:
			kicks += 1
			d = -d
			Input.action_release("move_left")
			Input.action_release("move_right")
			Input.action_press("move_right" if d > 0.0 else "move_left")
			release_next = true
			continue
		if p.is_on_floor() and absf(feet - out_top) < 3.0 \
				and (p.global_position.x < inn.position.x - 22.0 or p.global_position.x > inn.end.x + 22.0):
			out = true
			break
	Input.action_release("jump")
	Input.action_release("move_right")
	Input.action_release("move_left")
	res["ok"] = out and not inside_solid
	res["why"] = "preso %dq, ao soltar %s, 1s depois %s (dentro de sólido=%s), sai=%s (%d kicks)" % [held, str(settle), str(after), inside_solid, out, kicks]
	world.free()
	stage.free()
	return res

func _solids_of(root: Node) -> Array:
	var out: Array = []
	for c in root.get_children():
		if c is StaticBody2D and _rect_of(c).size != Vector2.ZERO:
			out.append({"name": c.name, "rect": _rect_of(c), "node": c})
	return out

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
