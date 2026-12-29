extends Node

signal lives_changed(lives: int)
signal max_hp_changed(max_hp: int)
signal stage_completed(stage_id: int)
signal ability_unlocked(ability_id: String)
signal ability_changed(ability_id: String)   # troca de habilidade ativa (Q/E em tempo real ou pelo menu de pausa)
signal character_changed(character: String)
signal armor_changed(armor: Dictionary)   # peça de armadura ganha/perdida, carga de save ou jogo novo
signal game_over

const DEFAULT_SAVE_PATH := "user://savegame.json"
# Propriedade (não const) para testes apontarem para um arquivo próprio e nunca
# tocarem o save real.
var save_path: String = DEFAULT_SAVE_PATH
const DEFAULT_LIVES := 3
const BASE_HP := 14
const HEART_HP_BONUS := 2

var active_character: String = "nyxal"
var lives: int = DEFAULT_LIVES
var max_hp: int = BASE_HP
var completed_stages: Array[int] = []
var collected_hearts: Array[int] = []
var collected_subtanks: Array[int] = []
var collected_life_ups: Array[int] = []   # stage_ids cujo 1UP já foi pego
var collected_ammo_caps: Array[int] = []  # stage_ids cujo AMMO_CAP já foi pego
var ammo_cap_bonus: int = 0               # soma ao teto de TODA habilidade de boss
var subtank_charges: Array[float] = [0.0, 0.0, 0.0, 0.0]
const ABILITY_MAX_AMMO: Dictionary = {
	"ignarath": 8,
	"cryovex": 15,
	"voltrix": 8,
	"gravitus": 12,
	"galerix": 20,
	"umbraex": 10,
	"luxar": 20,
	"terragor": 8,
}
# Ordem fixa de navegação: primária ("" = Buster/Espada) primeiro, depois os
# bosses 01-08 nessa ordem. Espelha _SLOTS em ui/pause_draw_panel.gd.
const ABILITY_ORDER: Array[String] = [
	"", "ignarath", "cryovex", "voltrix", "gravitus",
	"galerix", "umbraex", "luxar", "terragor",
]
var boss_abilities_unlocked: Array[String] = []
var selected_boss_ability: String = ""
var boss_ability_ammo: Dictionary = {}   # boss_id -> int
var zael_armor: Dictionary = {"helmet": false, "torso": false, "arms": false, "legs": false}
var zael_shot_types: Array[String] = ["single"]
var zael_selected_shot: String = "single"
const ZAEL_SHOT_ORDER: Array[String] = ["single", "spread", "rapid", "laser", "cannon"]

const _TOUCH_SCENE := preload("res://ui/touch_controls.tscn")

func _ready() -> void:
    # Travar orientação só faz sentido em tela de toque; em desktop web o display
    # server não suporta e cuspia "Orientation not supported" no console do jogador.
    if OS.get_name() == "Web" and DisplayServer.is_touchscreen_available():
        DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
        JavaScriptBridge.eval("screen.orientation.lock('landscape-primary').catch(function(){})")
    if OS.get_name() == "Web" or DisplayServer.is_touchscreen_available():
        add_child(_TOUCH_SCENE.instantiate())

func reset() -> void:
    active_character = "nyxal"
    lives = DEFAULT_LIVES
    max_hp = BASE_HP
    completed_stages.clear()
    collected_hearts.clear()
    collected_subtanks.clear()
    collected_life_ups.clear()
    collected_ammo_caps.clear()
    ammo_cap_bonus = 0
    subtank_charges = [0.0, 0.0, 0.0, 0.0]
    boss_abilities_unlocked.clear()
    selected_boss_ability = ""
    boss_ability_ammo.clear()
    zael_armor = {"helmet": false, "torso": false, "arms": false, "legs": false}
    zael_shot_types = ["single"]
    zael_selected_shot = "single"
    armor_changed.emit(zael_armor)

func set_active_character(character: String) -> void:
    # "nyxal" compartilha savedata/habilidades do Zael (extends Zael).
    assert(character in ["zael", "nyxal"], "invalid character: " + character)
    active_character = character
    character_changed.emit(character)

func collect_heart(stage_id: int) -> void:
    if collected_hearts.has(stage_id):
        return
    collected_hearts.append(stage_id)
    max_hp += HEART_HP_BONUS
    max_hp_changed.emit(max_hp)

func collect_life_up(stage_id: int) -> void:
    if collected_life_ups.has(stage_id):
        return
    collected_life_ups.append(stage_id)
    add_life()

func collect_ammo_cap(stage_id: int) -> void:
    if collected_ammo_caps.has(stage_id):
        return
    collected_ammo_caps.append(stage_id)
    ammo_cap_bonus += 1

func collect_subtank(subtank_index: int) -> void:
    if not collected_subtanks.has(subtank_index):
        collected_subtanks.append(subtank_index)

func charge_subtank(subtank_index: int, amount: float) -> void:
    if subtank_index < subtank_charges.size():
        subtank_charges[subtank_index] = min(1.0, subtank_charges[subtank_index] + amount)

func use_subtank(subtank_index: int) -> float:
    if subtank_index >= subtank_charges.size():
        return 0.0
    var charge := subtank_charges[subtank_index]
    subtank_charges[subtank_index] = 0.0
    return charge

func complete_stage(stage_id: int) -> void:
    if not completed_stages.has(stage_id):
        completed_stages.append(stage_id)
    stage_completed.emit(stage_id)

func unlock_ability(ability_id: String) -> void:
    if not boss_abilities_unlocked.has(ability_id):
        boss_abilities_unlocked.append(ability_id)
        boss_ability_ammo[ability_id] = get_ability_max_ammo(ability_id)
        ability_unlocked.emit(ability_id)

# Habilidades disponíveis pra navegação: primária ("") sempre + bosses
# desbloqueados, na ordem fixa de ABILITY_ORDER. Espelha ui/pause_menu.gd::_get_nav_list.
func get_ability_nav_list() -> Array[String]:
    var result: Array[String] = [""]
    for bid: String in ABILITY_ORDER.slice(1):
        if boss_abilities_unlocked.has(bid):
            result.append(bid)
    return result

# Troca a habilidade ativa em tempo real (botões Q/E, action ability_prev/next
# — ver character_base.gd), sem precisar abrir o menu de pausa. dir = -1
# (anterior) ou +1 (próxima), com wraparound.
func cycle_ability(dir: int) -> void:
    var nav := get_ability_nav_list()
    if nav.is_empty():
        return
    var idx := nav.find(selected_boss_ability)
    if idx < 0:
        idx = 0
    idx = (idx + dir + nav.size()) % nav.size()
    selected_boss_ability = nav[idx]
    ability_changed.emit(selected_boss_ability)

# Único ponto que calcula o teto de munição: constante base + bônus de AMMO_CAP.
func get_ability_max_ammo(ability_id: String) -> int:
    return int(ABILITY_MAX_AMMO.get(ability_id, 10)) + ammo_cap_bonus

func get_ability_ammo(ability_id: String) -> int:
    return int(boss_ability_ammo.get(ability_id, get_ability_max_ammo(ability_id)))

func use_ability_ammo(ability_id: String, amount: int = 1) -> bool:
    # Habilidade nunca desbloqueada não tem munição — sem isso o default de
    # get_ability_ammo (30) deixava usar ataque de boss sem tê-lo derrotado.
    if not boss_abilities_unlocked.has(ability_id):
        return false
    var cur: int = get_ability_ammo(ability_id)
    if cur < amount:
        return false
    boss_ability_ammo[ability_id] = cur - amount
    return true

func refill_ability_ammo(ability_id: String) -> void:
    boss_ability_ammo[ability_id] = get_ability_max_ammo(ability_id)

func refill_all_ability_ammo() -> void:
    # Só as desbloqueadas — nunca cria chave para habilidade que o jogador não tem.
    for id in boss_abilities_unlocked:
        refill_ability_ammo(id)

func unlock_zael_shot(shot_type: String) -> void:
    if not zael_shot_types.has(shot_type):
        zael_shot_types.append(shot_type)


func cycle_zael_shot(dir: int = 1) -> void:
    var idx := ZAEL_SHOT_ORDER.find(zael_selected_shot)
    for i in ZAEL_SHOT_ORDER.size():
        idx = (idx + dir + ZAEL_SHOT_ORDER.size()) % ZAEL_SHOT_ORDER.size()
        if zael_shot_types.has(ZAEL_SHOT_ORDER[idx]):
            zael_selected_shot = ZAEL_SHOT_ORDER[idx]
            return

func set_zael_armor(piece: String, value: bool) -> void:
    assert(piece in zael_armor, "invalid armor piece: " + piece)
    if zael_armor[piece] == value:
        return
    zael_armor[piece] = value
    armor_changed.emit(zael_armor)


func get_active_armor() -> Dictionary:
    return zael_armor

func has_full_armor() -> bool:
    var armor := get_active_armor()
    return armor["helmet"] and armor["torso"] and armor["arms"] and armor["legs"]

func lose_life() -> void:
    lives -= 1
    lives_changed.emit(lives)
    if lives <= 0:
        game_over.emit()

func add_life() -> void:
    lives += 1
    lives_changed.emit(lives)

func all_main_stages_complete() -> bool:
    for i in range(1, 9):
        if not completed_stages.has(i):
            return false
    return true

func save_game() -> void:
    var data := {
        "active_character": active_character,
        "lives": lives,
        "max_hp": max_hp,
        "completed_stages": Array(completed_stages),
        "collected_hearts": Array(collected_hearts),
        "collected_subtanks": Array(collected_subtanks),
        "collected_life_ups": Array(collected_life_ups),
        "collected_ammo_caps": Array(collected_ammo_caps),
        "ammo_cap_bonus": ammo_cap_bonus,
        "subtank_charges": Array(subtank_charges),
        "boss_abilities_unlocked": Array(boss_abilities_unlocked),
        "selected_boss_ability": selected_boss_ability,
        "boss_ability_ammo": boss_ability_ammo.duplicate(),
        "zael_armor": zael_armor.duplicate(),
        "zael_shot_types": Array(zael_shot_types),
        "zael_selected_shot": zael_selected_shot,
    }
    var file := FileAccess.open(save_path, FileAccess.WRITE)
    file.store_string(JSON.stringify(data))
    file.close()

func load_game() -> bool:
    if not FileAccess.file_exists(save_path):
        return false
    var file := FileAccess.open(save_path, FileAccess.READ)
    var text := file.get_as_text()
    file.close()
    var data: Variant = JSON.parse_string(text)
    if not data is Dictionary:
        return false
    active_character = data.get("active_character", "nyxal")
    lives = int(data.get("lives", DEFAULT_LIVES))
    max_hp = int(data.get("max_hp", BASE_HP))
    completed_stages = _to_int_array(data.get("completed_stages", []))
    collected_hearts = _to_int_array(data.get("collected_hearts", []))
    collected_subtanks = _to_int_array(data.get("collected_subtanks", []))
    collected_life_ups = _to_int_array(data.get("collected_life_ups", []))
    collected_ammo_caps = _to_int_array(data.get("collected_ammo_caps", []))
    ammo_cap_bonus = max(0, int(data.get("ammo_cap_bonus", 0)))
    subtank_charges = _to_float_array(data.get("subtank_charges", [0.0, 0.0, 0.0, 0.0]))
    boss_abilities_unlocked = _to_string_array(data.get("boss_abilities_unlocked", []))
    selected_boss_ability = data.get("selected_boss_ability", "")
    # Saneia saves antigos (época em que dava pra selecionar habilidade bloqueada):
    # seleção que não foi conquistada volta pro Buster.
    if selected_boss_ability != "" and not boss_abilities_unlocked.has(selected_boss_ability):
        selected_boss_ability = ""
    boss_ability_ammo = data.get("boss_ability_ammo", {})
    zael_armor = data.get("zael_armor", {"helmet": false, "torso": false, "arms": false, "legs": false})
    zael_shot_types = _to_string_array(data.get("zael_shot_types", ["single"]))
    zael_selected_shot = data.get("zael_selected_shot", "single")
    armor_changed.emit(zael_armor)
    return true

func has_save() -> bool:
    return FileAccess.file_exists(save_path)

func delete_save() -> void:
    if FileAccess.file_exists(save_path):
        DirAccess.remove_absolute(save_path)

func _to_int_array(raw: Array) -> Array[int]:
    var result: Array[int] = []
    for v in raw:
        result.append(int(v))
    return result

func _to_float_array(raw: Array) -> Array[float]:
    var result: Array[float] = []
    for v in raw:
        result.append(float(v))
    return result

func _to_string_array(raw: Array) -> Array[String]:
    var result: Array[String] = []
    for v in raw:
        result.append(str(v))
    return result
