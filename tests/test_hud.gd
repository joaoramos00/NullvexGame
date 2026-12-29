extends TestHarness

# HUD.
#
# O que mudou desde que esta suíte nasceu: a barra de HP virou um `Control`
# próprio (`ui/hp_bar.gd`), desenhado em segmentos no estilo MMX. Ela não é mais
# um `ProgressBar`, então não tem `.value`; o estado vive em `current_hp`/
# `max_hp` e entra por `set_hp()`. O `_hp_label` numérico deixou de existir, e
# o contador de vidas passou de "LIVES: 2" para "x 2". As asserções antigas
# liam a API velha e explodiam com "Invalid access to property 'value'".

func _ready() -> void:
    await test_hp_bar_updates()
    await test_hp_bar_clamps_at_zero()
    await test_lives_label_updates()
    await test_ability_label_updates()
    finish("HUD")

func _spawn_hud() -> CanvasLayer:
    var hud: CanvasLayer = load("res://ui/hud.tscn").instantiate()
    add_child(hud)
    await get_tree().process_frame   # deixa os @onready resolverem
    return hud

func test_hp_bar_updates() -> void:
    GameManager.reset()
    var hud := await _spawn_hud()
    var player: CharacterBase = load("res://characters/base/character_base.tscn").instantiate()
    add_child(player)
    hud.connect_to_player(player)
    check_eq(hud._hp_bar.current_hp, player.max_hp, "a barra começa cheia")
    # Dano de 1, não um número fixo grande: GameManager.BASE_HP é 14, então
    # 30 de dano matava o player e a barra media a morte, não o dano.
    player.take_damage(1)
    check_eq(hud._hp_bar.current_hp, player.max_hp - 1,
            "a barra acompanha o dano do player")
    check_eq(hud._hp_bar.max_hp, player.max_hp, "a barra conhece o HP máximo")
    player.queue_free()
    hud.queue_free()

## A barra desenha a fração cheia/vazia — HP 0 não pode virar divisão por zero
## nem segmento aceso.
func test_hp_bar_clamps_at_zero() -> void:
    var hud := await _spawn_hud()
    hud._hp_bar.set_hp(0, 100)
    check_eq(hud._hp_bar.current_hp, 0, "aceita HP 0")
    hud._hp_bar.set_hp(0, 0)
    check_eq(hud._hp_bar.max_hp, 0, "aceita max_hp 0 sem quebrar")
    hud.queue_free()

func test_lives_label_updates() -> void:
    GameManager.reset()
    var hud := await _spawn_hud()
    var before: int = GameManager.lives
    GameManager.lose_life()
    check_eq(hud._lives_label.text, "x %d" % (before - 1),
            "o contador de vidas segue o GameManager")
    hud.queue_free()

func test_ability_label_updates() -> void:
    GameManager.reset()
    var hud := await _spawn_hud()
    check_eq(hud._ability_label.text, "SINGLE", "mostra o tiro ativo em maiúsculas")
    hud.queue_free()
