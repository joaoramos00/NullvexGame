# tests/test_ability_ammo.gd
# Munição de habilidade de boss: recarga de fase e colectável ABILITY_AMMO.
# Segue o padrão de falha de `test_shaft_dims.gd`/`test_shaft_camera.gd`: NUNCA
# `assert()`. Um assert que falha dentro de uma função de teste não impede
# `_ready` de seguir imprimindo o marcador de sucesso e sair com 0 — o teste
# reportava PASS com `refill_all_ability_ammo` destripado. `_check` conta a
# falha, imprime `FAIL:` e deixa os casos restantes rodarem; o exit code sai de
# `_fail`.
extends Node

var _fail := 0
# Nós criados por `_spawn`/`_spawn_player`; liberados no fim de cada caso (sem
# isso o ObjectDB acusa nós vazados na saída).
var _spawned: Array[Node] = []

func _cleanup() -> void:
    for n in _spawned:
        if is_instance_valid(n):
            n.free()
    _spawned.clear()

func _check(cond: bool, msg: String) -> bool:
    if cond:
        print("PASS: ", msg)
    else:
        print("FAIL: ", msg)
        _fail += 1
    return cond

func _ready() -> void:
    # O pickup toca SFX; um stream ainda tocando na saída vaza AudioStreamMP3 e
    # playbacks no ObjectDB. Este teste não mede áudio, e play_sfx(null) é no-op.
    AudioLibrary.sfx_collectible = null
    test_recarga_enche_todas_as_desbloqueadas()
    _cleanup()
    test_recarga_nao_cria_chave_de_habilidade_nao_desbloqueada()
    _cleanup()
    test_pickup_recarrega_a_selecionada()
    _cleanup()
    test_pickup_com_municao_cheia_nao_estoura()
    _cleanup()
    test_pickup_sem_habilidade_nao_cria_chave()
    _cleanup()
    test_pickup_reaparece()
    _cleanup()
    if _fail > 0:
        print("FAILED: %d" % _fail)
        get_tree().quit(1)
        return
    print("ALL TESTS PASSED")
    get_tree().quit(0)

func test_recarga_enche_todas_as_desbloqueadas() -> void:
    GameManager.reset()
    GameManager.unlock_ability("ignarath")
    GameManager.unlock_ability("terragor")
    GameManager.use_ability_ammo("ignarath", 5)
    GameManager.refill_all_ability_ammo()
    _check(GameManager.get_ability_ammo("ignarath") == 8,
        "recarga_enche_todas: ignarath em 8 (veio %d)" % GameManager.get_ability_ammo("ignarath"))
    _check(GameManager.get_ability_ammo("terragor") == 8,
        "recarga_enche_todas: terragor em 8 (veio %d)" % GameManager.get_ability_ammo("terragor"))

func test_recarga_nao_cria_chave_de_habilidade_nao_desbloqueada() -> void:
    GameManager.reset()
    GameManager.unlock_ability("ignarath")
    GameManager.refill_all_ability_ammo()
    _check(not GameManager.boss_ability_ammo.has("luxar"), "recarga_nao_cria_chave_fantasma")

func test_pickup_recarrega_a_selecionada() -> void:
    GameManager.reset()
    GameManager.unlock_ability("cryovex")
    GameManager.selected_boss_ability = "cryovex"
    GameManager.use_ability_ammo("cryovex", 10)
    var c := _spawn(Collectible.Type.ABILITY_AMMO)
    c._on_body_entered(_spawn_player())
    _check(GameManager.get_ability_ammo("cryovex") == 15,
        "pickup_recarrega_a_selecionada: 15 (veio %d)" % GameManager.get_ability_ammo("cryovex"))

func test_pickup_com_municao_cheia_nao_estoura() -> void:
    GameManager.reset()
    GameManager.unlock_ability("cryovex")
    GameManager.selected_boss_ability = "cryovex"
    # Gasta 1 -> 14; o pickup deve parar exatamente no teto (15), sem passar.
    GameManager.use_ability_ammo("cryovex", 1)
    _check(GameManager.get_ability_ammo("cryovex") == 14,
        "municao_cheia: gasto de 1 deixa 14 (veio %d)" % GameManager.get_ability_ammo("cryovex"))
    var c := _spawn(Collectible.Type.ABILITY_AMMO)
    c._on_body_entered(_spawn_player())
    _check(GameManager.get_ability_ammo("cryovex") == 15,
        "municao_cheia: pickup para no teto 15 (veio %d)" % GameManager.get_ability_ammo("cryovex"))
    # Segundo pickup com munição cheia continua em 15.
    var c2 := _spawn(Collectible.Type.ABILITY_AMMO)
    c2._on_body_entered(_spawn_player())
    _check(GameManager.get_ability_ammo("cryovex") == 15,
        "municao_cheia: 2o pickup segue em 15 (veio %d)" % GameManager.get_ability_ammo("cryovex"))

func test_pickup_sem_habilidade_nao_cria_chave() -> void:
    GameManager.reset()
    var antes := GameManager.boss_ability_ammo.size()
    var c := _spawn(Collectible.Type.ABILITY_AMMO)
    c._on_body_entered(_spawn_player())
    _check(GameManager.boss_ability_ammo.size() == antes, "pickup_sem_habilidade_nao_cria_chave")

func test_pickup_reaparece() -> void:
    GameManager.reset()
    GameManager.unlock_ability("cryovex")
    GameManager.selected_boss_ability = "cryovex"
    var c := _spawn(Collectible.Type.ABILITY_AMMO)
    c._on_body_entered(_spawn_player())
    _check(c.is_queued_for_deletion(), "pickup_reaparece: a instancia coletada some")
    _check(not c._already_collected(), "pickup_reaparece: nao fica marcado como coletado")
    # Nova entrada na fase: instância nova não é descartada.
    var c2 := _spawn(Collectible.Type.ABILITY_AMMO)
    _check(not c2.is_queued_for_deletion(), "pickup_reaparece: instancia nova sobrevive")

func _spawn(type: Collectible.Type, props: Dictionary = {}) -> Collectible:
    var scene := load("res://stages/collectible.tscn")
    var c: Collectible = scene.instantiate()
    c.collectible_type = type
    for key in props:
        c.set(key, props[key])
    add_child(c)
    _spawned.append(c)
    return c

func _spawn_player() -> CharacterBase:
    var scene := load("res://characters/base/character_base.tscn")
    var p: CharacterBase = scene.instantiate()
    add_child(p)
    _spawned.append(p)
    return p
