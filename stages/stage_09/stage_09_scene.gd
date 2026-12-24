# stages/stage_09/stage_09_scene.gd — Gauntlet: os 8 bosses em sequência.
# Cada boss tem sua sala (tileset da fase de origem); entre as salas, um
# CorridorSection com checkpoint cuja porta de entrada só abre quando o boss
# anterior cai. Sem cura entre as lutas (heal_on_entry=false).
extends "res://stages/final_stage_base.gd"

const _BOSS_ORDER := ["Ignarath", "Cryovex", "Voltrix", "Gravitus", "Galerix", "Umbraex", "Luxar", "Terragor"]
const _START_W := 640.0
const _ROOM_W := 1408.0
const _STEP := 2304.0            # sala + corredor

var _corridors: Array[CorridorSection] = []
var _defeated := 0

func _zone_tile_path(zone: String) -> String:
	# zone = "b1".."b8" → tileset da zona final da fase daquele boss
	var id := int(zone.substr(1))
	return "res://stages/stage_%02d/Stage_%02dT_z4.png" % [id, id]

func _room_left(i: int) -> float:
	return _START_W + i * _STEP

func _ready() -> void:
	if StageManager.current_stage_id < 0:
		StageManager.current_stage_id = 9
	super._ready()
	_floor_seg("b1", 0.0, _START_W)
	_ceil_segs.append([0.0, _START_W, FLOOR_Y - _BOSS_INTERIOR, "b1"])
	for i in _BOSS_ORDER.size():
		var zone := "b%d" % (i + 1)
		var boss := get_node(_BOSS_ORDER[i]) as BossBase
		boss.stage_id = -1        # não conclui a fase de origem nem dá habilidade
		boss.ability_id = ""
		var left := _room_left(i)
		# seal_right só na ÚLTIMA sala: nas outras a parede da direita selaria a saída
		# pro corredor seguinte (ver _build_boss_room na final_stage_base).
		_build_boss_room(boss, zone, left, left + _ROOM_W, i == _BOSS_ORDER.size() - 1)
		boss.boss_defeated.connect(func(_ab: String) -> void: _on_boss_defeated(i))
		if i < _BOSS_ORDER.size() - 1:
			_corridors.append(_make_corridor("CP%d" % (i + 1), left + _ROOM_W, zone, i + 1, true))
	_build_ceilings()
	queue_redraw()

func _on_boss_defeated(idx: int) -> void:
	_defeated += 1
	if idx < _corridors.size():
		_corridors[idx].open_entry()
	if _defeated == _BOSS_ORDER.size():
		GameManager.complete_stage(9)

func _zone_spawn(zone: int) -> Vector2:
	if zone >= 1 and zone <= _BOSS_ORDER.size():
		return Vector2(_room_left(zone - 1) - 128.0, 760)
	return Vector2.ZERO
