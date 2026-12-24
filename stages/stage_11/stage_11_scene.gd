# stages/stage_11/stage_11_scene.gd — Núcleo do Vazio (Nullvex, forma verdadeira)
#   Z1 ponte do núcleo — aproximação curta
#   CP1
#   Arena do NullvexTrue (larga, com 2 plataformas internas)
extends "res://stages/final_stage_base.gd"

const _GRUNT := preload("res://characters/enemies/stage_06/enemy_shadow_stalker.tscn")
const _BAT   := preload("res://characters/enemies/stage_06/enemy_umbra_bat.tscn")
const _ORB   := preload("res://characters/enemies/stage_06/enemy_void_orbiter.tscn")

const _CP1_X := 1536.0
const _BOSS_L := 2432.0
const _BOSS_R := 4352.0

func _zone_tile_path(_zone: String) -> String:
	return "res://stages/stage_11/Stage_11T_z1.png"

func _ready() -> void:
	if StageManager.current_stage_id < 0:
		StageManager.current_stage_id = 11
	super._ready()
	_make_corridor("CP1", _CP1_X, "z1", 1)
	_floor_seg("z1", 0.0, 640.0)
	_floor_seg("z1", 768.0, _CP1_X)            # abismo 640-768
	# DEGRAU (96px) e não cobertura (160px): a laje fica sobre a boca do abismo, e a
	# 160px do piso o abismo virava armadilha fechada — mesma correção e mesma aritmética
	# da fase 10 (laje de 64px: passar por baixo exige >=144px do piso, subir em cima
	# exige <=118px; entre os dois não é nem passagem nem plataforma).
	_fixed_plat("Z1_Plat", "z1", 704.0, FLOOR_Y - 96.0)
	_ceil_segs.append([0.0, _CP1_X, FLOOR_Y - 512.0, "z1"])
	_build_boss_room($NullvexTrue as BossBase, "z1", _BOSS_L, _BOSS_R)
	_fixed_plat("Arena_PlatL", "z1", _BOSS_L + 448.0, FLOOR_Y - 192.0, 256.0)
	_fixed_plat("Arena_PlatR", "z1", _BOSS_R - 448.0, FLOOR_Y - 192.0, 256.0)
	_build_ceilings()
	_spawn_zone(1, {
		_GRUNT: [Vector2(1100, 760)],
		_BAT: [Vector2(500, 540)],
		_ORB: [Vector2(1300, 600)],
	})
	queue_redraw()

func _zone_spawn(zone: int) -> Vector2:
	match zone:
		1: return Vector2(200, 760)
		2: return Vector2(_CP1_X + _CORR_W + 128.0, 760)
	return Vector2.ZERO
