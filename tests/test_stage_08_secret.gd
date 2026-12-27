# tests/test_stage_08_secret.gd
# Segredo do registro 1 da fase 08 (ALCOVA COBERTA NO CUME da subida, guarda o Coração): o que a fase
# CONSTRUIU bate com `SecretChamber.geometry()` (a escapabilidade estática é do gate
# `tests/test_secret_escape.gd`), a boca é um vão permanente, o interior está coberto exceto a fresta de
# 64x64, a calha da rota não perde vão livre nem muda, nada some sob o bot, e o corpo REAL — em pé no
# topo da parede da boca do shaft — atravessa a calha A SALTO, entra, alcança o Coração, e volta à rota.
#
# Nada de fase é redigitado: a entrada vem de `SECRETS`; a calha, o shaft e o piso da rota, do que
# `_build_zone3` constrói; os retângulos esperados, de `SecretChamber.geometry()`.
extends Node

const _STAGE_08 := preload("res://stages/stage_08/stage_08_scene.gd")
const _TSCN := "res://stages/stage_08/stage_08.tscn"
const JUMP_RISE := 117.6    # pulo simples, pés (medido)
const BODY_H := 80.0
const MIN_SPAN := 192.0     # vão livre mínimo da rota (a calha)
const CHUTE_L := 8192.0     # face direita da parede obrigatória (= face esquerda da calha)
const CHUTE_R := 8384.0     # face esquerda da Z3_ShaftChuteR (= SHAFT_CHUTE_X)

var _fails := 0
var _entry: Dictionary
var _model: Dictionary

func _ready() -> void:
	_entry = _STAGE_08.SECRETS[0]
	_model = SecretChamber.geometry(_entry)
	await _test_a_cena_real_constroi_o_segredo()
	_test_construido_bate_com_geometry()
	_test_a_soleira_e_o_topo_da_parede_sao_uma_linha_de_pes()
	_test_cobertura_conceals_o_interior_exceto_a_fresta_e_revela_ao_entrar()
	_test_boca_visivel_e_a_fresta_mostra_o_piso()
	_test_piso_tem_a_pista_visual()
	_test_coracao_dentro_do_interior_e_unico()
	_test_coracao_no_grupo_collectible()
	await _test_a_cena_real_conserva_os_outros_premios_e_so_um_coracao()
	_test_a_calha_da_rota_nao_perde_vao_livre()
	_test_o_segredo_nao_e_achado_do_piso()
	_test_nada_some_sob_o_bot()
	await _test_o_caminho_do_bot_desce_a_calha_sem_tocar_o_segredo()
	await _test_sem_pular_a_beira_cai_na_calha()
	await _test_o_salto_atravessa_a_calha_entra_e_alcanca_o_coracao()
	await _test_salto_cedo_demais_cai_na_calha_e_volta_a_rota()
	await _test_volta_do_interior_a_rota()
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
# terreno da Z3 (piso, shaft, calha, soleira) e o segredo.
func _stage() -> Node2D:
	var stage: Node2D = _STAGE_08.new()
	stage.call("_build_zone3")
	stage.call("_build_zone_ceilings08")   # o teto de colisão (segmentos): o gate e o teste de interior vazio o enxergam
	stage.call("_build_secrets")
	return stage

func _rect_of(node: Node) -> Rect2:
	for c in node.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape is RectangleShape2D:
			var sz: Vector2 = ((c as CollisionShape2D).shape as RectangleShape2D).size
			var ctr: Vector2 = (node as Node2D).global_position + (c as Node2D).position
			return Rect2(ctr - sz * 0.5, sz)
	return Rect2()

## Todo corpo sólido retangular da fase, inclusive os do `ShaftSection`.
func _solids(stage: Node) -> Array:
	var out: Array = []
	var stack: Array = [stage]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
			if c is StaticBody2D and _rect_of(c).size != Vector2.ZERO:
				out.append({"name": String(c.name), "rect": _rect_of(c), "node": c})
	return out

func _by_name(stage: Node, n: String) -> Rect2:
	for s: Dictionary in _solids(stage):
		if s["name"] == n:
			return s["rect"]
	return Rect2()

func _heart(stage: Node) -> Collectible:
	return stage.get_node_or_null("Heart") as Collectible

# ─── Testes de montagem ───────────────────────────────────────────────────────

# O que o JOGO monta: a cena inteira entrando na árvore (`_ready` real), não o script puro.
func _test_a_cena_real_constroi_o_segredo() -> void:
	var saved := DebugBoot.no_enemies
	DebugBoot.no_enemies = true
	var scene := (load(_TSCN) as PackedScene).instantiate()
	add_child(scene)
	await get_tree().physics_frame
	var names := SecretChamber.node_names(_entry)
	var want: Array = []
	for key: String in ["roof", "back", "floor", "cover", "reveal"]:
		want.append(names[key])
	want.append("Heart")
	want.append("Z3_SummitSill")
	var ok := true
	for n: String in want:
		if scene.get_node_or_null(n) == null:
			_fail("a cena real não construiu %s" % n); ok = false
	if ok:
		print("PASS: a cena real (com _ready) constrói a câmara, a soleira e o Coração")
	scene.queue_free()
	DebugBoot.no_enemies = saved
	await get_tree().physics_frame

func _test_construido_bate_com_geometry() -> void:
	var stage := _stage()
	var names := SecretChamber.node_names(_entry)
	var ok := true
	for sol: Dictionary in _model["solids"]:
		var nm: String = names[sol["name"]]
		var want: Rect2 = sol["rect"]
		var got := _by_name(stage, nm)
		if got.size == Vector2.ZERO:
			_fail("%s não foi construído" % nm); ok = false
		elif not got.position.is_equal_approx(want.position) or not got.size.is_equal_approx(want.size):
			_fail("%s construído em %s, geometry() diz %s" % [nm, got, want]); ok = false
	if stage.get_node_or_null(names["wall"]) != null:
		_fail("a boca tem um nó (%s): é um vão, não pode ter colisão" % names["wall"]); ok = false
	var mouth: Rect2 = _model["mouth"]
	var sill := _by_name(stage, "Z3_SummitSill")
	if not (is_equal_approx(sill.position.x, mouth.position.x) and is_equal_approx(sill.size.x, mouth.size.x)
			and is_equal_approx(sill.position.y, mouth.end.y)):
		_fail("a soleira %s não está sob a boca %s" % [sill, mouth]); ok = false
	for s: Dictionary in _solids(stage):
		if (s["rect"] as Rect2).intersects(mouth, false):
			_fail("sólido %s %s dentro da boca %s" % [s["name"], s["rect"], mouth]); ok = false
	if ok:
		print("PASS: roof/back/floor construídos batem com SecretChamber.geometry(); a boca %s é vão (sem nó nem sólido)" % str(mouth))
	stage.free()

# Da quina da parede da calha (ChuteR) à soleira e ao piso do interior é UMA linha de pés: o corpo anda
# sem degrau (um degrau de 32px já travaria a entrada de quem pousa na quina).
func _test_a_soleira_e_o_topo_da_parede_sao_uma_linha_de_pes() -> void:
	var stage := _stage()
	var chute := _by_name(stage, "Z3_ShaftChuteR")
	var sill := _by_name(stage, "Z3_SummitSill")
	var floor_r := _by_name(stage, SecretChamber.node_names(_entry)["floor"])
	var ok := true
	if not (is_equal_approx(chute.position.y, sill.position.y) and is_equal_approx(sill.position.y, floor_r.position.y)):
		_fail("topos diferentes: parede %.0f, soleira %.0f, piso %.0f" % [chute.position.y, sill.position.y, floor_r.position.y]); ok = false
	if not is_equal_approx(chute.end.x, sill.position.x) or not is_equal_approx(sill.end.x, floor_r.position.x):
		_fail("a linha de pés tem fresta: parede até x%.0f, soleira %.0f..%.0f, piso desde x%.0f" % [chute.end.x, sill.position.x, sill.end.x, floor_r.position.x]); ok = false
	if ok:
		print("PASS: topo da parede da calha, soleira e piso do interior são uma linha de pés só (y%.0f, x%.0f..%.0f)" % [chute.position.y, chute.position.x, floor_r.end.x])
	stage.free()

func _covered(rects: Array, p: Vector2) -> bool:
	for r: Rect2 in rects:
		if r.has_point(p):
			return true
	return false

# A cobertura CONCEALS: todo ponto do interior fora da fresta está dentro de um retângulo dela; o ponto
# da fresta, não; e o Coração, o fundo do interior, está coberto (ninguém o vê de fora). O sensor a tira
# ao entrar. Também: a cobertura não tem colisão e está acima do cenário (z 7, como a das outras fases).
func _test_cobertura_conceals_o_interior_exceto_a_fresta_e_revela_ao_entrar() -> void:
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
	var covered_px := 0.0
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
			if _covered(rects, p):
				covered_px += 256.0
			y += 16.0
		x += 16.0
	var want_px := inn.get_area() - gap.get_area()
	if absf(covered_px - want_px) > 1.0:
		_fail("a cobertura esconde %.0fpx² do interior, o esperado é %.0f (interior menos a fresta)" % [covered_px, want_px]); ok = false
	var heart := _heart(stage)
	if heart == null or not _covered(rects, heart.position):
		_fail("o Coração não está sob a cobertura: aparece de fora"); ok = false
	if (cover as Node2D).z_index < 7:
		_fail("a cobertura tem z_index %d, abaixo do cenário da câmara (7)" % (cover as Node2D).z_index); ok = false
	if cover is CollisionObject2D or cover.find_children("*", "CollisionShape2D", true, false).size() > 0:
		_fail("a cobertura tem colisão: arte que mente sobre colisão"); ok = false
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
		print("PASS: a cobertura esconde o interior inteiro (%.0f de %.0fpx²) exceto a fresta %s, o Coração está sob ela, sem colisão, z7; o sensor a tira ao entrar" % [covered_px, inn.get_area(), gap])
	stage.free()

# A QUINA EXPOSTA, vista do topo da parede da boca do shaft: (a) a cobertura não toca a boca; (b) a linha
# de visão do cume, ao nível da fresta, atravessa a calha e a boca e chega à fresta sem sólido; (c) a
# fresta fica no canto de baixo (mostra o PISO, não ar); (d) o Coração não aparece por ela.
func _test_boca_visivel_e_a_fresta_mostra_o_piso() -> void:
	var stage := _stage()
	var names := SecretChamber.node_names(_entry)
	var mouth: Rect2 = _model["mouth"]
	var gap: Rect2 = _model["gap_rect"]
	var inn: Rect2 = _model["interior"]
	var ok := true
	for r: Rect2 in stage.get_node(names["cover"]).get("rects"):
		if r.intersects(mouth):
			_fail("a cobertura %s tampa a boca %s: de fora não se veria o entalhe" % [r, mouth]); ok = false
	var eye := Vector2(CHUTE_L - 32.0, gap.get_center().y)   # em pé no topo da parede da boca do shaft, à altura da fresta
	var tgt := gap.get_center()
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if r.position.x < tgt.x and r.end.x > eye.x and r.position.y < tgt.y and r.end.y > tgt.y and s["name"] != names["wall"]:
			_fail("a linha de visão do cume %s → %s bate em %s %s" % [eye, tgt, s["name"], r]); ok = false
	if not is_equal_approx(gap.end.y, inn.end.y):
		_fail("a fresta de olhar %s não está no canto de BAIXO do interior %s (o piso não apareceria)" % [gap, inn]); ok = false
	var h := _heart(stage)
	if h != null and gap.intersects(Rect2(h.position - Vector2(12.0, 12.0), Vector2(24.0, 24.0))):
		_fail("o Coração aparece pela fresta de olhar"); ok = false
	if ok:
		print("PASS: a cobertura não tampa a boca %s, a linha de visão do cume chega à fresta %s e a fresta mostra o piso" % [mouth, gap])
	stage.free()

func _test_piso_tem_a_pista_visual() -> void:
	var stage := _stage()
	var names := SecretChamber.node_names(_entry)
	var rock: String = stage.call("_zone_tile_path", _entry["zone"])
	var face: String = stage.call("_zone_tile_path", SecretChamber.face_zone(_entry))
	var ok := true
	if rock == face:
		_fail("o piso e a rocha resolvem para o mesmo tile (%s): sem pista" % rock.get_file()); ok = false
	var got := String(stage.get_node(names["floor"]).get_meta("tileset_override", ""))
	if got != face:
		_fail("o piso desenhado com %s, a pista pede %s" % [got.get_file(), face.get_file()]); ok = false
	for key: String in ["roof", "back"]:
		var g2 := String(stage.get_node(names[key]).get_meta("tileset_override", ""))
		if g2 != rock:
			_fail("%s desenhado com %s, devia ser a rocha %s" % [key, g2.get_file(), rock.get_file()]); ok = false
	var sill_tex := String(stage.get_node("Z3_SummitSill").get_meta("tileset_override", ""))
	if sill_tex != rock:
		_fail("a soleira desenhada com %s, devia ser a rocha %s" % [sill_tex.get_file(), rock.get_file()]); ok = false
	if stage.get_node("Z3_SummitSill").has_meta("lava_override"):
		_fail("a soleira tem lava_override: o modo força 7 linhas de tile e transborda sob o corpo de 64px"); ok = false
	if ok:
		print("PASS: o piso é %s contra a rocha %s (a pista: cor que destoa); a soleira é rocha em preenchimento" % [face.get_file(), rock.get_file()])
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
	if node.is_in_group("collectible") and node.stage_id == 8:
		print("PASS: Heart (stage_id %d) entra no grupo 'collectible' — a seta-radar o enxerga" % node.stage_id)
	else:
		_fail("Heart stage_id %d, no grupo collectible = %s" % [node.stage_id, node.is_in_group("collectible")])
	node.free()
	GameManager.collected_hearts = saved
	stage.free()

# A migração: o Coração velho (8900,662, na Z3_ExtraLedge) saiu — o ÚNICO Coração é o da câmara — e o
# cannon, o sub-tank, o 1UP e a munição seguem (1 cada) onde estavam. Lido da cena REAL.
func _test_a_cena_real_conserva_os_outros_premios_e_so_um_coracao() -> void:
	var saved := DebugBoot.no_enemies
	DebugBoot.no_enemies = true
	var scene := (load(_TSCN) as PackedScene).instantiate()
	add_child(scene)
	await get_tree().physics_frame
	var ok := true
	var kinds := {}
	var pos := {}
	for c in scene.get_children():
		if c is Collectible:
			var t := int((c as Collectible).collectible_type)
			kinds[t] = int(kinds.get(t, 0)) + 1
			pos[t] = (c as Node2D).global_position
	if int(kinds.get(Collectible.Type.HEART, 0)) != 1:
		_fail("a cena real tem %d corações, devia ter exatamente 1" % int(kinds.get(Collectible.Type.HEART, 0))); ok = false
	elif not (_model["interior"] as Rect2).has_point(pos[Collectible.Type.HEART]):
		_fail("o único Coração da cena real está em %s, fora do interior" % str(pos[Collectible.Type.HEART])); ok = false
	for t: int in [Collectible.Type.SHOT_ZAEL, Collectible.Type.SUBTANK, Collectible.Type.LIFE_UP, Collectible.Type.ABILITY_AMMO]:
		if int(kinds.get(t, 0)) != 1:
			_fail("esperava exatamente 1 colectável do tipo %d na cena real, há %d" % [t, int(kinds.get(t, 0))]); ok = false
	if pos.has(Collectible.Type.SHOT_ZAEL) and (pos[Collectible.Type.SHOT_ZAEL] as Vector2) != Vector2(8850.0, 662.0):
		_fail("o cannon mudou de lugar: %s" % str(pos[Collectible.Type.SHOT_ZAEL])); ok = false
	scene.queue_free()
	DebugBoot.no_enemies = saved
	await get_tree().physics_frame
	if ok:
		print("PASS: a cena real tem 1 Coração (no interior); cannon (8850,662), sub-tank, 1UP e munição seguem (1 cada)")

# ─── A rota ───────────────────────────────────────────────────────────────────

# A calha é a rota obrigatória (descida do shaft): o vão entre a parede esquerda (face x8192) e a
# direita (face x8384) é de 192 do topo ao piso e NÃO é reduzido por nada do segredo. Mede-se do
# construído, linha a linha de altura.
func _test_a_calha_da_rota_nao_perde_vao_livre() -> void:
	var stage := _stage()
	var chute := _by_name(stage, "Z3_ShaftChuteR")
	var ok := true
	if chute.size == Vector2.ZERO:
		_fail("a parede direita da calha (Z3_ShaftChuteR) não foi construída — a medida não provaria nada")
		stage.free()
		return
	if not (is_equal_approx(chute.position.x, CHUTE_R) and is_equal_approx(chute.position.y, -992.0) and is_equal_approx(chute.end.y, 448.0)):
		_fail("Z3_ShaftChuteR mudou: %s (era x8384, -992..448)" % str(chute)); ok = false
	var min_gap := 1e9
	var y := -992.0 + 16.0
	while y < 448.0:
		var right_face := 1e9
		var left_face := -1e9
		for s: Dictionary in _solids(stage):
			var r: Rect2 = s["rect"]
			if y < r.position.y or y > r.end.y:
				continue
			if r.position.x >= CHUTE_L - 0.001 and r.position.x < right_face and r.end.x > CHUTE_L + 0.001:
				right_face = r.position.x
			if r.end.x <= CHUTE_L + 0.001 and r.end.x > left_face:
				left_face = r.end.x
		min_gap = minf(min_gap, minf(right_face, CHUTE_R) - maxf(left_face, CHUTE_L))
		y += 32.0
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if r.position.x < CHUTE_R - 0.001 and r.end.x > CHUTE_L + 0.001 and r.end.y > -992.0 and r.position.y < 448.0:
			_fail("sólido %s %s está dentro do vão da calha x[%.0f,%.0f]" % [s["name"], r, CHUTE_L, CHUTE_R]); ok = false
	if min_gap < MIN_SPAN - 0.001:
		_fail("o vão da calha mede %.0f, menos que %.0f" % [min_gap, MIN_SPAN]); ok = false
	if ok:
		print("PASS: a calha mede %.0fpx em todas as alturas (x%.0f..%.0f), Z3_ShaftChuteR é a de antes e nenhum sólido entra nela" % [min_gap, CHUTE_L, CHUTE_R])
	stage.free()

# Do piso da rota (y800) ninguém chega à soleira (1.8k acima): nenhum apoio sólido a alcança por degrau, e
# nenhum degrau a um pulo sob a soleira (o único acesso é o salto do cume).
func _test_o_segredo_nao_e_achado_do_piso() -> void:
	var stage := _stage()
	var names := SecretChamber.node_names(_entry)
	var mouth: Rect2 = _model["mouth"]
	var ok := true
	var floor_top := 800.0
	var rise := floor_top - mouth.end.y
	if rise < 6.0 * JUMP_RISE:
		_fail("a soleira está só %.0fpx acima do piso da rota (menos de 6 pulos: dá para chegar pulando)" % rise); ok = false
	var inn: Rect2 = _model["interior"]
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if r.position.x < inn.end.x + 64.0 and r.end.x > CHUTE_R and r.position.y > mouth.end.y + 0.001 \
				and r.position.y <= mouth.end.y + JUMP_RISE \
				and not String(s["name"]).begins_with("Z3_ShaftChuteR") and not String(s["name"]).begins_with("Z3_SummitSill") \
				and not (s["name"] in [names["roof"], names["back"], names["floor"]]):
			_fail("%s %s é um degrau a um pulo sob a soleira" % [s["name"], r]); ok = false
	if ok:
		print("PASS: a soleira fica %.0fpx acima do piso da rota (%.1f pulos) e nada serve de degrau até ela" % [rise, rise / JUMP_RISE])
	stage.free()

func _test_nada_some_sob_o_bot() -> void:
	var saved := DebugBoot.bot_enabled
	var snaps: Array = []
	for flag: bool in [false, true]:
		DebugBoot.bot_enabled = flag
		var stage := _stage()
		var snap := []
		for s: Dictionary in _solids(stage):
			if s["node"] is BrittleWall:
				continue   # o entulho some sob o bot DE PROPÓSITO (rota obrigatória), e não é do segredo
			snap.append("%s %s" % [s["name"], s["rect"]])
		snap.sort()
		snaps.append(snap)
		stage.free()
	DebugBoot.bot_enabled = saved
	if snaps[0] == snaps[1] and not (snaps[0] as Array).is_empty():
		print("PASS: o construído é idêntico com e sem bot_enabled (%d peças fora o entulho): a alcova não some nem muda sob o bot" % (snaps[0] as Array).size())
	else:
		_fail("o construído difere sob o bot: %s" % str(snaps))

# ─── O corpo REAL ─────────────────────────────────────────────────────────────

## Mundo de teste: os sólidos CONSTRUÍDOS (reparentados, inclusive os do shaft; menos o entulho, que
## é do caminho do piso e não do cume) + o player real.
func _world() -> Dictionary:
	var stage := _stage()
	var world := Node2D.new()
	add_child(world)
	for s: Dictionary in _solids(stage):
		var n: Node2D = s["node"]
		if n is BrittleWall:
			continue
		var gp := n.global_position
		n.get_parent().remove_child(n)
		world.add_child(n)
		n.global_position = gp
	var p := (load("res://characters/ranged/nyxal/nyxal.tscn") as PackedScene).instantiate() as CharacterBody2D
	world.add_child(p)
	var reveal := stage.get_node(SecretChamber.node_names(_entry)["reveal"]) as Area2D
	stage.remove_child(reveal)
	world.add_child(reveal)
	var cover := stage.get_node(SecretChamber.node_names(_entry)["cover"])
	stage.remove_child(cover)
	world.add_child(cover)
	stage.free()
	return {"world": world, "p": p, "fo": _feet_offset(p), "reveal": reveal, "cover": cover}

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

## Solta o player em pé no topo da parede da boca do shaft (`Mouth_Wall_R`, x8128..8192, topo y-992) em
## `start_x` e roda `policy(p, i)` a cada quadro. Devolve onde ele parou: na linha de pés do cume
## (`on_summit`: pés em y-992 e x além da face da parede da calha) ou no piso da rota (y800).
func _run(policy: Callable, start_x: float, frames: int = 400) -> Dictionary:
	var w := await _world()
	var world: Node2D = w["world"]
	var p: CharacterBody2D = w["p"]
	var fo: float = w["fo"]
	var inn: Rect2 = _model["interior"]
	p.global_position = Vector2(start_x, -992.0 - fo - 2.0)
	p.velocity = Vector2.ZERO
	await _settle(20)
	var res := {"inside": false, "on_summit": false, "on_route": false, "revealed": false, "frames": 0,
		"max_x": start_x, "jumps": 0}
	var cover = w["cover"]
	for i in frames:
		policy.call(p, i, res)
		await get_tree().physics_frame
		res["frames"] = i
		res["max_x"] = maxf(res["max_x"], p.global_position.x)
		var feet := p.global_position.y + fo
		if p.global_position.x > inn.position.x + 4.0 and p.global_position.x < inn.end.x and feet <= inn.end.y + 3.0 and feet > inn.position.y:
			res["inside"] = true
		if p.is_on_floor() and absf(feet - inn.end.y) < 3.0 and p.global_position.x > CHUTE_R - 20.0:
			res["on_summit"] = true
		if p.is_on_floor() and feet > 700.0:
			res["on_route"] = true
			break
		if res["on_summit"] and res.get("done_on_summit", false):
			break
	res["revealed"] = not is_instance_valid(cover) or cover.is_queued_for_deletion()
	res["end"] = p.global_position
	res["feet"] = p.global_position.y + fo
	_release_all()
	world.free()
	return res

## A política do salto: corre para a direita; ao passar de `takeoff_x`, UM pulo por contato com o chão
## (aperta no chão, solta no ar — nunca re-aperta). Para quando pousa no cume.
## Aperta para a direita, mas solta ao raspar a face da parede da calha ABAIXO do cume (salto errado):
## segurar contra a parede é wall slide, que cai devagar; quem erra solta e cai.
func _hold_right_unless_sliding(p: CharacterBody2D) -> void:
	if p.global_position.x >= CHUTE_R - 22.0 and p.global_position.y > -992.0 + 8.0:
		Input.action_release("move_right")
	else:
		Input.action_press("move_right")

func _leap_policy(takeoff_x: float) -> Callable:
	return func(p: CharacterBody2D, _i: int, res: Dictionary) -> void:
		_hold_right_unless_sliding(p)
		if p.is_on_floor():
			if p.global_position.x >= takeoff_x and res["jumps"] == 0:
				Input.action_press("jump")
				res["jumps"] = 1
		else:
			Input.action_release("jump")
		if res["on_summit"] and p.global_position.x > _model["interior"].position.x + 8.0:
			res["done_on_summit"] = true

func _test_o_caminho_do_bot_desce_a_calha_sem_tocar_o_segredo() -> void:
	# o gabarito do bot desce pelo meio da calha (anda até o meio e solta)
	var r := await _run(func(p: CharacterBody2D, _i: int, _res: Dictionary) -> void:
		if p.global_position.x < (CHUTE_L + CHUTE_R) * 0.5 - 8.0:
			Input.action_press("move_right")
		else:
			Input.action_release("move_right"), 8160.0)
	if r["on_route"] and not r["inside"] and r["max_x"] < CHUTE_R - 20.0 and absf(r["feet"] - 800.0) < 4.0:
		print("PASS: descendo pelo meio da calha (o caminho do bot) o player REAL cai no piso da rota (pés y%.0f, x máx %.0f) sem chegar ao segredo" % [r["feet"], r["max_x"]])
	else:
		_fail("descendo pelo meio da calha o player não fez a rota: %s" % str(r))

# Sem pular, a beira da parede só leva à calha: andar para a direita NÃO entra no segredo. O segredo
# é do salto, e o teste do salto só vale porque este o contrasta.
func _test_sem_pular_a_beira_cai_na_calha() -> void:
	var r := await _run(func(p: CharacterBody2D, _i: int, _res: Dictionary) -> void:
		_hold_right_unless_sliding(p), 8140.0)
	if r["on_route"] and not r["inside"] and not r["on_summit"]:
		print("PASS: andando para a direita sem pular o player REAL cai na calha e chega ao piso da rota (x máx %.0f): o segredo exige o salto" % r["max_x"])
	else:
		_fail("sem pular o player não devia chegar ao segredo: %s" % str(r))

# O achado, com o player REAL e UM pulo: em pé no cume corre para a direita e pula na beira; atravessa a
# calha, pousa na quina da parede dela (ou na soleira) e entra. A JANELA de decolagem é medida: varre os x
# de decolagem e exige que os últimos 24px da beira (que é o que o jogador faz por instinto, "pular na
# beira") passem todos. Dentro: anda até o Coração; a cobertura some.
func _test_o_salto_atravessa_a_calha_entra_e_alcanca_o_coracao() -> void:
	var inn: Rect2 = _model["interior"]
	var heart_x: float = inn.end.x - 32.0
	var ok := true
	var line := ""
	var good := []
	for tx: float in [8140.0, 8144.0, 8148.0, 8152.0, 8156.0, 8160.0, 8176.0, 8184.0, 8192.0, 8200.0]:
		var r := await _run(_leap_policy(tx), 8140.0)
		line += " [%.0f:%s]" % [tx, "ok" if (r["on_summit"] and r["inside"]) else ("calha" if r["on_route"] else "?")]
		if r["on_summit"] and r["inside"]:
			good.append(tx)
	print("INFO: decolagem -> resultado:%s" % line)
	# a beira da parede é x8192; o jogador só pula ENQUANTO está no chão (sem coyote): os últimos 16px
	# da beira (centro em 8176..8192, o 'pular na beira' do instinto) têm de passar todos
	for tx: float in [8176.0, 8184.0, 8192.0]:
		if not good.has(tx):
			_fail("pular com o centro em x%.0f (a no máximo 16px da beira) não atravessou a calha" % tx); ok = false
	if good.has(8140.0):
		_fail("pular lá do meio da parede (x8140) também atravessa: então a calha não é um salto, é um passo"); ok = false
	# dentro: alcança o Coração e a cobertura some
	var r2 := await _run(_leap_policy(8184.0), 8140.0, 600)
	if not (r2["on_summit"] and r2["inside"] and r2["revealed"]):
		_fail("o salto da beira não terminou dentro com a cobertura revelada: %s" % str(r2)); ok = false
	var w := await _world()
	var world: Node2D = w["world"]
	var p: CharacterBody2D = w["p"]
	var fo: float = w["fo"]
	p.global_position = Vector2(inn.position.x - 8.0, inn.end.y - fo - 2.0)
	await _settle(10)
	var reached := false
	Input.action_press("move_right")
	for i in 120:
		await get_tree().physics_frame
		var feet := p.global_position.y + fo
		if absf(p.global_position.x - heart_x) < 20.0 and feet - BODY_H < inn.end.y - 56.0 and feet > inn.end.y - 56.0:
			reached = true
			break
	_release_all()
	world.free()
	if not reached:
		_fail("de dentro o player não alcançou o x do Coração (%.0f)" % heart_x); ok = false
	if ok:
		print("PASS: o player REAL, em pé no cume, com UM pulo na beira atravessa a calha, entra (cobertura revelada) e alcança o Coração (x%.0f); janela medida %s" % [heart_x, str(good)])

# Errar o salto (cedo demais) não prende: cai na calha, que é a descida da rota, e chega ao piso.
func _test_salto_cedo_demais_cai_na_calha_e_volta_a_rota() -> void:
	var r := await _run(_leap_policy(8140.0), 8140.0)
	if r["on_route"] and not r["on_summit"] and absf(r["feet"] - 800.0) < 4.0:
		print("PASS: pular cedo demais (x8140) cai na calha e o player REAL chega ao piso da rota (pés y%.0f): errar o salto não prende" % r["feet"])
	else:
		_fail("o salto cedo demais devia cair na calha e descer à rota: %s" % str(r))

# A volta: do fundo do interior, andar para a esquerda leva para fora da boca, pelo topo da parede da
# calha, e a queda segue a calha até o piso da rota — sem pular, e também com UM pulo por contato com o
# chão. Ninguém fica preso.
func _test_volta_do_interior_a_rota() -> void:
	var inn: Rect2 = _model["interior"]
	var line := ""
	var ok := true
	for jump_once: bool in [false, true]:
		var w := await _world()
		var world: Node2D = w["world"]
		var p: CharacterBody2D = w["p"]
		var fo: float = w["fo"]
		p.global_position = Vector2(inn.end.x - 24.0, inn.end.y - fo - 2.0)
		await _settle(10)
		var jumped := false
		var out_frame := -1
		var end_feet := -1e9
		Input.action_press("move_left")
		for i in 900:
			if jump_once and not jumped and p.is_on_floor():
				Input.action_press("jump")
				jumped = true
			elif jumped and Input.is_action_pressed("jump") and not p.is_on_floor():
				Input.action_release("jump")
			await get_tree().physics_frame
			if out_frame < 0 and p.global_position.x < CHUTE_R - 24.0:
				out_frame = i   # já passou da quina esquerda da parede da calha: cai
				Input.action_release("move_left")
			end_feet = p.global_position.y + fo
			if out_frame >= 0 and p.is_on_floor() and end_feet > 700.0:
				break
		_release_all()
		var landed := p.is_on_floor() and end_feet > 780.0 and end_feet < 830.0
		world.free()
		line += " [%s: saiu no quadro %d, pés finais y%.0f]" % ["com 1 pulo" if jump_once else "andando", out_frame, end_feet]
		if out_frame < 0 or not landed:
			ok = false
	if ok:
		print("PASS: do fundo do interior o player REAL sai pela boca e a queda pela calha o devolve ao piso da rota (y800):%s" % line)
	else:
		_fail("o player real não voltou à rota:%s" % line)
