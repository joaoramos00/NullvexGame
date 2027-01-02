# stages/stage_05/stage_05_scene.gd — Galerix (vento)
# Rebuild completo no molde dos stages 02/03/04: estende a base stage_scene.gd,
# zonas construídas em código, 2 corredores com checkpoint e arena de boss.
# Identidade de vento:
#   Z1 corrente horizontal — rajadas empurram o jogador ao longo do piso
#   Z2 coluna de updraft   — shaft vertical erguido por câmaras de empuxo
#   Z3 plataformas soltas  — deslizam quando pisadas, sobre abismo
#   Z4 corredor final      — canhões de vento até a sala do Galerix
extends "res://stages/stage_scene.gd"

const _BLIZZARD := preload("res://stages/stage_02/blizzard_zone.gd")
const _LIFT := preload("res://stages/stage_04/lift_zone.gd")
const _SLIDER := preload("res://stages/stage_05/sliding_platform.gd")
const _GALE := {
	"runner":   preload("res://characters/enemies/stage_05/enemy_gale_runner.tscn"),
	"glider":   preload("res://characters/enemies/stage_05/enemy_claw_glider.tscn"),
	"lancer":   preload("res://characters/enemies/stage_05/enemy_airfoil_lancer.tscn"),
	"harrier":  preload("res://characters/enemies/stage_05/enemy_sky_harrier.tscn"),
	"wisp":     preload("res://characters/enemies/stage_05/enemy_turbine_wisp.tscn"),
	"swarm":    preload("res://characters/enemies/stage_05/enemy_feather_swarm.tscn"),
	"grappler": preload("res://characters/enemies/stage_05/enemy_gale_grappler.tscn"),
	"turret":   preload("res://characters/enemies/stage_05/enemy_gale_turret.tscn"),
	"fan":      preload("res://characters/enemies/stage_05/enemy_updraft_fan.tscn"),
}

const FLOOR_Y := 800.0     # piso de Z1 e do shaft (base)
const FLOOR_Y2 := -800.0   # piso elevado de Z2(topo)/Z3/Z4/boss
const _CORR_INTERIOR := 192.0

const _CP1_ENTRY_X := 3136.0
const _CP1_EXIT_X := 4032.0
const _CP2_ENTRY_X := 8000.0
const _CP2_EXIT_X := 8896.0
const _BOSS_L := 10240.0
const _BOSS_R := 11648.0

# Roster de vento por zona: kind (chave de _GALE) → posições.
const Z1_ENEMIES := {
	"runner": [Vector2(700.0, 760.0), Vector2(2100.0, 760.0)],
	"glider": [Vector2(1400.0, 760.0)],
	# 2450 e não 2700: a alcova do Gravitus ocupa 2688–3104 (poço + coluna do portão).
	"lancer": [Vector2(2450.0, 760.0)],
}
const Z2_ENEMIES := {
	# Nada voador acima de y-200: o trecho de wall jump (-800..-384) é de precisão e
	# levar um golpe em pleno chute não tem resposta. (A wisp estava em -500, o
	# harrier em -300.)
	"harrier": [Vector2(4200.0, 400.0), Vector2(4300.0, -100.0)],
	"wisp":    [Vector2(4100.0, 0.0), Vector2(4350.0, 200.0)],
	# enemy_updraft_fan (Task 5) não era spawnado em zona nenhuma — órfão até
	# a revisão final da Task 10. Shaft interior x:[4064,4448]; alturas
	# espaçadas ao longo da subida, complementando o lift_zone.
	"fan":     [Vector2(4256.0, 400.0), Vector2(4256.0, -200.0)],
}
const Z3_ENEMIES := {
	"swarm":    [Vector2(5600.0, -850.0), Vector2(7200.0, -850.0)],
	"grappler": [Vector2(6400.0, -900.0)],
}
const Z4_ENEMIES := {
	# y=-840 = FLOOR_Y2(-800) - 40, mesmo offset "40px acima da superfície" que
	# Z1_ENEMIES usa sobre FLOOR_Y(800) (y=760). O valor anterior (736.0) era
	# resto do scaffold da Task 6 (calibrado pro piso baixo FLOOR_Y, não pro
	# piso elevado FLOOR_Y2 de Z4) — o turret (tem gravidade, ver
	# enemy_gale_turret.gd::_physics_process) caía 1536px no vazio até o
	# kill-plane, nunca ficando de pé no corredor.
	"turret": [Vector2(9200.0, -840.0), Vector2(9900.0, -840.0)],
}

var _door_tex: Texture2D = null
var _glass_tex: Texture2D = null
var _camera_locked := false
var _camera_target := Vector2.ZERO
var _camera_zoom_tgt := 2.0
var _zone1_enemies: Array[Node] = []
var _zone2_enemies: Array[Node] = []
var _zone3_enemies: Array[Node] = []
var _zone4_enemies: Array[Node] = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if StageManager.current_stage_id < 0:
		StageManager.current_stage_id = 5
	super._ready()
	_door_tex = load("res://stages/door_pixellab.png") as Texture2D
	_glass_tex = load("res://stages/stage_05/stage_05_glass.png") as Texture2D
	_setup_corridors()
	_build_zone1()
	_build_secrets()
	_build_zone2()
	_build_zone3()
	_build_zone4()
	_build_boss_arena()
	_build_zone_ceilings05()
	_setup_zone_triggers()
	_spawn_zone_enemies(1)
	queue_redraw()

func _zone_tile_path(zone: String) -> String:
	# Case EXATO do arquivo (PCK web é case-sensitive). Arena do boss usa z4.
	var z := zone.to_lower()
	if z == "boss":
		z = "z4"
	return "res://stages/stage_05/Stage_05T_%s.png" % z

func _process(delta: float) -> void:
	var cam := $Camera2D as Camera2D
	if _camera_locked:
		cam.global_position = cam.global_position.lerp(_camera_target, 0.12)
		cam.zoom = cam.zoom.lerp(Vector2(_camera_zoom_tgt, _camera_zoom_tgt), 0.12)
		queue_redraw()
		return
	if not DebugBoot.bot_enabled:
		cam.zoom = cam.zoom.lerp(Vector2(2.0, 2.0), 0.12)
	super._process(delta)

# ── Corredores (checkpoints) ─────────────────────────────────────────────────

func _setup_corridors() -> void:
	_make_corridor("CP1", _CP1_ENTRY_X, _CP1_EXIT_X, "z1", FLOOR_Y, 1)
	_make_corridor("CP2", _CP2_ENTRY_X, _CP2_EXIT_X, "z3", FLOOR_Y2, 2)

func _make_corridor(name_prefix: String, entry_x: float, exit_x: float, zone: String, floor_y: float, checkpoint_index: int) -> CorridorSection:
	var width := exit_x - entry_x
	var corr := CorridorSection.new()
	corr.name = name_prefix
	corr.tileset = _cached_override_tex(_zone_tile_path(zone))
	corr.glass_tex = _glass_tex
	corr.door_tex = _door_tex
	var floor_cy := floor_y + 32.0
	var ceil_cy := floor_y - _CORR_INTERIOR - 32.0
	var mid_y := (floor_cy + ceil_cy) * 0.5
	corr.floor_center = Vector2(entry_x + width * 0.5, floor_cy)
	corr.floor_size = Vector2(width, 64.0)
	corr.ceil_center = Vector2(entry_x + width * 0.5, ceil_cy)
	corr.ceil_size = Vector2(width, 64.0)
	corr.wall_l_center = Vector2(entry_x, mid_y)
	corr.wall_l_size = Vector2(64.0, _CORR_INTERIOR + 64.0)
	corr.wall_r_center = Vector2(exit_x, mid_y)
	corr.wall_r_size = Vector2(64.0, _CORR_INTERIOR + 64.0)
	corr.entry_x = entry_x
	corr.exit_x = exit_x
	corr.save_checkpoint = true
	corr.heal_on_entry = false
	corr.checkpoint_index = checkpoint_index
	corr.checkpoint_respawn_x = exit_x + 128.0
	corr.cam_center = Vector2(entry_x + width * 0.5, mid_y)
	corr.cam_zoom = 2.0
	corr.glass_lateral_x = entry_x - 64.0
	corr.glass_fill_x = entry_x
	corr.glass_fill_cols = int(width / 64.0)
	corr.camera_lock_requested.connect(_on_corridor_cam_lock)
	corr.player_traversed.connect(_on_corridor_traversed)
	add_child(corr)
	corr.setup(_player)
	return corr

func _on_corridor_cam_lock(center: Vector2, zoom: float) -> void:
	_camera_locked = true
	_camera_target = center
	_camera_zoom_tgt = zoom

func _on_corridor_traversed() -> void:
	_camera_locked = false

# ── Spawn de inimigos por zona ───────────────────────────────────────────────

func _setup_zone_triggers() -> void:
	_make_zone_trigger("Z2Trigger", Rect2(_CP1_EXIT_X, -1600.0, 3200.0, 2500.0), 2)
	_make_zone_trigger("Z3Trigger", Rect2(4800.0, -1600.0, 3200.0, 900.0), 3)
	_make_zone_trigger("Z4Trigger", Rect2(_CP2_EXIT_X, -1600.0, 2200.0, 900.0), 4)

func _make_zone_trigger(node_name: String, rect: Rect2, zone: int) -> void:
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
			_spawn_zone_enemies(zone))
	add_child(area)

func _spawn_zone_enemies(zone: int) -> void:
	if DebugBoot.no_enemies:
		return
	var target: Array[Node]
	var table: Dictionary
	match zone:
		1: target = _zone1_enemies; table = Z1_ENEMIES
		2: target = _zone2_enemies; table = Z2_ENEMIES
		3: target = _zone3_enemies; table = Z3_ENEMIES
		4: target = _zone4_enemies; table = Z4_ENEMIES
		_: return
	if not target.is_empty():
		return
	for kind: String in table:
		var scene: PackedScene = _GALE[kind]
		for pos in table[kind]:
			var e := scene.instantiate()
			(e as Node2D).global_position = pos
			add_child(e)
			target.append(e)

# ── Helpers de terreno (mesmo vocabulário dos stages 02/03/04) ───────────────

func _floor_seg(zone: String, x0: float, x1: float, surface_y: float, dr: int = 3) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.name = "%s_Floor_%d" % [zone, int(x0)]
	b.collision_layer = 1
	b.collision_mask = 0
	var w := x1 - x0
	var h := dr * float(_TS)
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(w, h)
	cs.shape = shape
	cs.position = Vector2(x0 + w * 0.5, surface_y + h * 0.5)
	b.add_child(cs)
	b.set_meta("lava_override", _zone_tile_path(zone))
	add_child(b)
	return b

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

func _glass_wall(x_center: float, top_y: float, height: float) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.name = "Z_Glass_%d" % int(x_center)
	b.collision_layer = 1
	b.collision_mask = 0
	b.add_to_group("no_wall_grab")
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(64.0, height)
	cs.shape = shape
	cs.position = Vector2(x_center, top_y + height * 0.5)
	b.add_child(cs)
	b.set_meta("tileset_override", "res://stages/stage_05/stage_05_glass.png")
	add_child(b)
	return b

func _fixed_plat(n: String, zone: String, cx: float, top_y: float, w: float = 128.0) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.name = n
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = Vector2(cx, top_y + 16.0)
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(w, 32.0)
	cs.shape = sh
	b.add_child(cs)
	b.set_meta("platform_override", _zone_tile_path(zone))
	add_child(b)
	return b

func _wind_current(n: String, pos: Vector2, size: Vector2, force: Vector2) -> void:
	var w: Area2D = _BLIZZARD.new()
	w.name = n
	w.set("force", force)
	w.position = pos
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = size
	cs.shape = sh
	w.add_child(cs)
	add_child(w)

func _updraft_column(n: String, pos: Vector2, size: Vector2, force: float = 700.0) -> void:
	var l: Area2D = _LIFT.new()
	l.name = n
	l.set("lift_force", force)
	l.set("size", size)
	l.position = pos
	add_child(l)

func _sliding_plat(n: String, zone: String, pos: Vector2, dir: float = 1.0, dist: float = 220.0) -> void:
	var p: AnimatableBody2D = _SLIDER.new()
	p.name = n
	p.set("slide_dir", dir)
	p.set("slide_distance", dist)
	p.collision_layer = 1
	p.collision_mask = 0
	p.position = pos
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(96.0, 32.0)
	cs.shape = sh
	p.add_child(cs)
	p.set_meta("platform_override", _zone_tile_path(zone))
	add_child(p)

# ── Zona 1 — Entrada / corrente de vento horizontal ──────────────────────────

func _build_zone1() -> void:
	# Piso normal até o poço de entrada da alcova do Gravitus; de _ALCOVE_WELL_X a
	# x_in o piso cai 64px (topo 864) e de x_in em diante tudo sai de
	# `SecretAlcove.build`. A laje de teto dela devolve o piso a 800 até 3104.
	var alcove: Dictionary = SECRET_ALCOVES[0]
	_build_z1_ground()                                  # piso 0.._ALCOVE_WELL_X + o piso falso (SECRETS)
	_floor_seg("z1", _ALCOVE_WELL_X, alcove["x_in"], alcove["entry_top"])
	SecretAlcove.build(self, alcove["zone"], alcove["x_in"], alcove["x_end"],
		alcove["gate"], alcove["required"], alcove["gate_script"])
	# 1UP DENTRO da alcova (chão 928; 872 deixa o item 56px acima dele). O coração
	# segue à vista na Z3_ExtraLedge.
	var life := preload("res://stages/collectible.tscn").instantiate()
	life.name = "LifeUp"
	life.set("collectible_type", Collectible.Type.LIFE_UP)
	life.set("stage_id", 5)
	life.global_position = Vector2(2960.0, 872.0)
	add_child(life)
	# Passo D-bis do Plano 17: UM pickup de munição de habilidade na rota principal,
	# ANTES da alcova. Na fase 05 a alcova fica na Z1 (a peça só conhece o piso y800),
	# então não há "depois da subida": o pickup vai no trecho de piso que leva ao poço.
	# Reaparece a cada entrada e recarrega só a habilidade selecionada — conveniência,
	# não rede de segurança (a recarga garantida é `refill_all_ability_ammo()`).
	var ammo := preload("res://stages/collectible.tscn").instantiate()
	ammo.name = "AbilityAmmo"
	ammo.set("collectible_type", Collectible.Type.ABILITY_AMMO)
	ammo.set("stage_id", 5)
	ammo.global_position = Vector2(2300.0, 760.0)
	add_child(ammo)
	# Trechos de corrente: empurra a favor (ajuda travessia) e contra
	# (obriga cronometrar pulo) alternados ao longo da zona.
	_wind_current("Z1Wind_A", Vector2(900.0, 700.0), Vector2(700.0, 200.0), Vector2(140.0, 0.0))
	_wind_current("Z1Wind_B", Vector2(2400.0, 700.0), Vector2(700.0, 200.0), Vector2(-160.0, 0.0))

# ── Zona 2 — Coluna de updraft vertical ──────────────────────────────────────
# Shaft estreito (448px, 7 tiles) subindo de FLOOR_Y (piso) até FLOOR_Y2 (topo,
# 1600px acima) — câmara de empuxo cobre os primeiros 1184px (até y-384) e ergue
# o jogador; os 416px finais são de wall jump (Plano 17, ver SHAFT_* abaixo). Alcova lateral no meio do shaft guarda a armadura de Braços do Zael.

# ── Alcova de portão (Plano 17) ──────────────────────────────────────────────
# Portão do Gravitus, guardando o 1UP da fase (que ficava à vista na Z3_ExtraLedge).
# `SecretAlcove` só sabe o piso y800, e na fase 05 SÓ a Z1 tem piso nessa altura
# (a Z3/Z4 ficam em y-800): a alcova fica no fim da Z1, antes do corredor do CP1.
# x_end 3104 = face esquerda da parede do corredor (centrada em 3136); o poço de
# entrada são 2 tiles (2688–2816) com catch em 864. A geometria inteira sai de
# `SecretAlcove.build`; esta tabela é a fonte do x e a que o gate lê.
# `gate_script` null ⇒ `AbilityGate` (só abre com o projétil do Gravitus).
const SECRET_ALCOVES := [
	{"zone": "z1", "x_in": 2816.0, "x_end": 3104.0, "gate": "Z1_GravitusGate",
	 "required": "gravitus", "entry_top": FLOOR_Y + 64.0, "gate_script": null},
]
const _ALCOVE_WELL_X := 2688.0

# SEGREDOS do registro 1 (guardam o Coração da fase). Convenção das chaves e a
# geometria: `stages/secret_chamber.gd` (a fase constrói DELA; o gate
# `tests/test_secret_escape.gd` mede o construído contra ela).
# Fase 05: PISO FALSO — um trecho de NUVEM. No piso da Z1 (topo 800), 128px são uma
# `CrumblingLedge` desenhada com o tile da z4 (nuvem branca, crosta azul) no meio da terra da
# z1 (crosta marrom): cede 0.5s depois do pouso e VOLTA em 1.2s. Sob ela há um poço de 128 de
# largura e 192 de vão livre, com o Coração. Caráter: é um patamar de céu no meio do chão, e
# quem PARA em cima dele (para lutar com o corredor que nasce a 12px, em x2100) o atravessa;
# correndo, cruza antes de ceder (medido com o player real). Estreito de propósito: da laje ao
# piso do poço são 256px, então a volta é por WALL KICK nas duas faces, e quem ficou preso
# com a laje recomposta a reabre tocando-a por baixo. Fica a 576px do poço da alcova do
# Gravitus (2688) e a 1630px da coluna da armadura de Braços (x3872..4192, a Z2): nada do
# segredo toca aquela geometria. Sob o bot a laje fica SÓLIDA (`CrumblingLedge` não cede com
# `bot_enabled`): a rota do bot passa por cima, intacta.
const SECRETS := [
	{"zone": "z1", "face_zone": "z4", "kind": "false_floor", "x_in": 2112.0, "x_end": 2240.0,
	 "interior_top": 864.0, "interior_bottom": 1056.0, "piece": "Z1_CloudPatch",
	 "clue": "um trecho de 128px do piso da Z1 é de NUVEM (tile da z4: branco com crosta azul) no meio da terra de crosta marrom da z1, e logo abaixo da laje uma fresta de 64x64 deixa ver o poço vazio por baixo do piso"},
]
# Terreno ao redor do segredo (o gate o chama antes de `_build_secrets`): o piso da Z1,
# dos dois lados da laje, rente ao topo dela.
const SECRET_CONTEXT := ["_build_z1_ground", "_build_zone_ceilings05"]

## O piso da Z1 (0.._ALCOVE_WELL_X) com o trecho do piso falso aberto: vai de 0 até `x_in`
## e de `x_end` até o poço da alcova; a laje (`SecretChamber.build`) fecha o vão rente a eles.
func _build_z1_ground() -> void:
	var e: Dictionary = SECRETS[0]
	_floor_seg("z1", 0.0, e["x_in"], FLOOR_Y)
	_floor_seg("z1", e["x_end"], _ALCOVE_WELL_X, FLOOR_Y)

func _build_secrets() -> void:
	for e: Dictionary in SECRETS:
		match e["kind"]:
			"false_floor":
				SecretChamber.build(self, e)
				_place_secret_heart(e)
			_:
				push_error("stage_05: kind de segredo sem construtor: %s" % e["kind"])

## O Coração mora no poço, 56px acima do piso, na metade direita (a fresta fica à
## esquerda e não o mostra). Continua um `collectible.tscn` (grupo "collectible": a
## seta-radar do Capacete o enxerga — é a rede de segurança do segredo).
func _place_secret_heart(e: Dictionary) -> void:
	var g := SecretChamber.geometry(e)
	var inn: Rect2 = g["interior"]
	var heart := preload("res://stages/collectible.tscn").instantiate()
	heart.name = "Heart"
	heart.set("collectible_type", Collectible.Type.HEART)
	heart.set("stage_id", 5)
	heart.position = Vector2(inn.position.x + (SecretChamber.GAP + inn.size.x) * 0.5, inn.end.y - 56.0)
	add_child(heart)

# ── Subida obrigatória no TOPO da coluna de updraft (Plano 17, Tarefa 9) ─────
# A fase 05 já sobe: a Z2 é um shaft de 1600px erguido por câmara de empuxo, e a
# Z3 nasce em y-800. Não ganha um segundo poço. O que ela ganha é o ÚLTIMO TRECHO
# sem vento: a `Z2_Updraft` deixou de chegar ao piso de pouso (antes ia a y-850, 50px
# ACIMA da superfície -800, e levava o player até a saída sem um único chute) e
# agora morre em `SHAFT_BOTTOM` (-384). Dali ao piso de pouso (-800) são 416px de
# wall jump por baffles, na mesma coluna e entre as MESMAS paredes (interior 384:
# 4064–4448, medido com `--geom=05`). Interior 384 com baffle de 192 deixa vão livre
# 192, o mesmo vão de todo o rollout.
# O topo do shaft (-800) é o topo do piso de pouso: a `Shaft_Wall_R` fica rente à
# superfície do `z2_Floor_4480` (x4480–4800): quem escala a face R chega ao topo da
# parede, passa por cima e anda ao piso de pouso.
# Tabelas no formato das `_Z4_*` da fase 01 (topos ≡ 32 mod 64); o gate de dimensões
# `tests/test_shaft_dims.gd` lê ESTAS constantes.
const SHAFT_RECT := Rect2(4064.0, -800.0, 384.0, 416.0)   # interior 384, fundo y-384
const SHAFT_MOUTH := Rect2(0.0, 0.0, 0.0, 0.0)            # sem boca: sai por cima da parede R
const SHAFT_CEIL_GAP := Vector2(4064.0, 4448.0)           # sem tampa: o interior é a saída
const SHAFT_PLAT_DEPTH := 192.0                           # vão livre 384-192 = 192
const SHAFT_BOTTOM := -384.0                              # = SHAFT_RECT.end.y; topo do empuxo
# [nome, lado, topo, espinhos_embaixo] — topos ≡32 (mod 64). UM baffle, L, topo -608,
# no meio dos 416px: é o descanso. A subida em si é a ESCADA DE CHUTES pela face R, que
# fica inteira livre até o topo (-800): cada chute de parede sobe ~131px, e a parede
# acaba rente ao piso de pouso, então o último chute já passa por cima dela e o player
# anda pra Z3. Medido com o bot: um baffle ACIMA da face que se escala (R em cima de
# um chute vindo da L, ou o contrário) barra o chute pela base — a 1ª versão desta
# tabela (R,L,R a cada 128) travou o bot a 543px de altura por isso.
const SHAFT_WALL_PLATS := [
	["Z2ShaftPlat1", "L", -608.0, false],
]
# Sem saliências: o baffle é o descanso (o sujeito do gate declara `rests_are_baffles`).
const SHAFT_FOOTHOLDS := []
# O QUE SEGURA ESTA SUBIDA: só o bot (`tests/bot/paths/stage_05.gd`). O gate de
# dimensões modela escada de parede como ALCANCE, não como escada, e não tem limite
# inferior para o descanso: zerar o baffle é pego, mas um baffle único longe demais
# da saída passa verde. Que 416px de chutes pela face R sobem de verdade foi medido
# pela corrida de bot, nenhum teste de aritmética prova isso.
const SHAFT_CRUMBLES := []

const _Z2_SHAFT_L := 4032.0
const _Z2_SHAFT_R := 4480.0
const _Z2_SHAFT_TOP := FLOOR_Y2
const _Z2_SHAFT_BOTTOM := FLOOR_Y
const _Z2_ARMOR_ALCOVE_Y := 32.0

func _build_zone2() -> void:
	# Piso da base do shaft. Sem ele o interior do shaft ([4064,4448] em y800) era vão
	# aberto até o kill plane (y1500): quem entrasse pelo corredor caía direto, e o
	# updraft não segura ninguém parado (empuxo 700 < gravidade 980 = 280px/s² pra
	# baixo). Achado pelo bot: died@4256,1602.
	_floor_seg("z2", _Z2_SHAFT_L, _Z2_SHAFT_R, FLOOR_Y)
	# Parede ESQUERDA do shaft: começa na linha do teto do corredor (y608), não no chão.
	# Descendo até y832 ela tapava a porta de saída do CP1 — o vão livre do corredor é
	# y[608,800] em x~4032, exatamente onde a parede ficava — e a zona 2 virava
	# inalcançável (o corredor terminava em parede). Mesma ideia da Z2_WallR, que
	# não pode tapar a saída pra Z3 (ver abaixo).
	# Plano 17: as paredes de BAIXO terminam em SHAFT_BOTTOM (-384); de lá até -800
	# quem as constrói é o `ShaftSection` do topo (mesmas faces, 4064 e 4448).
	# Janela de 128px (y-96..32) na parede ESQUERDA, por onde se alcança a
	# `Z2_ArmorLedge`: a parede direita é a face da subida obrigatória e fica inteira.
	var wallL_win_top := -96.0
	var wallL_win_bot := 32.0
	_solid_block("z2", "Z2_WallL", _Z2_SHAFT_L,
		(wallL_win_bot + 576.0) * 0.5, 64.0, 576.0 - wallL_win_bot)
	var wall_l_upper := _solid_block("z2", "Z2_WallL_Upper", _Z2_SHAFT_L,
		(SHAFT_BOTTOM + wallL_win_top) * 0.5, 64.0, wallL_win_top - SHAFT_BOTTOM)
	# Face externa lisa: sem wall grab, quem sai pela janela nao escala por fora ate
	# o topo da parede e atravessa o vao de dash — atalho da subida obrigatoria.
	wall_l_upper.add_to_group("no_wall_grab")
	# Desenho: `_solid_block` poe `lava_override`, que pinta no minimo 7 linhas (288px
	# -> 5 fisicas, 7 desenhadas) e cobriria a janela de rocha. `tileset_override`
	# (modo fill) desenha exatamente o retangulo de colisao, y-384..-96.
	var wl_tile = wall_l_upper.get_meta("lava_override")
	wall_l_upper.remove_meta("lava_override")
	wall_l_upper.set_meta("tileset_override", wl_tile)
	# Medido (revisao final do Plano 18): o super pulo de Galerix (~295px) a partir da
	# saliencia (pes em y32) leva o topo do corpo a -343, 41px aquem dos -384 que
	# precisa pra agarrar `Shaft_Wall_L` e pular a subida obrigatoria. O fecho vale por
	# pouco: subir a saliencia, baixar `Shaft_Wall_L` ou pôr qualquer degrau nessa
	# coluna reabre o atalho. `no_wall_grab` aqui tambem alisa 288px da face esquerda
	# INTERIOR do shaft, nao so a face externa.
	# Z2_WallR (do fundo até SHAFT_BOTTOM) e o trecho de cima, do `ShaftSection`,
	# formam uma parede só até y-800, rente à superfície do piso de pouso: a saída
	# pra Z3 é POR CIMA dela (a antiga parede parava em -672 e deixava o empuxo
	# fazer o serviço). `z2_Floor_4480` cobre 4480–4800, então a parede nunca
	# veda a saída — só o interior 4064–4448 fica sem teto.
	var wallr_bottom := _Z2_SHAFT_BOTTOM + 32.0
	var wallr_top := SHAFT_BOTTOM
	var wallr_h := wallr_bottom - wallr_top
	var wallr_cy := (wallr_bottom + wallr_top) * 0.5
	_solid_block("z2", "Z2_WallR", _Z2_SHAFT_R, wallr_cy, 64.0, wallr_h)
	# Câmara de empuxo: cobre a coluna do fundo (1350) até SHAFT_BOTTOM. Era
	# [-850, 1350], 50px ACIMA da superfície do piso de pouso (-800), de propósito
	# (folga de momento pra chegar na plataforma) — e por isso a subida inteira era
	# de vento. Ver task-10-final-review-fix-report.md pra a aritmética antiga.
	# Plano 17: o empuxo MORRE em SHAFT_BOTTOM (-384) — antes ia a y-850 e erguia o
	# player até a saída. Base inalterada (1350); o último trecho é de wall jump.
	var lift_bottom := 1350.0
	_updraft_column("Z2_Updraft", Vector2((_Z2_SHAFT_L + _Z2_SHAFT_R) * 0.5, (SHAFT_BOTTOM + lift_bottom) * 0.5),
		Vector2(_Z2_SHAFT_R - _Z2_SHAFT_L - 32.0, lift_bottom - SHAFT_BOTTOM), 700.0)
	_build_shaft_top()
	# Alcova lateral pro colectável (armadura Braços do Zael), na parede ESQUERDA:
	# janela da `Z2_WallL`/`Z2_WallL_Upper` (x4000..4064, y-96..32) abre direto na
	# `Z2_ArmorLedge` (x3872..4000, topo y32). A parede direita é a face da subida
	# obrigatória e nunca leva segredo (Plano 18; a 1ª tentativa, na direita, fez o
	# bot sair pela janela e cair).
	# Faixa andavel continua em y32: ledge (3872..4000) -> topo da Z2_WallL (4000..4064)
	# -> `Z2_ArmorFoot` (4064..4192, dentro do shaft). Sem um apoio no interior a
	# janela e indistinguivel de parede para quem sobe (medido no motor).
	_fixed_plat("Z2_ArmorLedge", "z2", _Z2_SHAFT_L - 96.0, _Z2_ARMOR_ALCOVE_Y, 128.0)
	_fixed_plat("Z2_ArmorFoot", "z2", _Z2_SHAFT_L + 96.0, _Z2_ARMOR_ALCOVE_Y, 128.0)
	var armor := preload("res://stages/collectible.tscn").instantiate()
	armor.set("collectible_type", Collectible.Type.ARMOR_ZAEL)
	armor.set("armor_piece", "arms")
	armor.global_position = Vector2(_Z2_SHAFT_L - 96.0, _Z2_ARMOR_ALCOVE_Y - 40.0)
	add_child(armor)
	# Aterrissagem no topo do shaft — plataforma plana levando pra Z3. Começa
	# no centro da Z2_WallR (não Z2_WallL): começar em _Z2_SHAFT_L cobriria o
	# interior do shaft [4064,4448] com essa laje (y:[-800,-608]), selando a
	# subida por baixo — bug crítico corrigido na revisão final da Task 10.
	_floor_seg("z2", _Z2_SHAFT_R, 4800.0, FLOOR_Y2)

# Trecho de wall jump do topo da coluna: `ShaftSection` entre y-800 e SHAFT_BOTTOM.
func _build_shaft_top() -> void:
	var shaft := ShaftSection.new()
	shaft.name = "Z2Shaft"
	shaft.tileset = _cached_override_tex(_zone_tile_path("z2"))
	shaft.outside_fill = 0.0        # sobe em céu aberto: fora das paredes não há rocha
	shaft.shaft_rect = SHAFT_RECT
	shaft.mouth_rect = SHAFT_MOUTH
	shaft.ceiling_gap = SHAFT_CEIL_GAP
	shaft.plat_depth = SHAFT_PLAT_DEPTH
	shaft.wall_plats = SHAFT_WALL_PLATS
	shaft.footholds = SHAFT_FOOTHOLDS
	shaft.spikes = []               # sem instant-kill: o perigo da fase é o vento
	shaft.crumbles = SHAFT_CRUMBLES
	shaft.shaft_mode_requested.connect(_on_shaft_mode)
	add_child(shaft)
	shaft.setup(_player)

func _on_shaft_mode(active: bool) -> void:
	if _cam_ctrl != null:
		_cam_ctrl.set_shaft_mode(active)

# ── Zona 3 — Plataformas deslizantes sobre abismo ────────────────────────────
# Piso fixo nas pontas (chegada de Z2 e chegada no corredor CP2), 3
# plataformas deslizantes no meio cobrindo o abismo — cada uma desliza numa
# direção diferente pra exigir timing, não só posição estática. Posições
# recalculadas a partir dos spans de mundo reais de _floor_seg/_sliding_plat
# (não os valores "de prosa"): o salto plano do jogador alcança ~196px
# (SPEED=200 × tempo de voo do JUMP_VELOCITY/GRAVITY) e ~118px de altura —
# ver docs/.../reference_jump_height.md. Cada trecho abaixo fica com folga
# (134-154px, margem sob o teto de 196px) medida ponta-a-ponta das
# collision shapes reais, não dos centros.
func _build_zone3() -> void:
	_floor_seg("z3", 4800.0, 5400.0, FLOOR_Y2)
	# Z3_Slide1: repouso [5552,5648]; desliza +1 até 220 → estende [5772,5868].
	# Piso1→repouso: 5552-5400=152px. Precisa esperar deslizar pra reduzir o
	# vão até a Slide2 (152→134px), por isso desliza NA DIREÇÃO da próxima.
	_sliding_plat("Z3_Slide1", "z3", Vector2(5600.0, FLOOR_Y2 - 16.0), 1.0, 220.0)
	# Z3_Slide2: repouso [6002,6098]; desliza -1 (PRA LONGE da Slide3) até 220
	# → mínimo [5782,5878]. Slide1(estendida, 5868)→repouso: 134px — pulo
	# direto funciona; mas o jogador precisa saltar pra Slide3 sem demorar
	# (senão ela deriva pra esquerda e o vão cresce) — aqui mora o "timing".
	_sliding_plat("Z3_Slide2", "z3", Vector2(6050.0, FLOOR_Y2 - 16.0), -1.0, 220.0)
	# Z3_Slide3: repouso [6252,6348]; desliza +1 até 260 → estende [6512,6608].
	# Slide2(repouso, 6098)→repouso: 154px. Espera deslizar pra alcançar o
	# piso2 (152px se saltar da extensão máxima).
	_sliding_plat("Z3_Slide3", "z3", Vector2(6300.0, FLOOR_Y2 - 16.0), 1.0, 260.0)
	_floor_seg("z3", 6760.0, _CP2_ENTRY_X, FLOOR_Y2)
	# Vida extra (1UP) + coração num desvio elevado, acessível ficando na
	# Z3_Slide1 até ela deslizar pra extensão máxima (dir +1, ~1.57s parado
	# nela) — nesse ponto seu span [5772,5868] fica embaixo da saliência
	# [5770,5930]: é só pular reto pra cima, 98px de ganho vertical (dentro do
	# teto de ~118px de altura de pulo). Pra continuar, desce de volta pra
	# Z3_Slide2 (ainda perto do repouso [6002,6098], já que a extensão da
	# Slide1 é rápida) e segue a sequência normal Slide2→Slide3.
	# A laje fica ACIMA do corredor de pulo (topo -1088, face de baixo -1056), não a
	# 66px do topo da plataforma como antes (-930..-898). Medido: em pé na Slide1 (topo
	# -832) a cabeça do player nasce em -912, ou seja DENTRO da faixa da laje antiga —
	# e como a deslizante anda sozinha enquanto alguém está em cima, quem ficava parado
	# era carregado pra baixo dela e espremido pra fora, no abismo (bot: o player
	# terminava em y-776, 138px abaixo da altura de pé). Não havia altura que
	# resolvesse com a laje no corredor: o player tem 80px, o pulo sobe 118px e a laje
	# tem 32px — 6px de folga total entre "caber embaixo" e "alcançar o topo". No apex
	# a cabeça chega a -1030, então a face de baixo precisa ficar acima disso.
	_fixed_plat("Z3_ExtraLedge", "z3", 5850.0, FLOOR_Y2 - 288.0, 160.0)
	# O 1UP que ficava AQUI mudou-se para dentro da alcova do `Z1_GravitusGate`
	# (ver SECRET_ALCOVES): portão que não guarda nada contraria a regra do spec.
	# O Coração que ficava AQUI (sobre a Z3_ExtraLedge) mudou-se para o poço do piso falso
	# da Z1 (ver SECRETS, `_build_secrets`).

# ── Zona 4 — Corredor final com canhões de vento ─────────────────────────────

func _build_zone4() -> void:
	_floor_seg("z4", _CP2_EXIT_X, _BOSS_L, FLOOR_Y2)

# ── Sala do boss (Galerix) ────────────────────────────────────────────────────
# Padrão B (porta aberta + trigger, skill new-boss-room): arena aberta,
# aggro por Area2D de entrada — não por distância.

# Debug ?zone=N: spawna o player no início de uma zona (padrão das fases 01-04).
func _zone_spawn(zone: int) -> Vector2:
	match zone:
		1: return Vector2(200.0, 720.0)      # Z1 — piso baixo (y800)
		2: return Vector2(4256.0, 720.0)     # base do shaft de updraft (entre as paredes)
		3: return Vector2(4900.0, -882.0)    # topo do shaft / início da Z3 (piso y-800)
		4: return Vector2(8950.0, -882.0)    # Z4, saída do CP2
		5: return Vector2(10340.0, -882.0)   # arena do boss
		_: return Vector2.ZERO
	return Vector2.ZERO

func _build_boss_arena() -> void:
	_floor_seg("boss", _BOSS_L, _BOSS_R, FLOOR_Y2)
	# Parede direita (fim de arena, sem porta): altura 512 (8 tiles, múltiplo
	# de 64 — regra de ouro da skill new-boss-room) em vez dos 480 "de prosa"
	# do plano original (7.5 tiles, deixaria a última linha do tileset de lava
	# cortada ao meio).
	_solid_block("boss", "Boss_WallR", _BOSS_R + 32.0, FLOOR_Y2 - 256.0, 64.0, 512.0)
	_solid_block("boss", "Boss_WallL_Top", _BOSS_L + 32.0, FLOOR_Y2 - 352.0, 64.0, 256.0)
	var galerix := get_node_or_null("Galerix")
	if galerix:
		galerix.visible = true
		galerix.global_position = Vector2((_BOSS_L + _BOSS_R) * 0.5, FLOOR_Y2 - 64.0)
		galerix.set("auto_aggro", false)
		# Sem estes três, BossBase mantém os defaults de arena_left/right/floor
		# (100/1820/500 — coordenadas de outra parte do mapa, ver boss_base.gd:35-37),
		# deixando _clamp_to_arena()/os limites de _do_combat() como código morto
		# (bug crítico da Stage 06, ver memória project_stage06_rework — aqui o
		# dash de Galerix só não escapava por coincidência de timing, não por
		# estar de fato contido pela arena).
		galerix.set("arena_left", _BOSS_L + 64.0)
		galerix.set("arena_right", _BOSS_R - 64.0)
		galerix.set("arena_floor", FLOOR_Y2)
		var trig := Area2D.new()
		trig.name = "BossRoomTrigger"
		trig.collision_layer = 0
		trig.collision_mask = 2
		trig.position = Vector2((_BOSS_L + _BOSS_R) * 0.5, FLOOR_Y2 - 150.0)
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(_BOSS_R - _BOSS_L - 200.0, 300.0)
		cs.shape = sh
		trig.add_child(cs)
		add_child(trig)
		trig.body_entered.connect(func(b: Node) -> void:
			# O boss é resolvido na hora, sem capturar o nó: com `--noenemies=1` (bot) o
			# `stage_scene._ready()` libera o boss, e a captura pendurada fazia o engine
			# cuspir "Lambda capture at index 0 was freed" + erro de script ao entrar na
			# sala. Mesmo caso do stage_02 (commit 722ef2a).
			var boss := get_node_or_null("Galerix")
			if b is CharacterBase and boss:
				boss.call("aggro"))
		# NÃO chamar $HUD.connect_to_boss(galerix) aqui: Galerix já existe como
		# filho direto da cena (.tscn, Task 6, visible=false) ANTES de
		# super._ready() rodar — o loop genérico de stage_scene.gd::_ready()
		# (`for child in get_children(): if child is BossBase: ...`) já pega
		# esse nó e faz esse wiring (player, HUD, boss_aggro/boss_intro_ended)
		# de graça. Diferente do padrão "boss tardio" do stage_00/stage_01
		# (Ignarath/IntroBoss só nascem via add_child() em runtime, depois de
		# super._ready(), por isso PRECISAM de wiring manual — ver memória
		# reference_late_boss_spawn_hud.md). Repetir connect_to_boss aqui
		# conectaria hp_changed/boss_aggro/boss_defeated da HUD DUAS vezes no
		# mesmo callable (erro "already connected" em runtime).
		if galerix.has_signal("boss_defeated"):
			galerix.connect("boss_defeated", _on_boss_defeated)

func _on_boss_defeated(_ability_id: String) -> void:
	GameManager.save_game()

# ── Teto por zona ─────────────────────────────────────────────────────────────
# [x0, x1, y_surface] por zona. Z2 não tem teto próprio (é o shaft vertical,
# coberto pelas paredes) — Z3/Z4/Boss ficam a 300px acima de FLOOR_Y2.
# Sem teto nos corredores CP1/CP2 (têm o próprio, ver CorridorSection.ceil_*):
# Z1 termina em _CP1_ENTRY_X (3136, não _CP1_EXIT_X=4032 — esse trecho é o
# corredor) e Z3 termina em _CP2_ENTRY_X (8000, não _CP2_EXIT_X=8896, mesmo
# motivo). Confirmado contra o terreno real construído em _build_zone1/_build_zone3
# (_floor_seg termina exatamente nesses X), não os números "de prosa" do plano
# original da Task 10 (que citava 4032/8896, os X de saída do corredor).
const _CEIL05_SEGS := {
	"Z1":   [[0.0, _CP1_ENTRY_X, FLOOR_Y - 500.0]],
	"Z3":   [[4800.0, _CP2_ENTRY_X, FLOOR_Y2 - 300.0]],
	"Z4":   [[8896.0, 10240.0, FLOOR_Y2 - 300.0]],
	"Boss": [[10240.0, 11648.0, FLOOR_Y2 - 352.0 - 256.0]],
}
const _CEIL05_TEX := { "Z1": "z1", "Z3": "z3", "Z4": "z4", "Boss": "z4" }
const _CEIL05_TOP := 128.0
# Tile de face do teto (1,2) só é opaca na metade de CIMA — a colisão nominal
# (s[2]) fica na borda do tile, onde a arte já é transparente. Sobe só a
# COLISÃO em meio tile; o visual continua no valor nominal. Ver memória
# reference_ceiling_collision_gap.
const _CEIL05_FACE_GAP := 32.0

func _build_zone_ceilings05() -> void:
	for zk: String in _CEIL05_SEGS:
		var body := StaticBody2D.new()
		body.name = "%sCeilSegs" % zk
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
		for s: Array in _CEIL05_SEGS[zk]:
			var cs := CollisionShape2D.new()
			var sh := SegmentShape2D.new()
			sh.a = Vector2(s[0], (s[2] as float) - _CEIL05_FACE_GAP)
			sh.b = Vector2(s[1], (s[2] as float) - _CEIL05_FACE_GAP)
			cs.shape = sh
			body.add_child(cs)

func _ceil05_surface_at(zk: String, wx: float) -> float:
	for s: Array in _CEIL05_SEGS[zk]:
		if wx >= (s[0] as float) and wx < (s[1] as float):
			return s[2]
	# Fronteira entre zonas: sem isso, o el/er da coluna de borda acha que a
	# zona vizinha "não tem teto ali" e desenha face semi-transparente em vez
	# de preenchimento sólido. Ver memória reference_ceiling_zone_boundary.
	for zk2: String in _CEIL05_SEGS:
		if zk2 == zk:
			continue
		for s: Array in _CEIL05_SEGS[zk2]:
			if wx >= (s[0] as float) and wx < (s[1] as float):
				return s[2]
	return -1.0

func _ceil05_solid(zk: String, wx: float, y: float) -> bool:
	var yb := _ceil05_surface_at(zk, wx)
	return yb > 0.0 and y < yb

func _draw() -> void:
	super._draw()
	_draw_zone_ceilings05()

func _draw_zone_ceilings05() -> void:
	var ts := float(_TS)
	for zk: String in _CEIL05_SEGS:
		var segs: Array = _CEIL05_SEGS[zk]
		var tex := _cached_override_tex(_zone_tile_path(_CEIL05_TEX[zk] as String))
		if tex == null:
			continue
		var sts := TileAtlas.cell_size(tex)   # 64 na V06, 32 no legado
		var x0f: float = segs[0][0]
		var x1f: float = segs[segs.size() - 1][1]
		var x := x0f
		while x < x1f:
			var yb := _ceil05_surface_at(zk, x)
			var y := _CEIL05_TOP
			while y < yb:
				var ed := not _ceil05_solid(zk, x, y + ts)
				var el := not _ceil05_solid(zk, x - ts, y)
				var er := not _ceil05_solid(zk, x + ts, y)
				var tile: Vector2i
				if   ed and el: tile = Vector2i(0, 2)
				elif ed and er: tile = Vector2i(3, 3)
				elif ed:        tile = Vector2i(1, 2)
				elif el:        tile = Vector2i(1, 0)
				elif er:        tile = Vector2i(3, 2)
				elif not _ceil05_solid(zk, x - ts, y + ts): tile = Vector2i(2, 2)
				elif not _ceil05_solid(zk, x + ts, y + ts): tile = Vector2i(3, 1)
				else:           tile = Vector2i(2, 1)
				draw_texture_rect_region(tex, Rect2(x, y, ts, ts),
					Rect2(float(tile.x) * sts, float(tile.y) * sts, sts, sts))
				y += ts
			x += ts
