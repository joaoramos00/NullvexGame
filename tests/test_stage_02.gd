extends Node

var _passed := 0
var _failed := 0

func _ready() -> void:
	_test_scene_loads()
	_test_required_nodes_exist()
	_test_stage_ice_floor_covers_full_stage()
	_test_collectibles_are_configured()
	_print_results()
	get_tree().quit(0 if _failed == 0 else 1)

func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  PASS: " + msg)
	else:
		_failed += 1
		print("  FAIL: " + msg)

func _instance_stage() -> Node:
	var scene := load("res://stages/stage_02/stage_02.tscn") as PackedScene
	_assert(scene != null, "stage_02 scene loads")
	if scene == null:
		return null
	var inst := scene.instantiate()
	return inst

func _test_scene_loads() -> void:
	var inst := _instance_stage()
	_assert(inst != null, "stage_02 scene instantiates")
	if inst != null:
		inst.free()

func _test_required_nodes_exist() -> void:
	var inst := _instance_stage()
	if inst == null:
		return
	for node_name in [
		"PlayerSpawn", "StageController", "HUD", "PauseMenu", "GameOver", "StageComplete", "Camera2D",
		"Z1Marker", "Z2Marker", "MB02Marker", "Z3Marker", "Z4Marker", "Cryovex",
		"SubTank", "LifeUp", "SpreadZael"   # o Heart não mora mais na .tscn: o segredo o constrói
	]:
		_assert(inst.get_node_or_null(node_name) != null, "%s exists" % node_name)
	_assert(inst.get_script() != null, "stage root has custom script")
	inst.free()

func _test_stage_ice_floor_covers_full_stage() -> void:
	var inst := _instance_stage()
	if inst == null:
		return
	var ice := inst.get_node_or_null("StageIceFloor") as Area2D
	_assert(ice != null, "StageIceFloor exists")
	_assert(ice != null and ice.get_script() != null, "StageIceFloor uses ice floor adapter")
	var shape_node := ice.get_node_or_null("CollisionShape2D") as CollisionShape2D if ice != null else null
	var rect := shape_node.shape as RectangleShape2D if shape_node != null else null
	_assert(rect != null, "StageIceFloor has rectangle shape")
	_assert(rect != null and rect.size.x >= 14500.0, "StageIceFloor covers full stage width")
	_assert(rect != null and rect.size.y >= 600.0, "StageIceFloor covers all stage floor heights")
	inst.free()

func _test_collectibles_are_configured() -> void:
	var inst := _instance_stage()
	if inst == null:
		return
	inst.call("_build_secrets")   # o Coração é construído no poço do piso falso (ver SECRETS)
	var heart := inst.get_node_or_null("Heart") as Collectible
	var subtank := inst.get_node_or_null("SubTank") as Collectible
	var helmet := inst.get_node_or_null("LifeUp") as Collectible
	var spread := inst.get_node_or_null("SpreadZael") as Collectible
	_assert(heart != null and heart.stage_id == 2, "heart stage_id is 2")
	_assert(subtank != null and subtank.collectible_type == Collectible.Type.SUBTANK, "subtank type configured")
	_assert(subtank != null and subtank.subtank_index == 0, "subtank index is 0")
	_assert(helmet != null and helmet.collectible_type == Collectible.Type.LIFE_UP, "LifeUp type configured")
	_assert(helmet != null and helmet.stage_id == 2, "LifeUp stage_id configured")
	_assert(spread != null and spread.collectible_type == Collectible.Type.SHOT_ZAEL, "Spread type configured")
	_assert(spread != null and spread.ability_id == "spread", "Spread ability_id configured")
	inst.free()

func _print_results() -> void:
	print("\n=== test_stage_02: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		push_error("TESTS FAILED")
