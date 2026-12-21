# stages/stage_10/stage_10_scene.gd — Cidadela do Vazio (Nullvex, forma humanoide)
#   Z1 muralha externa — degraus e plataformas
#   CP1
#   Z2 pátio interno    — dois abismos curtos e plataformas suspensas
#   CP2
#   Z3 antessala        — curta, sem inimigos
#   Sala do Nullvex
extends "res://stages/final_stage_base.gd"

const _GRUNT  := preload("res://characters/enemies/stage_06/enemy_shadow_stalker.tscn")
const _BAT    := preload("res://characters/enemies/stage_06/enemy_umbra_bat.tscn")
const _ORB    := preload("res://characters/enemies/stage_06/enemy_void_orbiter.tscn")
const _TURRET := preload("res://characters/enemies/stage_06/enemy_eclipse_turret.tscn")
const _POUNCE := preload("res://characters/enemies/stage_06/enemy_night_pouncer.tscn")

const _CP1_X := 3200.0
const _CP2_X := 8192.0
const _BOSS_L := 9600.0
const _BOSS_R := 11008.0

func _zone_tile_path(zone: String) -> String:
	return "res://stages/stage_10/Stage_10T_%s.png" % ("z1" if zone == "z1" else "z2")

func _ready() -> void:
	if StageManager.current_stage_id < 0:
		StageManager.current_stage_id = 10
	super._ready()
	_make_corridor("CP1", _CP1_X, "z1", 1)
	_make_corridor("CP2", _CP2_X, "z2", 2)
	_build_zone1()
	_build_zone2()
	_build_zone3()
	_build_boss_room($Nullvex as BossBase, "z2", _BOSS_L, _BOSS_R)
	_build_ceilings()
	_make_zone_trigger("Z2Trigger", Rect2(_CP1_X + _CORR_W, 300.0, _CP2_X - _CP1_X - _CORR_W, 900.0),
			func() -> void: _spawn_zone(2, {
				_GRUNT: [Vector2(4800, 760), Vector2(6900, 760)],
				_POUNCE: [Vector2(5900, 760)],
				_BAT: [Vector2(5300, 560), Vector2(7400, 540)],
				_TURRET: [Vector2(7800, 736)],
			}))
	_spawn_zone(1, {
		_GRUNT: [Vector2(900, 760), Vector2(2600, 760)],
		_BAT: [Vector2(1700, 540)],
		_ORB: [Vector2(2200, 600)],
	})
	queue_redraw()

func _build_zone1() -> void:
	_floor_seg("z1", 0.0, 1344.0)
	_floor_seg("z1", 1344.0, 2240.0, FLOOR_Y - 64.0)   # degrau
	_floor_seg("z1", 2240.0, _CP1_X)
	_fixed_plat("Z1_Plat1", "z1", 1792.0, FLOOR_Y - 192.0)
	_fixed_plat("Z1_Plat2", "z1", 2688.0, FLOOR_Y - 128.0, 192.0)
	_ceil_segs.append([0.0, _CP1_X, FLOOR_Y - 512.0, "z1"])

func _build_zone2() -> void:
	var x0 := _CP1_X + _CORR_W
	_floor_seg("z2", x0, 5376.0)
	_floor_seg("z2", 5504.0, 6400.0)          # abismo 5376-5504 (128px)
	_floor_seg("z2", 6528.0, _CP2_X)          # abismo 6400-6528
	_fixed_plat("Z2_Plat1", "z2", 5440.0, FLOOR_Y - 160.0)
	_fixed_plat("Z2_Plat2", "z2", 6464.0, FLOOR_Y - 160.0)
	_fixed_plat("Z2_High", "z2", 5952.0, FLOOR_Y - 256.0, 192.0)
	_ceil_segs.append([x0, _CP2_X, FLOOR_Y - 512.0, "z2"])

func _build_zone3() -> void:
	var x0 := _CP2_X + _CORR_W
	_floor_seg("z2", x0, _BOSS_L)
	_ceil_segs.append([x0, _BOSS_L, FLOOR_Y - _BOSS_INTERIOR, "z2"])

func _zone_spawn(zone: int) -> Vector2:
	match zone:
		1: return Vector2(200, 760)
		2: return Vector2(_CP1_X + _CORR_W + 128.0, 760)
		3: return Vector2(_CP2_X + _CORR_W + 128.0, 760)
	return Vector2.ZERO
