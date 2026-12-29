extends Area2D
class_name Collectible

# Valores fixos: as .tscn guardam o int (3 e 5 eram itens da Zara, removidos).
enum Type { HEART = 0, SUBTANK = 1, ARMOR_ZAEL = 2, SHOT_ZAEL = 4, LIFE_UP = 6, ABILITY_AMMO = 7, AMMO_CAP = 8 }

const COLORS := {
    Type.HEART:       Color.RED,
    Type.SUBTANK:     Color.CYAN,
    Type.ARMOR_ZAEL:  Color.GOLD,
    Type.SHOT_ZAEL:   Color.GREEN,
    Type.LIFE_UP:     Color.WHITE,
    Type.ABILITY_AMMO: Color.ORANGE,
    Type.AMMO_CAP:    Color.MAGENTA,
}

@export var collectible_type: Type = Type.HEART
## Chave de "já coletado" por fase. IGNORADO por ABILITY_AMMO (o único não
## permanente: reaparece a cada entrada, sem registro por fase) — não o preencha
## nas .tscn desse tipo, lê como se o pickup fosse por fase e não é.
@export var stage_id: int = 0
@export var subtank_index: int = 0
@export var armor_piece: String = ""
@export var ability_id: String = ""

func _ready() -> void:
    if _already_collected():
        queue_free()
        return
    add_to_group("collectible")
    body_entered.connect(_on_body_entered)
    queue_redraw()

func _draw() -> void:
    draw_circle(Vector2.ZERO, 12.0, COLORS.get(collectible_type, Color.WHITE))

func _on_body_entered(body: Node) -> void:
    if not body is CharacterBase:
        return
    AudioManager.play_sfx(AudioLibrary.sfx_collectible)
    _collect()
    queue_free()

func _collect() -> void:
    match collectible_type:
        Type.HEART:
            GameManager.collect_heart(stage_id)
        Type.SUBTANK:
            GameManager.collect_subtank(subtank_index)
        Type.ARMOR_ZAEL:
            GameManager.set_zael_armor(armor_piece, true)
        Type.SHOT_ZAEL:
            GameManager.unlock_zael_shot(ability_id)
        Type.LIFE_UP:
            GameManager.collect_life_up(stage_id)
        Type.ABILITY_AMMO:
            var sel: String = GameManager.selected_boss_ability
            if sel != "" and GameManager.boss_abilities_unlocked.has(sel):
                GameManager.refill_ability_ammo(sel)
        Type.AMMO_CAP:
            GameManager.collect_ammo_cap(stage_id)

func _already_collected() -> bool:
    match collectible_type:
        Type.HEART:
            return GameManager.collected_hearts.has(stage_id)
        Type.SUBTANK:
            return GameManager.collected_subtanks.has(subtank_index)
        Type.ARMOR_ZAEL:
            return GameManager.zael_armor.get(armor_piece, false)
        Type.SHOT_ZAEL:
            return GameManager.zael_shot_types.has(ability_id)
        Type.LIFE_UP:
            return GameManager.collected_life_ups.has(stage_id)
        Type.ABILITY_AMMO:
            return false  # único não permanente: reaparece a cada entrada na fase
        Type.AMMO_CAP:
            return GameManager.collected_ammo_caps.has(stage_id)
    return false
