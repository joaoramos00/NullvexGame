# tests/test_ability_wall.gd
# AbilityWall: só cede ao poder certo, desbloqueado, no número de acertos pedido.
# NUNCA `assert()`: `_check` conta a falha e imprime `FAIL:`; o exit code sai de `_fail`.
extends Node

var _fail := 0

# Captura erros do motor: a dupla conexao do mesmo callable NAO muda a contagem de
# conexoes (a primeira sobrevive), so deixa um erro no log; este Logger o torna assertavel.
class _ErrCatcher extends Logger:
	var count := 0
	# Conta SO o erro de conexao duplicada; erros alheios nao acusam a guarda.
	func _log_error(_fn: String, _file: String, _l: int, code: String, rationale: String, _e: bool, _t: int, _bt: Array) -> void:
		if code.contains("already connected") or rationale.contains("already connected"):
			count += 1

func _check(cond: bool, msg: String) -> bool:
	if cond:
		print("PASS: ", msg)
	else:
		print("FAIL: ", msg)
		_fail += 1
	return cond

func _spawn(ability: String, hits: int = 1) -> AbilityWall:
	var w := AbilityWall.new()
	w.required_ability = ability
	w.hits_required = hits
	add_child(w)
	return w

func _ready() -> void:
	test_poder_certo_abre()
	test_poder_errado_nao_abre()
	test_habilidade_trancada_nao_abre()
	test_tiro_comum_nao_abre()
	test_tres_acertos()
	test_acerto_errado_nao_conta()
	test_emite_uma_vez()
	await test_some_sob_bot()
	await test_projetil_real_abre()
	await test_projetil_real_abre_sem_detector_previo()
	if _fail > 0:
		print("FAILED: %d" % _fail)
		get_tree().quit(1)
		return
	print("ALL TESTS PASSED")
	get_tree().quit(0)

func test_poder_certo_abre() -> void:
	GameManager.reset()
	GameManager.unlock_ability("cryovex")
	var w := _spawn("cryovex")
	_check(w.try_destroy("cryovex") == true, "poder certo abre")
	_check(w.is_queued_for_deletion(), "poder certo: a parede some")
	_check(w.is_in_group("ability_wall"), "grupo ability_wall")
	_check(not w.is_in_group("ability_gate"), "nao esta no grupo ability_gate")

func test_poder_errado_nao_abre() -> void:
	# CONTROLE NEGATIVO: poder errado NÃO abre (senão vira CrackedWall de novo).
	GameManager.reset()
	GameManager.unlock_ability("cryovex")
	GameManager.unlock_ability("galerix")   # o errado TAMBÉM está desbloqueado
	var w := _spawn("cryovex")
	_check(w.try_destroy("galerix") == false, "poder errado nao abre")
	_check(not w.is_queued_for_deletion(), "poder errado: a parede segue de pe")
	w.queue_free()

func test_habilidade_trancada_nao_abre() -> void:
	GameManager.reset()
	var w := _spawn("cryovex")
	_check(w.try_destroy("cryovex") == false, "habilidade trancada nao abre")
	_check(not w.is_queued_for_deletion(), "habilidade trancada: a parede segue de pe")
	w.queue_free()

func test_tiro_comum_nao_abre() -> void:
	GameManager.reset()
	GameManager.unlock_ability("cryovex")
	var w := _spawn("cryovex")
	_check(w.try_destroy("") == false, "tiro comum nao abre")
	w.queue_free()

func test_tres_acertos() -> void:
	GameManager.reset()
	GameManager.unlock_ability("cryovex")
	var w := _spawn("cryovex", 3)
	_check(w.try_destroy("cryovex") == false, "1 de 3 nao abre")
	_check(not w.is_queued_for_deletion(), "1 de 3: segue de pe")
	_check(w.try_destroy("cryovex") == false, "2 de 3 nao abre")
	_check(not w.is_queued_for_deletion(), "2 de 3: segue de pe")
	_check(w.try_destroy("cryovex") == true, "3 de 3 abre")
	_check(w.is_queued_for_deletion(), "3 de 3: some")

func test_acerto_errado_nao_conta() -> void:
	GameManager.reset()
	GameManager.unlock_ability("cryovex")
	GameManager.unlock_ability("galerix")
	var w := _spawn("cryovex", 2)
	w.try_destroy("galerix")
	w.try_destroy("galerix")
	_check(w.try_destroy("cryovex") == false, "acertos errados nao somam: 1 certo de 2 nao abre")
	_check(w.try_destroy("cryovex") == true, "2 certos de 2 abrem")

func test_emite_uma_vez() -> void:
	GameManager.reset()
	GameManager.unlock_ability("cryovex")
	var w := _spawn("cryovex", 2)
	var n := [0]
	w.wall_destroyed.connect(func() -> void: n[0] += 1)
	w.try_destroy("cryovex")
	_check(n[0] == 0, "wall_destroyed nao emite antes do limiar")
	w.try_destroy("cryovex")
	w.try_destroy("cryovex")
	_check(n[0] == 1, "wall_destroyed emite 1 vez (veio %d)" % n[0])

func test_some_sob_bot() -> void:
	GameManager.reset()
	DebugBoot.bot_enabled = true
	var w := _spawn("cryovex")
	var ctl_off := _spawn("cryovex")   # nasce sob bot também; ambos devem sumir
	_check(not w.is_queued_for_deletion(), "sob bot: ainda nao enfileirada logo apos _ready (deferido)")
	await get_tree().process_frame
	_check(not is_instance_valid(w) or w.is_queued_for_deletion(), "some sob DebugBoot.bot_enabled")
	_check(not is_instance_valid(ctl_off) or ctl_off.is_queued_for_deletion(), "some sob bot (segunda)")
	DebugBoot.bot_enabled = false
	# Controle: fora do bot a parede NÃO some sozinha.
	var w2 := _spawn("cryovex")
	await get_tree().process_frame
	_check(is_instance_valid(w2) and not w2.is_queued_for_deletion(), "fora do bot a parede permanece")
	w2.queue_free()

func test_projetil_real_abre() -> void:
	# Detector montado ANTES de entrar na árvore (a guarda is_connected).
	GameManager.reset()
	GameManager.unlock_ability("cryovex")
	var w := AbilityWall.new()
	w.required_ability = "cryovex"
	w.global_position = Vector2(500.0, 0.0)
	w._ensure_shapes()
	var det := w.get_node("HitDetector") as Area2D
	det.area_entered.connect(w._on_hit)
	var catcher := _ErrCatcher.new()
	OS.add_logger(catcher)
	add_child(w)
	OS.remove_logger(catcher)
	_check(catcher.count == 0, "montar com detector pre-ligado nao gera erro de conexao duplicada (guarda is_connected)")
	# Pino barato, NAO detecta a guarda ausente: o Godot recusa a duplicata e mantem uma conexao,
	# entao a contagem fica 1 com ou sem a guarda. Quem detecta e o _ErrCatcher acima.
	_check(det.area_entered.get_connections().size() == 1, "detector tem exatamente 1 conexao a _on_hit")
	_check(det.collision_layer == 0, "detector: collision_layer == 0")
	_check(det.collision_mask == 8, "detector: collision_mask == 8")
	var p: Area2D = load("res://characters/ranged/player_ice_arrow.gd").new()
	p.set("dir", 1.0)
	p.global_position = Vector2(500.0, 0.0)
	add_child(p)
	for i in 6:
		await get_tree().physics_frame
	_check(not is_instance_valid(w) or w.is_queued_for_deletion(), "projetil real do poder certo abre (detector pre-ligado)")
	if is_instance_valid(w):
		w.queue_free()
	if is_instance_valid(p):
		p.queue_free()

func test_projetil_real_abre_sem_detector_previo() -> void:
	# Modo de falha real do projeto: add_child ANTES de existir HitDetector.
	GameManager.reset()
	GameManager.unlock_ability("cryovex")
	var w := AbilityWall.new()
	w.required_ability = "cryovex"
	w.global_position = Vector2(500.0, 0.0)
	add_child(w)
	var p: Area2D = load("res://characters/ranged/player_ice_arrow.gd").new()
	p.set("dir", 1.0)
	p.global_position = Vector2(500.0, 0.0)
	add_child(p)
	for i in 6:
		await get_tree().physics_frame
	_check(not is_instance_valid(w) or w.is_queued_for_deletion(), "projetil real abre parede sem detector previo")
	if is_instance_valid(w):
		w.queue_free()
	if is_instance_valid(p):
		p.queue_free()
