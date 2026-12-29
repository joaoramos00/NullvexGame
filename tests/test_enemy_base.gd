extends TestHarness

# HP e i-frames do EnemyBase.
#
# As asserções NÃO usam mais números de dano fixos: o grunt base tem
# `max_hp = 2` (era muito maior quando esta suíte nasceu), então `take_damage(10)`
# matava o inimigo e os testes de dano parcial e de invencibilidade mediam a
# morte, não o que diziam medir. Agora o dano sai do próprio `max_hp`, então
# rebalancear o inimigo não quebra o teste de novo.

func _ready() -> void:
    test_initial_hp()
    test_take_damage()
    test_invincibility_after_hit()
    test_death_on_lethal_damage()
    test_no_damage_when_dead()
    finish("EnemyBase")

func test_initial_hp() -> void:
    var enemy := _spawn()
    check_eq(enemy.current_hp, enemy.max_hp, "nasce com o HP cheio")
    check(not enemy.is_dead, "nasce vivo")
    enemy.queue_free()

## Dano NÃO letal tira exatamente o que mandou. 1 de dano é sempre não letal
## porque `_spawn_tanky` garante `max_hp >= 2`.
func test_take_damage() -> void:
    var enemy := _spawn_tanky()
    var before: int = enemy.current_hp
    enemy.take_damage(1)
    check_eq(enemy.current_hp, before - 1, "take_damage(1) tira 1 de HP")
    check(not enemy.is_dead, "dano não letal não mata")
    enemy.queue_free()

## O segundo golpe dentro da janela de i-frames é ignorado.
func test_invincibility_after_hit() -> void:
    var enemy := _spawn_tanky()
    var before: int = enemy.current_hp
    enemy.take_damage(1)
    # EnemyBase guarda os i-frames em `_invincible` (privado) — não herda
    # CharacterBase, então não existe `is_invincible` aqui.
    check(enemy._invincible, "fica invencível depois de levar dano")
    enemy.take_damage(1)   # barrado pelos i-frames
    check_eq(enemy.current_hp, before - 1, "2º golpe nos i-frames não tira HP")
    enemy.queue_free()

func test_death_on_lethal_damage() -> void:
    var enemy := _spawn()
    var died_flag := [false]   # Array capturado por referência no lambda
    enemy.died.connect(func() -> void: died_flag[0] = true)
    enemy.take_damage(enemy.max_hp)
    check(enemy.is_dead, "dano letal mata")
    check_eq(enemy.current_hp, 0, "HP trava em 0, não fica negativo")
    check(died_flag[0], "emite died")
    enemy.queue_free()

func test_no_damage_when_dead() -> void:
    var enemy := _spawn()
    enemy.take_damage(enemy.max_hp)
    check(enemy.is_dead, "morreu")
    # queue_free é deferido, então o nó ainda responde
    enemy.take_damage(999)   # tem de ser ignorado
    check_eq(enemy.current_hp, 0, "morto não leva mais dano")
    enemy.queue_free()

func _spawn() -> EnemyBase:
    var scene := load("res://characters/enemies/enemy_base.tscn")
    var enemy: EnemyBase = scene.instantiate()
    add_child(enemy)
    return enemy

## Inimigo com HP suficiente para sobreviver a 1 de dano, qualquer que seja o
## balanceamento do grunt base.
func _spawn_tanky() -> EnemyBase:
    var enemy := _spawn()
    if enemy.max_hp < 2:
        enemy.max_hp = 2
        enemy.current_hp = 2
    return enemy
