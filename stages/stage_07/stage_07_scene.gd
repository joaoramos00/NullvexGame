# stages/stage_07/stage_07_scene.gd — Luxar (luz)
# Rebuild completo no molde dos stages 02-06: estende a base stage_scene.gd,
# zonas construídas em código, 2 corredores com checkpoint e arena de boss.
# Identidade de luz:
#   Z1 feixes retos          — hazards de luz fixos, timing/posicionamento
#   Z2 feixes espelhados     — feixes com dobra + interruptores permanentes
#   Z3 visão limitada        — escurecimento de tela + portões por interruptor
#   Z4 corredor final        — canhões de luz até a sala do Luxar
extends "res://stages/stage_scene.gd"

const _BEAM := preload("res://stages/stage_07/light_beam.gd")
const _SWITCH := preload("res://stages/stage_07/light_switch.gd")
const _VISION := preload("res://stages/stage_07/vision_limit_zone.gd")
const _LUXAR_ROSTER := {
	"cub":     preload("res://characters/enemies/stage_07/enemy_lion_cub_runner.tscn"),
	"guard":   preload("res://characters/enemies/stage_07/enemy_solar_guard.tscn"),
	"ram":     preload("res://characters/enemies/stage_07/enemy_mirror_ram.tscn"),
	"drone":   preload("res://characters/enemies/stage_07/enemy_glasswing_drone.tscn"),
	"orbiter": preload("res://characters/enemies/stage_07/enemy_prism_orbiter.tscn"),
	"moth":    preload("res://characters/enemies/stage_07/enemy_mirror_moth.tscn"),
	"grabber": preload("res://characters/enemies/stage_07/enemy_sun_grabber.tscn"),
	"pylon":   preload("res://characters/enemies/stage_07/enemy_radiant_pylon.tscn"),
	"turret":  preload("res://characters/enemies/stage_07/enemy_beam_turret.tscn"),
}

const FLOOR_Y := 800.0
const _CORR_INTERIOR := 192.0

const _CP1_ENTRY_X := 3136.0
const _CP1_EXIT_X := 4032.0
const _CP2_ENTRY_X := 10432.0
const _CP2_EXIT_X := 11328.0
const _BOSS_L := 12672.0
const _BOSS_R := 14080.0

# ── Alcova de portão da fase (Plano 17) ──────────────────────────────────────
# A geometria (chão, laje, selo, portão, cobertura) vem inteira de
# `stages/secret_alcove.gd`; esta tabela é a ÚNICA fonte dos x/habilidade —
# `tests/test_secret_alcove.gd` mede a escapabilidade a partir DELA, e `entry_top`
# é o mesmo topo usado no poço de entrada. `gate_script` null ⇒ `AbilityGate`
# (exige o projétil DAQUELA habilidade). O `Z3_Gate` de luz (interruptor) NÃO é
# tocado: ele não é portão de habilidade e segue exatamente como estava.
# Fica no fim da Z3, depois da `Z3_ExtraLedge` (9820–9980, medida na sonda
# `--geom=07`) e encostando em 10400, 32px antes da face do corredor do CP2
# (10432) — os 32px restantes são a parede esquerda do próprio corredor.
# Guarda o 1UP da fase, que antes ficava à vista sobre a `Z3_ExtraLedge`: portão
# que não guarda nada contraria a regra do spec.
const SECRET_ALCOVES := [
	{"zone": "z3", "x_in": 10112.0, "x_end": 10400.0, "gate": "Z3_UmbraexGate",
	 "required": "umbraex", "entry_top": FLOOR_Y + 64.0, "gate_script": null},
]
# SEGREDOS do registro 1 (achados na primeira passagem, guardam o Coração da fase).
# Convenção das chaves e a geometria: `stages/secret_chamber.gd` (a fase constrói
# DELA; `tests/test_secret_escape.gd` mede o construído contra ela).
# Fase 07: câmara SUSPENSA sobre a rota da Z2, no alto do desvio da armadura de
# pernas. O piso do interior fica a 256px do piso da rota (topo 544) e o sólido mais
# baixo dela (a base do piso da câmara e da prateleira, y608) deixa 192px livres
# sobre o piso — o mínimo; a rota nunca perde altura de pulo. Nada desce abaixo de
# y608. Chega-se a ela por WALL KICK: a prateleira (bloco de 64px, topo 544) tem a
# face esquerda VERTICAL e agarrável (y544..608); do pulo simples a partir da
# `Z2_ArmorLedge` (topo 702, apice dos pés 584) o corpo sobrepõe a face, agarra, e o
# chute (-500, sobe 127) passa o lábio da prateleira. A prateleira termina na face
# da parede frágil: o interior só se abre quebrando a parede. Interior à DIREITA da
# entrada, 320 de largura (a da fase 03 é 384, à esquerda do spawn).
# `face_zone` "z1": a rocha da câmara é z2, a face da parede precisa de outro tile.
const SECRETS := [
	{"zone": "z2", "face_zone": "z1", "kind": "brittle", "x_in": 5568.0, "x_end": 5888.0,
	 "interior_top": 352.0, "interior_bottom": 544.0, "piece": "Z2_SecretWall",
	 "clue": "bloco de rocha suspenso sobre a rota da Z2 (base a 192px acima do piso), sobre uma prateleira que se alcança por wall kick na face esquerda dela a partir da Z2_ArmorLedge; uma fresta de 64x64 no canto superior junto à parede deixa ver o interior vazio; a face da parede é de tile da z1 (a rocha em volta é z2) com tingimento marrom de entulho"},
]
# Terreno ao redor do segredo (o gate o chama antes de `_build_secrets`): a
# prateleira, que é o piso de FORA sob a coluna da parede.
const SECRET_CONTEXT := ["_build_secret_shelf", "_build_zone_ceilings07"]
# Face esquerda da prateleira (a face do wall kick): 132px depois da ponta da ledge
# (5180) e 52px depois da ponta do feixe `Z2_Beam1` (5260, 620).
const SECRET_SHELF_X0 := 5312.0

# Poço de entrada da alcova: 2 tiles inteiros (128px) entre o fim do piso normal
# da Z3 e a coluna do portão.
const _ALCOVE_WELL_X := 9984.0

# ── Subida obrigatória da Z1 (Plano 17) ──────────────────────────────────────
# Arranjo MEDIDO com `--geom=07` (nenhuma coordenada estimada). A sonda mostra o
# piso da fase CONTÍNUO de 0 a 14080 em y800..992, sem um vão sequer, e o teto de
# cada zona correndo plano em y300. A subida nasce no vão que `_CEIL07_SEGS` abre
# entre SHAFT_CEIL_GAP_L/R e sobe em céu aberto (`outside_fill = 0`).
#
# POR QUE NA Z1, e não no trecho vazio da Z2 (5288–8000), que é o maior da fase.
# Duas razões, e a ordem importa porque a primeira é a de DESENHO:
#
#  1. A `Z2_ArmorLedge` (x5020–5180) dá a ARMADURA DE PERNAS, e ela é OPCIONAL —
#     fica num desvio elevado. Uma subida obrigatória montada DEPOIS dela só seria
#     exercitada no estado COM armadura, enquanto metade dos jogadores chega sem.
#     Na Z1 a subida acontece com o kit nu, que é exatamente o que
#     `tests/test_shaft_dims.gd` modela (nenhum apoio extra, nenhuma habilidade).
#  2. Com a armadura no bolso, a NAVEGAÇÃO DESTE BOT desaba. O `wall_cross` de
#     `tests/bot/stage_bot.gd` toca pulo a cada frame enquanto está na parede, e
#     perna = um pulo no ar por pulo (`characters/ranged/zael.gd:272-275`) cuja
#     caminhada zera `velocity.y` enquanto o timer corre
#     (`characters/base/character_base.gd:178-180`). O toque extra GASTA essa
#     caminhada e o bot fica flutuando em vez de chutar: medido, a escada de
#     agarres da mesma geometria cai de 709·475·344 para 709·651·520 e a travessia
#     sai 170px baixa demais (`BOT_STUCK:wall_cross@5199`, trace
#     `DBG_WC ... vy=0 w=false f=false`).
#
#     ISSO NÃO É BYPASS DE JOGADOR, e a distinção é importante para quem copiar
#     esta nota: a caminhada no ar dura ~0.6s, não ganha altura nenhuma e não
#     abre caminho por cima nem por baixo da parede obrigatória. Quem tem perna
#     sobe a mesma parede, só com uma pausa a mais no ar. O que quebra é a
#     navegação cega do bot, não a fase.
# A janela é o vão entre os dois feixes retos da Z1 (áreas medidas em 1052–1148 e
# 2352–2448): 1204px livres, e o envelope inteiro (tampa 1408 → face direita da
# calha 2304) cabe com 260px de pista de entrada depois do primeiro feixe.
#
# O ENVELOPE é o das fases 03/06 (interior 512, baffles de 320 ⇒ vão livre de
# exatos 192, fundo do shaft em 448 sobre piso de entrada em 800), deslocado em x.
# Reaproveitar a grade playtestada é de propósito; o que muda aqui é o CARÁTER.
#   · x1984–2048 = parede obrigatória. De y992 (dentro do piso) ao topo da boca
#     (y−992) ela veda o caminho: 448..992 é da stage (`Z1_ShaftWall`), de 448 pra
#     cima é a parede direita do ShaftSection + a da boca. Passa-se POR CIMA.
#   · boca de 96px alinhada à DIREITA (1888–1984): sai-se no topo da parede.
#   · descida pela calha 2048–2240, fechada à direita por `Z1_ShaftChuteR`
#     (pendurada no teto, fundo em y448, pro piso seguir passável por baixo).
#
# CARÁTER (Plano 17, fase 07): SALIÊNCIAS LONGAS E POUCAS, VÃO ALTO — precisão.
#   · Cadência 384 entre os dois baffles: a MAIS ALTA do rollout (02 usa 256,
#     03/04/06 usam 320, a fase 01 usa ~448) — é o "vão alto" do caráter.
#   · Só DUAS saliências, de 128px de altura cada (as outras fases usam 64): face
#     agarrável duas vezes mais longa, e metade dos descansos. Quem erra o agarre
#     não acha outro 64px acima — acha 128px de face e depois nada.
#   · UM crumble só, no meio do vão Plat1→Plat2, e como atalho: a subida fecha com
#     parede + baffle + saliência, todos permanentes.
#   · `spikes = []` e nenhum baffle espinhado: o perigo desta fase é a precisão do
#     agarre, não o instant-kill — por isso `spike_tex` não é necessário aqui.
#
# FOLGA DO PISO DE ENTRADA (conta que NENHUM gate faz — `_check_headroom` exclui
# de propósito o fundo do envelope, porque a entrada é geometria da fase):
# piso de entrada com topo em 800 (em pé, cabeça em 720); o sólido mais baixo
# acima da câmara de entrada é a BASE da Plat1 (topo 352 + 64 = 416), na coluna
# 1472–1792 ⇒ 384px de folga de pé. Na faixa do crumble (1664–1792) a base dele
# fica em 192 ⇒ 608px, e no vão livre junto à parede obrigatória (1792–1984) o
# mais baixo é a base da Plat2 (32) ⇒ 768px. Nenhuma dessas é < 80 (corpo), e a
# subida começa 448px acima do piso (topo da Plat1, 352), alcançados pela FACE da
# `Z1_ShaftWall`, que vai de 448 a 992 e nunca entra em "no_wall_grab".
const SHAFT_RECT := Rect2(1472.0, -576.0, 512.0, 1024.0)   # interior 512, fundo y448
const SHAFT_MOUTH := Rect2(1888.0, -992.0, 96.0, 416.0)    # boca à direita
const SHAFT_PLAT_DEPTH := 320.0                            # vão livre 512-320 = 192
const SHAFT_WALL_X := 1984.0                               # face esquerda da parede obrigatória
const SHAFT_WALL_W := 64.0
const SHAFT_CHUTE_X := 2240.0                              # parede direita da calha de descida
# Vão aberto no teto da zona. Vive aqui e é LIDO por `_CEIL07_SEGS` — o número não
# é redigitado lá. (Não confundir com `ShaftSection.ceiling_gap`, que é o vão da
# tampa do próprio shaft: lá vale o default, a boca.)
const SHAFT_CEIL_GAP_L := 1472.0    # = SHAFT_RECT.position.x
const SHAFT_CEIL_GAP_R := 2304.0    # = face direita da Z1_ShaftChuteR
# Lado de ENTRADA da parede (x < SHAFT_WALL_X), sobre o piso real 0–3136.
const SHAFT_RESPAWN := Vector2(1344.0, 768.0)
# [nome, lado, topo, espinhos_embaixo] — topos ≡32 (mod 64); cadência 384.
const SHAFT_WALL_PLATS := [
	["Z1ShaftPlat1", "L", 352.0, false],
	["Z1ShaftPlat2", "R", -32.0, false],
]
# [nome, wall_x (face real), cy, lado, h] — LONGAS (h 128, topo = cy − h/2) e só
# duas. Cada uma fica na MESMA parede do baffle de baixo, com a base 128px acima
# do topo dele (folga de pé 128 ≥ 80), e a faixa de y de cada uma fica FORA da
# faixa do baffle da parede oposta — se as duas projeções se cruzassem numa mesma
# altura o vão livre cairia de 192 para 128 (foi por isso que as fases 02 e 04,
# com interior 576 e baffle de 384, não puderam ter saliência nenhuma).
const SHAFT_FOOTHOLDS := [
	["Z1ShaftFoot1", 1472.0,  160.0, "L", 128.0],   # topo 96, base 224
	["Z1ShaftFoot2", 1984.0, -224.0, "R", 128.0],   # topo -288, base -160
]
# [nome, cx, topo, w] — pouso transitório no meio do vão Plat1→Plat2, na faixa x
# em que o céu acima está livre até a base da Plat2 (32) ⇒ 128px de folga de pé.
# 192px acima do topo da Plat1: não é degrau a partir dela (pulo simples sobe
# 117.6), é agarre de ar. Nunca é rota: o crumble volta depois de ceder.
const SHAFT_CRUMBLES := [
	["Z1ShaftCrumble1", 1728.0, 160.0, 128.0],
]

# Roster de luz por zona: kind (chave de _LUXAR_ROSTER) → posições.
# O `guard` ficava em x1400, a 56px do respawn do shaft (`SHAFT_RESPAWN` x1344):
# quem morresse no alto da subida reaparecia encostado nele. Mudou para x900, no
# trecho entre o `cub` de 700 e o primeiro feixe (1052–1148), longe tanto do
# respawn quanto da câmara de entrada do shaft (que começa em 1472).
# O segundo `cub` ficava em x2100, DENTRO da calha de descida (2048–2240): quem
# saísse do topo da subida obrigatória pousava em cima dele, e levar dano ao
# aterrissar de uma escalada é golpe sem resposta possível — a mesma injustiça
# do caso do respawn, só que chegando por vontade em vez de por morte. Mudou
# para x2550, depois do segundo feixe (2352–2448) e longe do pickup de munição
# em x2144.
const Z1_ENEMIES := {
	"cub":   [Vector2(700.0, 760.0), Vector2(2550.0, 760.0)],
	"guard": [Vector2(900.0, 760.0)],
	"ram":   [Vector2(2700.0, 760.0)],
}
const Z2_ENEMIES := {
	"drone":   [Vector2(4700.0, 500.0), Vector2(6200.0, 450.0)],
	"orbiter": [Vector2(6400.0, 600.0)],   # era 5400: dentro da câmara secreta. Patrulha ±110 (+raio 26): 6264..6536, livre da laje de fundo (até 5952)
	"pylon":   [Vector2(6800.0, 760.0)],
}
const Z3_ENEMIES := {
	"grabber": [Vector2(8600.0, 700.0)],
	"moth":    [Vector2(9400.0, 650.0), Vector2(10000.0, 650.0)],
}
const Z4_ENEMIES := {
	"turret": [Vector2(11600.0, 736.0), Vector2(12300.0, 736.0)],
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
		StageManager.current_stage_id = 7
	super._ready()
	_door_tex = load("res://stages/door_pixellab.png") as Texture2D
	_glass_tex = load("res://stages/stage_07/stage_07_glass.png") as Texture2D
	_setup_corridors()
	_build_zone1()
	_build_zone2()
	_build_secret_shelf()
	_build_secrets()
	_build_zone3()
	_build_zone4()
	_build_boss_arena()
	_build_zone_ceilings07()
	_setup_zone_triggers()
	_spawn_zone_enemies(1)
	queue_redraw()

func _zone_tile_path(zone: String) -> String:
	var z := zone.to_lower()
	if z == "boss":
		z = "z4"
	return "res://stages/stage_07/Stage_07T_%s.png" % z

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
	_make_corridor("CP2", _CP2_ENTRY_X, _CP2_EXIT_X, "z3", FLOOR_Y, 2)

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
	_make_zone_trigger("Z2Trigger", Rect2(_CP1_EXIT_X, 300.0, 5600.0, 900.0), 2)
	_make_zone_trigger("Z3Trigger", Rect2(8000.0, 300.0, 3200.0, 900.0), 3)
	_make_zone_trigger("Z4Trigger", Rect2(_CP2_EXIT_X, 300.0, 2200.0, 900.0), 4)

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
		var scene: PackedScene = _LUXAR_ROSTER[kind]
		for pos in table[kind]:
			var e := scene.instantiate()
			(e as Node2D).global_position = pos
			add_child(e)
			target.append(e)

# ── Helpers de terreno (mesmo vocabulário dos stages 02-06) ──────────────────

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
	b.set_meta("tileset_override", "res://stages/stage_07/stage_07_glass.png")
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

# ── Helpers de luz ────────────────────────────────────────────────────────────

func _light_beam(n: String, pos: Vector2, local_points: Array, damage_val: int = 10) -> LightBeam:
	var beam: LightBeam = _BEAM.new()
	beam.name = n
	var pts: Array[Vector2] = []
	for p in local_points:
		pts.append(p as Vector2)
	beam.points = pts
	beam.damage = damage_val
	beam.position = pos
	add_child(beam)
	return beam

func _light_switch(n: String, pos: Vector2, size: Vector2, target: Node, target_active: bool) -> void:
	var sw: Area2D = _SWITCH.new()
	sw.name = n
	sw.position = pos
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = size
	cs.shape = sh
	sw.add_child(cs)
	add_child(sw)
	sw.set("target_path", sw.get_path_to(target))
	sw.set("target_active_value", target_active)

func _vision_zone(n: String, pos: Vector2, size: Vector2) -> void:
	var vz: Area2D = _VISION.new()
	vz.name = n
	vz.collision_layer = 0
	vz.collision_mask = 2
	vz.position = pos
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = size
	cs.shape = sh
	vz.add_child(cs)
	add_child(vz)

func _light_gate(n: String, zone: String, cx: float, top_y: float, w: float = 128.0, h: float = 192.0) -> StaticBody2D:
	# Portão que começa TRANCADO (invisível/sem colisão) até um light_switch
	# ligar. Mesma técnica de crumbling_ledge (skip_base_draw + disabled).
	var b := StaticBody2D.new()
	b.name = n
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = Vector2(cx, top_y)
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(w, h)
	cs.shape = sh
	cs.disabled = true
	b.add_child(cs)
	b.set_meta("lava_override", _zone_tile_path(zone))
	b.set_meta("skip_base_draw", true)
	add_child(b)
	return b

# ── Zona 1 — Entrada / feixes retos ───────────────────────────────────────────

func _build_zone1() -> void:
	_floor_seg("z1", 0.0, _CP1_ENTRY_X, FLOOR_Y)
	# 2 feixes verticais fixos, rentes ao chão (base em FLOOR_Y, 96px de
	# altura) — não bloqueiam a passagem, o jogador precisa pular por cima
	# no timing/posicionamento certo (altura máx. de pulo ≈117.5px, então
	# 96px deixa margem de segurança sem raspar o teto do pulo).
	_light_beam("Z1_Beam1", Vector2(1100.0, FLOOR_Y),
		[Vector2(0.0, 0.0), Vector2(0.0, -96.0)])
	_build_zone1_shaft()
	_light_beam("Z1_Beam2", Vector2(2400.0, FLOOR_Y),
		[Vector2(0.0, 0.0), Vector2(0.0, -96.0)])

# ── Zona 2 — Feixes espelhados + interruptores ────────────────────────────────
# Feixe com 1 dobra (vertical do teto até o chão + diagonal até o receptor).
# A perna vertical tem 260px de altura — bem além do alcance de pulo
# (~117.5px, JUMP_VELOCITY²/(2×GRAVITY) = 480²/1960, ver character_base.gd),
# então NÃO é esquivável pulando. Por isso o interruptor Z2_Switch1 fica
# 144px ANTES do feixe (x=4850 vs início do feixe em x≈4994), sobre piso
# sólido contínuo desde a saída do corredor CP1 — o jogador sempre alcança e
# aciona o interruptor sem nunca precisar tocar o feixe primeiro. Desligar o
# feixe abre a passagem e o desvio elevado com a armadura de Zael (Pernas).
func _build_zone2() -> void:
	_floor_seg("z2", _CP1_EXIT_X, 4700.0, FLOOR_Y)
	var beam1 := _light_beam("Z2_Beam1", Vector2(5000.0, FLOOR_Y),
		[Vector2(0.0, -260.0), Vector2(0.0, 0.0), Vector2(260.0, -180.0)])
	_light_switch("Z2_Switch1", Vector2(4850.0, FLOOR_Y - 40.0), Vector2(64.0, 80.0), beam1, false)
	_floor_seg("z2", 4700.0, 7000.0, FLOOR_Y)
	# Armadura de Zael (Pernas, cf. tabela do CLAUDE.md p/ Fase 07) num desvio
	# elevado logo depois da dobra do feixe — mesma altura/offset usados em
	# stage_06 Z2_ArmorLedge (FLOOR_Y-98 = 98px acima do piso, dentro do
	# alcance de pulo de ~117.5px; colecionável 40px acima do topo da
	# plataforma).
	_fixed_plat("Z2_ArmorLedge", "z2", 5100.0, FLOOR_Y - 98.0, 160.0)
	var armor := preload("res://stages/collectible.tscn").instantiate()
	armor.set("collectible_type", Collectible.Type.ARMOR_ZAEL)
	armor.set("armor_piece", "legs")
	armor.global_position = Vector2(5100.0, FLOOR_Y - 138.0)
	add_child(armor)
	# Termina em x=8000 (não em _CP2_ENTRY_X=10432): a partir daí o piso passa
	# a ser responsabilidade da Zona 3 (_build_zone3, tileset "z3"). Encurtado
	# nesta task (10) porque a versão original ia até _CP2_ENTRY_X e duplicava
	# fisicamente o piso da Zona 3 inteira (8000-10432): dois StaticBody2D
	# sobrepostos no mesmo retângulo, cada um com override de textura de zona
	# diferente (z2 vs z3) — mesma classe de bug de piso invadindo território
	# da zona seguinte já visto na Stage 06 (Zona 2→3).
	_floor_seg("z2", 7000.0, 8000.0, FLOOR_Y)

# Subida obrigatória da Z1. Ver o bloco SHAFT_* no topo para o arranjo medido.
func _build_zone1_shaft() -> void:
	# Trecho da parede obrigatória abaixo do teto da zona (do fundo do shaft, 448,
	# até dentro do piso, 992). É a face que o player agarra para sair do chão:
	# jamais em "no_wall_grab".
	_solid_block("z1", "Z1_ShaftWall", SHAFT_WALL_X + SHAFT_WALL_W * 0.5, 720.0,
		SHAFT_WALL_W, 544.0)
	# Parede direita da calha de descida: pendurada no teto (fundo em y448), para o
	# piso seguir passável por baixo. Sem ela, quem cai do topo pela direita pousa
	# sobre a LINHA de colisão do teto (SegmentShape2D).
	_solid_block("z1", "Z1_ShaftChuteR", SHAFT_CHUTE_X + SHAFT_WALL_W * 0.5, -272.0,
		SHAFT_WALL_W, 1440.0)
	# Borda esquerda da tampa do shaft (mesma cura das fases 02/03/04/06): sem ela o
	# overshoot na saída da boca vira bolso sem volta do lado de ENTRADA.
	_solid_block("z1", "Z1_ShaftCapWallL", SHAFT_RECT.position.x - SHAFT_WALL_W * 0.5,
		-784.0, SHAFT_WALL_W, 416.0)
	var shaft := ShaftSection.new()
	shaft.name = "Z1Shaft"
	shaft.tileset = _cached_override_tex(_zone_tile_path("z1"))
	shaft.outside_fill = 0.0        # sobe em céu aberto: fora das paredes não há rocha
	shaft.shaft_rect = SHAFT_RECT
	shaft.mouth_rect = SHAFT_MOUTH
	shaft.plat_depth = SHAFT_PLAT_DEPTH
	shaft.wall_plats = SHAFT_WALL_PLATS
	shaft.footholds = SHAFT_FOOTHOLDS
	shaft.spikes = []               # sem instant-kill: o perigo daqui é a precisão do agarre
	shaft.crumbles = SHAFT_CRUMBLES
	shaft.shaft_mode_requested.connect(_on_shaft_mode)
	shaft.player_reached_top.connect(_on_shaft_topped)
	add_child(shaft)
	shaft.setup(_player)
	# Passo D-bis do Plano 17: UM pickup de munição de habilidade na rota principal,
	# DEPOIS do shaft e ANTES da alcova (que fica em 10112). No meio da calha de
	# descida (2048–2240), onde o player pousa ao descer do topo. Reaparece a cada
	# entrada e recarrega só a habilidade selecionada — conveniência, não rede de
	# segurança (a recarga garantida é a da entrada na fase,
	# `GameManager.refill_all_ability_ammo()` em `stage_scene.gd`).
	var ammo := preload("res://stages/collectible.tscn").instantiate()
	ammo.name = "AbilityAmmo"
	ammo.set("collectible_type", Collectible.Type.ABILITY_AMMO)
	ammo.set("stage_id", 7)
	ammo.global_position = Vector2(2144.0, 760.0)
	add_child(ammo)

func _on_shaft_mode(active: bool) -> void:
	if _cam_ctrl != null:
		_cam_ctrl.set_shaft_mode(active)

# Chegar ao topo grava o respawn do LADO DE ENTRADA da parede: morrer lá em cima
# devolve o player ao pé da subida, nunca do lado de saída.
#
# Esta é a ÚNICA fase do rollout em que o shaft vem ANTES do CP1: a parede fica em
# x1984 e o corredor do CP1 só começa em 3136 (nas fases 02/03/04/06 a subida cai
# entre os dois checkpoints). Então este nó não substitui um checkpoint existente
# — ele grava o índice 1 pela primeira vez, no pé da subida, e o corredor do CP1
# depois o sobrescreve com o mesmo índice, mais à frente. O guarda `<= 1` segue
# certo: impede só que o CP2 (índice 2) seja puxado de volta pra cá.
#
# NÃO "CONSERTE" ISTO PONDO UM CHECKPOINT DEPOIS DO TOPO. Morrer na subida custa
# refazê-la, e isso é deliberado: um checkpoint no alto ficaria do lado de SAÍDA
# da parede obrigatória, e a primeira morte depois dele entregaria de graça a
# travessia que a fase existe para cobrar — é exatamente a invariante que
# `_test_respawn_on_entry_side` reprova. Antes do CP1 o custo de uma morte é
# recomeçar a fase, que aqui são ~1400px de piso plano.
func _on_shaft_topped() -> void:
	if StageManager.checkpoint_index <= 1:
		StageManager.save_checkpoint(SHAFT_RESPAWN, 1)

# ── Zona 3 — Visão limitada + portões ─────────────────────────────────────────
# Trecho com CanvasModulate escurecido (vision_limit_zone) cobrindo o piso
# inteiro da zona (8000-10400, vs. piso 8000-10432); um interruptor (dentro
# da zona escura, mas alcançado ANDANDO no piso — não precisa de visão) abre
# um portão logo depois, guardando a vida extra + coração.
#
# IMPORTANTE — polaridade do portão (achado nesta task, não no brief
# original): _light_gate() sempre cria o portão DESTRANCADO por padrão
# (disabled=true, invisível) para SÓ o interruptor travá-lo/destravá-lo.
# Se o portão começasse destrancado e o interruptor o ATIVASSE (trancasse)
# depois — como o rascunho original desta task escrevia
# (`_light_switch(..., gate, true)`) — o resultado seria um portão sólido de
# 192px de altura (> pulo máx. ~117.5px) se fechando NO CAMINHO à frente do
# jogador assim que ele pisasse no interruptor (que fica ANTES do portão, no
# único caminho possível): softlock permanente e incondicional, já que o
# interruptor é toggle único (não rearma). Por isso aqui o portão é montado
# manualmente para começar TRANCADO/sólido (mesmo padrão de Z1_Beam/Z2_Beam1,
# que também começam ativos por padrão) e o interruptor o DESTRANCA
# (`target_active_value = false`, mesma semântica usada em Z2_Switch1 pra
# desligar o feixe) — abrindo a passagem depois de encontrado.
func _build_zone3() -> void:
	# Piso normal até o poço de entrada da alcova do portão do Umbraex (Plano 17);
	# de _ALCOVE_WELL_X a x_in o piso cai 64px (topo 864) formando o poço, e de x_in
	# em diante a geometria inteira sai de `SecretAlcove.build`. A laje de teto dela
	# (topo 800, de x_in+64 a x_end) devolve o piso normal até 10400 — os 32px até a
	# face do corredor do CP2 (10432) são a parede esquerda do próprio corredor.
	_floor_seg("z3", 8000.0, _ALCOVE_WELL_X, FLOOR_Y)
	var alcove: Dictionary = SECRET_ALCOVES[0]
	_floor_seg("z3", _ALCOVE_WELL_X, alcove["x_in"], alcove["entry_top"])
	SecretAlcove.build(self, alcove["zone"], alcove["x_in"], alcove["x_end"],
		alcove["gate"], alcove["required"], alcove["gate_script"])
	_vision_zone("Z3_Dark", Vector2(9200.0, FLOOR_Y - 200.0), Vector2(2400.0, 700.0))
	var gate := _light_gate("Z3_Gate", "z3", 9700.0, FLOOR_Y - 96.0, 64.0, 192.0)
	# Sob DebugBoot.bot_enabled o interruptor Z3_Switch1 fica inerte
	# (light_switch.gd ignora o toque do bot), então o portão NUNCA abriria —
	# um portão sólido de 192px (> pulo máx.) travaria a travessia do StageBot
	# em x=9700 permanentemente. Mesmo motivo pelo qual stage_02/ice_gate.gd faz
	# queue_free() no bot ("bot não tem as habilidades; abre os gates pra validar
	# a travessia"). Deixa o portão aberto (disabled=true/invisível, estado
	# inicial de _light_gate) só no modo bot.
	if not DebugBoot.bot_enabled:
		var gate_cs := gate.get_child(0) as CollisionShape2D
		gate_cs.disabled = false          # começa TRANCADO/sólido (ver nota acima)
		gate.remove_meta("skip_base_draw")  # e visível, desenhado com o tile "z3"
	_light_switch("Z3_Switch1", Vector2(9300.0, FLOOR_Y - 40.0), Vector2(64.0, 80.0), gate, false)
	# Vida extra (1UP) + coração num desvio depois do portão.
	_fixed_plat("Z3_ExtraLedge", "z3", 9900.0, FLOOR_Y - 98.0, 160.0)
	# O 1UP que ficava AQUI, à vista sobre a Z3_ExtraLedge, mudou-se para dentro da
	# alcova do `Z3_UmbraexGate` (ver SECRET_ALCOVES, construída no topo desta
	# função): a regra do spec é que o `AbilityGate` guarde o 1UP/sub-tank da fase,
	# e portão que não guarda nada não é portão. Chão da alcova em 928; 872 deixa o
	# item 56px acima dele. O coração fica na saliência (prêmio à vista).
	var axe := preload("res://stages/collectible.tscn").instantiate()
	axe.name = "LifeUp"
	axe.set("collectible_type", Collectible.Type.LIFE_UP)
	axe.set("stage_id", 7)
	axe.global_position = Vector2(10250.0, 872.0)
	add_child(axe)
	# O Coração mudou-se para a câmara secreta da Z2 (ver SECRETS, `_build_secrets`).

# ── Segredos (registro 1) ────────────────────────────────────────────────────

## Prateleira de 64px (o piso de FORA da câmara, na altura de `interior_bottom`), da
## face do wall kick até a parede frágil. Do `SECRET_CONTEXT`, não da `_build_zone2`.
## Bloco de piso (tile de piso, 1 fileira): o tile desenhado é a colisão.
func _build_secret_shelf() -> void:
	var e: Dictionary = SECRETS[0]
	var shelf := _floor_seg("z2", SECRET_SHELF_X0, e["x_in"], e["interior_bottom"], 1)
	shelf.name = "Z2_SecretShelf"

func _build_secrets() -> void:
	for e: Dictionary in SECRETS:
		match e["kind"]:
			"brittle":
				SecretChamber.build(self, e)
				_place_secret_heart(e)
			_:
				push_error("stage_07: kind de segredo sem construtor: %s" % e["kind"])

## O Coração mora no centro do interior, 56px acima do piso (o mesmo recuo do 1UP
## da alcova). Continua um `collectible.tscn` (grupo "collectible": a seta-radar do
## Capacete o enxerga — é a rede de segurança do segredo).
func _place_secret_heart(e: Dictionary) -> void:
	var inn: Rect2 = SecretChamber.geometry(e)["interior"]
	var heart := preload("res://stages/collectible.tscn").instantiate()
	heart.name = "Heart"
	heart.set("collectible_type", Collectible.Type.HEART)
	heart.set("stage_id", 7)
	heart.position = Vector2(inn.get_center().x, inn.end.y - 56.0)
	add_child(heart)

# ── Zona 4 — Corredor final com canhões de luz ────────────────────────────────
# Corredor simples (sem CorridorSection/checkpoint): piso sólido ligando a
# saída do corredor CP2 (_CP2_EXIT_X=11328) até a entrada da sala do boss
# (_BOSS_L=12672) — sem gap/overlap com a Zona 3 (termina em _CP2_ENTRY_X,
# coberta pelo piso do corredor CP2) nem com a sala do boss (que começa
# exatamente em _BOSS_L). Roster de 2 enemy_beam_turret já posicionado em
# Z4_ENEMIES (x=11600/12300, ambos dentro do span [11328, 12672] deste piso).

func _build_zone4() -> void:
	_floor_seg("z4", _CP2_EXIT_X, _BOSS_L, FLOOR_Y)

# ── Sala do boss (Luxar) ───────────────────────────────────────────────────────
# Padrão B (porta aberta + trigger, skill new-boss-room): arena aberta,
# aggro por Area2D de entrada — não por distância.
#
# Boss room 64px check (skill new-boss-room): Boss_WallR altura 512 = 8×64 ✓,
# Boss_WallL_Top altura 256 = 4×64 ✓, largura da sala _BOSS_R-_BOSS_L =
# 14080-12672 = 1408 = 22×64 ✓. Luxar já vem posicionado na .tscn (Task 8)
# em (13376, 736) = ((_BOSS_L+_BOSS_R)*0.5, FLOOR_Y-64) — bate exatamente com
# o cálculo abaixo, confirmando que o node pré-existente já foi colocado
# alinhado a estes mesmos números.

# Debug ?zone=N: spawna o player no início de uma zona (padrão das fases 01-06).
func _zone_spawn(zone: int) -> Vector2:
	match zone:
		1: return Vector2(200.0, 720.0)       # Z1 — piso de saída
		2: return Vector2(4100.0, 720.0)      # Z2 — depois do CP1
		3: return Vector2(8100.0, 720.0)      # Z3 — entrada da zona escura
		4: return Vector2(11400.0, 720.0)     # Z4 — saída do CP2
		5: return Vector2(12740.0, 720.0)     # arena do boss
		6: return Vector2(1772.0, 720.0)      # pé da subida obrigatória da Z1
		_: return Vector2.ZERO
	return Vector2.ZERO

func _build_boss_arena() -> void:
	_floor_seg("boss", _BOSS_L, _BOSS_R, FLOOR_Y)
	_solid_block("boss", "Boss_WallR", _BOSS_R + 32.0, FLOOR_Y - 256.0, 64.0, 512.0)
	_solid_block("boss", "Boss_WallL_Top", _BOSS_L + 32.0, FLOOR_Y - 448.0, 64.0, 256.0)
	var luxar := get_node_or_null("Luxar")
	if luxar:
		luxar.visible = true
		luxar.global_position = Vector2((_BOSS_L + _BOSS_R) * 0.5, FLOOR_Y - 64.0)
		luxar.set("auto_aggro", false)
		# Sem estes três, BossBase mantém os defaults de arena_left/right/floor
		# (100/1820/500 — coordenadas de outra parte do mapa, ver boss_base.gd:35-37).
		# Luxar usa _clamp_to_arena() em _do_combat (luxar.gd:85) pra não sair
		# voando pra fora da sala; sem isto o boss vaga pelo mapa inteiro.
		# Inset de 64px = espessura dos blocos Boss_WallR/Boss_WallL_Top acima
		# (largura 64 cada), mantendo o boss afastado das paredes.
		luxar.set("arena_left", _BOSS_L + 64.0)
		luxar.set("arena_right", _BOSS_R - 64.0)
		luxar.set("arena_floor", FLOOR_Y)
		var trig := Area2D.new()
		trig.name = "BossRoomTrigger"
		trig.collision_layer = 0
		trig.collision_mask = 2
		trig.position = Vector2((_BOSS_L + _BOSS_R) * 0.5, FLOOR_Y - 150.0)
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
			var boss := get_node_or_null("Luxar")
			if b is CharacterBase and boss:
				boss.call("aggro"))
		# NÃO chamar $HUD.connect_to_boss(luxar) aqui: Luxar já existe como
		# filho direto da cena (.tscn, Task 8, visible=false) ANTES de
		# super._ready() rodar — o loop genérico de stage_scene.gd::_ready()
		# (`for child in get_children(): if child is BossBase: ...`) já pega
		# esse nó e faz esse wiring (player, HUD, boss_aggro/boss_intro_ended)
		# de graça. Confirmado lendo stages/stage_scene.gd::_ready() diretamente
		# (mesmo padrão usado por stage_06_scene.gd::_build_boss_arena() para
		# Umbraex) — diferente do "boss tardio" do stage_00/stage_01
		# (Ignarath/IntroBoss só nascem via add_child() em runtime, depois de
		# super._ready(), por isso PRECISAM de wiring manual). Repetir
		# connect_to_boss aqui conectaria hp_changed/boss_aggro/boss_defeated
		# da HUD DUAS vezes no mesmo callable (erro "already connected" em
		# runtime).
		if luxar.has_signal("boss_defeated"):
			luxar.connect("boss_defeated", _on_boss_defeated)

func _on_boss_defeated(_ability_id: String) -> void:
	GameManager.save_game()

# ── Teto por zona ─────────────────────────────────────────────────────────────
# Cobertura de Z3 (portão+extra+coração, floors reais 8000→10432 escritos em
# _build_zone3): a entrada "Z2" abaixo cobre [_CP1_EXIT_X, _CP2_ENTRY_X] =
# [4032, 10432], que contém inteiramente o piso real de Z2 (4032→8000, ver
# _build_zone2) + Z3 (8000→10432, ver _build_zone3) — mesmo padrão já usado em
# stage_06 (Z2 cobre Z2+Z3 sem entrada própria). Confirmado lendo
# _CP1_EXIT_X/_CP2_ENTRY_X e os _floor_seg reais de Z2/Z3 neste arquivo: não há
# gap nem overlap, então nenhuma entrada "Z3" própria é necessária.
const _CEIL07_SEGS := {
	# Vão da subida obrigatória (SHAFT_CEIL_GAP_L/R). A tabela é colisão E fonte do
	# desenho por marching-squares, então tirar as linhas daqui é o que abre o teto
	# de verdade, arte inclusa. O fundo do shaft (y448) fica 148px ABAIXO deste
	# plano de propósito: os y do envelope são os playtestados das fases 03/06, e
	# deslocá-los para casar com o teto desta fase poria a Plat1 acima do que a
	# escada de agarres alcança. O efeito visível é que as duas paredes do shaft
	# descem como pilares pelo vão.
	"Z1":   [
		[0.0, SHAFT_CEIL_GAP_L, FLOOR_Y - 500.0],
		[SHAFT_CEIL_GAP_R, _CP1_ENTRY_X, FLOOR_Y - 500.0],
	],
	"Z2":   [[_CP1_EXIT_X, _CP2_ENTRY_X, FLOOR_Y - 500.0]],
	"Z4":   [[_CP2_EXIT_X, _BOSS_L, FLOOR_Y - 500.0]],
	"Boss": [[_BOSS_L, _BOSS_R, FLOOR_Y - 448.0 - 256.0]],
}
const _CEIL07_TEX := { "Z1": "z1", "Z2": "z2", "Z4": "z4", "Boss": "z4" }
const _CEIL07_TOP := 128.0
const _CEIL07_FACE_GAP := 32.0

func _build_zone_ceilings07() -> void:
	for zk: String in _CEIL07_SEGS:
		var body := StaticBody2D.new()
		body.name = "%sCeilSegs" % zk
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
		for s: Array in _CEIL07_SEGS[zk]:
			var cs := CollisionShape2D.new()
			var sh := SegmentShape2D.new()
			sh.a = Vector2(s[0], (s[2] as float) - _CEIL07_FACE_GAP)
			sh.b = Vector2(s[1], (s[2] as float) - _CEIL07_FACE_GAP)
			cs.shape = sh
			body.add_child(cs)

func _ceil07_surface_at(zk: String, wx: float) -> float:
	for s: Array in _CEIL07_SEGS[zk]:
		if wx >= (s[0] as float) and wx < (s[1] as float):
			return s[2]
	for zk2: String in _CEIL07_SEGS:
		if zk2 == zk:
			continue
		for s: Array in _CEIL07_SEGS[zk2]:
			if wx >= (s[0] as float) and wx < (s[1] as float):
				return s[2]
	return -1.0

func _ceil07_solid(zk: String, wx: float, y: float) -> bool:
	var yb := _ceil07_surface_at(zk, wx)
	return yb > 0.0 and y < yb

func _draw() -> void:
	super._draw()
	_draw_zone_ceilings07()

func _draw_zone_ceilings07() -> void:
	var ts := float(_TS)
	for zk: String in _CEIL07_SEGS:
		var segs: Array = _CEIL07_SEGS[zk]
		var tex := _cached_override_tex(_zone_tile_path(_CEIL07_TEX[zk] as String))
		if tex == null:
			continue
		var sts := TileAtlas.cell_size(tex)   # 64 na V06, 32 no legado
		var x0f: float = segs[0][0]
		var x1f: float = segs[segs.size() - 1][1]
		var x := x0f
		while x < x1f:
			var yb := _ceil07_surface_at(zk, x)
			var y := _CEIL07_TOP
			while y < yb:
				var ed := not _ceil07_solid(zk, x, y + ts)
				var el := not _ceil07_solid(zk, x - ts, y)
				var er := not _ceil07_solid(zk, x + ts, y)
				var tile: Vector2i
				if   ed and el: tile = Vector2i(0, 2)
				elif ed and er: tile = Vector2i(3, 3)
				elif ed:        tile = Vector2i(1, 2)
				elif el:        tile = Vector2i(1, 0)
				elif er:        tile = Vector2i(3, 2)
				elif not _ceil07_solid(zk, x - ts, y + ts): tile = Vector2i(2, 2)
				elif not _ceil07_solid(zk, x + ts, y + ts): tile = Vector2i(3, 1)
				else:           tile = Vector2i(2, 1)
				draw_texture_rect_region(tex, Rect2(x, y, ts, ts),
					Rect2(float(tile.x) * sts, float(tile.y) * sts, sts, sts))
				y += ts
			x += ts
