extends Node
# Versões carregadas das 8 habilidades de boss (Nyxal + Braços).

var _fail := false
var _p: Zael
var _enemy: EnemyBase

func _check(cond: bool, msg: String) -> void:
	print(("PASS: " if cond else "FAIL: ") + msg)
	_fail = _fail or not cond

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _count(cls: Variant) -> int:
	var n := 0
	for c in get_children() + _p.get_children():
		if is_instance_of(c, cls):
			n += 1
	return n

func _fresh_enemy(x: float) -> void:
	if is_instance_valid(_enemy):
		_enemy.queue_free()
	_enemy = load("res://characters/enemies/enemy_base.tscn").instantiate()
	_enemy.max_hp = 999
	add_child(_enemy)
	_enemy.current_hp = 999
	_enemy.global_position = Vector2(x, 360)
	_enemy.set_physics_process(false)

func _fire(bid: String) -> bool:
	GameManager.selected_boss_ability = bid
	GameManager.refill_ability_ammo(bid)
	var before := GameManager.get_ability_ammo(bid)
	var ok: bool = _p._use_charged_ability()
	_check(ok and GameManager.get_ability_ammo(bid) == before - 3, "%s: dispara e gasta 3 de munição" % bid)
	return ok

func _ready() -> void:
	GameManager.reset()
	GameManager.set_active_character("nyxal")
	for b in ["ignarath", "cryovex", "voltrix", "gravitus", "galerix", "umbraex", "luxar", "terragor"]:
		GameManager.unlock_ability(b)
	GameManager.set_zael_armor("arms", true)
	var floor_body := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(4000, 64)
	cs.shape = sh
	floor_body.add_child(cs)
	floor_body.position = Vector2(500, 432)
	add_child(floor_body)
	_p = load("res://characters/ranged/nyxal/nyxal.tscn").instantiate()
	add_child(_p)
	_p.global_position = Vector2(300, 360)
	_p.facing_right = true
	await _frames(30)

	_fresh_enemy(380)
	_fire("ignarath")
	_check(_p._is_dashing and _p.is_invincible, "ignarath: investida invulnerável")
	await _frames(10)
	_check(_enemy.current_hp < 999, "ignarath: investida queima o inimigo")
	await _frames(30)

	_fire("cryovex")
	await _frames(2)
	_check(_count(PlayerCharged.IceBlock) == 1, "cryovex: cria bloco de gelo")

	_fresh_enemy(_p.global_position.x + 200)
	_fire("voltrix")
	await _frames(2)
	_check(_enemy.current_hp < 999, "voltrix: raio atinge inimigo visível")

	_fresh_enemy(_p.global_position.x + 260)
	_fire("gravitus")
	await _frames(45)
	_check(_count(PlayerCharged.BlackHole) == 1 and _enemy.current_hp < 999, "gravitus: buraco negro causa dano")

	await _frames(5)
	_fire("galerix")
	_check(_p.velocity.y < -500.0, "galerix: tornado lança a Nyxal para cima")
	await _frames(2)
	_check(_count(PlayerCharged.Tornado) == 1, "galerix: coluna de vento criada")
	await _frames(90)

	_fire("umbraex")
	await _frames(1)
	_check(_count(PlayerShadowKunai) == 8, "umbraex: leque de 8 kunais")

	_fire("luxar")
	_fire("luxar")
	await _frames(1)
	_check(_count(PlayerCharged.SolarShield) == 1, "luxar: um escudo solar por vez")

	_fire("terragor")
	await _frames(1)
	_check(_count(PlayerCharged.StoneQuake) == 2, "terragor: duas ondas de pedra")

	GameManager.boss_ability_ammo["voltrix"] = 2
	GameManager.selected_boss_ability = "voltrix"
	_check(not _p._use_charged_ability(), "sem munição suficiente não dispara carregada")

	# Escudo solar anula projétil hostil.
	var shield := PlayerCharged.SolarShield.new()
	add_child(shield)
	var proj: Area2D = load("res://characters/bosses/boss_projectile.tscn").instantiate()
	proj.projectile_velocity = Vector2.ZERO
	add_child(proj)
	for i in 6:
		await get_tree().physics_frame
		if not is_instance_valid(proj):
			break
		proj.global_position = shield._orbs[0].global_position
	_check(not is_instance_valid(proj), "luxar: escudo anula projétil hostil")

	# Terremoto derruba a parede de entulho da fase 08 de uma vez.
	StageManager.current_stage_id = 8
	var stage: Node = load("res://stages/stage_08/stage_08.tscn").instantiate()
	add_child(stage)
	await get_tree().process_frame
	var wall: Node2D = null
	for c in stage.get_children():
		if c.is_in_group("rubble_wall"):
			wall = c
	var q := PlayerCharged.StoneQuake.new()
	stage.add_child(q)
	q.global_position = Vector2(wall.global_position.x - 200, 800 - 28)
	for i in 50:
		await get_tree().physics_frame
		if not is_instance_valid(wall):
			break
	_check(not is_instance_valid(wall), "terragor: terremoto derruba entulho")

	print("ALL TESTS PASSED" if not _fail else "TESTS FAILED")
	get_tree().quit(1 if _fail else 0)
