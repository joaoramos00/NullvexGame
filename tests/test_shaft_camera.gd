# tests/test_shaft_camera.gd
# Cobre os sinais da ShaftSection: shaft_mode_requested (contador de enter/exit)
# e player_reached_top. O DESENHO (_draw) não é testável headless: tiles e
# junções só se validam visualmente.
extends Node

var _fail := 0
var _modes: Array = []
var _tops := 0

func _check(c: bool, msg: String) -> void:
	if c: print("PASS: ", msg)
	else:
		print("FAIL: ", msg); _fail += 1

func _ready() -> void:
	var player := CharacterBase.new()
	add_child(player)
	var s := ShaftSection.new()
	add_child(s)
	s.setup(player)
	s.shaft_mode_requested.connect(func(a: bool) -> void: _modes.append(a))
	s.player_reached_top.connect(func() -> void: _tops += 1)

	var cam := s.get_node_or_null("Shaft_CamArea") as Area2D
	var top := s.get_node_or_null("Shaft_TopArea") as Area2D
	_check(cam != null and top != null, "areas de camera e topo existem")
	_check(cam.collision_mask == 2 and top.collision_mask == 2, "areas olham a camada do player")

	cam.body_entered.emit(player)
	_check(_modes == [true], "entrar emite true")
	cam.body_entered.emit(player)   # straddle: segunda area/overlap
	_check(_modes == [true], "segundo enter nao reemite")
	cam.body_exited.emit(player)
	_check(_modes == [true], "sair de UMA com outra ativa nao desliga")
	cam.body_exited.emit(player)
	_check(_modes == [true, false], "sair da ultima emite false")
	cam.body_exited.emit(player)
	_check(_modes == [true, false], "exit extra nao emite nem fica negativo")
	cam.body_entered.emit(player)
	_check(_modes == [true, false, true], "reentrada volta a emitir true")
	var other := Node2D.new()
	cam.body_entered.emit(other)
	_check(_modes.size() == 3, "corpo que nao e o player e ignorado")

	top.body_entered.emit(other)
	_check(_tops == 0, "topo ignora nao-player")
	top.body_entered.emit(player)
	top.body_entered.emit(player)
	_check(_tops == 1, "player_reached_top emite uma vez")

	print("ALL TESTS PASSED" if _fail == 0 else "FAILED: %d" % _fail)
	get_tree().quit(1 if _fail > 0 else 0)
