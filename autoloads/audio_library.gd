extends Node
# SFX são pequenos (~400 KB no total) → carregados no boot e mantidos em RAM.
# BGM é grande (~54 MB nas 12 faixas) → carregado SOB DEMANDA via get_stage_bgm()
# e NÃO cacheado, pra não segurar todas as faixas na RAM ao mesmo tempo. Segurar
# as 12 estourava a memória do Edge no Xbox (SBOX_FATAL_MEMORY_EXCEEDED).

var sfx_jump: AudioStream
var sfx_shoot: AudioStream
var sfx_attack: AudioStream
var sfx_player_damage: AudioStream
var sfx_player_death: AudioStream
var sfx_enemy_death: AudioStream
var sfx_boss_damage: AudioStream
var sfx_boss_death: AudioStream
var sfx_collectible: AudioStream
var sfx_shot_l1: AudioStream
var sfx_shot_l2: AudioStream
var sfx_shot_l3: AudioStream
var sfx_ignarath_fire: AudioStream
var sfx_ignarath_clawwave: AudioStream
var sfx_dash: AudioStream
var sfx_wall_jump: AudioStream
var sfx_charge_ready: AudioStream
var sfx_boss_aggro: AudioStream
var sfx_boss_shoot: AudioStream
var sfx_enemy_shoot: AudioStream
var sfx_checkpoint: AudioStream
var sfx_stage_complete: AudioStream
var sfx_game_over: AudioStream
var sfx_enemy_hit: AudioStream
var sfx_shot_wall: AudioStream
var sfx_ability_ignarath: AudioStream
var sfx_ability_cryovex: AudioStream
var sfx_ability_voltrix: AudioStream
var sfx_ability_gravitus: AudioStream
var sfx_ability_galerix: AudioStream
var sfx_ability_umbraex: AudioStream
var sfx_ability_luxar: AudioStream
var sfx_ability_terragor: AudioStream
var sfx_ability_switch: AudioStream
var sfx_menu_move: AudioStream
var sfx_menu_confirm: AudioStream
var sfx_menu_cancel: AudioStream
var sfx_pause_open: AudioStream
var sfx_pause_close: AudioStream
var sfx_attack_dual_blades: AudioStream
var sfx_attack_glaive: AudioStream
var sfx_attack_claws: AudioStream
var sfx_attack_war_axe: AudioStream
var sfx_attack_sword_2: AudioStream
var sfx_attack_dual_blades_2: AudioStream
var sfx_attack_glaive_2: AudioStream
var sfx_attack_claws_2: AudioStream
var sfx_attack_war_axe_2: AudioStream
var sfx_attack_sword_3: AudioStream
var sfx_attack_dual_blades_3: AudioStream
var sfx_attack_glaive_3: AudioStream
var sfx_attack_claws_3: AudioStream
var sfx_attack_war_axe_3: AudioStream
var sfx_boss_phase_shift: AudioStream
var sfx_door_open: AudioStream
var sfx_door_close: AudioStream

const _BGM_BY_STAGE := {
	0: "bgm_intro", 1: "bgm_stage_01", 2: "bgm_stage_02", 3: "bgm_stage_03",
	4: "bgm_stage_04", 5: "bgm_stage_05", 6: "bgm_stage_06", 7: "bgm_stage_07",
	8: "bgm_stage_08", 9: "bgm_gauntlet", 10: "bgm_nullvex", 11: "bgm_nullvex_true",
}

func _ready() -> void:
	sfx_jump          = load("res://assets/audio/sfx/sfx_jump.mp3")
	sfx_shoot         = load("res://assets/audio/sfx/sfx_shoot.mp3")
	sfx_attack        = load("res://assets/audio/sfx/sfx_attack.mp3")
	sfx_player_damage = load("res://assets/audio/sfx/sfx_player_damage.mp3")
	sfx_player_death  = load("res://assets/audio/sfx/sfx_player_death.mp3")
	sfx_enemy_death   = load("res://assets/audio/sfx/sfx_enemy_death.mp3")
	sfx_boss_damage   = load("res://assets/audio/sfx/sfx_boss_damage.mp3")
	sfx_boss_death    = load("res://assets/audio/sfx/sfx_boss_death.mp3")
	sfx_collectible   = load("res://assets/audio/sfx/sfx_collectible.mp3")
	sfx_shot_l1       = load("res://assets/audio/sfx/sfx_shot_l1.mp3")
	sfx_shot_l2       = load("res://assets/audio/sfx/sfx_shot_l2.mp3")
	sfx_shot_l3       = load("res://assets/audio/sfx/sfx_shot_l3.mp3")
	sfx_ignarath_fire = load("res://assets/audio/sfx/sfx_ignarath_fire.mp3")
	sfx_ignarath_clawwave = load("res://assets/audio/sfx/sfx_ignarath_clawwave.mp3")
	sfx_dash          = load("res://assets/audio/sfx/sfx_dash.mp3")
	sfx_wall_jump     = load("res://assets/audio/sfx/sfx_wall_jump.mp3")
	sfx_charge_ready  = load("res://assets/audio/sfx/sfx_charge_ready.mp3")
	sfx_boss_aggro    = load("res://assets/audio/sfx/sfx_boss_aggro.mp3")
	sfx_boss_shoot    = load("res://assets/audio/sfx/sfx_boss_shoot.mp3")
	sfx_enemy_shoot   = load("res://assets/audio/sfx/sfx_enemy_shoot.mp3")
	sfx_checkpoint    = load("res://assets/audio/sfx/sfx_checkpoint.mp3")
	sfx_stage_complete = load("res://assets/audio/sfx/sfx_stage_complete.mp3")
	sfx_game_over     = load("res://assets/audio/sfx/sfx_game_over.mp3")
	sfx_enemy_hit     = load("res://assets/audio/sfx/sfx_enemy_hit.mp3")
	sfx_shot_wall     = load("res://assets/audio/sfx/sfx_shot_wall.mp3")
	sfx_ability_ignarath = load("res://assets/audio/sfx/sfx_ability_ignarath.mp3")
	sfx_ability_cryovex  = load("res://assets/audio/sfx/sfx_ability_cryovex.mp3")
	sfx_ability_voltrix  = load("res://assets/audio/sfx/sfx_ability_voltrix.mp3")
	sfx_ability_gravitus = load("res://assets/audio/sfx/sfx_ability_gravitus.mp3")
	sfx_ability_galerix  = load("res://assets/audio/sfx/sfx_ability_galerix.mp3")
	sfx_ability_umbraex  = load("res://assets/audio/sfx/sfx_ability_umbraex.mp3")
	sfx_ability_luxar    = load("res://assets/audio/sfx/sfx_ability_luxar.mp3")
	sfx_ability_terragor = load("res://assets/audio/sfx/sfx_ability_terragor.mp3")
	sfx_ability_switch   = load("res://assets/audio/sfx/sfx_ability_switch.mp3")
	sfx_menu_move     = load("res://assets/audio/sfx/sfx_menu_move.mp3")
	sfx_menu_confirm  = load("res://assets/audio/sfx/sfx_menu_confirm.mp3")
	sfx_menu_cancel   = load("res://assets/audio/sfx/sfx_menu_cancel.mp3")
	sfx_pause_open    = load("res://assets/audio/sfx/sfx_pause_open.mp3")
	sfx_pause_close   = load("res://assets/audio/sfx/sfx_pause_close.mp3")
	sfx_attack_dual_blades = load("res://assets/audio/sfx/sfx_attack_dual_blades.mp3")
	sfx_attack_glaive      = load("res://assets/audio/sfx/sfx_attack_glaive.mp3")
	sfx_attack_claws       = load("res://assets/audio/sfx/sfx_attack_claws.mp3")
	sfx_attack_war_axe     = load("res://assets/audio/sfx/sfx_attack_war_axe.mp3")
	sfx_attack_sword_2        = load("res://assets/audio/sfx/sfx_attack_sword_2.mp3")
	sfx_attack_dual_blades_2  = load("res://assets/audio/sfx/sfx_attack_dual_blades_2.mp3")
	sfx_attack_glaive_2       = load("res://assets/audio/sfx/sfx_attack_glaive_2.mp3")
	sfx_attack_claws_2        = load("res://assets/audio/sfx/sfx_attack_claws_2.mp3")
	sfx_attack_war_axe_2      = load("res://assets/audio/sfx/sfx_attack_war_axe_2.mp3")
	sfx_attack_sword_3        = load("res://assets/audio/sfx/sfx_attack_sword_3.mp3")
	sfx_attack_dual_blades_3  = load("res://assets/audio/sfx/sfx_attack_dual_blades_3.mp3")
	sfx_attack_glaive_3       = load("res://assets/audio/sfx/sfx_attack_glaive_3.mp3")
	sfx_attack_claws_3        = load("res://assets/audio/sfx/sfx_attack_claws_3.mp3")
	sfx_attack_war_axe_3      = load("res://assets/audio/sfx/sfx_attack_war_axe_3.mp3")
	sfx_boss_phase_shift   = load("res://assets/audio/sfx/sfx_boss_phase_shift.mp3")
	sfx_door_open          = load("res://assets/audio/sfx/sfx_door_open.mp3")
	sfx_door_close         = load("res://assets/audio/sfx/sfx_door_close.mp3")

# Carrega o BGM da fase SOB DEMANDA (não cacheia). O AudioManager troca o stream
# do player; a faixa anterior fica sem referência e é liberada da memória.
func get_stage_bgm(stage_id: int) -> AudioStream:
	var bgm_name: String = _BGM_BY_STAGE.get(stage_id, "")
	if bgm_name == "":
		return null
	return load("res://assets/audio/bgm/%s.ogg" % bgm_name)
