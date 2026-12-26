# tests/test_stage_05_armor.gd
# Gate da alcova da armadura de Braços da fase 05 (parede ESQUERDA do shaft Z2):
# janela em x4000..4064 y-96..32, saliência Z2_ArmorLedge (x3872..4000, topo y32),
# apoio interno Z2_ArmorFoot (x4064..4192, topo y32) e a armadura 40px acima da
# saliência. A parede DIREITA (x4448..4512) é a face da subida obrigatória e fica inteira.
# Asserções geométricas leem as RectangleShape2D reais da cena; o atalho da parede
# externa é medido no motor, com o player de verdade.
extends Node

const _STAGE_SCENE := preload("res://stages/stage_05/stage_05.tscn")
const FEET_OFF := 82.0   # origem do player = topo do apoio - 82

var _fails := 0
var _passes := 0
var _rects: Array[Rect2] = []
var _stage: Node

func _ready() -> void:
	_stage = _STAGE_SCENE.instantiate()
	add_child(_stage)
	await get_tree().process_frame
	await get_tree().process_frame
	_collect(_stage)
	_run()
	await _run_engine()
	print("%d passed, %d failed" % [_passes, _fails])
	if _fails == 0:
		print("ALL TESTS PASSED")
	get_tree().quit(1 if _fails > 0 else 0)

func _collect(n: Node) -> void:
	if n is StaticBody2D:
		for c in n.get_children():
			if c is CollisionShape2D and c.shape is RectangleShape2D:
				var sz: Vector2 = (c.shape as RectangleShape2D).size
				var ctr: Vector2 = (n as StaticBody2D).global_position + c.position
				_rects.append(Rect2(ctr - sz * 0.5, sz))
	for ch in n.get_children():
		_collect(ch)

# Algum sólido TOCA a área r (basta um pixel). Serve às asserções de "vazio".
func _solid_overlaps(r: Rect2) -> bool:
	for s in _rects:
		if s.intersects(r):
			return true
	return false

# TODA a área r é sólida (amostragem a cada 16x8 px, união de vários sólidos).
func _solid_covers(r: Rect2) -> bool:
	var y := r.position.y + 4.0
	while y < r.end.y:
		var x := r.position.x + 4.0
		while x < r.end.x:
			var hit := false
			for s in _rects:
				if s.has_point(Vector2(x, y)):
					hit = true
					break
			if not hit:
				return false
			x += 16.0
		y += 8.0
	return true

# Borda direita da saliência (maior end.x entre os sólidos de topo 32 e 32px de
# altura que terminam na face externa da janela). Contiguidade = 0.
func _gap_between_window_and_ledge() -> float:
	var ledge_right := -INF
	for s in _rects:
		if is_equal_approx(s.position.y, 32.0) and s.size.y == 32.0 and s.end.x > 3800.0 and s.end.x <= 4000.0 + 0.01:
			ledge_right = maxf(ledge_right, s.end.x)
	return absf(ledge_right - 4000.0)

func _top_of(name_: String) -> float:
	var n := _stage.get_node_or_null(name_) as StaticBody2D
	if n == null:
		return INF
	var cs := n.get_child(0) as CollisionShape2D
	return n.global_position.y + cs.position.y - (cs.shape as RectangleShape2D).size.y * 0.5

func _run() -> void:
	_check(not _solid_overlaps(Rect2(4000.0, -96.0, 64.0, 128.0)),
		"janela: nenhum solido em x4000..4064 y-96..32")
	_check(_solid_covers(Rect2(3872.0, 32.0, 128.0, 32.0)),
		"saliencia: Z2_ArmorLedge cobre inteira x3872..4000 y32..64")
	_check(is_equal_approx(_top_of("Z2_ArmorLedge"), 32.0), "saliencia: topo em y32")
	_check(_gap_between_window_and_ledge() == 0.0,
		"contiguidade: borda direita da saliencia = face externa da janela (x4000)")
	_check(_solid_covers(Rect2(4000.0, -384.0, 64.0, 288.0)),
		"WallL_Upper: solida de y-384 a y-96")
	_check(_solid_covers(Rect2(4000.0, 32.0, 64.0, 544.0)),
		"WallL: solida de y32 a y576")
	_check(_solid_covers(Rect2(4064.0, 32.0, 128.0, 32.0)),
		"Z2_ArmorFoot: cobre inteiro x4064..4192 y32..64")
	_check(is_equal_approx(_top_of("Z2_ArmorFoot"), 32.0),
		"Z2_ArmorFoot: topo em y32 (faixa andavel com WallL e saliencia)")
	# vao livre ao lado do apoio: 4192..4448 (256px), do topo do apoio ate a parede
	_check(not _solid_overlaps(Rect2(4192.0, -384.0, 256.0, 416.0)),
		"vao livre: 256px (x4192..4448) ao lado do apoio, y-384..32, sem solido")
	_check(_solid_covers(Rect2(4448.0, -384.0, 64.0, 1216.0)),
		"WallR inteira: solida de y-384 a y832 (face da subida)")
	var armor: Node2D = null
	for c in _stage.get_children():
		if c.get("armor_piece") == "arms":
			armor = c
	_check(armor != null and armor.global_position.is_equal_approx(Vector2(3936.0, -8.0)),
		"armadura de Bracos em (3936,-8), 40px acima da saliencia")
	var wl := _stage.get_node_or_null("Z2_WallL_Upper")
	_check(wl != null and wl.is_in_group("no_wall_grab"),
		"WallL_Upper no grupo no_wall_grab")
	# Desenho: lava_override pinta no minimo 7 linhas (rocha sobre a janela); fill
	# (tileset_override) pinta exatamente o retangulo de colisao. O render de
	# stage_scene.gd escolhe lava primeiro, entao a ausencia de lava_override e
	# a presenca de tileset_override == extensao desenhada y-384..-96.
	_check(wl != null and not wl.has_meta("lava_override") and wl.has_meta("tileset_override"),
		"WallL_Upper: desenhada em modo fill (sem lava_override) -> extensao = colisao y-384..-96")

# Medido no motor: segurando DIREITA e pulando por 600 frames, o
# player nunca esta fora do shaft (x < 4040) com os pes acima de y-384 (o topo da
# WallL_Upper). Parte do apice de um pulo da saliencia (feet -85) rente a face
# EXTERNA, segurando direita e dando pulos: com wall grab ela escala a face ate
# -867 (medido, controle sem no_wall_grab); com o grupo fica em -190. Entrar pela
# janela e subir pelo shaft (x > 4064) e o caminho legitimo, nao restringido aqui.
func _run_engine() -> void:
	var p := _find_player(_stage)
	if p == null:
		_check(false, "motor: player nao encontrado")
		return
	p.global_position = Vector2(3958.0, -85.0 - FEET_OFF)   # apice de um pulo da saliencia, rente a face externa
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame
	Input.action_press("move_right")
	var min_feet_outside := INF
	for i in 600:
		if i % 20 == 0:
			Input.action_press("jump")
		await get_tree().physics_frame
		if i % 20 == 2:
			Input.action_release("jump")
		if p.global_position.x < 4040.0:
			min_feet_outside = minf(min_feet_outside, p.global_position.y + FEET_OFF)
	Input.action_release("move_right")
	Input.action_release("jump")
	print("MEASURE atalho: pes minimos com x<4040 = %d" % int(min_feet_outside))
	_check(min_feet_outside > -384.0,
		"motor: fora do shaft (x<4040) os pes nunca passam de y-384 (min %d)" % int(min_feet_outside))

func _find_player(n: Node) -> CharacterBody2D:
	if n is CharacterBody2D and n.is_in_group("player"):
		return n
	for c in n.get_children():
		var r := _find_player(c)
		if r != null:
			return r
	return null

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passes += 1
		print("PASS: %s" % msg)
	else:
		_fails += 1
		print("FAIL: %s" % msg)
