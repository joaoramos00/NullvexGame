extends Node

var _fail := false

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: ", msg)
	else:
		print("FAIL: ", msg)
		_fail = true

func _bullets() -> Array:
	var out := []
	for n in get_children():
		if n is ZaelBullet:
			out.append(n)
	return out

func _clear_bullets() -> void:
	for b in _bullets():
		remove_child(b)
		b.free()

func _ready() -> void:
	GameManager.reset()
	GameManager.set_active_character("nyxal")
	_check(GameManager.get_active_armor() == GameManager.zael_armor, "nyxal usa armadura do Zael")

	GameManager.unlock_zael_shot("laser")
	GameManager.zael_selected_shot = "single"
	GameManager.cycle_zael_shot(1)
	_check(GameManager.zael_selected_shot == "laser", "cycle pula tiros não coletados")
	GameManager.cycle_zael_shot(1)
	_check(GameManager.zael_selected_shot == "single", "cycle volta ao single")

	var p: Zael = load("res://characters/ranged/nyxal/nyxal.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame

	var hp := p.current_hp
	p.take_damage(4)
	_check(p.current_hp == hp - 4, "sem torso: dano cheio")
	p.is_invincible = false
	GameManager.set_zael_armor("torso", true)
	hp = p.current_hp
	p.take_damage(4)
	_check(p.current_hp == hp - 2, "torso: metade do dano")

	_check(not p._can_air_walk(), "sem pernas não anda no ar")

	GameManager.unlock_zael_shot("spread")
	GameManager.zael_selected_shot = "spread"
	p.facing_right = true
	p._fire(1)
	var bs := _bullets()
	_check(bs.size() == 2 and bs[0].direction == -bs[1].direction, "spread dispara pros dois lados")
	_clear_bullets()

	GameManager.zael_selected_shot = "laser"
	p._fire(1)
	bs = _bullets()
	_check(bs.size() == 1 and bs[0].pierce == 1, "laser atravessa 1")
	_clear_bullets()

	GameManager.unlock_zael_shot("cannon")
	GameManager.zael_selected_shot = "cannon"
	p._fire(2)
	bs = _bullets()
	_check(bs.size() == 1 and bs[0].damage > Zael.BULLET_DAMAGE[2] and bs[0].lifetime > 0.0, "cannon: dano alto, alcance curto")
	_clear_bullets()

	for piece in ["helmet", "arms", "legs"]:
		GameManager.set_zael_armor(piece, true)
	GameManager.zael_selected_shot = "single"
	p._fire(1)
	bs = _bullets()
	_check(bs.size() == 1 and bs[0].pierce == -1, "armadura completa: Nova Buster atravessa tudo")
	_clear_bullets()

	var lives := GameManager.lives
	GameManager.collect_life_up(3)
	GameManager.collect_life_up(3)
	_check(GameManager.lives == lives + 1, "1UP soma vida uma vez por fase")

	print("ALL TESTS PASSED" if not _fail else "TESTS FAILED")
	get_tree().quit(1 if _fail else 0)
