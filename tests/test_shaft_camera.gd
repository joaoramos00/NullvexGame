# tests/test_shaft_camera.gd
# ShaftSection: shaft_mode_requested e player_reached_top com um CharacterBase REAL
# movido pelo physics server (detecção de verdade, não body_entered.emit manual).
# O DESENHO (_draw) não é testável headless: tiles/junções só se validam visualmente.
extends Node

var _fail := 0
var _modes: Array = []
var _tops := 0

func _check(c: bool, msg: String) -> void:
	if c: print("PASS: ", msg)
	else:
		print("FAIL: ", msg); _fail += 1

func _frames(n: int = 3) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	var player := CharacterBase.new()
	player.collision_layer = 2          # camada do player
	player.gravity_scale = 0.0
	player.add_child(_box(Vector2(40, 80)))
	add_child(player)
	var s := ShaftSection.new()
	add_child(s)
	s.setup(player)
	s.shaft_mode_requested.connect(func(a: bool) -> void: _modes.append(a))
	s.player_reached_top.connect(func() -> void: _tops += 1)
	var sr := s.shaft_rect
	var outside := Vector2(sr.position.x - 2000.0, sr.get_center().y)
	var mid := sr.get_center()
	var top := Vector2(s.mouth_rect.get_center().x, s.mouth_rect.position.y + 32.0)

	player.global_position = outside
	await _frames()
	_check(_modes.is_empty(), "fora do shaft: nada emitido")
	player.global_position = mid
	await _frames()
	_check(_modes == [true], "player real entra: shaft_mode_requested(true)")
	_check(_tops == 0, "meio do shaft nao dispara topo")
	player.global_position = top
	await _frames()
	_check(_tops == 1, "player real no topo: player_reached_top")
	# Morte no meio da subida + respawn abaixo do topo (sai da area) + nova subida.
	player.global_position = outside
	await _frames()
	_check(_modes == [true, false], "sair emite false")
	player.global_position = mid
	await _frames()
	player.global_position = top
	await _frames()
	_check(_tops == 2, "segunda subida dispara topo de novo (re-arma ao sair)")
	# Ficar no topo nao repete.
	await _frames()
	_check(_tops == 2, "permanecer no topo nao repete o sinal")
	# Morte com respawn DENTRO do envelope (nunca sai da cam area): abaixo da faixa
	# do topo, ainda dentro de Shaft_CamArea. Re-arma pela saida da faixa do topo.
	var modes_before := _modes.size()
	player.global_position = mid
	await _frames()
	_check(_modes.size() == modes_before, "respawn interno nao saiu da cam area")
	player.global_position = top
	await _frames()
	_check(_tops == 3, "re-sobe sem sair da cam area: topo dispara de novo")

	print("ALL TESTS PASSED" if _fail == 0 else "FAILED: %d" % _fail)
	get_tree().quit(1 if _fail > 0 else 0)

func _box(size: Vector2) -> CollisionShape2D:
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = size
	cs.shape = sh
	return cs
