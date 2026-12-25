# tests/test_ability_gate.gd
# AbilityGate: só abre com o projétil da habilidade exigida, e só com ela
# desbloqueada. Segue o padrão de falha de `test_shaft_dims.gd`/`test_shaft_camera.gd`:
# NUNCA `assert()`. Um assert que falha dentro de uma função de teste não impede
# `_ready` de seguir imprimindo o marcador de sucesso e sair com 0 — o teste
# reportava PASS com o sujeito inteiro quebrado. `_check` conta a falha, imprime
# `FAIL:` e deixa os casos restantes rodarem; o exit code sai de `_fail`.
extends Node

const PROJECTILES := {
	"ignarath": "res://characters/ranged/player_fire_wave.gd",
	"cryovex": "res://characters/ranged/player_ice_arrow.gd",
	"voltrix": "res://characters/ranged/player_thunder_bolt.gd",
	"gravitus": "res://characters/ranged/player_gravity_missile.gd",
	"galerix": "res://characters/ranged/player_wind_gust.gd",
	"umbraex": "res://characters/ranged/player_shadow_kunai.gd",
	"luxar": "res://characters/ranged/player_solar_corona.gd",
	"terragor": "res://characters/ranged/player_stone_shard.gd",
}

var _fail := 0

func _check(cond: bool, msg: String) -> bool:
	if cond:
		print("PASS: ", msg)
	else:
		print("FAIL: ", msg)
		_fail += 1
	return cond

func _ready() -> void:
	test_abre_com_a_habilidade_certa()
	test_nao_abre_com_habilidade_errada()
	test_nao_abre_com_tiro_comum()
	test_nao_abre_sem_desbloqueio()
	test_tiro_perfurante_nao_destroi_duas_vezes()
	await test_some_no_modo_bot()
	await test_projeteis_abrem()
	await test_projetil_errado_nao_abre()
	if _fail > 0:
		print("FAILED: %d" % _fail)
		get_tree().quit(1)
		return
	print("ALL TESTS PASSED")
	get_tree().quit(0)

func _spawn_gate(ability: String) -> AbilityGate:
	var g := AbilityGate.new()
	g.required_ability = ability
	add_child(g)
	return g

func test_abre_com_a_habilidade_certa() -> void:
	for id: String in GameManager.ABILITY_ORDER.slice(1):
		GameManager.reset()
		GameManager.unlock_ability(id)
		var g := _spawn_gate(id)
		var opened := g.try_destroy(id)
		_check(opened, "abre_com_a_habilidade_certa: %s devolve true" % id)
		_check(g.is_queued_for_deletion(),
			"abre_com_a_habilidade_certa: %s some do mundo" % id)
		if not g.is_queued_for_deletion():
			g.queue_free()

func test_nao_abre_com_habilidade_errada() -> void:
	GameManager.reset()
	GameManager.unlock_ability("terragor")
	GameManager.unlock_ability("cryovex")
	var g := _spawn_gate("terragor")
	_check(g.try_destroy("cryovex") == false, "nao_abre_com_habilidade_errada: devolve false")
	_check(not g.is_queued_for_deletion(), "nao_abre_com_habilidade_errada: portao segue de pe")
	g.queue_free()

func test_nao_abre_com_tiro_comum() -> void:
	GameManager.reset()
	GameManager.unlock_ability("terragor")
	var g := _spawn_gate("terragor")
	_check(g.try_destroy("") == false, "nao_abre_com_tiro_comum: devolve false")
	_check(not g.is_queued_for_deletion(), "nao_abre_com_tiro_comum: portao segue de pe")
	g.queue_free()

func test_nao_abre_sem_desbloqueio() -> void:
	GameManager.reset()
	var g := _spawn_gate("terragor")
	_check(g.try_destroy("terragor") == false, "nao_abre_sem_desbloqueio: devolve false")
	_check(not g.is_queued_for_deletion(), "nao_abre_sem_desbloqueio: portao segue de pe")
	g.queue_free()

func test_tiro_perfurante_nao_destroi_duas_vezes() -> void:
	GameManager.reset()
	GameManager.unlock_ability("terragor")
	var g := _spawn_gate("terragor")
	var emitidos := [0]
	g.gate_destroyed.connect(func() -> void: emitidos[0] += 1)
	g.try_destroy("terragor")
	g.try_destroy("terragor")
	_check(emitidos[0] == 1,
		"tiro_perfurante_nao_destroi_duas_vezes: 1 emissao (veio %d)" % emitidos[0])

func test_some_no_modo_bot() -> void:
	DebugBoot.bot_enabled = true
	var g := _spawn_gate("terragor")
	await get_tree().process_frame
	_check(not is_instance_valid(g) or g.is_queued_for_deletion(), "some_no_modo_bot")
	DebugBoot.bot_enabled = false

# Coloca o projétil de verdade sobre o portão e deixa a física detectar.
func _fire(id: String, gate_ability: String, unlock: bool) -> bool:
	GameManager.reset()
	if unlock:
		GameManager.unlock_ability(gate_ability)
	var g := _spawn_gate(gate_ability)
	g.global_position = Vector2(500.0, 0.0)
	var p: Area2D = load(PROJECTILES[id]).new()
	p.set("dir", 1.0)
	p.global_position = Vector2(500.0, 0.0)
	add_child(p)
	for i in 6:
		await get_tree().physics_frame
	var opened := not is_instance_valid(g) or g.is_queued_for_deletion()
	if is_instance_valid(g):
		g.queue_free()
	if is_instance_valid(p):
		p.queue_free()
	return opened

# Um caso que falha NÃO pode abortar os outros sete: com `assert` o primeiro
# projétil quebrado matava a corrotina e os demais nem rodavam.
func test_projeteis_abrem() -> void:
	for id: String in PROJECTILES:
		var opened: bool = await _fire(id, id, true)
		_check(opened, "projetil_%s_abre" % id)

func test_projetil_errado_nao_abre() -> void:
	var opened: bool = await _fire("cryovex", "terragor", true)
	_check(not opened, "projetil_errado_nao_abre")
