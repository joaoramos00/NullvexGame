extends TestHarness

# Zael — o personagem de backup. Projétil, níveis de carga e o SpriteFrames.
#
# A contagem de `jump` estava travada em 9, de quando a arte vinha de
# `ZaelJump.png`; hoje ele monta 4 quadros de `ZaelJump_new.png`. Como um
# `assert` que falha aborta a função inteira, os checks de `shoot_1/2/3` logo
# abaixo nunca chegavam a rodar — a suíte estava verificando menos do que
# parecia. Agora a contagem esperada vem de uma tabela única e nenhum check
# interrompe os outros.

# Quadros que `Zael._setup_sprite_frames()` monta de fato, por animação.
# Se regerar a arte do Zael com outra contagem, ajuste AQUI.
const EXPECTED_FRAMES := {
    "idle": 8, "run": 6, "jump": 4,
    "shoot_1": 1, "shoot_2": 2, "shoot_3": 3,
    "dash": 2, "wall_slide": 2, "hurt": 3, "death": 6,
    "run_shoot": 9, "jump_shoot": 2, "dash_shoot": 2,
}

func _ready() -> void:
    await test_bullet_properties()
    test_charge_levels()
    await test_zael_animations()
    finish("Zael")

func test_bullet_properties() -> void:
    var scene := load("res://characters/ranged/zael_bullet.tscn")
    var bullet = scene.instantiate()
    add_child(bullet)
    bullet.damage = 12
    bullet.direction = -1.0
    check_eq(bullet.damage, 12, "damage deve ser 12")
    check_eq(bullet.direction, -1.0, "direction deve ser -1.0")
    check_eq(bullet.SPEED, 500.0, "SPEED deve ser 500.0")
    bullet.queue_free()

func test_charge_levels() -> void:
    check_eq(Zael.get_charge_level(0.0), 1, "L1: timer 0.0")
    check_eq(Zael.get_charge_level(0.39), 1, "L1: timer 0.39")
    check_eq(Zael.get_charge_level(0.4), 2, "L2: timer 0.4")
    check_eq(Zael.get_charge_level(1.19), 2, "L2: timer 1.19")
    check_eq(Zael.get_charge_level(1.2), 3, "L3: timer 1.2")
    check_eq(Zael.get_charge_level(2.0), 3, "L3: timer 2.0")

func test_zael_animations() -> void:
    var zael = load("res://characters/ranged/zael.tscn").instantiate()
    add_child(zael)
    await get_tree().process_frame
    var sf: SpriteFrames = zael.get_node("AnimatedSprite2D").sprite_frames
    if not check(sf != null, "Zael monta um SpriteFrames"):
        zael.queue_free()
        return
    check(not sf.has_animation("walk"), "Zael não deve ter animação 'walk'")
    for anim: String in EXPECTED_FRAMES:
        if not check(sf.has_animation(anim), "Zael deve ter animação '%s'" % anim):
            continue
        check_eq(sf.get_frame_count(anim), int(EXPECTED_FRAMES[anim]),
                "contagem de quadros de '%s'" % anim)
    # Nada de quadro vazio: uma anim registrada sem frame some em silêncio na
    # tela. "default" fica de fora porque `SpriteFrames.new()` já nasce com ela
    # vazia e o Zael, ao contrário da Nyxal, não a remove — inofensiva (nunca é
    # tocada), mas é lixo que o SpriteFrames carrega.
    for anim: String in sf.get_animation_names():
        if anim == "default":
            continue
        check(sf.get_frame_count(anim) > 0, "'%s' tem pelo menos 1 quadro" % anim)
    check(sf.has_animation("default") and sf.get_frame_count("default") == 0,
            "a anim 'default' vazia do SpriteFrames segue aí, sem uso")
    zael.queue_free()
