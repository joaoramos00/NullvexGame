extends CanvasLayer

@onready var _hp_bar:     Control = $Control/HPBar
@onready var _lives_label: Label  = $Control/LivesLabel
@onready var _ability_label: Label = $Control/AbilityLabel
@onready var _boss_bar:   Control = $Control/BossHPBar
@onready var _boss_label: Label   = $Control/BossLabel

# Mantido em sync com ui/hp_bar.gd::HP_PER_PIXEL (não dá pra preload().CONST em GDScript).
const _HP_PER_PIXEL := 12.0
const _BAR_BOTTOM   := 462.0

func _ready() -> void:
	_update_lives(GameManager.lives)
	_update_ability(_active_ability())
	GameManager.lives_changed.connect(_update_lives)
	GameManager.character_changed.connect(func(_c): _update_ability(_active_ability()))
	GameManager.max_hp_changed.connect(_update_bar_height)
	_update_bar_height(GameManager.max_hp)

func connect_to_player(player: CharacterBase) -> void:
	player.hp_changed.connect(_update_hp)
	_update_hp(player.current_hp, player.max_hp)

func connect_to_boss(boss: BossBase) -> void:
	_boss_bar.set_hp(boss.current_hp, boss.max_hp)
	# Fases com vários bosses (gauntlet 09): a barra assume o boss que agrotou.
	boss.boss_aggro.connect(func() -> void:
		_boss_bar.set_hp(boss.current_hp, boss.max_hp)
		_show_boss_bar())
	boss.hp_changed.connect(_update_boss_hp)
	boss.boss_defeated.connect(_on_boss_defeated)

func _show_boss_bar() -> void:
	_boss_bar.visible = true
	_boss_label.visible = true

func _update_hp(current: int, maximum: int) -> void:
	_hp_bar.set_hp(current, maximum)

func _update_boss_hp(current: int, maximum: int) -> void:
	_boss_bar.set_hp(current, maximum)

func _on_boss_defeated(_ability: String) -> void:
	_boss_bar.visible = false
	_boss_label.visible = false

# Esconde a barra sem o boss ter sido derrotado (ex.: player morreu e o boss
# foi despawnado — a barra reaparece no próximo aggro do boss recriado).
func hide_boss_bar() -> void:
	_boss_bar.visible = false
	_boss_label.visible = false

func _update_lives(lives: int) -> void:
	_lives_label.text = "x %d" % lives

func _update_ability(ability: String) -> void:
	_ability_label.text = ability.to_upper()

func _active_ability() -> String:
	return GameManager.zael_selected_shot

func _update_bar_height(max_hp: int) -> void:
	var bar_h := float(max_hp) * _HP_PER_PIXEL
	_hp_bar.offset_top    = _BAR_BOTTOM - bar_h
	_hp_bar.offset_bottom = _BAR_BOTTOM
