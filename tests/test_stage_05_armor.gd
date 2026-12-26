# tests/test_stage_05_armor.gd
# Gate da janela na Z2_WallR da fase 05: a armadura de Braços tem de ser alcançável.
# Lê as formas de colisão REAIS da cena instanciada (aritmética apenas; a prova
# no motor é a sonda `--geom=05`).
extends Node

const _STAGE_SCENE := preload("res://stages/stage_05/stage_05.tscn")

var _fails := 0
var _passes := 0
var _rects: Array[Rect2] = []
var _stage: Node

func _ready() -> void:
	_stage = _STAGE_SCENE.instantiate()
	add_child(_stage)
	await get_tree().process_frame
	_collect(_stage)
	_run()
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

# Há sólido que cubra TODA a área r? (união por faixas verticais: basta um
# retângulo que a contenha, ou a cobertura por vários — aqui união simples em y.)
func _solid_overlaps(r: Rect2) -> bool:
	for s in _rects:
		if s.intersects(r):
			return true
	return false

func _solid_covers(r: Rect2) -> bool:
	# amostra a cada 8px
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

func _gap_between_window_and_ledge() -> float:
	# face externa da janela = x4000; borda direita da saliencia deve coincidir
	var ledge_right := -INF
	for s in _rects:
		if is_equal_approx(s.position.y, 32.0) and s.size.y == 32.0 and s.end.x > 3800.0 and s.end.x <= 4000.0 + 0.01:
			ledge_right = maxf(ledge_right, s.end.x)
	return absf(ledge_right - 4000.0)

func _run() -> void:
	_check(not _solid_overlaps(Rect2(4000.0, -96.0, 64.0, 128.0)),
		"janela: nenhum solido em x4000..4064 y-96..32")
	_check(_solid_overlaps(Rect2(3872.0, 32.0, 128.0, 32.0)),
		"saliencia: Z2_ArmorLedge presente em x3872..4000 y32..64")
	_check(_gap_between_window_and_ledge() == 0.0,
		"contiguidade: vao zero entre janela e saliencia")
	_check(_solid_covers(Rect2(4000.0, -384.0, 64.0, 288.0)),
		"WallL_Upper: solida de y-384 a y-96")
	_check(_solid_covers(Rect2(4000.0, 32.0, 64.0, 544.0)),
		"WallL: solida de y32 a y576")
	_check(_solid_covers(Rect2(4064.0, 32.0, 128.0, 32.0)),
		"Z2_ArmorFoot: solido em x4064..4192 y32..64 (faixa andavel)")
	_check(_solid_overlaps(Rect2(4064.0, 32.0, 1.0, 1.0)),
		"faixa: topo da WallL em y32 encosta no pe")
	_check(_solid_covers(Rect2(4448.0, -384.0, 64.0, 1216.0)),
		"WallR inteira: solida de y-384 a y832 (face da subida)")

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passes += 1
		print("PASS: %s" % msg)
	else:
		_fails += 1
		print("FAIL: %s" % msg)
