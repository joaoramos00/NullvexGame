# tests/test_ammo_cap.gd
# AMMO_CAP: teto de munição concentrado em get_ability_max_ammo(), bônus por
# fase (sem fazenda), save/load e save antigo. NUNCA `assert()` (ver
# test_ability_ammo.gd): `_check` conta a falha e o exit code sai de `_fail`.
# Cada caso monta o próprio estado (reset + save explícito) — não herda do anterior.
extends Node

var _fail := 0
var _real_before: Variant = null

func _check(cond: bool, msg: String) -> bool:
    if cond:
        print("PASS: ", msg)
    else:
        print("FAIL: ", msg)
        _fail += 1
    return cond

func _ready() -> void:
    _real_before = _real_save_snapshot()
    GameManager.save_path = TEST_SAVE
    _case_ceiling_and_per_stage()
    _case_refill_use()
    _case_collectible()
    _case_roundtrip()
    _case_legacy_save()
    _check(_real_save_snapshot() == _real_before, "save real intocado (save_path redirecionado)")
    GameManager.delete_save()
    GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
    GameManager.reset()
    if _fail == 0:
        print("ALL TESTS PASSED")
    else:
        print("FAILED: ", _fail)
    get_tree().quit(1 if _fail > 0 else 0)

const TEST_SAVE := "user://test_ammo_cap.json"
const REAL_SAVE := GameManager.DEFAULT_SAVE_PATH

# Foto do save real (conteudo, ou null se nao existe) — so lido, nunca escrito.
func _real_save_snapshot() -> Variant:
    if not FileAccess.file_exists(REAL_SAVE):
        return null
    var f := FileAccess.open(REAL_SAVE, FileAccess.READ)
    var t := f.get_as_text()
    f.close()
    return t

func _case_ceiling_and_per_stage() -> void:
    GameManager.reset()
    _check(GameManager.get_ability_max_ammo("ignarath") == 8, "teto base ignarath 8")
    _check(GameManager.get_ability_max_ammo("cryovex") == 15, "teto base cryovex 15")
    _check(GameManager.get_ability_max_ammo("desconhecida") == 10, "id desconhecido: base 10")
    GameManager.collect_ammo_cap(3)
    _check(GameManager.get_ability_max_ammo("ignarath") == 9, "ignarath 9 com 1 cap")
    _check(GameManager.get_ability_max_ammo("cryovex") == 16, "cryovex 16 com 1 cap")
    GameManager.collect_ammo_cap(3)
    _check(GameManager.get_ability_max_ammo("ignarath") == 9, "mesma fase nao conta duas vezes")
    _check(GameManager.ammo_cap_bonus == 1, "bonus segue 1 apos repetir a fase")
    GameManager.collect_ammo_cap(5)
    _check(GameManager.ammo_cap_bonus == 2, "outra fase soma")

func _case_refill_use() -> void:
    GameManager.reset()
    GameManager.collect_ammo_cap(3)
    GameManager.unlock_ability("ignarath")
    _check(GameManager.get_ability_ammo("ignarath") == 9, "unlock enche ate 9")
    GameManager.refill_ability_ammo("ignarath")
    _check(GameManager.get_ability_ammo("ignarath") == 9, "refill enche ate 9")
    _check(GameManager.use_ability_ammo("ignarath", 9) == true, "gasta os 9")
    _check(GameManager.get_ability_ammo("ignarath") == 0, "zerou em 0")
    _check(GameManager.use_ability_ammo("ignarath", 1) == false, "gasto com 0 recusado")
    _check(GameManager.get_ability_ammo("ignarath") == 0, "segue 0, nunca negativo")
    # default de get_ability_ammo (sem chave no dicionario) tambem passa pelo teto
    GameManager.boss_ability_ammo.erase("ignarath")
    _check(GameManager.get_ability_ammo("ignarath") == 9, "default sem chave = teto com bonus")

func _case_collectible() -> void:
    GameManager.reset()
    var scene := load("res://stages/collectible.tscn")
    var c: Collectible = scene.instantiate()
    c.collectible_type = Collectible.Type.AMMO_CAP
    c.stage_id = 4
    add_child(c)
    c._collect()
    _check(GameManager.ammo_cap_bonus == 1 and GameManager.collected_ammo_caps.has(4), "Collectible AMMO_CAP coleta")
    var c2: Collectible = scene.instantiate()
    c2.collectible_type = Collectible.Type.AMMO_CAP
    c2.stage_id = 4
    add_child(c2)
    _check(c2.is_queued_for_deletion(), "AMMO_CAP ja coletado some ao reentrar")
    c.free()
    c2.free()

func _case_roundtrip() -> void:
    GameManager.reset()
    GameManager.collect_ammo_cap(3)
    GameManager.save_game()
    GameManager.reset()
    _check(GameManager.ammo_cap_bonus == 0, "reset zera o bonus")
    _check(GameManager.collected_ammo_caps.is_empty(), "reset zera a lista")
    _check(GameManager.load_game(), "load_game le o save")
    _check(GameManager.ammo_cap_bonus == 1, "save/load preserva o bonus")
    _check(GameManager.collected_ammo_caps.has(3), "save/load preserva a lista")

func _case_legacy_save() -> void:
    # Estado sujo na memoria + save ESCRITO A MAO sem as chaves novas: load_game
    # tem que cair nos defaults, nao herdar o que estava na memoria.
    GameManager.reset()
    GameManager.collect_ammo_cap(7)
    var legacy := {
        "active_character": "nyxal", "lives": 3, "max_hp": 16,
        "completed_stages": [1], "collected_hearts": [], "collected_subtanks": [],
        "collected_life_ups": [], "subtank_charges": [0.0, 0.0, 0.0, 0.0],
        "boss_abilities_unlocked": [], "selected_boss_ability": "",
        "boss_ability_ammo": {}, "zael_armor": {"helmet": false, "torso": false, "arms": false, "legs": false},
        "zael_shot_types": ["single"], "zael_selected_shot": "single",
    }
    var f := FileAccess.open(GameManager.save_path, FileAccess.WRITE)
    f.store_string(JSON.stringify(legacy))
    f.close()
    _check(GameManager.ammo_cap_bonus == 1, "pre-condicao: memoria suja com bonus 1")
    _check(GameManager.load_game(), "load_game le save antigo")
    _check(GameManager.ammo_cap_bonus == 0, "save antigo da bonus 0")
    _check(GameManager.collected_ammo_caps.is_empty(), "save antigo da lista vazia")
    _check(GameManager.get_ability_max_ammo("ignarath") == 8, "save antigo: teto base")
