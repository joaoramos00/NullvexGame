# stages/final_stage_base.gd — base das fases finais (09-11).
# Mesmo molde dos stages 02-08 (ver stage_08_scene.gd): estende stage_scene.gd,
# terreno construído em código (múltiplos de 64, superfície em FLOOR_Y),
# corredores CorridorSection com checkpoint, inimigos spawnados por zona,
# teto por segmento e sala de boss com BossRoomTrigger (auto_aggro=false).
extends "res://stages/stage_scene.gd"

const FLOOR_Y := 800.0
const _CORR_W := 896.0          # largura canônica de corredor (Corr1 do stage_00)
const _CORR_INTERIOR := 192.0
const _BOSS_INTERIOR := 448.0   # piso→teto da sala do boss (7 tiles)
const _BOSS_DOOR_H := 320.0     # vão de entrada da sala (5 tiles)
const _CEIL_THICK := 192.0      # espessura desenhada do teto (3 tiles)
const _BG_COLOR := Color(0.04, 0.02, 0.09)

var _door_tex: Texture2D = null
# Teto por segmento: [x0, x1, surface_y, zone]. Preenchido pelas subclasses.
var _ceil_segs: Array = []
var _zone_enemies: Dictionary = {}   # zone(int) -> Array[Node]

# Caminho do tileset por zona ("z1", "z2", "boss"...). Subclasse sobrescreve.
func _zone_tile_path(_zone: String) -> String:
	return ""

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	super._ready()
	_door_tex = load("res://stages/door_pixellab.png") as Texture2D

# ── Terreno ──────────────────────────────────────────────────────────────────

func _floor_seg(zone: String, x0: float, x1: float, surface_y: float = FLOOR_Y, dr: int = 3) -> StaticBody2D:
	var w := x1 - x0
	var h := dr * float(_TS)
	return _solid_block(zone, "%s_Floor_%d" % [zone, int(x0)], x0 + w * 0.5, surface_y + h * 0.5, w, h)

func _solid_block(zone: String, n: String, cx: float, cy: float, w: float, h: float) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.name = n
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = Vector2(cx, cy)
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(w, h)
	cs.shape = sh
	b.add_child(cs)
	b.set_meta("lava_override", _zone_tile_path(zone))
	add_child(b)
	return b

# Plataforma flutuante de 1 tile de altura (topo em top_y).
func _fixed_plat(n: String, zone: String, cx: float, top_y: float, w: float = 128.0) -> StaticBody2D:
	var b := _solid_block(zone, n, cx, top_y + 32.0, w, 64.0)
	b.remove_meta("lava_override")
	b.set_meta("platform_override", _zone_tile_path(zone))
	return b

# ── Corredor com checkpoint ──────────────────────────────────────────────────

func _make_corridor(name_prefix: String, entry_x: float, zone: String, checkpoint_index: int,
		manual: bool = false) -> CorridorSection:
	var exit_x := entry_x + _CORR_W
	var corr := CorridorSection.new()
	corr.name = name_prefix
	corr.tileset = _cached_override_tex(_zone_tile_path(zone))
	corr.door_tex = _door_tex
	var floor_cy := FLOOR_Y + 32.0
	var ceil_cy := FLOOR_Y - _CORR_INTERIOR - 32.0
	var mid_y := (floor_cy + ceil_cy) * 0.5
	corr.floor_center = Vector2(entry_x + _CORR_W * 0.5, floor_cy)
	corr.floor_size = Vector2(_CORR_W, 64.0)
	corr.ceil_center = Vector2(entry_x + _CORR_W * 0.5, ceil_cy)
	corr.ceil_size = Vector2(_CORR_W, 64.0)
	corr.wall_l_center = Vector2(entry_x, mid_y)
	corr.wall_l_size = Vector2(64.0, _CORR_INTERIOR + 64.0)
	corr.wall_r_center = Vector2(exit_x, mid_y)
	corr.wall_r_size = Vector2(64.0, _CORR_INTERIOR + 64.0)
	corr.entry_x = entry_x
	corr.exit_x = exit_x
	# entry_manual sob o bot: a porta de entrada de um corredor manual só abre via
	# open_entry(), que a stage_09 chama quando o boss anterior cai. O bot não tem input
	# de attack em lugar nenhum do autopilot (ver tests/bot/stage_bot.gd), então ele é
	# estruturalmente incapaz de derrubar um boss — e como esses corredores estão no
	# caminho OBRIGATÓRIO do gauntlet, sem esse bypass o bot travaria na primeira porta
	# e as 8 salas nunca seriam verificadas. Mesma saída da brittle_wall.gd e da
	# ice_gate.gd, pelo mesmo motivo. Fora do bot nada muda.
	corr.entry_manual = manual and not DebugBoot.bot_enabled
	corr.save_checkpoint = true
	corr.heal_on_entry = false
	corr.checkpoint_index = checkpoint_index
	corr.checkpoint_respawn_x = exit_x + 128.0
	corr.cam_center = Vector2(entry_x + _CORR_W * 0.5, mid_y)
	corr.cam_zoom = 2.0
	add_child(corr)
	corr.setup(_player)
	return corr

# ── Inimigos por zona ────────────────────────────────────────────────────────

func _make_zone_trigger(node_name: String, rect: Rect2, on_enter: Callable) -> Area2D:
	var area := Area2D.new()
	area.name = node_name
	area.collision_layer = 0
	area.collision_mask = 2
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	cs.shape = shape
	area.add_child(cs)
	area.position = rect.position + rect.size * 0.5
	area.body_entered.connect(func(body: Node) -> void:
		if body.is_in_group("player"):
			on_enter.call())
	add_child(area)
	return area

# table: {PackedScene: [Vector2, ...]}. Spawna uma vez por zona.
func _spawn_zone(zone: int, table: Dictionary) -> void:
	if DebugBoot.no_enemies or _zone_enemies.has(zone):
		return
	var spawned: Array[Node] = []
	for scene: PackedScene in table:
		for pos: Vector2 in table[scene]:
			var e := scene.instantiate() as Node2D
			e.global_position = pos
			add_child(e)
			spawned.append(e)
	_zone_enemies[zone] = spawned

# ── Sala do boss (porta aberta + trigger, padrão B como stages 02-08) ────────

# seal_right=false pra sala que TEM continuação pela direita (as 7 primeiras do
# gauntlet). A parede da direita aqui nasceu do padrão das fases 02-08, onde a arena
# ENCERRA a fase e ela é o fim do mundo; no gauntlet, com altura cheia (de 288 até o
# piso em 800), ela selava a sala e o corredor seguinte ficava atrás dela — abrir a
# porta não adiantava, porque a porta fica 34px ANTES da parede. Medido com o bot:
# BOT_STUCK:walk_to@2027 encostado na Ignarath_BossWallR [2048,2112], com a porta já
# aberta. Nenhum jogador passava da primeira sala.
func _build_boss_room(boss: BossBase, zone: String, left: float, right: float,
		seal_right: bool = true) -> void:
	_floor_seg(zone, left, right)
	var wall_h := _BOSS_INTERIOR + 64.0
	if seal_right:
		_solid_block(zone, "%s_BossWallR" % boss.name, right + 32.0, FLOOR_Y - wall_h * 0.5, 64.0, wall_h)
	var lintel_h := _BOSS_INTERIOR - _BOSS_DOOR_H
	_solid_block(zone, "%s_BossWallLTop" % boss.name, left + 32.0,
			FLOOR_Y - _BOSS_DOOR_H - lintel_h * 0.5, 64.0, lintel_h)
	_ceil_segs.append([left, right + 64.0, FLOOR_Y - _BOSS_INTERIOR, zone])
	boss.global_position = Vector2((left + right) * 0.5, FLOOR_Y - 64.0)
	boss.auto_aggro = false
	boss.arena_left = left + 64.0
	boss.arena_right = right - 64.0
	boss.arena_floor = FLOOR_Y
	# O boss é resolvido na hora, pelo nome, sem capturar o nó: com `--noenemies=1` (bot)
	# ele é liberado no _ready e a captura pendurada fazia o engine cuspir
	# "Nonexistent function 'aggro' in base 'Nil'" ao entrar na sala. Mesmo caso já
	# corrigido nas fases 02-08 (commits 722ef2a e a4cc7c7).
	var boss_name := String(boss.name)
	_make_zone_trigger("%s_RoomTrigger" % boss.name,
			Rect2(left + 160.0, FLOOR_Y - 300.0, right - left - 320.0, 300.0),
			func() -> void:
				var b := get_node_or_null(NodePath(boss_name))
				if b:
					b.call("aggro"))

# ── Teto ─────────────────────────────────────────────────────────────────────

func _build_ceilings() -> void:
	var body := StaticBody2D.new()
	body.name = "CeilSegs"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for s: Array in _ceil_segs:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(s[1] - s[0], 64.0)
		cs.shape = sh
		cs.position = Vector2((s[0] + s[1]) * 0.5, s[2] - 32.0)
		body.add_child(cs)
	body.set_meta("skip_base_draw", true)

func _draw() -> void:
	draw_rect(Rect2(-2000, -2000, 40000, 6000), _BG_COLOR)
	super._draw()
	_draw_ceilings()

func _draw_ceilings() -> void:
	var ts := float(_TS)
	for s: Array in _ceil_segs:
		var tex := _cached_override_tex(_zone_tile_path(s[3]))
		if tex == null:
			continue
		var sts := TileAtlas.cell_size(tex)   # 64 na V06, 32 no legado
		var x0: float = s[0]
		var x1: float = s[1]
		var yb: float = s[2]
		var x := x0
		while x < x1:
			var y := yb - _CEIL_THICK
			while y < yb:
				var bottom := y + ts >= yb
				var left := x <= x0
				var right := x + ts >= x1
				var tile := Vector2i(2, 1)
				if bottom and left:    tile = Vector2i(0, 2)
				elif bottom and right: tile = Vector2i(3, 3)
				elif bottom:           tile = Vector2i(1, 2)
				draw_texture_rect_region(tex, Rect2(x, y, ts, ts),
					Rect2(float(tile.x) * sts, float(tile.y) * sts, sts, sts))
				y += ts
			x += ts
