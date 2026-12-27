# tests/test_stage_04_secret.gd
# Segredo do registro 1 da fase 04 (ALCOVA COBERTA na calha de descida, guarda o Coração): o que a
# fase CONSTRUIU bate com `SecretChamber.geometry()` (a escapabilidade estática é do gate
# `tests/test_secret_escape.gd`), a boca é um vão permanente da parede direita da calha, o interior
# está coberto exceto a fresta de 64x64, a calha da rota não perde vão livre nem muda, nada some sob
# o bot, e o corpo REAL — descendo a calha — cai na soleira, entra, e volta à rota.
#
# Nada de fase é redigitado: a entrada vem de `SECRETS`; a calha e o piso da rota, do que
# `_build_zone2` constrói; os retângulos esperados, de `SecretChamber.geometry()`.
extends Node

const _STAGE_04 := preload("res://stages/stage_04/stage_04_scene.gd")
const _TSCN := "res://stages/stage_04/stage_04.tscn"
const JUMP_RISE := 117.6    # pulo simples, pés (medido)
const BODY_H := 80.0
const MIN_SPAN := 192.0     # vão livre mínimo da rota (a calha)

var _fails := 0
var _entry: Dictionary
var _model: Dictionary

func _ready() -> void:
	_entry = _STAGE_04.SECRETS[0]
	_model = SecretChamber.geometry(_entry)
	await _test_a_cena_real_constroi_o_segredo()
	_test_construido_bate_com_geometry()
	_test_boca_e_vao_da_parede_da_calha_e_nada_mais_mudou()
	_test_cobertura_com_fresta_e_revela_ao_entrar()
	_test_boca_visivel_da_calha_e_a_fresta_mostra_o_piso()
	_test_piso_tem_a_pista_visual()
	_test_coracao_dentro_do_interior_e_unico()
	_test_coracao_no_grupo_collectible()
	_test_cena_nao_traz_o_coracao_antigo_e_conserva_os_outros_premios()
	_test_a_calha_da_rota_nao_perde_vao_livre()
	_test_o_segredo_nao_e_achado_fora_da_calha()
	_test_nada_some_sob_o_bot()
	await _test_o_caminho_do_bot_pelo_meio_da_calha_passa_sem_tocar_a_boca()
	await _test_quem_desce_colado_na_parede_direita_cai_na_soleira_e_entra()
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
# terreno da Z2 (pisos, shaft e calha) e o segredo.
func _stage() -> Node2D:
	var stage: Node2D = _STAGE_04.new()
	stage.call("_build_zone2")
	stage.call("_build_zone_ceilings04")   # o teto de colisão (segmentos): o gate e o teste de interior vazio o enxergam
	stage.call("_build_secrets")
	return stage

func _rect_of(node: Node) -> Rect2:
	for c in node.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape is RectangleShape2D:
			var sz: Vector2 = ((c as CollisionShape2D).shape as RectangleShape2D).size
			var ctr: Vector2 = (node as Node2D).global_position + (c as Node2D).position
			return Rect2(ctr - sz * 0.5, sz)
	return Rect2()

## Todo corpo sólido retangular da fase, inclusive os do `ShaftSection` (paredes do shaft e da boca).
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
	want.append("Z2_ShaftChuteR_Top")
	want.append("Z2_ShaftChuteR_Base")
	var ok := true
	for n: String in want:
		if scene.get_node_or_null(n) == null:
			_fail("a cena real não construiu %s" % n); ok = false
	var hearts := 0
	for c in scene.get_children():
		if c is Collectible and (c as Collectible).collectible_type == Collectible.Type.HEART:
			hearts += 1
	if hearts != 1:
		_fail("a cena real tem %d corações, devia ter exatamente 1" % hearts); ok = false
	if ok:
		print("PASS: a cena real (com _ready) constrói a câmara, a calha cortada e o Coração (único)")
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
	if ok:
		print("PASS: roof/back/floor construídos batem com SecretChamber.geometry(); a boca é vão (sem nó)")
	stage.free()

# A parede direita da calha é a mesma de antes MENOS a boca: as duas metades somam o retângulo antigo
# (x9280..9344, -992..448) tirando exatamente `mouth`, e a face esquerda (x9280) segue de ponta a ponta
# fora da boca — o vão da calha não mudou.
func _test_boca_e_vao_da_parede_da_calha_e_nada_mais_mudou() -> void:
	var stage := _stage()
	var mouth: Rect2 = _model["mouth"]
	var top := _by_name(stage, "Z2_ShaftChuteR_Top")
	var base := _by_name(stage, "Z2_ShaftChuteR_Base")
	var old := Rect2(9280.0, -992.0, 64.0, 1440.0)   # o que a fase tinha (`Z2_ShaftChuteR`, centro -272, altura 1440)
	var ok := true
	if top.position != old.position or base.end != old.end:
		_fail("as metades %s / %s não cobrem os extremos da parede antiga %s" % [top, base, old]); ok = false
	if not is_equal_approx(top.end.y, mouth.position.y) or not is_equal_approx(base.position.y, mouth.end.y):
		_fail("a boca %s não é o vão entre as metades (%s termina em %.0f, %s começa em %.0f)" % [mouth, top, top.end.y, base, base.position.y]); ok = false
	if not (is_equal_approx(top.position.x, old.position.x) and is_equal_approx(base.position.x, old.position.x)
			and is_equal_approx(top.size.x, old.size.x) and is_equal_approx(base.size.x, old.size.x)):
		_fail("as metades mudaram a largura/posição da parede (face esquerda x%.0f)" % old.position.x); ok = false
	if not is_equal_approx(mouth.position.x, old.position.x) or not is_equal_approx(mouth.size.x, old.size.x):
		_fail("a boca %s não está dentro do x da parede %s" % [mouth, old]); ok = false
	var solids_in_chute := 0
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if r.position.y > old.position.y - 1.0 and r.end.y < old.end.y + 1.0 and r.end.x > 9088.0 and r.position.x < 9280.0 \
				and not String(s["name"]).begins_with("Z2_Shaft") and not String(s["name"]).begins_with("Mouth_") and not String(s["name"]).begins_with("Shaft_"):
			solids_in_chute += 1
	if solids_in_chute != 0:
		_fail("o segredo pôs %d sólidos dentro da calha (x9088..9280)" % solids_in_chute); ok = false
	if ok:
		print("PASS: a parede da calha é a antiga %s menos a boca %s (metades %s e %s); a face x%.0f e o vão não mudaram" % [old, mouth, top, base, old.position.x])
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

# A QUINA EXPOSTA, vista de quem desce: (a) a cobertura não toca a boca (de fora se vê o entalhe);
# (b) da calha, ao nível da fresta, a linha de visão atravessa a boca e chega à fresta sem sólido; (c) o
# que a fresta mostra é o PISO (o tile de `face_zone`), não ar: ela fica no canto de baixo; (d) o Coração
# não aparece por ela.
func _test_boca_visivel_da_calha_e_a_fresta_mostra_o_piso() -> void:
	var stage := _stage()
	var names := SecretChamber.node_names(_entry)
	var mouth: Rect2 = _model["mouth"]
	var gap: Rect2 = _model["gap_rect"]
	var inn: Rect2 = _model["interior"]
	var ok := true
	for r: Rect2 in stage.get_node(names["cover"]).get("rects"):
		if r.intersects(mouth):
			_fail("a cobertura %s tampa a boca %s: de fora não se veria o entalhe" % [r, mouth]); ok = false
	var eye := Vector2(mouth.position.x - 96.0, gap.get_center().y)   # no meio da calha, ao nível da fresta
	var tgt := gap.get_center()
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if r.position.x < tgt.x and r.end.x > eye.x and r.position.y < tgt.y and r.end.y > tgt.y and s["name"] != names["wall"]:
			_fail("a linha de visão da calha %s → %s bate em %s %s" % [eye, tgt, s["name"], r]); ok = false
	if not is_equal_approx(gap.end.y, inn.end.y):
		_fail("a fresta de olhar %s não está no canto de BAIXO do interior %s (o piso não apareceria)" % [gap, inn]); ok = false
	var h := _heart(stage)
	if h != null and gap.intersects(Rect2(h.position - Vector2(12.0, 12.0), Vector2(24.0, 24.0))):
		_fail("o Coração aparece pela fresta de olhar"); ok = false
	if ok:
		print("PASS: a cobertura não tampa a boca %s, a linha de visão da calha chega à fresta %s e a fresta mostra o piso (canto de baixo)" % [mouth, gap])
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
	# a rocha da câmara é a MESMA da parede da calha em volta: só o piso destoa
	var wall_tex := String(stage.get_node("Z2_ShaftChuteR_Top").get_meta("tileset_override", ""))
	if wall_tex != rock:
		_fail("a rocha da câmara (%s) não é a da parede da calha (%s): a câmara não se funde a ela" % [rock.get_file(), wall_tex.get_file()]); ok = false
	if ok:
		print("PASS: o piso é %s contra a rocha %s, a mesma da parede da calha (a pista: cor que destoa)" % [face.get_file(), rock.get_file()])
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
	if node.is_in_group("collectible") and node.stage_id == 4:
		print("PASS: Heart (stage_id %d) entra no grupo 'collectible' — a seta-radar o enxerga" % node.stage_id)
	else:
		_fail("Heart stage_id %d, no grupo collectible = %s" % [node.stage_id, node.is_in_group("collectible")])
	node.free()
	GameManager.collected_hearts = saved
	stage.free()

# A migração: o Coração velho (sob o Z3_Crusher3, (13050,700)) saiu da .tscn — o ÚNICO Coração é o
# da câmara — e o Rapid, o sub-tank, o 1UP e a munição seguem (1 cada) na .tscn.
func _test_cena_nao_traz_o_coracao_antigo_e_conserva_os_outros_premios() -> void:
	var scene := (load(_TSCN) as PackedScene).instantiate()
	var ok := true
	var kinds := {}
	for c in scene.get_children():
		if c.get("collectible_type") != null:
			var t := int(c.get("collectible_type"))
			kinds[t] = int(kinds.get(t, 0)) + 1
			if t == Collectible.Type.HEART:
				_fail("a .tscn traz um Coração: %s em %s" % [c.name, str((c as Node2D).position)]); ok = false
	for t: int in [Collectible.Type.SHOT_ZAEL, Collectible.Type.SUBTANK, Collectible.Type.LIFE_UP, Collectible.Type.ABILITY_AMMO]:
		if int(kinds.get(t, 0)) != 1:
			_fail("esperava exatamente 1 colectável do tipo %d na .tscn, há %d" % [t, int(kinds.get(t, 0))]); ok = false
	scene.free()
	if ok:
		print("PASS: a .tscn não traz Coração; Rapid, sub-tank, 1UP e munição seguem (1 cada)")

# ─── A rota ───────────────────────────────────────────────────────────────────

# A calha é a rota obrigatória (descida do shaft): o vão entre a parede esquerda (face x9088) e a direita
# (face x9280) é de 192 do topo ao piso e NÃO é reduzido por nada do segredo. Mede-se do construído.
func _test_a_calha_da_rota_nao_perde_vao_livre() -> void:
	var stage := _stage()
	var left := Rect2()
	for s: Dictionary in _solids(stage):
		if s["name"] == "Shaft_Wall_R":
			left = s["rect"]
	var ok := true
	if left.size == Vector2.ZERO:
		_fail("a parede esquerda da calha (Shaft_Wall_R) não foi construída — a medida não provaria nada")
		stage.free()
		return
	var min_gap := 1e9
	var y := -992.0 + 16.0
	while y < 448.0:
		var right_face := 1e9
		var left_face := -1e9
		for s: Dictionary in _solids(stage):
			var r: Rect2 = s["rect"]
			if y < r.position.y or y > r.end.y:
				continue
			if r.position.x >= 9088.0 - 0.001 and r.position.x < right_face and r.end.x > 9088.0 + 0.001 and r.position.x > left.end.x - 0.001:
				right_face = r.position.x
			if r.end.x <= 9088.0 + 0.001 and r.end.x > left_face:
				left_face = r.end.x
		min_gap = minf(min_gap, minf(right_face, 9280.0 + 64.0) - maxf(left_face, 9088.0))
		y += 32.0
	# do topo da boca até o piso: o que está entre a face direita e a esquerda de cada altura
	var rightmost_in_chute := 0
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if r.position.x < 9280.0 - 0.001 and r.end.x > 9088.0 + 0.001 and r.end.y > -992.0 and r.position.y < 448.0 \
				and not String(s["name"]).begins_with("Shaft_Wall") and not String(s["name"]).begins_with("Z2_ShaftWall") and not String(s["name"]).begins_with("Mouth_"):
			rightmost_in_chute += 1
	if rightmost_in_chute != 0:
		_fail("%d sólidos da fase estão dentro do vão da calha x[9088,9280]" % rightmost_in_chute); ok = false
	if (9280.0 - left.end.x) < MIN_SPAN - 0.001:
		_fail("o vão da calha é %.0f, menos que %.0f" % [9280.0 - left.end.x, MIN_SPAN]); ok = false
	if ok:
		print("PASS: a calha mede %.0fpx (face x%.0f a x9280), nenhum sólido do segredo entra nela, %.0f >= %.0f" % [9280.0 - left.end.x, left.end.x, 9280.0 - left.end.x, MIN_SPAN])
	stage.free()

# De pé no piso da rota (y800) sob a calha, ninguém chega à boca: a boca está 1.2k acima, e a calha só
# se atravessa por dentro.
func _test_o_segredo_nao_e_achado_fora_da_calha() -> void:
	var stage := _stage()
	var mouth: Rect2 = _model["mouth"]
	var ok := true
	var floor_top := 800.0
	var rise := floor_top - mouth.end.y
	if rise < 6.0 * JUMP_RISE:
		_fail("a soleira está só %.0fpx acima do piso da rota (menos de 6 pulos: dá para chegar pulando)" % rise); ok = false
	# nenhum apoio sólido na faixa de alturas entre o piso e a boca dentro do x da boca/câmara
	var inn: Rect2 = _model["interior"]
	for s: Dictionary in _solids(stage):
		var r: Rect2 = s["rect"]
		if r.position.x < inn.end.x and r.end.x > mouth.position.x and r.position.y > mouth.end.y and r.position.y < floor_top - 1.0 \
				and not String(s["name"]).begins_with("Z2_ShaftChuteR") and not String(s["name"]).begins_with("Z2_ShaftCrusher"):
			_fail("%s %s é um apoio sob a boca entre o piso e a soleira" % [s["name"], r]); ok = false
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
			snap.append("%s %s" % [s["name"], s["rect"]])
		snap.sort()
		snaps.append(snap)
		stage.free()
	DebugBoot.bot_enabled = saved
	if snaps[0] == snaps[1] and not (snaps[0] as Array).is_empty():
		print("PASS: o construído é idêntico com e sem bot_enabled (%d peças): a alcova não some nem muda sob o bot" % (snaps[0] as Array).size())
	else:
		_fail("o construído difere sob o bot: %s" % str(snaps))

# ─── O corpo REAL ─────────────────────────────────────────────────────────────

## Mundo de teste: os sólidos CONSTRUÍDOS (reparentados, inclusive os do shaft) + o player real.
func _world() -> Dictionary:
	var stage := _stage()
	var world := Node2D.new()
	add_child(world)
	for s: Dictionary in _solids(stage):
		var n: Node2D = s["node"]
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

## Solta o player no alto da calha (em pé sobre a parede da boca do shaft, `Mouth_Wall_R`) e devolve a
## trajetória de uma descida em que `policy(p, i)` decide o que apertar a cada quadro.
func _drop(policy: Callable, start_x: float = 9100.0) -> Dictionary:
	var w := await _world()
	var world: Node2D = w["world"]
	var p: CharacterBody2D = w["p"]
	var fo: float = w["fo"]
	var inn: Rect2 = _model["interior"]
	p.global_position = Vector2(start_x, -992.0 - fo - 2.0)
	p.velocity = Vector2.ZERO
	await _settle(20)
	var res := {"max_x": 0.0, "inside": false, "on_sill": false, "end": Vector2.ZERO, "frames": 0,
		"sill_y": _model["interior"].end.y, "revealed": false}
	var cover = w["cover"]
	for i in 600:
		policy.call(p, i)
		await get_tree().physics_frame
		res["frames"] = i
		res["max_x"] = maxf(res["max_x"], p.global_position.x)
		var feet := p.global_position.y + fo
		if p.global_position.x > inn.position.x + 4.0 and p.global_position.x < inn.end.x and feet <= inn.end.y + 3.0 and feet > inn.position.y:
			res["inside"] = true
		if p.is_on_floor() and absf(feet - inn.end.y) < 3.0 and p.global_position.x > 9280.0 - 24.0:
			res["on_sill"] = true
			break
		if p.is_on_floor() and feet > inn.end.y + 100.0:
			break
	res["revealed"] = not is_instance_valid(cover) or cover.is_queued_for_deletion()
	res["end"] = p.global_position
	res["feet"] = p.global_position.y + fo
	_release_all()
	world.free()
	return res

func _test_o_caminho_do_bot_pelo_meio_da_calha_passa_sem_tocar_a_boca() -> void:
	# o gabarito do bot (tests/bot/paths/stage_04.gd): anda até o meio da calha (x9184) e solta
	var r := await _drop(func(p: CharacterBody2D, _i: int) -> void:
		if p.global_position.x < 9184.0 - 8.0:
			Input.action_press("move_right")
		else:
			Input.action_release("move_right"))
	if not r["on_sill"] and not r["inside"] and r["feet"] > 700.0:
		print("PASS: descendo pelo meio da calha (o gabarito do bot) o player REAL passa pela altura da boca sem tocá-la e pousa no piso (pés y%.0f, x máx %.0f)" % [r["feet"], r["max_x"]])
	else:
		_fail("descendo pelo meio da calha o player tocou a alcova: %s" % str(r))

# O achado, com o player REAL: quem desce a calha SEGURANDO para a direita (agarrado à parede que ela
# tem, a da direita) chega à altura da boca, a parede acaba, e ele cai na soleira (pés na base do
# interior) — já dentro. Dali, andando para dentro, chega ao Coração; e a cobertura sumiu.
# Parte do alto da parede da boca do shaft (em pé nela, como quem acabou de subir), sem pular.
func _test_quem_desce_colado_na_parede_direita_cai_na_soleira_e_entra() -> void:
	var heart_x: float = _model["interior"].end.x - 32.0
	var r := await _drop(func(_p: CharacterBody2D, _i: int) -> void:
		Input.action_press("move_right"), 9056.0)
	var ok := true
	if not (r["on_sill"] and r["inside"]):
		_fail("descendo apertando para a direita o player não parou na soleira/dentro: %s" % str(r)); ok = false
	if not r["revealed"]:
		_fail("entrou no interior e a cobertura continua: o sensor não a tirou (%s)" % str(r)); ok = false
	# dentro: segue para a direita até o fundo e alcança o Coração (corpo sobre o x dele, à altura dele)
	var w := await _world()
	var world: Node2D = w["world"]
	var p: CharacterBody2D = w["p"]
	var fo: float = w["fo"]
	var inn: Rect2 = _model["interior"]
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
		print("PASS: o player REAL descendo a calha apertando para a direita pousa na soleira (pés y%.0f, x%.0f, %d quadros), entra, a cobertura some e ele alcança o Coração (x%.0f)" % [r["feet"], r["end"].x, r["frames"], heart_x])

# A volta: do fundo do interior, andar para a esquerda leva para fora da boca e a queda segue a calha
# até o piso da rota — sem pular, e também com UM pulo por contato com o chão. Ninguém fica preso.
func _test_volta_do_interior_a_rota() -> void:
	var inn: Rect2 = _model["interior"]
	var mouth: Rect2 = _model["mouth"]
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
		for i in 700:
			if jump_once and not jumped and p.is_on_floor():
				Input.action_press("jump")
				jumped = true
			elif jumped and Input.is_action_pressed("jump") and not p.is_on_floor():
				Input.action_release("jump")
			await get_tree().physics_frame
			if out_frame < 0 and p.global_position.x < mouth.position.x - 24.0:
				out_frame = i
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
		print("PASS: do fundo do interior o player REAL sai pela boca e a queda o devolve ao piso da rota (y800):%s" % line)
	else:
		_fail("o player real não voltou à rota:%s" % line)
