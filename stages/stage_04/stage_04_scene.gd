# stages/stage_04/stage_04_scene.gd — Gravitus (gravidade)
# Rebuild completo no molde dos stages 02/03: estende a base stage_scene.gd,
# zonas construídas em código, 3 corredores com checkpoint e arena de boss.
# Identidade gravitacional:
#   Z1 poços de gravidade — sucção radial perto de poços/abismos + alcova secreta
#   Z2 câmaras de empuxo  — baixa gravidade: flutua sobre abismos e sobe a torre
#   Z3 esmagadores        — blocos que caem do teto em ciclos; poços = refúgios
#   Z4 singularidade      — sucção sobre abismo com pouso central + esmagador
extends "res://stages/stage_scene.gd"

const _WELL := preload("res://stages/stage_04/grav_well_zone.gd")
const _LIFT := preload("res://stages/stage_04/lift_zone.gd")
const _CRUSHER := preload("res://stages/stage_04/crusher.gd")
const _GATE := preload("res://stages/stage_02/ice_gate.gd")       # gate genérico (required_ability)
const _SPIKES_TEX := preload("res://stages/spikes.png")           # tira de espinhos do shaft da Z2
const _GRAV := {
	"guard":   preload("res://characters/enemies/stage_04/enemy_grav_guard.tscn"),
	"brute":   preload("res://characters/enemies/stage_04/enemy_mass_brute.tscn"),
	"mine":    preload("res://characters/enemies/stage_04/enemy_gravity_mine.tscn"),
	"pylon":   preload("res://characters/enemies/stage_04/enemy_crush_pylon.tscn"),
	"turret":  preload("res://characters/enemies/stage_04/enemy_singularity_turret.tscn"),
	"well":    preload("res://characters/enemies/stage_04/enemy_grav_well.tscn"),
	"drone":   preload("res://characters/enemies/stage_04/enemy_void_drone.tscn"),
	"orbiter": preload("res://characters/enemies/stage_04/enemy_debris_orbiter.tscn"),
	"mauler":  preload("res://characters/enemies/stage_04/enemy_orbit_mauler.tscn"),
}

const FLOOR_Y := 800.0

# Alcovas de portão da fase. A geometria (chão, laje, selo, portão, cobertura)
# vem inteira de `stages/secret_alcove.gd`; esta tabela é a ÚNICA fonte dos x/
# habilidade — `tests/test_secret_alcove.gd` mede a escapabilidade a partir DELA,
# e `entry_top` é o mesmo topo usado no catch do poço que serve de entrada.
# `gate_script` = _GATE ⇒ portão legado (ice_gate), comportamento inalterado.
const SECRET_ALCOVES := [
	{"zone": "z1", "x_in": 3100.0, "x_end": 3400.0, "gate": "Z1_VoltrixGate",
	 "required": "voltrix", "entry_top": FLOOR_Y + 64.0, "gate_script": _GATE},
	# Portão do Luxar (Plano 17): guarda o 1UP da fase, que antes ficava à vista
	# sobre a ilha Z4_FP1 (17420,620). `gate_script` null ⇒ `AbilityGate`, que ao
	# contrário do `ice_gate` legado da linha de cima exige o projétil DAQUELA
	# habilidade, não um tiro qualquer. A geometria é a mesma peça para os dois.
	{"zone": "z4", "x_in": 16400.0, "x_end": 16700.0, "gate": "Z4_LuxarGate",
	 "required": "luxar", "entry_top": FLOOR_Y + 64.0, "gate_script": null},
]

# ── Subida obrigatória da Z2 (Plano 17) ──────────────────────────────────────
# Arranjo MEDIDO com `--geom=04` (nenhuma coordenada estimada). O trecho
# 8360–9600 da Z2 corre plano (Z2_Floor_8360, topo 800) sob teto em y448; o shaft
# nasce em cima desse teto, no vão que `_CEIL04_SEGS` abre entre SHAFT_CEIL_GAP_L
# e SHAFT_CEIL_GAP_R, e sobe em céu aberto (`outside_fill = 0`).
# O envelope é o da fase 02, deslocado +2432 em x: interior 576 com baffles de
# 384 ⇒ vão livre de exatos 192px, o alcance de pulo no grid. Reaproveitar a
# grade já playtestada é de propósito — o que muda aqui é o PERIGO, não a medida.
#   · x9024–9088 = parede obrigatória. De y992 (dentro do piso) ao topo da boca
#     (y-992) ela veda o caminho: 448..992 é da stage (`Z2_ShaftWall`), de 448
#     pra cima é a parede direita do ShaftSection + a da boca. Passa-se POR CIMA.
#   · boca de 96px alinhada à DIREITA (8928–9024): sai-se no topo da parede.
#   · descida pela calha 9088–9280, fechada à direita por `Z2_ShaftChuteR`
#     (pendurada no teto, fundo em y448, pro piso seguir passável por baixo).
# CARÁTER (Plano 17, fase 04): ESPINHOS SOB OS BAFFLES. Esta é a primeira fase do
# jogo a usar `spikes_under` — o piloto (fase 03) e a fase 02 passavam tira
# nenhuma. Dois dos quatro baffles (Plat2 e Plat3) penduram tira de espinhos; o
# primeiro fica limpo para o pé da subida não ser instant-kill, e o quarto também. `spike_tex` é OBRIGATÓRIO (kill
# sem arte = morte invisível) e `setup()` grita se faltar.
const SHAFT_RECT := Rect2(8448.0, -576.0, 576.0, 1024.0)   # interior 576, fundo y448
const SHAFT_MOUTH := Rect2(8928.0, -992.0, 96.0, 416.0)    # boca à direita
const SHAFT_PLAT_DEPTH := 384.0                            # vão livre 576-384 = 192
const SHAFT_WALL_X := 9024.0                               # face esquerda da parede obrigatória
const SHAFT_WALL_W := 64.0
const SHAFT_CHUTE_X := 9280.0                              # parede direita da calha de descida
# Vão aberto no teto da zona. Vive aqui e é LIDO por `_CEIL04_SEGS` — o número
# não é redigitado lá. (Não confundir com `ShaftSection.ceiling_gap`, que é o vão
# da tampa do próprio shaft: lá vale o default, a boca.)
const SHAFT_CEIL_GAP_L := 8448.0    # = SHAFT_RECT.position.x
const SHAFT_CEIL_GAP_R := 9344.0    # = face direita da Z2_ShaftChuteR
# Lado de ENTRADA da parede. Não é o 8320 que sairia do deslocamento da fase 02:
# 8320 cai DENTRO do abismo 7800–8360. 8400 é o primeiro x com piso de verdade.
const SHAFT_RESPAWN := Vector2(8400.0, 720.0)
# [nome, lado, topo, espinhos_embaixo] — topos ≡32 (mod 64). A tira fica na parte
# INTERNA da base do baffle (8672–8800 nos dois lados, pelo recuo externo de
# `strip_x0`), então não pega a borda de montaria: pune quem atravessa o MEIO do
# poço na altura errada, não quem monta o baffle.
#
# CADÊNCIA 320 SOB BAFFLE ESPINHADO — a medida que custou uma corrida de bot.
# A folga de pé do gate (80px até a faixa de kill) NÃO basta: ela mede quem está
# EM PÉ, e o jogador que PULA sobe 117.6px. Em pé no topo T a origem fica em
# T−BODY_H e a cabeça do pulo em T−BODY_H−JUMP_RISE = T−197.6; a faixa de kill do
# baffle de cima (topo U) vai de U+STRIP_DROP a U+STRIP_DROP+STRIP_D, isto é de
# U+57 a U+89. Para o pulo não entrar nela é preciso
# T − U >= STRIP_DROP + STRIP_D + BODY_H + JUMP_RISE = 57+32+80+117.6 = 286.6,
# isto é 320 no grid de 64. (Em pé, a origem MEDIDA no motor fica em T−82, 2px
# mais folgada que a constante; o gate usa a constante, que é o lado seguro.)
# Com os 256 da fase 02 (que não tem espinho) o bot morreu
# ao simplesmente PULAR em cima da Plat2, sob a tira da Plat3 (died@8784,−77) —
# nenhum teste ficou vermelho, porque a folga de pé era de 167px.
# Daí o arranjo: 352 → 32 → −288 são passos de 320 e carregam os espinhos; a
# Plat4 fica a 192 da Plat3 e é LIMPA (192 < 286.6), e o topo dela a −480 deixa
# os 96px de folga de pé até a tampa (−576); a Plat4 da fase 02 (topo −416, mesma tampa) tinha 160.
const SHAFT_WALL_PLATS := [
	["Z2ShaftPlat1", "L",  352.0, false],   # pé da subida: sem espinho, de propósito
	["Z2ShaftPlat2", "R",   32.0, true],
	["Z2ShaftPlat3", "L", -288.0, true],
	["Z2ShaftPlat4", "R", -480.0, false],   # 192 acima da Plat3 ⇒ não pode ser espinhada
]
# SEM saliências, DE PROPÓSITO, pela MESMA razão da fase 02 (ver a nota longa em
# stage_02_scene.gd): interior 576 com baffle de 384 deixa exatos 192px de vão,
# então qualquer projeção de 64px na parede oposta na mesma faixa de y derruba o
# MIN_CLEAR_H do gate, e o que sobraria cai dentro de uma via de escalada. Aqui
# há ainda um terceiro impedimento: as tiras de espinho ocupam 8672–8800 em três
# alturas, e saliência sob uma tira é morte invisível (a folga de pé do gate mede
# até a faixa de kill, 25px ABAIXO da rocha). O descanso desta subida são os
# crumbles. `expects_footholds = false` em tests/test_shaft_dims.gd.
const SHAFT_FOOTHOLDS := []
# [nome, cx, topo, w] — um no meio de cada vão entre baffles, do lado em que o
# céu acima está livre. Os três ficam FORA da faixa x das tiras de espinho
# (8672–8800) de propósito: um crumble sob uma tira seria pouso com a cabeça na
# zona de morte. Folga de pé medida: 128px sobre a Plat1 (352-(192+32)) e sobre a Plat2
# (32-(-128+32)); nenhum crumble sobre a Plat3 (o vão Plat3→Plat4 mede 192, ver
# abaixo); 96 sobre a Plat4 contra a tampa (-480-(-576)). Corpo 80.
const SHAFT_CRUMBLES := [
	["Z2ShaftCrumble1", 8576.0,  192.0, 64.0],   # meio do vão baffle1→baffle2, faixa esquerda
	["Z2ShaftCrumble2", 8912.0, -128.0, 64.0],   # meio do vão baffle2→baffle3, faixa direita
	# O vão Plat3→Plat4 mede 192: crumble ali entalaria (não cabe apoio com 80px
	# de folga entre dois baffles a 192 de distância). Dois crumbles, como na fase 01.
]

const _CORR_INTERIOR := 192.0

const _CP1_ENTRY_X := 9600.0
const _CP1_EXIT_X := 10400.0
const _CP2_ENTRY_X := 15200.0
const _CP2_EXIT_X := 16000.0
const _CP3_ENTRY_X := 19200.0
const _CP3_EXIT_X := 20000.0
const _BOSS_L := 20000.0
const _BOSS_R := 21400.0

# Roster gravitacional por zona: kind (chave de _GRAV) → posições.
const Z1_ENEMIES := {
	"guard": [Vector2(700, 760), Vector2(2200, 760)],
	"mine":  [Vector2(1500, 600)],
	"drone": [Vector2(3800, 560)],
	"well":  [Vector2(3250, 760)],   # sobre o teto da alcova — guarda o segredo
}
const Z2_ENEMIES := {
	"guard":   [Vector2(6400, 760)],
	"mauler":  [Vector2(5900, 500), Vector2(8100, 500)],   # interceptam a flutuação nos vãos
	"orbiter": [Vector2(6800, 560)],
	"pylon":   [Vector2(8700, 760)],
	"mine":    [Vector2(9300, 600)],
}
const Z3_ENEMIES := {
	"guard":   [Vector2(10600, 760), Vector2(14500, 760)],
	"brute":   [Vector2(12400, 760)],
	"drone":   [Vector2(11200, 560)],
	"orbiter": [Vector2(13500, 540)],
	"mine":    [Vector2(14000, 620)],   # paira sobre o poço-refúgio
}
const Z4_ENEMIES := {
	"brute":  [Vector2(16300, 760)],
	"well":   [Vector2(16600, 760)],    # soma sucção com o poço do abismo
	"mauler": [Vector2(17400, 520)],
	"drone":  [Vector2(16950, 540)],
	"turret": [Vector2(18900, 740)],
	"pylon":  [Vector2(18700, 760)],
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
		StageManager.current_stage_id = 4
	super._ready()
	_door_tex = load("res://stages/door_pixellab.png") as Texture2D
	_glass_tex = load("res://stages/stage_04/stage_04_glass.png") as Texture2D
	_setup_corridors()
	_build_zone1()
	_build_zone2()
	_build_zone3()
	_build_zone4()
	_build_boss_arena()
	_build_zone_ceilings04()
	_build_secrets()
	_setup_zone_triggers()
	_spawn_zone_enemies(1)
	queue_redraw()

func _zone_tile_path(zone: String) -> String:
	# Case EXATO do arquivo (PCK web é case-sensitive). Arena do boss usa z4.
	var z := zone.to_lower()
	if z == "boss":
		z = "z4"
	return "res://stages/stage_04/Stage_04T_%s.png" % z

# Câmera: trava de corredor tem prioridade; fora dela, segue o player via base.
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
	_make_corridor("CP1", _CP1_ENTRY_X, _CP1_EXIT_X, 1)
	_make_corridor("CP2", _CP2_ENTRY_X, _CP2_EXIT_X, 2)
	_make_corridor("CP3", _CP3_ENTRY_X, _CP3_EXIT_X, 3)

func _make_corridor(name_prefix: String, entry_x: float, exit_x: float, checkpoint_index: int) -> CorridorSection:
	var width := exit_x - entry_x
	var corr := CorridorSection.new()
	corr.name = name_prefix
	var zone := "z2" if checkpoint_index == 1 else ("z3" if checkpoint_index == 2 else "z4")
	corr.tileset = _cached_override_tex(_zone_tile_path(zone))
	corr.glass_tex = _glass_tex
	corr.door_tex = _door_tex
	var floor_cy := FLOOR_Y + 32.0
	var ceil_cy := FLOOR_Y - _CORR_INTERIOR - 32.0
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
	_make_zone_trigger("Z2Trigger", Rect2(4800, 300, 4800, 900), 2)
	_make_zone_trigger("Z3Trigger", Rect2(_CP1_EXIT_X, 300, 4800, 900), 3)
	_make_zone_trigger("Z4Trigger", Rect2(_CP2_EXIT_X, 300, 3200, 900), 4)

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
		1:
			target = _zone1_enemies
			table = Z1_ENEMIES
		2:
			target = _zone2_enemies
			table = Z2_ENEMIES
		3:
			target = _zone3_enemies
			table = Z3_ENEMIES
		4:
			target = _zone4_enemies
			table = Z4_ENEMIES
		_:
			return
	if not target.is_empty():
		return
	for kind: String in table:
		var scene: PackedScene = _GRAV[kind]
		for pos in table[kind]:
			var e := scene.instantiate()
			(e as Node2D).global_position = pos
			add_child(e)
			target.append(e)

# ── Helpers de terreno (mesmo vocabulário dos stages 02/03) ──────────────────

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
	b.set_meta("tileset_override", "res://stages/stage_04/stage_04_glass.png")
	add_child(b)
	return b

func _recoverable_pit(zone: String, left_x: float, right_x: float, gap_x0: float, gap_x1: float, depth: float = 96.0) -> void:
	_floor_seg(zone, left_x, gap_x0, FLOOR_Y)
	_floor_seg(zone, gap_x1, right_x, FLOOR_Y)
	_floor_seg(zone, gap_x0, gap_x1, FLOOR_Y + depth)

func _deadly_gap(zone: String, left_x: float, right_x: float, gap_x0: float, gap_x1: float) -> void:
	_floor_seg(zone, left_x, gap_x0, FLOOR_Y)
	_floor_seg(zone, gap_x1, right_x, FLOOR_Y)
	_glass_wall(gap_x0 + 32.0, FLOOR_Y, 320.0)
	_glass_wall(gap_x1 - 32.0, FLOOR_Y, 320.0)

func _fp(n: String, zone: String, left_x: float, lc: int, pc: int, rc: int, er: int = 1) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.name = n
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = Vector2.ZERO
	var tile := 64.0
	var total_c := lc + pc + rc
	var floor_cs := CollisionShape2D.new()
	var fsh := RectangleShape2D.new()
	fsh.size = Vector2(total_c * tile, 2.0 * tile)
	floor_cs.shape = fsh
	floor_cs.position = Vector2(left_x + total_c * 0.5 * tile, FLOOR_Y + tile)
	b.add_child(floor_cs)
	var plat_cs := CollisionShape2D.new()
	var psh := RectangleShape2D.new()
	psh.size = Vector2(pc * tile, er * tile)
	plat_cs.shape = psh
	plat_cs.position = Vector2(left_x + (lc + pc * 0.5) * tile, FLOOR_Y - er * tile * 0.5)
	b.add_child(plat_cs)
	add_child(b)
	b.set_meta("fp_params", {
		"left_cols": lc, "plat_cols": pc, "right_cols": rc,
		"elev_rows": er, "depth_rows": 2, "hole_dir": 0,
		"left_x": left_x, "surface_y": FLOOR_Y, "tex_path": _zone_tile_path(zone),
	})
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

func _well_zone(n: String, pos: Vector2, pull: float = 220.0, radius: float = 240.0) -> void:
	var w: Area2D = _WELL.new()
	w.name = n
	w.set("pull_strength", pull)
	w.set("radius", radius)
	w.position = pos
	add_child(w)

func _lift(n: String, pos: Vector2, size: Vector2, force: float = 700.0) -> void:
	var l: Area2D = _LIFT.new()
	l.name = n
	l.set("lift_force", force)
	l.set("size", size)
	l.position = pos
	add_child(l)

func _crusher(n: String, cx: float, wait_t: float = 1.2, zone: String = "z3") -> void:
	# Bloco 128×96 em repouso embutido no teto (surface 448): centro y 496;
	# desce 260 → base a ~804 (esmaga até o chão). `zone` só escolhe a arte: o
	# esmagador nasceu na Z3, mas a Z2 ganhou um (Plano 17) e rocha de Z3 numa
	# parede de Z2 se vê de longe.
	var c: AnimatableBody2D = _CRUSHER.new()
	c.name = n
	c.set("wait_time", wait_t)
	c.collision_layer = 1
	c.collision_mask = 0
	c.position = Vector2(cx, 496.0)
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(128.0, 96.0)
	cs.shape = sh
	c.add_child(cs)
	c.set_meta("tileset_override", _zone_tile_path(zone))
	add_child(c)

# ── Zonas ─────────────────────────────────────────────────────────────────────

# Z1 — poços de gravidade: sucção radial perto do abismo + alcova secreta do
# Rapid (gate exige a habilidade do Voltrix — revisita).
func _build_zone1() -> void:
	_floor_seg("Z1", 0.0, 1200.0, FLOOR_Y)
	_fp("Z1_FP1", "z1", 1200.0, 3, 5, 3)          # 1200–1904, plat 1392–1712 topo 736
	_floor_seg("Z1", 1904.0, 2600.0, FLOOR_Y)
	_floor_seg("Z1", 2600.0, 2900.0, FLOOR_Y)
	_floor_seg("Z1", 2900.0, 3100.0, SECRET_ALCOVES[0]["entry_top"])   # catch do poço = entrada da alcova (topo 864)
	var alcove: Dictionary = SECRET_ALCOVES[0]
	SecretAlcove.build(self, alcove["zone"], alcove["x_in"], alcove["x_end"],
		alcove["gate"], alcove["required"], alcove["gate_script"])
	_deadly_gap("Z1", 3400.0, 4800.0, 4200.0, 4380.0)    # vão pulável, mas com sucção
	_well_zone("Z1_Well1", Vector2(4290.0, 620.0), 200.0, 240.0)

# Z2 — câmaras de empuxo: flutua sobre dois abismos largos e sobe a torre do
# SubTank pela lateral, tudo dentro das lift zones.
func _build_zone2() -> void:
	_floor_seg("Z2", 4800.0, 5600.0, FLOOR_Y)
	# vão mortal 5600–6160 (560): só atravessa flutuando no empuxo
	_floor_seg("Z2", 6160.0, 7800.0, FLOOR_Y)
	_glass_wall(5632.0, FLOOR_Y, 320.0)
	_glass_wall(6128.0, FLOOR_Y, 320.0)
	_lift("Z2_Lift1", Vector2(5880.0, 550.0), Vector2(760.0, 500.0))
	_solid_block("z2", "Z2_Tower", 7164.0, 640.0, 128.0, 320.0)   # torre: topo 480
	_lift("Z2_Lift2", Vector2(7000.0, 540.0), Vector2(200.0, 520.0))
	# vão mortal 7800–8360 (560), segunda flutuação
	_floor_seg("Z2", 8360.0, 9600.0, FLOOR_Y)
	_glass_wall(7832.0, FLOOR_Y, 320.0)
	_glass_wall(8328.0, FLOOR_Y, 320.0)
	_lift("Z2_Lift3", Vector2(8080.0, 550.0), Vector2(760.0, 500.0))
	# Poço no PÉ da subida (antes em 8900,600 r220, que alcançava as duas faces
	# agarráveis e o começo da escalada — perigo que o bot NÃO exercita, porque
	# `grav_well_zone` é inerte sob `DebugBoot.bot_enabled`). Recentrado no meio do
	# interior com raio 160: alcança 8576–8896 × y480–800, ou seja 128px de folga
	# até cada face (8448/9024) e nada acima do fundo do shaft (y448). Puxa quem
	# atravessa o vão aberto do pé, não quem escala.
	_well_zone("Z2_Well1", Vector2(8736.0, 640.0), 180.0, 160.0)
	_build_zone2_shaft()

# Subida obrigatória da Z2. Ver o bloco SHAFT_* no topo para o arranjo medido.
func _build_zone2_shaft() -> void:
	# Trecho da parede obrigatória abaixo do teto (de 448 ao piso). É a face que
	# o player agarra para sair do chão: jamais em "no_wall_grab".
	_solid_block("z2", "Z2_ShaftWall", SHAFT_WALL_X + SHAFT_WALL_W * 0.5, 720.0,
		SHAFT_WALL_W, 544.0)
	# Parede direita da calha de descida: pendurada no teto (fundo em y448), para
	# o piso seguir passável por baixo. Sem ela, quem cai do topo pela direita
	# pousa sobre a LINHA de colisão do teto (SegmentShape2D em y416).
	_build_chute_wall()
	# Borda esquerda da tampa do shaft (mesma cura das fases 02/03): sem ela o
	# overshoot na saída da boca vira bolso sem volta do lado de ENTRADA.
	_solid_block("z2", "Z2_ShaftCapWallL", SHAFT_RECT.position.x - SHAFT_WALL_W * 0.5,
		-784.0, SHAFT_WALL_W, 416.0)
	var shaft := ShaftSection.new()
	shaft.name = "Z2Shaft"
	shaft.tileset = _cached_override_tex(_zone_tile_path("z2"))
	shaft.spike_tex = _SPIKES_TEX   # OBRIGATÓRIO: há tira sob baffle (kill sem arte = morte invisível)
	shaft.outside_fill = 0.0        # sobe em céu aberto: fora das paredes não há rocha
	shaft.shaft_rect = SHAFT_RECT
	shaft.mouth_rect = SHAFT_MOUTH
	shaft.plat_depth = SHAFT_PLAT_DEPTH
	shaft.wall_plats = SHAFT_WALL_PLATS
	shaft.footholds = SHAFT_FOOTHOLDS
	shaft.spikes = []               # espinho de FACE: nenhum; o perigo desta fase é a tira sob o baffle
	shaft.crumbles = SHAFT_CRUMBLES
	shaft.shaft_mode_requested.connect(_on_shaft_mode)
	shaft.player_reached_top.connect(_on_shaft_topped)
	add_child(shaft)
	shaft.setup(_player)
	# Esmagador da Z2 (caráter desta fase, Plano 17): repousa embutido no teto
	# 9344–9472, que é exatamente onde `SHAFT_CEIL_GAP_R` devolve o teto, e cai
	# sobre o piso logo à direita da calha. A plataforma de pouso da descida
	# (9088–9280, 192px) é a sala de espera: dali se vê o ciclo e se corre.
	_crusher("Z2_ShaftCrusher", 9408.0, 1.1, "z2")

func _on_shaft_mode(active: bool) -> void:
	if _cam_ctrl != null:
		_cam_ctrl.set_shaft_mode(active)

# Chegar ao topo grava o respawn do LADO DE ENTRADA da parede: morrer lá em cima
# devolve o player ao pé da subida, nunca do lado de saída. O shaft fica ANTES do
# CP1 (índice 1, corredor em 9600), então só grava enquanto não há checkpoint
# nenhum — o CP1 depois sobrescreve a posição com o mesmo índice.
func _on_shaft_topped() -> void:
	if StageManager.checkpoint_index <= 0:
		StageManager.save_checkpoint(SHAFT_RESPAWN, 1)

# ─── Segredo do registro 1: ALCOVA COBERTA NA CALHA (Plano 19, Tarefa 7) ──────
# Convenção das chaves e a geometria: `stages/secret_chamber.gd` (a fase constrói DELA; o gate
# `tests/test_secret_escape.gd` mede o construído contra ela).
# Z2, na parede DIREITA da calha de descida do shaft (9088..9280), 1.2k acima do piso: uma reentrância
# aberta na `Z2_ShaftChuteR` (a boca, 9280..9344 x -608..-416, 192px de vão) dá para uma câmara de
# 128x192 (9344..9472) que a cobertura desenha de rocha. Ninguém a vê vindo do piso, nem a cruza no
# shaft: ela só aparece a quem DESCE a calha — a descida é a única hora em que o jogador passa por
# aquela altura, e passa em queda ou agarrado à parede direita, que acaba na boca e o põe na soleira.
# É o segredo de quem CAI: a fase da gravidade esconde o prêmio onde só a queda o encontra.
# A calha não muda: a face esquerda da parede (x9280) e o vão de 192 da calha são os mesmos; a soleira
# (topo -416) é a própria parede, 64px de largura dentro do x que ela já ocupava. O bot desce pelo
# meio (x9184) e nunca toca a boca.
const SECRETS := [
	{"zone": "z2", "face_zone": "z3", "kind": "covered_alcove", "x_in": 9344.0, "x_end": 9472.0,
	 "interior_top": -608.0, "interior_bottom": -416.0, "piece": "Z2_ChuteNook",
	 "clue": "uma reentrância de 64x192 aberta na parede direita da calha de descida, a 600px do topo: pela boca vê-se uma câmara de rocha com uma janela de 64x64 no canto de baixo onde o piso é de tile dourado (z3) contra a rocha violeta (z2)"},
]
# Terreno ao redor do segredo (o gate o chama antes de `_build_secrets`): a parede da calha cortada
# pela boca — a metade de baixo é a soleira, o piso de fora de onde se sai.
const SECRET_CONTEXT := ["_build_chute_wall", "_build_zone_ceilings04"]

## A `Z2_ShaftChuteR` (x9280..9344, -992..448) em duas metades com a boca de `SECRETS` no meio. A de
## cima fica em modo `tileset_override` (preenchimento) para que a borda desenhada seja a do corpo
## físico; a de baixo é a mesma peça de antes (piso/crosta em cima), agora com a soleira como topo.
func _build_chute_wall() -> void:
	var mouth: Rect2 = SecretChamber.geometry(SECRETS[0])["wall_rect"]
	var top_y := -992.0
	var bot_y := 448.0
	var up := _solid_block("z2", "Z2_ShaftChuteR_Top", SHAFT_CHUTE_X + SHAFT_WALL_W * 0.5,
		(top_y + mouth.position.y) * 0.5, SHAFT_WALL_W, mouth.position.y - top_y)
	up.remove_meta("lava_override")
	up.set_meta("tileset_override", _zone_tile_path("z2"))
	_solid_block("z2", "Z2_ShaftChuteR_Base", SHAFT_CHUTE_X + SHAFT_WALL_W * 0.5,
		(mouth.end.y + bot_y) * 0.5, SHAFT_WALL_W, bot_y - mouth.end.y)

func _build_secrets() -> void:
	for e: Dictionary in SECRETS:
		match e["kind"]:
			"covered_alcove":
				SecretChamber.build(self, e)
				_place_secret_heart(e)
			_:
				push_error("stage_04: kind de segredo sem construtor: %s" % e["kind"])

## O Coração mora no fundo do interior (a 32px do fundo), 56px acima do piso: a fresta de olhar fica junto
## à boca e não o mostra. Continua um `collectible.tscn` (grupo "collectible": a seta-radar do Capacete o enxerga).
## Antes morava a (13050,700), sob o `Z3_Crusher3`.
func _place_secret_heart(e: Dictionary) -> void:
	var inn: Rect2 = SecretChamber.geometry(e)["interior"]
	var heart := preload("res://stages/collectible.tscn").instantiate()
	heart.name = "Heart"
	heart.set("collectible_type", Collectible.Type.HEART)
	heart.set("stage_id", 4)
	heart.position = Vector2(inn.end.x - 32.0, inn.end.y - 56.0)
	add_child(heart)

# Z3 — esmagadores: quatro crushers em ciclos defasados; poços recuperáveis são
# os refúgios. (O Coração que ficava sob o terceiro mudou-se para o segredo da calha.)
func _build_zone3() -> void:
	_floor_seg("Z3", 10400.0, 11400.0, FLOOR_Y)
	_crusher("Z3_Crusher1", 10900.0, 1.2)
	_recoverable_pit("Z3", 11400.0, 12200.0, 11700.0, 11900.0)
	_floor_seg("Z3", 12200.0, 13600.0, FLOOR_Y)
	_crusher("Z3_Crusher2", 12700.0, 0.9)
	_crusher("Z3_Crusher3", 13050.0, 1.7)   # (o Coração morava embaixo; hoje está no segredo SECRETS)
	_recoverable_pit("Z3", 13600.0, 14400.0, 13900.0, 14100.0)
	_floor_seg("Z3", 14400.0, 15200.0, FLOOR_Y)
	_crusher("Z3_Crusher4", 14800.0, 1.4)

# Z4 — singularidade: abismo com sucção e pouso central, ilha do Torso,
# esmagador e vão final limpo.
func _build_zone4() -> void:
	_floor_seg("Z4", 16000.0, 16200.0, FLOOR_Y)
	# Alcova do portão do Luxar (Plano 17), no molde da Z1: poço de 200px com
	# catch em 864 = entrada, alcova 16400–16700, e o teto dela (16464–16700,
	# topo 800) volta a ser piso normal até a borda do abismo em 16800.
	var alcove4: Dictionary = SECRET_ALCOVES[1]
	_floor_seg("Z4", 16200.0, 16400.0, alcove4["entry_top"])
	SecretAlcove.build(self, alcove4["zone"], alcove4["x_in"], alcove4["x_end"],
		alcove4["gate"], alcove4["required"], alcove4["gate_script"])
	_floor_seg("Z4", 16700.0, 16800.0, FLOOR_Y)
	# vão mortal 16800–17160 (360) com POUSO central e sucção por cima
	_glass_wall(16832.0, FLOOR_Y, 320.0)
	_glass_wall(17128.0, FLOOR_Y, 320.0)
	_fixed_plat("Z4_MidPlat", "z4", 16980.0, FLOOR_Y)
	_well_zone("Z4_Well1", Vector2(16980.0, 560.0), 220.0, 260.0)
	_fp("Z4_FP1", "z4", 17160.0, 2, 4, 2)         # 17160–17672, plat 17288–17544 topo 736
	_floor_seg("Z4", 17672.0, 18400.0, FLOOR_Y)
	_crusher("Z4_Crusher1", 18100.0, 1.1)
	_deadly_gap("Z4", 18400.0, 19200.0, 18400.0 + 110.0, 18400.0 + 290.0)
	# nota: _deadly_gap cria os pisos 18400–18510 e 18690–19200

# Arena do Gravitus (após o CP3): sala fechada; luta começa pelo gatilho de
# ENTRADA (auto_aggro off — regra do projeto).
func _build_boss_arena() -> void:
	_floor_seg("Boss", _BOSS_L, _BOSS_R, FLOOR_Y)
	_solid_block("boss", "Boss_WallR", _BOSS_R + 32.0, 560.0, 64.0, 480.0)
	_solid_block("boss", "Boss_WallL_Top", _BOSS_L + 32.0, 448.0, 64.0, 256.0)
	var grav := get_node_or_null("Gravitus")
	if grav:
		grav.set("auto_aggro", false)
		var trig := Area2D.new()
		trig.name = "BossRoomTrigger"
		trig.collision_layer = 0
		trig.collision_mask = 2
		trig.position = Vector2((_BOSS_L + _BOSS_R) * 0.5, 650.0)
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
			var boss := get_node_or_null("Gravitus")
			if b is CharacterBase and boss:
				boss.call("aggro"))

# ── Tetos estilo stage 00 ────────────────────────────────────────────────────
const _CEIL04_SEGS := {
	"Z1": [
		[   0.0, 1344.0, 448.0],
		[1344.0, 1760.0, 384.0],   # ilha Z1_FP1
		[1760.0, 4800.0, 448.0],
	],
	"Z2": [
		[4800.0, 7040.0, 448.0],
		[7040.0, 7296.0, 320.0],   # torre do SubTank (topo 480 + folga 160)
		# Vão da subida obrigatória (SHAFT_CEIL_GAP_L/R). A tabela é colisão E
		# fonte do desenho por marching-squares, então tirar as linhas daqui é o
		# que abre o teto de verdade, arte inclusa.
		[7296.0, SHAFT_CEIL_GAP_L, 448.0],
		[SHAFT_CEIL_GAP_R, 9600.0, 448.0],
	],
	"Z3": [
		[10400.0, 15200.0, 448.0],  # reto: crushers repousam embutidos no teto
	],
	"Z4": [
		[16000.0, 17216.0, 448.0],
		[17216.0, 17600.0, 384.0],  # ilha Z4_FP1
		[17600.0, 19200.0, 448.0],
	],
	"Boss": [
		[20000.0, 21400.0, 384.0],
	],
}
const _CEIL04_TEX := { "Z1": "z1", "Z2": "z2", "Z3": "z3", "Z4": "z4", "Boss": "z4" }
const _CEIL04_TOP := 128.0
# Ver stage_02_scene.gd::_CEIL02_FACE_GAP / memória reference_ceiling_collision_gap.
const _CEIL04_FACE_GAP := 32.0

func _build_zone_ceilings04() -> void:
	for zk: String in _CEIL04_SEGS:
		var body := StaticBody2D.new()
		body.name = "%sCeilSegs" % zk
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
		for s: Array in _CEIL04_SEGS[zk]:
			var cs := CollisionShape2D.new()
			var sh := SegmentShape2D.new()
			sh.a = Vector2(s[0], (s[2] as float) - _CEIL04_FACE_GAP)
			sh.b = Vector2(s[1], (s[2] as float) - _CEIL04_FACE_GAP)
			cs.shape = sh
			body.add_child(cs)

func _ceil04_surface_at(zk: String, wx: float) -> float:
	for s: Array in _CEIL04_SEGS[zk]:
		if wx >= (s[0] as float) and wx < (s[1] as float):
			return s[2]
	# Ver memória reference_ceiling_zone_boundary.
	for zk2: String in _CEIL04_SEGS:
		if zk2 == zk:
			continue
		for s: Array in _CEIL04_SEGS[zk2]:
			if wx >= (s[0] as float) and wx < (s[1] as float):
				return s[2]
	return -1.0

func _ceil04_solid(zk: String, wx: float, y: float) -> bool:
	var yb := _ceil04_surface_at(zk, wx)
	return yb > 0.0 and y < yb

func _draw() -> void:
	super._draw()
	_draw_zone_ceilings04()

func _draw_zone_ceilings04() -> void:
	var ts := float(_TS)
	for zk: String in _CEIL04_SEGS:
		var segs: Array = _CEIL04_SEGS[zk]
		var tex := _cached_override_tex(_zone_tile_path(_CEIL04_TEX[zk] as String))
		if tex == null:
			continue
		var sts := TileAtlas.cell_size(tex)   # 64 na V06, 32 no legado
		var x0f: float = segs[0][0]
		var x1f: float = segs[segs.size() - 1][1]
		var x := x0f
		while x < x1f:
			var yb := _ceil04_surface_at(zk, x)
			var y := _CEIL04_TOP
			while y < yb:
				var ed := not _ceil04_solid(zk, x, y + ts)
				var el := not _ceil04_solid(zk, x - ts, y)
				var er := not _ceil04_solid(zk, x + ts, y)
				var tile: Vector2i
				if   ed and el: tile = Vector2i(0, 2)
				elif ed and er: tile = Vector2i(3, 3)
				elif ed:        tile = Vector2i(1, 2)
				elif el:        tile = Vector2i(1, 0)
				elif er:        tile = Vector2i(3, 2)
				elif not _ceil04_solid(zk, x - ts, y + ts): tile = Vector2i(2, 2)
				elif not _ceil04_solid(zk, x + ts, y + ts): tile = Vector2i(3, 1)
				else:           tile = Vector2i(2, 1)
				draw_texture_rect_region(tex, Rect2(x, y, ts, ts),
					Rect2(tile.x * sts, tile.y * sts, sts, sts))
				y += ts
			x += ts

# Debug ?zone=N: spawna o player no início de uma zona.
func _zone_spawn(zone: int) -> Vector2:
	match zone:
		1: return Vector2(200.0, 720.0)
		2: return Vector2(4900.0, 720.0)
		3: return Vector2(10500.0, 720.0)
		4: return Vector2(16100.0, 720.0)
		5: return Vector2(20100.0, 720.0)   # arena do boss
		6: return Vector2(7050.0, 720.0)    # DEBUG: pé da torre do SubTank (Z2) — calibrar a subida
		_: return Vector2.ZERO
	return Vector2.ZERO
