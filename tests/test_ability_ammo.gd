extends Node

func _ready() -> void:
    test_recarga_enche_todas_as_desbloqueadas()
    test_recarga_nao_cria_chave_de_habilidade_nao_desbloqueada()
    test_pickup_recarrega_a_selecionada()
    test_pickup_com_municao_cheia_nao_estoura()
    test_pickup_sem_habilidade_nao_cria_chave()
    test_pickup_reaparece()
    print("ALL TESTS PASSED")
    get_tree().quit(0)

func test_recarga_enche_todas_as_desbloqueadas() -> void:
    GameManager.reset()
    GameManager.unlock_ability("ignarath")
    GameManager.unlock_ability("terragor")
    GameManager.use_ability_ammo("ignarath", 5)
    GameManager.refill_all_ability_ammo()
    assert(GameManager.get_ability_ammo("ignarath") == 8)
    assert(GameManager.get_ability_ammo("terragor") == 8)
    print("PASS: recarga_enche_todas_as_desbloqueadas")

func test_recarga_nao_cria_chave_de_habilidade_nao_desbloqueada() -> void:
    GameManager.reset()
    GameManager.unlock_ability("ignarath")
    GameManager.refill_all_ability_ammo()
    assert(not GameManager.boss_ability_ammo.has("luxar"))
    print("PASS: recarga_nao_cria_chave_fantasma")

func test_pickup_recarrega_a_selecionada() -> void:
    GameManager.reset()
    GameManager.unlock_ability("cryovex")
    GameManager.selected_boss_ability = "cryovex"
    GameManager.use_ability_ammo("cryovex", 10)
    var c := _spawn(Collectible.Type.ABILITY_AMMO)
    c._on_body_entered(_spawn_player())
    assert(GameManager.get_ability_ammo("cryovex") == 15)
    print("PASS: pickup_recarrega_a_selecionada")

func test_pickup_com_municao_cheia_nao_estoura() -> void:
    GameManager.reset()
    GameManager.unlock_ability("cryovex")
    GameManager.selected_boss_ability = "cryovex"
    # Gasta 1 -> 14; o pickup deve parar exatamente no teto (15), sem passar.
    GameManager.use_ability_ammo("cryovex", 1)
    assert(GameManager.get_ability_ammo("cryovex") == 14)
    var c := _spawn(Collectible.Type.ABILITY_AMMO)
    c._on_body_entered(_spawn_player())
    assert(GameManager.get_ability_ammo("cryovex") == 15)
    # Segundo pickup com munição cheia continua em 15.
    var c2 := _spawn(Collectible.Type.ABILITY_AMMO)
    c2._on_body_entered(_spawn_player())
    assert(GameManager.get_ability_ammo("cryovex") == 15)
    print("PASS: pickup_com_municao_cheia_nao_estoura")

func test_pickup_sem_habilidade_nao_cria_chave() -> void:
    GameManager.reset()
    var antes := GameManager.boss_ability_ammo.size()
    var c := _spawn(Collectible.Type.ABILITY_AMMO)
    c._on_body_entered(_spawn_player())
    assert(GameManager.boss_ability_ammo.size() == antes)
    print("PASS: pickup_sem_habilidade_nao_cria_chave")

func test_pickup_reaparece() -> void:
    GameManager.reset()
    GameManager.unlock_ability("cryovex")
    GameManager.selected_boss_ability = "cryovex"
    var c := _spawn(Collectible.Type.ABILITY_AMMO)
    c._on_body_entered(_spawn_player())
    assert(c.is_queued_for_deletion())
    assert(not c._already_collected())
    # Nova entrada na fase: instância nova não é descartada.
    var c2 := _spawn(Collectible.Type.ABILITY_AMMO)
    assert(not c2.is_queued_for_deletion())
    print("PASS: pickup_reaparece")

func _spawn(type: Collectible.Type, props: Dictionary = {}) -> Collectible:
    var scene := load("res://stages/collectible.tscn")
    var c: Collectible = scene.instantiate()
    c.collectible_type = type
    for key in props:
        c.set(key, props[key])
    add_child(c)
    return c

func _spawn_player() -> CharacterBase:
    var scene := load("res://characters/base/character_base.tscn")
    var p: CharacterBase = scene.instantiate()
    add_child(p)
    return p
