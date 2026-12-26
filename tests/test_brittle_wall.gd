# tests/test_brittle_wall.gd
# BrittleWall (ex-rubble_wall do stage 08): quebra com qualquer golpe em N acertos,
# ou de uma vez com breaks_rubble (ondas de Terragor); mantem o grupo "rubble_wall".
# NUNCA `assert()`: `_check` conta a falha e imprime `FAIL:`.
extends Node

var _fail := 0
var _destroyed := 0

func _check(cond: bool, msg: String) -> bool:
	if cond:
		print("PASS: ", msg)
	else:
		print("FAIL: ", msg)
		_fail += 1
	return cond

func _plain_hit() -> Area2D:
	var a := Area2D.new()
	add_child(a)
	return a

func _terragor_hit() -> Area2D:
	var a := Area2D.new()
	a.set_script(load("res://tests/_brittle_hit.gd"))
	add_child(a)
	return a

func _wall() -> BrittleWall:
	var w := BrittleWall.new()
	add_child(w)
	return w

func _alive(w: Node) -> bool:
	return is_instance_valid(w) and not w.is_queued_for_deletion()

func _on_destroyed() -> void:
	_destroyed += 1

func _ready() -> void:
	DebugBoot.bot_enabled = false
	test_tres_golpes()
	test_breaks_rubble()
	test_grupo()
	test_hits_required_configuravel()
	await test_bot()
	if _fail > 0:
		print("FAILED: %d" % _fail)
		get_tree().quit(1)
		return
	print("ALL TESTS PASSED")
	get_tree().quit(0)

func test_tres_golpes() -> void:
	var wall := _wall()
	_check(wall.hits_required == 3, "hits_required padrao = 3")
	wall.wall_destroyed.connect(_on_destroyed)
	_destroyed = 0
	wall._on_hit(_plain_hit())
	_check(_alive(wall) and _destroyed == 0, "1 de 3 nao abre")
	wall._on_hit(_plain_hit())
	_check(_alive(wall) and _destroyed == 0, "2 de 3 nao abre")
	wall._on_hit(_plain_hit())
	_check(is_instance_valid(wall) and wall.is_queued_for_deletion(), "3 de 3 abre")
	_check(_destroyed == 1, "wall_destroyed emitido uma vez no 3o golpe")
	wall._on_hit(_plain_hit())
	_check(_destroyed == 1, "golpe apos abrir nao reemite wall_destroyed")

func test_breaks_rubble() -> void:
	var wall2 := _wall()
	wall2.wall_destroyed.connect(_on_destroyed)
	_destroyed = 0
	wall2._on_hit(_terragor_hit())
	_check(is_instance_valid(wall2) and wall2.is_queued_for_deletion(), "breaks_rubble abre de uma vez")
	_check(_destroyed == 1, "breaks_rubble emite wall_destroyed")

func test_grupo() -> void:
	var wall3 := _wall()
	# player_charged.gd:337 procura exatamente este grupo
	_check(wall3.is_in_group("rubble_wall"), "grupo rubble_wall preservado")
	_check(_alive(wall3), "fora do bot a parede permanece")

func test_hits_required_configuravel() -> void:
	var w := BrittleWall.new()
	w.hits_required = 1
	add_child(w)
	w._on_hit(_plain_hit())
	_check(is_instance_valid(w) and w.is_queued_for_deletion(), "hits_required=1 abre no 1o golpe")

func test_bot() -> void:
	DebugBoot.bot_enabled = true
	var wall4 := _wall()
	_check(_alive(wall4), "sob bot: ainda nao enfileirada logo apos _ready (deferido)")
	await get_tree().process_frame
	DebugBoot.bot_enabled = false
	# Controle fora do bot, mesmo caminho, mesmo numero de frames: tem de sobreviver,
	# senao "freed" abaixo nao provaria nada sobre o bypass do bot.
	var ctl := _wall()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not is_instance_valid(wall4), "some sob DebugBoot.bot_enabled (liberada)")
	_check(_alive(ctl), "controle fora do bot sobrevive aos mesmos frames")
