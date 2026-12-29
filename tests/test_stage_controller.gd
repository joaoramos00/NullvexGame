extends TestHarness

# StageController e Checkpoint.
#
# O que mudou desde que esta suíte nasceu: `_on_player_died()` virou assíncrono
# — faz `await _fade_to(1.0)` (FADE_DURATION = 0,4s) ANTES de chamar
# `GameManager.lose_life()`. As asserções antigas liam `GameManager.lives` no
# mesmo frame do `died.emit()`, quando o fade mal tinha começado, e falhavam
# por medir cedo demais. Agora esperamos o fade terminar.

## Espera até `cond` virar true, ou desistir. Devolve se conseguiu.
## Melhor que um sleep fixo: não depende do frame rate do headless.
func _await_until(cond: Callable, timeout: float = 3.0) -> bool:
    var waited := 0.0
    while waited < timeout:
        if bool(cond.call()):
            return true
        waited += await _frame_delta()
    return bool(cond.call())

func _frame_delta() -> float:
    var t0 := Time.get_ticks_usec()
    await get_tree().process_frame
    return float(Time.get_ticks_usec() - t0) / 1_000_000.0

func _ready() -> void:
    await test_lose_life_on_player_death()
    await test_no_respawn_when_dead_already()
    await test_died_is_connected_through_the_player_setter()
    test_checkpoint_saves_position()
    test_checkpoint_not_downgraded()
    test_checkpoint_ignores_non_player()
    finish("StageController")

func test_lose_life_on_player_death() -> void:
    GameManager.reset()
    var player := _spawn_player()
    var sc := _spawn_controller(player)
    var initial_lives: int = GameManager.lives
    player.died.emit()
    check_eq(GameManager.lives, initial_lives,
            "a vida NÃO é debitada no mesmo frame (o fade vem antes)")
    var dropped := await _await_until(
            func() -> bool: return GameManager.lives == initial_lives - 1)
    check(dropped, "depois do fade, died debita uma vida")
    sc.queue_free(); player.queue_free()

func test_no_respawn_when_dead_already() -> void:
    GameManager.reset()
    GameManager.lives = 1
    var player := _spawn_player()
    var sc := _spawn_controller(player)
    player.died.emit()
    var zeroed := await _await_until(func() -> bool: return GameManager.lives == 0)
    check(zeroed, "a última vida zera o contador (game over)")
    sc.queue_free(); player.queue_free()

## O controller conecta `died` por property setter, para aguentar player
## spawnado depois. Trocar o player tem de desconectar o antigo — senão a morte
## de um player já descartado ainda debitaria vida.
func test_died_is_connected_through_the_player_setter() -> void:
    GameManager.reset()
    var first := _spawn_player()
    var sc := _spawn_controller(first)
    check(first.died.get_connections().size() == 1, "conecta no player atribuído")
    var second := _spawn_player()
    sc.player = second
    check_eq(first.died.get_connections().size(), 0,
            "desconecta o player anterior ao trocar")
    check_eq(second.died.get_connections().size(), 1, "conecta no player novo")
    sc.queue_free(); first.queue_free(); second.queue_free()

func test_checkpoint_saves_position() -> void:
    StageManager.reset()
    StageManager.spawn_position = Vector2(100, 100)
    var cp := _spawn_checkpoint(1)
    cp.global_position = Vector2(500, 200)
    var player := _spawn_player()
    player.global_position = Vector2(123, 456)   # irrelevante de propósito
    cp._on_body_entered(player)
    check_eq(StageManager.checkpoint_position, Vector2(500, 200),
            "o checkpoint grava a posição DELE, não a do player")
    cp.queue_free(); player.queue_free()

func test_checkpoint_not_downgraded() -> void:
    StageManager.reset()
    StageManager.save_checkpoint(Vector2(1000, 200), 2)
    var cp := _spawn_checkpoint(1)   # índice menor que o atual (2)
    var player := _spawn_player()
    cp._on_body_entered(player)
    check_eq(StageManager.checkpoint_index, 2,
            "checkpoint anterior não rebaixa o progresso")
    cp.queue_free(); player.queue_free()

func test_checkpoint_ignores_non_player() -> void:
    StageManager.reset()
    var cp := _spawn_checkpoint(1)
    var enemy_scene := load("res://characters/enemies/enemy_base.tscn")
    var enemy: EnemyBase = enemy_scene.instantiate()
    add_child(enemy)
    cp._on_body_entered(enemy)
    check_eq(StageManager.checkpoint_index, 0, "inimigo não ativa checkpoint")
    cp.queue_free(); enemy.queue_free()

func _spawn_player() -> CharacterBase:
    var scene := load("res://characters/base/character_base.tscn")
    var p: CharacterBase = scene.instantiate()
    add_child(p)
    return p

func _spawn_controller(player: CharacterBase) -> StageController:
    var scene := load("res://stages/stage_controller.tscn")
    var sc: StageController = scene.instantiate()
    sc.player = player
    add_child(sc)
    return sc

func _spawn_checkpoint(index: int) -> Checkpoint:
    var scene := load("res://stages/checkpoint.tscn")
    var cp: Checkpoint = scene.instantiate()
    cp.checkpoint_index = index
    add_child(cp)
    return cp
