extends Node
# Checagens comuns às fases finais: padrão dos stages 02-08.

var fail := false

func check(cond: bool, msg: String) -> void:
	print(("PASS: " if cond else "FAIL: ") + msg)
	if not cond:
		fail = true

func load_stage(id: int) -> Node:
	GameManager.reset()
	GameManager.set_active_character("nyxal")
	StageManager.current_stage_id = id
	var scene: Node = load("res://stages/stage_%02d/stage_%02d.tscn" % [id, id]).instantiate()
	add_child(scene)
	return scene

func common(scene: Node, n_corridors: int, bosses: Array) -> void:
	var corrs := scene.get_children().filter(func(c): return c is CorridorSection)
	check(corrs.size() == n_corridors, "%d corredores CorridorSection" % n_corridors)
	for c: CorridorSection in corrs:
		check(c.save_checkpoint and not c.heal_on_entry, "%s salva checkpoint sem curar" % c.name)
		check(fmod(c.exit_x - c.entry_x, 64.0) == 0.0, "%s largura múltipla de 64" % c.name)
	for bname: String in bosses:
		var b := scene.get_node(bname) as BossBase
		check(not b.auto_aggro, "%s auto_aggro=false" % bname)
		check(scene.get_node_or_null("%s_RoomTrigger" % bname) != null, "%s tem BossRoomTrigger" % bname)
		check(b.arena_floor == 800.0, "%s arena_floor no FLOOR_Y" % bname)
	var bad := 0
	for c in scene.get_children():
		if c is StaticBody2D and c.name != "CeilSegs":
			for sc in c.get_children():
				if sc is CollisionShape2D and sc.shape is RectangleShape2D:
					var sz: Vector2 = sc.shape.size
					if fmod(sz.x, 64.0) != 0.0 or fmod(sz.y, 64.0) != 0.0:
						bad += 1
						print("  fora da grade: ", c.name, " ", sz)
	check(bad == 0, "todo terreno em múltiplos de 64")
	check(scene.get_node_or_null("CeilSegs") != null, "tem teto")

func player_lands() -> void:
	for i in 90:
		await get_tree().physics_frame
	var p := get_tree().get_first_node_in_group("player") as Node2D
	check(p != null and absf(p.global_position.y - 760.0) < 48.0, "player pousa no piso (y=%.0f)" % (p.global_position.y if p else -1.0))

func finish() -> void:
	print("ALL TESTS PASSED" if not fail else "TESTS FAILED")
	get_tree().quit(1 if fail else 0)
