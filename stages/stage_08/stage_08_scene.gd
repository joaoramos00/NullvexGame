# stages/stage_08/stage_08_scene.gd — Terragor (terra)
# Rebuild completo no molde dos stages 02-07: estende a base stage_scene.gd,
# zonas construídas em código, 2 corredores com checkpoint e arena de boss.
# Identidade de terra/mina:
#   Z1 piso instável   — saliências que desmoronam (crumbling_ledge.gd, reuso direto)
#   Z2 desabamentos    — blocos que esmagam em ciclo (crusher.gd, reuso direto)
#   Z3 túnel de mina    — parede de entulho quebrável por ataque (brittle_wall.gd, NOVO)
#   Z4 corredor final   — canhões de pedra até a sala do Terragor
extends "res://stages/stage_scene.gd"

const _CRUMBLE := preload("res://stages/crumbling_ledge.gd")   # script genérico
const _CRUSHER := preload("res://stages/stage_04/crusher.gd")           # script genérico (Task 8)
const _RUBBLE := preload("res://stages/brittle_wall.gd")        # (Task 9)
const _TERRAGOR_ROSTER := {
	"grunt":   preload("res://characters/enemies/stage_08/enemy_terra_grunt.tscn"),
	"brute":   preload("res://characters/enemies/stage_08/enemy_mossback_brute.tscn"),
	"mole":    preload("res://characters/enemies/stage_08/enemy_drill_mole.tscn"),
	"wasp":    preload("res://characters/enemies/stage_08/enemy_gem_wasp.tscn"),
	"glider":  preload("res://characters/enemies/stage_08/enemy_stone_glider.tscn"),
	"orbiter": preload("res://characters/enemies/stage_08/enemy_ore_orbiter.tscn"),
	"snare":   preload("res://characters/enemies/stage_08/enemy_root_snare.tscn"),
	"turret":  preload("res://characters/enemies/stage_08/enemy_boulder_turret.tscn"),
	"totem":   preload("res://characters/enemies/stage_08/enemy_fossil_totem.tscn"),
}

const FLOOR_Y := 800.0
const _CORR_INTERIOR := 192.0

const _CP1_ENTRY_X := 3200.0
const _CP1_EXIT_X := 4096.0
const _CP2_ENTRY_X := 10496.0
const _CP2_EXIT_X := 11392.0
const _BOSS_L := 12544.0
const _BOSS_R := 13952.0

# ── Alcova do portão do Cryovex (Plano 17) ────────────────────────────────────
# Fim da Z3 (piso 8700–10496), antes do corredor do CP2: a face esquerda da parede
# do corredor é x10464 (entry_x 10496 − 32) e a alcova termina em 10400, deixando
# 64px de piso normal até ela. Guarda o SUB-TANK da fase, que antes ficava à vista
# sobre a `Z3_ExtraLedge` (o 1UP continua na `Z2_ArmorLedge`): portão que não guarda
# nada contraria a regra do spec. `gate_script` null ⇒ `AbilityGate`, que só abre com
# o projétil do CRYOVEX (fraqueza do Terragor na cadeia).
const SECRET_ALCOVES := [
	{"zone": "z3", "x_in": 10112.0, "x_end": 10400.0, "gate": "Z3_CryovexGate",
	 "required": "cryovex", "entry_top": FLOOR_Y + 64.0, "gate_script": null},
]
# Poço de entrada da alcova: 2 tiles inteiros (128px) entre o piso normal da Z3 e a
# coluna do portão.
const _ALCOVE_WELL_X := 9984.0

# ── Subida obrigatória da Z3 (Plano 17) ──────────────────────────────────────
# Arranjo MEDIDO com `--geom=08` (nenhuma coordenada estimada). Sondagem: o piso é
# UMA laje contínua y800..992 de x0 a x3200 exceto o vão de 1600–2080, que NÃO é um
# poço de que se possa entrar — são três saliências que desmoronam sem NADA embaixo
# (queda, não rota inferior). A rota é monótona esquerda→direita, então a subida é
# entrada pela ESQUERDA, como nas outras fases; entrada pela direita exigiria
# inventar topologia (rota que cruza a parede antes de subir).
#
# POR QUE NA Z3, antes da `Z3_RubbleWall`: o trecho 7296–8668 é piso plano e vazio
# entre a saída da Z2 e o entulho. O envelope (parede de borda da tampa 7488..7552 → face
# direita da calha 8448) deixa 220px de piso até o entulho do caminho.
#
# ENVELOPE PRÓPRIO (não é cópia da 03/06): interior 576 (as outras usam 512) com
# `plat_depth` 384, mantendo o vão livre de exatos 192 entre a borda de um baffle e a
# parede oposta. A parede obrigatória e a calha ficam onde estavam (x8128–8192 e
# 8192–8384); só a parede ESQUERDA recuou 64px, de modo que todo movimento ancorado
# na parede direita é o mesmo da 06 e o que muda é a metade esquerda.
#   · x8128–8192 = parede obrigatória. De y992 (dentro do piso) ao topo da boca
#     (y−992) ela veda o caminho: 448..992 é da stage (`Z3_ShaftWall`), de 448 pra
#     cima é a parede direita do ShaftSection + a da boca. Passa-se POR CIMA.
#   · boca de 96px alinhada à DIREITA (8032–8128): sai-se no topo da parede.
#   · descida pela calha 8192–8384, fechada à direita por `Z3_ShaftChuteR`
#     (pendurada no teto, fundo em y448, pro piso seguir passável por baixo).
#   · RITMO: baffles em 352 (L) · 32 (R) · −288 (L) e três saliências de 96/96/64
#     (as 03/06 têm 64 nas três e dois crumbles em outro x). A cadência de baffles
#     (320/320) é a das 03/06 DE PROPÓSITO e por medida, não por cópia: a quina da
#     parede direita é onde a escada de agarres do bot cai sob a base da saliência
#     seguinte. Medido nesta fase: com Plat2 em −32 (cadência 384) e Foot em −416
#     o agarre cai a 4px da base e o chute rende 5px (BOT_STUCK@8015,−338); com a
#     Foot em −480 o topo fica a 96px da tampa e a escada não monta (janela de 16px).
#     A cadência igual vale na chaminé direita; o que é da 08 é a metade esquerda
#     (interior 576), as saliências altas, o crumble e o entulho.
#
# CARÁTER (Plano 17, fase 08): ENTULHO DENTRO DA SUBIDA + crumbles. O
# `Z3_ClimbRubble` fica na parede ESQUERDA (x7552–7616), y−224..−160, colado à
# base da laje da Plat3 e projetando 64px para dentro.
# COMO SE QUEBRA (medido no motor, `bot_enabled` falso, Nyxal real, 3 acertos): o
# tiro em wall grab sai PARA FORA da parede agarrada (`zael.gd` `_fire` usa
# `_wall_normal`), então entulho na face que se agarra leva 0 acertos em 4 tiros e
# entulho na parede OPOSTA quebra. O tiro nasce 58px acima dos pés, então a faixa
# −224..−160 é alcançada por quem tem os pés entre −166 e −102 voltado para a
# esquerda: EM PÉ NA FOOT2 (R, topo −160 — medido, quebrou) ou agarrado à parede
# direita com os pés nessa faixa. Plat1 e Foot1 NÃO alcançam (peito em ~y312 e
# ~y120, fora da faixa).
#
# POR QUE NA PAREDE ESQUERDA E NESSA FAIXA (medido, e é por isto que ele NÃO fica
# na direita): entulho na parede direita em y128..256 (a primeira tentativa) COME o
# chute de quem agarra a direita — com os pés entre 328 e 384 o chute rende 1–79px
# em vez de 131 (cabeça na base do entulho), e entre 392 e 460 ainda perde 7px. Um
# sólido sem topo pisável não facilita nada: só pode ser neutro ou obstruir. Na
# esquerda, com a base em y−160, o chute de wall grab rende 131 inteiros com os pés
# a partir de 56, e os agarres da rota na parede esquerda (pés ~102–113 e a face da
# Foot1) ficam 50px acima do limite. Só quem agarra a esquerda ABAIXO de y~48 (pés)
# perde altura de chute — e essa faixa fica sob a laje da Plat3, onde a subida
# já não passa. Sob o bot o entulho some; o gate não o modela.
#   · não é apoio: a subida não pisa nele;
#   · não toca baffle: o topo (−224) é a base da laje da Plat3 (L), e na parede
#     direita à mesma altura só há a Foot2 (projeta 64) ⇒ vão livre 448 ≥ 192;
#   · nenhum apoio da parede esquerda fica sob ele a menos de 80: o mais próximo é
#     a Foot1 (topo 160), 320px abaixo;
#   · topo −224 e base −160 ≡ 32 (mod 64).
# `spikes = []` e nenhum baffle espinhado: o perigo é o apoio que cede, não o
# instant-kill — por isso `spike_tex` não é necessário aqui.
#
# FOLGA DO PISO DE ENTRADA (conta que NENHUM gate faz — `_check_headroom` exclui de
# propósito o fundo do envelope): piso de entrada com topo em 800 (cabeça em 720); o
# sólido mais baixo acima da câmara de entrada é a base da Plat1 (topo 352 + 64 =
# 416), na coluna 7552–7936 ⇒ 384px de folga de pé, muito acima dos 80 do corpo.
const SHAFT_RECT := Rect2(7552.0, -576.0, 576.0, 1024.0)   # interior 576, fundo y448
const SHAFT_MOUTH := Rect2(8032.0, -992.0, 96.0, 416.0)    # boca à direita
const SHAFT_PLAT_DEPTH := 384.0                            # vão livre 576-384 = 192
const SHAFT_WALL_X := 8128.0                               # face esquerda da parede obrigatória
const SHAFT_WALL_W := 64.0
const SHAFT_CHUTE_X := 8384.0                              # parede direita da calha de descida
# Vão aberto no teto da zona. Vive aqui e é LIDO por `_CEIL08_SEGS` — o número não
# é redigitado lá. (Não confundir com `ShaftSection.ceiling_gap`, que é o vão da
# tampa do próprio shaft: lá vale o default, a boca.)
const SHAFT_CEIL_GAP_L := 7552.0    # = SHAFT_RECT.position.x
const SHAFT_CEIL_GAP_R := 8448.0    # = face direita da Z3_ShaftChuteR
# Lado de ENTRADA da parede (x < SHAFT_WALL_X), sobre o piso real 7296–8700.
const SHAFT_RESPAWN := Vector2(7424.0, 768.0)
# [nome, lado, topo, espinhos_embaixo] — topos ≡32 (mod 64).
const SHAFT_WALL_PLATS := [
	["Z3ShaftPlat1", "L",  352.0, false],
	["Z3ShaftPlat2", "R",   32.0, false],
	["Z3ShaftPlat3", "L", -288.0, false],
]
# [nome, wall_x (face real), cy, lado, h] — respiros entre baffles. Cada uma fica
# FORA da faixa de y do baffle da parede oposta (senão o vão livre cai de 192).
const SHAFT_FOOTHOLDS := [
	["Z3ShaftFoot1", 7552.0,  208.0, "L", 96.0],    # topo 160, base 256
	["Z3ShaftFoot2", 8128.0, -112.0, "R", 96.0],    # topo -160, base -64
	["Z3ShaftFoot3", 8128.0, -384.0, "R", 64.0],    # topo -416, última antes da boca
]
# [nome, cx, topo, w] — pousos transitórios no meio do vão livre (7744–7936).
# Atalho, nunca rota.
const SHAFT_CRUMBLES := [
	["Z3ShaftCrumble1", 7840.0,  224.0, 128.0],
	["Z3ShaftCrumble2", 7840.0,  -96.0, 128.0],
]
# Entulho DENTRO da subida: [nome, cx, cy, h]. Largura 64 (face em x7616), colado à
# parede esquerda (7552). Ver o parágrafo do caráter para a medição.
const SHAFT_RUBBLE := ["Z3_ClimbRubble", 7584.0, -192.0, 64.0]

# Roster de terra por zona: kind (chave de _TERRAGOR_ROSTER) → posições.
const Z1_ENEMIES := {
	"grunt": [Vector2(500.0, 760.0), Vector2(2900.0, 760.0)],
	"brute": [Vector2(1100.0, 760.0)],
	"mole":  [Vector2(2400.0, 760.0)],
}
const Z2_ENEMIES := {
	"wasp":   [Vector2(4700.0, 500.0), Vector2(5300.0, 450.0)],
	"glider": [Vector2(5600.0, 600.0)],
}
const Z3_ENEMIES := {
	"snare":   [Vector2(9200.0, 760.0)],
	"totem":   [Vector2(9800.0, 760.0)],
	"orbiter": [Vector2(10200.0, 650.0)],
}
const Z4_ENEMIES := {
	"turret": [Vector2(11700.0, 736.0), Vector2(12200.0, 736.0)],
}

var _door_tex: Texture2D = null
var _zone1_enemies: Array[Node] = []
var _zone2_enemies: Array[Node] = []
var _zone3_enemies: Array[Node] = []
var _zone4_enemies: Array[Node] = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if StageManager.current_stage_id < 0:
		StageManager.current_stage_id = 8
	super._ready()
	_door_tex = load("res://stages/door_pixellab.png") as Texture2D
	_setup_corridors()
	_build_zone1()
	_build_zone2()
	_build_zone3()
	_build_zone4()
	_build_boss_arena()
	_build_zone_ceilings08()
	_build_secrets()
	_setup_zone_triggers()
	_spawn_zone_enemies(1)
	queue_redraw()

func _zone_tile_path(zone: String) -> String:
	var z := zone.to_lower()
	if z == "boss":
		z = "z4"
	return "res://stages/stage_08/Stage_08T_%s.png" % z

# ── Corredores (checkpoints) ─────────────────────────────────────────────────

func _setup_corridors() -> void:
	_make_corridor("CP1", _CP1_ENTRY_X, _CP1_EXIT_X, "z1", FLOOR_Y, 1)
	_make_corridor("CP2", _CP2_ENTRY_X, _CP2_EXIT_X, "z3", FLOOR_Y, 2)

func _make_corridor(name_prefix: String, entry_x: float, exit_x: float, zone: String, floor_y: float, checkpoint_index: int) -> CorridorSection:
	var width := exit_x - entry_x
	var corr := CorridorSection.new()
	corr.name = name_prefix
	corr.tileset = _cached_override_tex(_zone_tile_path(zone))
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
	add_child(corr)
	corr.setup(_player)
	return corr

# ── Spawn de inimigos por zona ───────────────────────────────────────────────

func _setup_zone_triggers() -> void:
	_make_zone_trigger("Z2Trigger", Rect2(_CP1_EXIT_X, 300.0, _CP2_ENTRY_X - _CP1_EXIT_X, 900.0), 2)
	_make_zone_trigger("Z3Trigger", Rect2(7296.0, 300.0, _CP2_ENTRY_X - 7296.0, 900.0), 3)
	_make_zone_trigger("Z4Trigger", Rect2(_CP2_EXIT_X, 300.0, _BOSS_L - _CP2_EXIT_X, 900.0), 4)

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
		var scene: PackedScene = _TERRAGOR_ROSTER[kind]
		for pos in table[kind]:
			var e := scene.instantiate()
			(e as Node2D).global_position = pos
			add_child(e)
			target.append(e)

# ── Helpers de terreno (mesmo vocabulário dos stages 02-07) ──────────────────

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

# Saliência que desmorona (script genérico de stage_01, reuso cross-stage —
# mesmo padrão de stage_02::_ice_crumble). LandDetector Area2D chama
# touched() quando o player pousa em cima.
func _crumble_ledge(n: String, zone: String, cx: float, top_y: float, w: float = 160.0) -> void:
	var body := StaticBody2D.new()
	body.name = n
	body.set_script(_CRUMBLE)
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector2(cx, top_y + 16.0)
	body.set_meta("platform_override", _zone_tile_path(zone))
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(w, 32.0)
	cs.shape = sh
	body.add_child(cs)
	var det := Area2D.new()
	det.name = "LandDetector"
	det.collision_layer = 0
	det.collision_mask = 2
	var dcs := CollisionShape2D.new()
	var dsh := RectangleShape2D.new()
	dsh.size = Vector2(w, 16.0)
	dcs.shape = dsh
	dcs.position = Vector2(0.0, -24.0)
	det.add_child(dcs)
	det.body_entered.connect(func(b2: Node) -> void:
		if b2 is CharacterBase:
			body.call("touched"))
	body.add_child(det)
	add_child(body)

# Parede de entulho (brittle_wall.gd, Task 2): bloco sólido no caminho
# principal, largura 64, altura passada por `h` (bottom sempre flush com o
# piso — `center_y` é o CENTRO da CollisionShape2D, não o topo: bottom =
# center_y + h/2 deve dar FLOOR_Y). Quebra em `hits` hits de qualquer ataque
# do jogador (HitDetector collision_mask=8 = layer "player_attack", GAME_
# CONTEXT.md, confirmado independentemente pela Task 2 contra zael_bullet.tscn/
# hitbox de ataque — mesmo valor de cracked_wall.gd/ice_gate.gd).
# brittle_wall.gd declara `class_name BrittleWall`, mas esta função mantém o tipo
# base StaticBody2D: tipar como BrittleWall compilaria hoje, porém assim a promoção
# não mudou comportamento. As propriedades exportadas custom (hits_required) são
# setadas via .set(), mesmo padrão de crusher.gd em _build_zone2
# (c1.set("wait_time", ...)).
# tileset_override (NÃO lava_override): corpo pequeno (<7 tiles de altura) —
# lava_override força mínimo 7 linhas de tile e transborda abaixo da colisão
# (reference_lava_mode_min7 na memória do projeto; mesmo bug já mordeu
# cracked_wall.gd/segredo e os footholds/espinhos do shaft Z4, ambos
# resolvidos trocando para tileset_override/skip_base_draw).
func _rubble_wall(n: String, zone: String, cx: float, center_y: float, h: float, hits: int = 3) -> StaticBody2D:
	var b: StaticBody2D = _RUBBLE.new()
	b.name = n
	b.set("hits_required", hits)
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = Vector2(cx, center_y)
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(64.0, h)
	cs.shape = sh
	b.add_child(cs)
	var det := Area2D.new()
	det.name = "HitDetector"
	det.collision_layer = 0
	det.collision_mask = 8
	var dcs := CollisionShape2D.new()
	dcs.shape = sh
	det.add_child(dcs)
	b.add_child(det)
	b.set_meta("tileset_override", _zone_tile_path(zone))
	add_child(b)
	return b

# ── Zona 1 — Piso instável ────────────────────────────────────────────────────
# Pequeno abismo (1600→2080, 480px) atravessado por 3 saliências que
# desmoronam ~0.5s após o pouso e respawnam em 1.2s (crumbling_ledge.gd) —
# flush com o piso normal (top_y=FLOOR_Y, mesma superfície de _floor_seg).
# Geometria verificada (largura 160 cada, cx=1680/1840/2000 → spans
# [1600,1760]/[1760,1920]/[1920,2080]): cobre o vão 1600-2080 inteiro sem
# gap nem overlap. Sem piso embaixo do abismo: kill plane por-fase cobre a
# queda (herdado, sem código novo, ver reference_kill_plane na memória do
# projeto).

func _build_zone1() -> void:
	_floor_seg("z1", 0.0, 1600.0, FLOOR_Y)
	_crumble_ledge("Z1_Crumble1", "z1", 1680.0, FLOOR_Y, 160.0)
	_crumble_ledge("Z1_Crumble2", "z1", 1840.0, FLOOR_Y, 160.0)
	_crumble_ledge("Z1_Crumble3", "z1", 2000.0, FLOOR_Y, 160.0)
	_floor_seg("z1", 2080.0, _CP1_ENTRY_X, FLOOR_Y)

# ── Zona 2 — Desabamentos ─────────────────────────────────────────────────────
# Piso contínuo (_CP1_EXIT_X=4096 → 7296, sem gap, ver Task 9 que retoma o
# piso em 7296) com 2 crushers (crusher.gd, script genérico de stage_04)
# embutidos no teto da zona. Convenção de teto do projeto: superfície nominal
# = FLOOR_Y-500 = 300 (mesmo valor usado em todas as fases anteriores).
# Bloco 128×96 em repouso com o topo flush nessa superfície → centro de
# repouso = 300 + 48 (metade da altura) = 348. Travel calculado p/ a base do
# bloco alcançar o piso real (FLOOR_Y=800) na extensão máxima: centro na
# extensão máxima = FLOOR_Y - 48 = 752 → travel = 752 - 348 = 404. O script
# crusher.gd default travel=260 NÃO é suficiente (pararia em y=608, 144px
# acima do piso) — setado explicitamente abaixo.
# Clearance de teto p/ Task 11: colisão do teto sobe 32px acima do nominal
# (FLOOR_Y-500-32 = 268, convenção _CEIL_FACE_GAP do projeto); topo do
# crusher em repouso fica em 348-48=300, ou seja 32px abaixo da linha de
# colisão do teto (300 > 268) — sem overlap, margem real de 32px.
# Timing escalonado (wait_time 1.2/0.9) igual ao padrão de stage_04.
func _build_zone2() -> void:
	var rest_y := (FLOOR_Y - 500.0) + 48.0   # 348.0
	var travel := (FLOOR_Y - 48.0) - rest_y  # 404.0
	_floor_seg("z2", _CP1_EXIT_X, 4700.0, FLOOR_Y)
	var c1: AnimatableBody2D = _CRUSHER.new()
	c1.name = "Z2_Crusher1"
	c1.set("wait_time", 1.2)
	c1.set("travel", travel)
	c1.collision_layer = 1
	c1.collision_mask = 0
	c1.position = Vector2(5000.0, rest_y)
	var cs1 := CollisionShape2D.new()
	var sh1 := RectangleShape2D.new()
	sh1.size = Vector2(128.0, 96.0)
	cs1.shape = sh1
	c1.add_child(cs1)
	add_child(c1)
	_floor_seg("z2", 4700.0, 6000.0, FLOOR_Y)
	var c2: AnimatableBody2D = _CRUSHER.new()
	c2.name = "Z2_Crusher2"
	c2.set("wait_time", 0.9)
	c2.set("travel", travel)
	c2.collision_layer = 1
	c2.collision_mask = 0
	c2.position = Vector2(6200.0, rest_y)
	var cs2 := CollisionShape2D.new()
	var sh2 := RectangleShape2D.new()
	sh2.size = Vector2(128.0, 96.0)
	cs2.shape = sh2
	c2.add_child(cs2)
	add_child(c2)
	_floor_seg("z2", 6000.0, 7296.0, FLOOR_Y)
	# Vida extra (1UP) num desvio
	# elevado logo após o segundo crusher — mesma altura/offset usados nas
	# stages 06/07 (FLOOR_Y-98 = 98px acima do piso, dentro do alcance de
	# pulo real de ~117.5px [JUMP_VELOCITY=-480/GRAVITY=980 em
	# character_base.gd → v²/2g ≈ 117.55px]; colecionável 40px acima do topo
	# da plataforma). Ledge (x=6520-6680) fica bem afastada do crusher 2
	# (x=6136-6264), sem overlap horizontal.
	_fixed_plat("Z2_ArmorLedge", "z2", 6600.0, FLOOR_Y - 98.0, 160.0)
	var armor := preload("res://stages/collectible.tscn").instantiate()
	armor.name = "LifeUp"
	armor.set("collectible_type", Collectible.Type.LIFE_UP)
	armor.set("stage_id", 8)
	armor.global_position = Vector2(6600.0, FLOOR_Y - 138.0)
	add_child(armor)

# ── Zona 3 — Túnel de mineração ───────────────────────────────────────────────
# Piso contínuo de 7296 (fim real da Zona 2, Task 8) até _CP2_ENTRY_X=10496
# (início do corredor CP2, Task 7 — sem gap/overlap, mesmo padrão de CP1/Z1).
# Parede de entulho (brittle_wall.gd) trava o caminho ÚNICO em x=8700 — quebra
# em 3 hits de qualquer ataque do jogador (sem checagem de habilidade, ver
# comentário no topo de brittle_wall.gd: fase pode ser a primeira jogada).
#
# ALTURA (desvio do valor de exemplo do plano, 192px → 320px): o pulo normal
# alcança só ~117.5px, mas a Zona 3 é ar livre (sem teto físico até o
# corredor CP2, bem depois do gap) e o wall-slide/wall-jump deste projeto
# permite AGARRAR a parede ainda subindo (WALL_GRAB_MAX_RISE=160,
# character_base.gd) e então dar um wall-jump (WALL_JUMP_V=-500) a partir daí
# — encadeando os dois, o pico teórico é ~117.5 + 500²/(2·980) ≈ 245px acima
# do piso (bem mais que um pulo só). Um corpo de 192px (top a 192px do piso)
# ficaria abaixo desse pico teórico e correria risco real de ser saltado por
# cima via wall-jump (mesmo com o kick inicial jogando o player pra TRÁS —
# ele recupera controle horizontal já acima do topo da parede, dentro da
# janela de ~0.66s em que fica acima de 192px, e tem margem de sobra pra
# atravessar os 64px de largura). 320px (top a 320px do piso) fica ~75px
# acima desse pico teórico, então nem o wall-jump encadeado ultrapassa.
# Sem piso/parede oposta próxima pra encadear parede→parede (nada entre
# 7296 e 10496 além desta própria parede), então não há como ganhar altura
# além desse teto único de wall-jump.
# Largura 64 = cobre 100% da passagem (não há desvio elevado nem buraco no
# piso ao redor — piso contínuo dos dois lados, corpo cravado nele).
func _build_zone3() -> void:
	var wall_h := 320.0
	var wall_cy: float = FLOOR_Y - wall_h * 0.5  # 640.0 — bottom flush no piso (800)
	_floor_seg("z3", 7296.0, 8700.0, FLOOR_Y)
	_build_zone3_shaft()
	_rubble_wall("Z3_RubbleWall", "z3", 8700.0, wall_cy, wall_h, 3)
	# Piso normal até o poço de entrada da alcova do portão do Cryovex; de
	# _ALCOVE_WELL_X a x_in o piso cai 64px (topo 864) formando o poço, e de x_in em
	# diante a geometria inteira sai de `SecretAlcove.build`. A laje de teto dela
	# (topo 800, de x_in+64 a x_end) devolve o piso normal; de x_end até a entrada do
	# corredor do CP2 o piso é normal.
	_floor_seg("z3", 8700.0, _ALCOVE_WELL_X, FLOOR_Y)
	var alcove: Dictionary = SECRET_ALCOVES[0]
	_floor_seg("z3", _ALCOVE_WELL_X, alcove["x_in"], alcove["entry_top"])
	SecretAlcove.build(self, alcove["zone"], alcove["x_in"], alcove["x_end"],
		alcove["gate"], alcove["required"], alcove["gate_script"])
	_floor_seg("z3", alcove["x_end"], _CP2_ENTRY_X, FLOOR_Y)
	# Saliência com o cannon (o coração e o sub-tank mudaram-se: o coração para o segredo
	# SECRETS, o sub-tank para a alcova do portão), só alcançável depois de quebrar a
	# parede (nenhum desvio/pulo alternativo — piso plano dos dois lados,
	# única rota é através de x=8700). Ledge x=8800-9000 (200px), início 68px
	# depois da face direita da parede (8700+32=8732) — sem overlap. Mesmo
	# offset de altura/alcance de Z2_ArmorLedge (FLOOR_Y-98 = 98px acima do
	# piso, dentro do alcance de pulo ~117.5px; colecionáveis 40px acima do
	# topo). Extra do Zael (Cannon, cf. tabela CLAUDE.md Fase 08) + coração,
	# 50px de espaçamento entre si (colisão raio=12 cada — sem
	# overlap, mesmo padrão de espaçamento usado em stage_06).
	_fixed_plat("Z3_ExtraLedge", "z3", 8900.0, FLOOR_Y - 98.0, 200.0)
	var cannon := preload("res://stages/collectible.tscn").instantiate()
	cannon.set("collectible_type", Collectible.Type.SHOT_ZAEL)
	cannon.set("ability_id", "cannon")
	cannon.global_position = Vector2(8850.0, FLOOR_Y - 138.0)
	add_child(cannon)
	# (O coração morava aqui, em (8900, 662), à vista ao lado do cannon; hoje está no segredo SECRETS.)
	var subtank := preload("res://stages/collectible.tscn").instantiate()
	subtank.set("collectible_type", Collectible.Type.SUBTANK)
	subtank.set("subtank_index", 3)
	# O sub-tank agora fica DENTRO da alcova do `Z3_CryovexGate` (Plano 17; ver
	# SECRET_ALCOVES): a regra do spec é que o `AbilityGate` guarde o 1UP/sub-tank
	# da fase. Chão da alcova em 928; 872 deixa o item 56px acima dele. Cannon e
	# coração seguem à vista na saliência.
	subtank.global_position = Vector2(10250.0, 872.0)
	add_child(subtank)

# Subida obrigatória da Z3. Ver o bloco SHAFT_* no topo para o arranjo medido.
func _build_zone3_shaft() -> void:
	# Trecho da parede obrigatória abaixo do teto da zona (do fundo do shaft, 448,
	# até dentro do piso, 992). É a face que o player agarra para sair do chão:
	# jamais em "no_wall_grab".
	_solid_block("z3", "Z3_ShaftWall", SHAFT_WALL_X + SHAFT_WALL_W * 0.5, 720.0,
		SHAFT_WALL_W, 544.0)
	# Parede direita da calha de descida: pendurada no teto (fundo em y448), para o
	# piso seguir passável por baixo. Sem ela, quem cai do topo pela direita pousa
	# sobre a LINHA de colisão do teto.
	_solid_block("z3", "Z3_ShaftChuteR", SHAFT_CHUTE_X + SHAFT_WALL_W * 0.5, -272.0,
		SHAFT_WALL_W, 1440.0)
	_build_summit_sill()   # a soleira do segredo do cume (SECRETS), à direita da calha
	# Borda esquerda da tampa do shaft (mesma cura das fases 02/03/04/06/07): sem ela
	# o overshoot na saída da boca vira bolso sem volta do lado de ENTRADA.
	_solid_block("z3", "Z3_ShaftCapWallL", SHAFT_RECT.position.x - SHAFT_WALL_W * 0.5,
		-784.0, SHAFT_WALL_W, 416.0)
	var shaft := ShaftSection.new()
	shaft.name = "Z3Shaft"
	shaft.tileset = _cached_override_tex(_zone_tile_path("z3"))
	shaft.outside_fill = 0.0        # sobe em céu aberto: fora das paredes não há rocha
	shaft.shaft_rect = SHAFT_RECT
	shaft.mouth_rect = SHAFT_MOUTH
	shaft.plat_depth = SHAFT_PLAT_DEPTH
	shaft.wall_plats = SHAFT_WALL_PLATS
	shaft.footholds = SHAFT_FOOTHOLDS
	shaft.spikes = []               # sem instant-kill: o perigo é o apoio que cede
	shaft.crumbles = SHAFT_CRUMBLES
	shaft.shaft_mode_requested.connect(_on_shaft_mode)
	shaft.player_reached_top.connect(_on_shaft_topped)
	add_child(shaft)
	shaft.setup(_player)
	_rubble_wall(SHAFT_RUBBLE[0], "z3", SHAFT_RUBBLE[1], SHAFT_RUBBLE[2], SHAFT_RUBBLE[3], 3)
	# Passo D-bis do Plano 17: UM pickup de munição de habilidade na rota principal,
	# DEPOIS do shaft e ANTES da alcova (que fica em 10112). No meio da calha de
	# descida (8192–8384), onde o player pousa ao descer do topo. Reaparece a cada
	# entrada e recarrega só a habilidade selecionada — conveniência, não rede de
	# segurança (a recarga garantida é a da entrada na fase,
	# `GameManager.refill_all_ability_ammo()` em `stage_scene.gd`).
	var ammo := preload("res://stages/collectible.tscn").instantiate()
	ammo.name = "AbilityAmmo"
	ammo.set("collectible_type", Collectible.Type.ABILITY_AMMO)
	ammo.set("stage_id", 8)
	ammo.global_position = Vector2(8288.0, 760.0)
	add_child(ammo)

# ─── Segredo do registro 1: ALCOVA COBERTA NO CUME (Plano 19, Tarefa 8) ───────
# Convenção das chaves e a geometria: `stages/secret_chamber.gd` (a fase constrói DELA; o gate
# `tests/test_secret_escape.gd` mede o construído contra ela).
# No ALTO da parede direita da calha (`Z3_ShaftChuteR`, x8384..8448, topo y-992 — o nível do topo da
# subida), do outro lado do vão de 192 da calha: uma câmara de 128x192 (8512..8640, y-1184..-992)
# cujo piso é o próprio topo da parede, prolongado pela soleira (`Z3_SummitSill`, 8448..8512) sob a boca.
# A boca (8448..8512) fica aberta; a cobertura desenha a câmara de rocha com uma janela de 64x64 no
# canto de baixo, onde se vê o piso (tile z2, escuro, contra a rocha clara z3).
# Quem acha: o jogador que acabou de subir e está em pé no topo da parede da boca do shaft (8128..8192)
# vê, do outro lado da calha, um bloco de rocha com um entalhe — e atravessa A SALTO o vão de 192 (o
# pulo alcança 196, o pouso exige o corpo a 20px da quina: 152px de corrida do pé da beira). É o único
# segredo do registro 1 que se acha NO ALTO, por um salto sobre o vazio que a rota desce; os outros
# são achados por descer, por escavar, por pisar em falso ou por ficar atrás.
# A rota não muda: a calha (8192..8384, 192 de vão, fundo y448) segue intacta e nada entra nela; a
# soleira e a câmara ficam à DIREITA da parede da calha, onde antes só havia céu aberto. Errar o salto
# é cair na própria calha (a descida da rota), sem dano. A volta: da câmara anda-se para a esquerda
# pela boca, passa-se pelo topo da parede da calha e cai-se na calha, que desce até o piso da rota.
# O bot nunca atravessa a calha por cima: desce por ela.
const SECRETS := [
	{"zone": "z3", "face_zone": "z2", "kind": "covered_alcove", "x_in": 8512.0, "x_end": 8640.0,
	 "interior_top": -1184.0, "interior_bottom": -992.0, "piece": "Z3_SummitNook",
	 "clue": "no cume da subida, do outro lado da calha de descida, um bloco de rocha com um entalhe aberto de 64x192 no alto da parede direita da calha: pela boca vê-se uma câmara com uma janela de 64x64 no canto de baixo onde o piso é de tile escuro (z2) contra a rocha clara (z3)"},
]
# Terreno ao redor do segredo (o gate o chama antes de `_build_secrets`): a soleira sob a boca.
const SECRET_CONTEXT := ["_build_summit_sill", "_build_zone_ceilings08"]

## A soleira: piso de 64 sob a boca (8448..8512), com o topo no do `Z3_ShaftChuteR` (y-992) e no
## piso da câmara — uma só linha de pés da parede da calha ao fundo do interior.
func _build_summit_sill() -> void:
	var mouth: Rect2 = SecretChamber.geometry(SECRETS[0])["mouth"]
	var sill := _solid_block("z3", "Z3_SummitSill", mouth.get_center().x, mouth.end.y + 32.0,
		mouth.size.x, 64.0)
	sill.remove_meta("lava_override")
	sill.set_meta("tileset_override", _zone_tile_path("z3"))

func _build_secrets() -> void:
	for e: Dictionary in SECRETS:
		match e["kind"]:
			"covered_alcove":
				SecretChamber.build(self, e)
				_place_secret_heart(e)
			_:
				push_error("stage_08: kind de segredo sem construtor: %s" % e["kind"])

## O Coração mora no fundo do interior (a 32px do fundo), 56px acima do piso: a fresta de olhar fica junto
## à boca e não o mostra. Continua um `collectible.tscn` (grupo "collectible": a seta-radar do Capacete o enxerga).
## Antes morava a (8900,662), à vista na `Z3_ExtraLedge`, ao lado do cannon.
func _place_secret_heart(e: Dictionary) -> void:
	var inn: Rect2 = SecretChamber.geometry(e)["interior"]
	var heart := preload("res://stages/collectible.tscn").instantiate()
	heart.name = "Heart"
	heart.set("collectible_type", Collectible.Type.HEART)
	heart.set("stage_id", 8)
	heart.position = Vector2(inn.end.x - 32.0, inn.end.y - 56.0)
	add_child(heart)

func _on_shaft_mode(active: bool) -> void:
	if _cam_ctrl != null:
		_cam_ctrl.set_shaft_mode(active)

# Chegar ao topo grava o respawn do LADO DE ENTRADA da parede: morrer lá em cima
# devolve o player ao pé da subida, nunca do lado de saída. O shaft fica DEPOIS do
# CP1 (índice 1) e ANTES do CP2 (índice 2), por isso o guarda é `<= 1`: a posição
# do CP1 (x4160) é substituída pela do pé da subida, e o CP2 depois sobrescreve com
# índice 2 sem que este nó volte a mexer.
func _on_shaft_topped() -> void:
	if StageManager.checkpoint_index <= 1:
		StageManager.save_checkpoint(SHAFT_RESPAWN, 1)

# ── Zona 4 — Corredor final com canhões de pedra ──────────────────────────────
# Piso contínuo de _CP2_EXIT_X=11392 (saída do corredor CP2, Task 9) até
# _BOSS_L=12544 (início da sala do boss) — sem gap/overlap, mesmo padrão de
# Z1/CP1. Roster de 2 enemy_boulder_turret já posicionado por Z4_ENEMIES
# (Task 7: x=11700/12200, ambos dentro do span 11392-12544).

func _build_zone4() -> void:
	_floor_seg("z4", _CP2_EXIT_X, _BOSS_L, FLOOR_Y)

# ── Sala do boss (Terragor) ────────────────────────────────────────────────────
# Padrão B (porta aberta + trigger, skill new-boss-room): arena aberta, aggro
# por Area2D de entrada — não por distância (mesmo padrão de stage_01/05/06/07).
#
# Boss room 64px check (skill new-boss-room): Boss_WallR altura 512 = 8×64 ✓,
# Boss_WallL_Top altura 256 = 4×64 ✓, largura da sala _BOSS_R-_BOSS_L =
# 13952-12544 = 1408 = 22×64 ✓. Terragor spawna no centro da sala em
# (13248, 736) = ((_BOSS_L+_BOSS_R)*0.5, FLOOR_Y-64) — bate exatamente com o
# offset de _fixed_plat/roster (personagem em pé sobre o piso, base 64px
# acima da superfície).
#
# arena_left/right: inset de 64px = espessura dos blocos Boss_WallR/
# Boss_WallL_Top acima (_BOSS_L+64=12608, _BOSS_R-64=13888) — o spawn em
# x=13248 cai dentro desse intervalo com folga (~640px de cada lado).
#
# arena_floor: Terragor é walker terrestre (gravity padrão, não voa) — mas
# verificado em boss_base.gd::_clamp_to_arena() e terragor.gd inteiro (_do_
# combat/_do_attack/_do_rock_attack/_do_quake_attack) que NENHUM código lê
# `arena_floor` (só arena_left/arena_right são usados, via _clamp_to_arena,
# que só restringe velocity.x). O grep global confirma: apenas voltrix.gd e
# ignarath.gd de fato leem arena_floor (pra posicionar telégrafos/feixes
# verticais) — terragor.gd não. Mesmo achado da Stage 07 (Luxar, que voa,
# também não lê). Setado mesmo assim por convenção do projeto (Global
# Constraints do plano — bug real da Stage 06 foi omitir os 3 campos por
# completo, não usar um valor "errado" de arena_floor).
# Debug ?zone=N: spawna o player no início de uma zona (padrão das fases 01-07).
func _zone_spawn(zone: int) -> Vector2:
	match zone:
		1: return Vector2(200.0, 720.0)       # Z1 — antes das saliências que desmoronam
		2: return Vector2(4160.0, 720.0)      # Z2 — depois do CP1, antes dos esmagadores
		3: return Vector2(7360.0, 720.0)      # Z3 — antes da parede de entulho
		4: return Vector2(11460.0, 720.0)     # Z4 — saída do CP2
		5: return Vector2(12620.0, 720.0)     # arena do boss
		_: return Vector2.ZERO
	return Vector2.ZERO

func _build_boss_arena() -> void:
	_floor_seg("boss", _BOSS_L, _BOSS_R, FLOOR_Y)
	_solid_block("boss", "Boss_WallR", _BOSS_R + 32.0, FLOOR_Y - 256.0, 64.0, 512.0)
	_solid_block("boss", "Boss_WallL_Top", _BOSS_L + 32.0, FLOOR_Y - 448.0, 64.0, 256.0)
	var terragor := get_node_or_null("Terragor")
	if terragor:
		terragor.visible = true
		terragor.global_position = Vector2((_BOSS_L + _BOSS_R) * 0.5, FLOOR_Y - 64.0)
		terragor.set("auto_aggro", false)
		# Sem estes três, BossBase mantém os defaults de arena_left/right/floor
		# (arena_right=1820 default) — bug crítico da Stage 06 (Global Constraints).
		terragor.set("arena_left", _BOSS_L + 64.0)
		terragor.set("arena_right", _BOSS_R - 64.0)
		terragor.set("arena_floor", FLOOR_Y)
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
			var boss := get_node_or_null("Terragor")
			if b is CharacterBase and boss:
				boss.call("aggro"))
		# $HUD.connect_to_boss já é chamado pelo loop genérico de stage_scene.gd::
		# _ready() (roda ANTES de _build_boss_arena, pra qualquer BossBase filho
		# já presente na .tscn) — não duplicar aqui (mesmo caso já resolvido nas
		# Stages 06/07, ver reference_late_boss_spawn_hud na memória do projeto:
		# só se aplica a boss criado DEPOIS do super._ready(), não é o caso aqui
		# porque Terragor já existe na .tscn desde a Task 7).
		if terragor.has_signal("boss_defeated"):
			terragor.connect("boss_defeated", _on_boss_defeated)
		if terragor.has_signal("ground_smash"):
			terragor.connect("ground_smash", _on_terragor_ground_smash)

func _on_boss_defeated(_ability_id: String) -> void:
	GameManager.save_game()

func _on_terragor_ground_smash() -> void:
	if _cam_ctrl != null:
		_cam_ctrl.shake(12.0, 0.35)

# ── Teto por zona ─────────────────────────────────────────────────────────────
# Cobertura de Z2+Z3 (desabamentos+armadura / túnel de mineração+entulho): a
# entrada "Z2" abaixo cobre [_CP1_EXIT_X, _CP2_ENTRY_X] = [4096, 10496], MENOS o vão da
# subida obrigatória da Z3 (SHAFT_CEIL_GAP_L..R = 7552..8448), aberto de propósito.
# Confirmado contra os _floor_seg REAIS escritos nas Tasks 8/9 (não os números
# de exemplo do plano):
#   Z2 (_build_zone2): 4096→4700, 4700→6000, 6000→7296 → piso real 4096→7296.
#   Z3 (_build_zone3): 7296→8700, 8700→10496          → piso real 7296→10496.
#   Combinado: 4096→10496 — bate exatamente com [_CP1_EXIT_X, _CP2_ENTRY_X],
#   sem gap nem overlap, tirando o vão do shaft. Mesmo padrão de stage_06/07 (sem
#   entrada "Z3" própria).
const _CEIL08_SEGS := {
	"Z1":   [[0.0, _CP1_ENTRY_X, FLOOR_Y - 500.0]],
	# Vão da subida obrigatória (SHAFT_CEIL_GAP_L/R). A tabela é colisão E fonte do
	# desenho por marching-squares, então tirar o trecho daqui é o que abre o teto de
	# verdade, arte inclusa.
	"Z2":   [
		[_CP1_EXIT_X, SHAFT_CEIL_GAP_L, FLOOR_Y - 500.0],
		[SHAFT_CEIL_GAP_R, _CP2_ENTRY_X, FLOOR_Y - 500.0],
	],
	"Z4":   [[_CP2_EXIT_X, _BOSS_L, FLOOR_Y - 500.0]],
	"Boss": [[_BOSS_L, _BOSS_R, FLOOR_Y - 448.0 - 256.0]],
}
const _CEIL08_TEX := { "Z1": "z1", "Z2": "z2", "Z4": "z4", "Boss": "z4" }
const _CEIL08_TOP := 128.0
const _CEIL08_FACE_GAP := 32.0

# Clearance vs. Z2_Crusher1/2 (_build_zone2, Task 8): superfície nominal do
# teto de Z2 = FLOOR_Y-500 = 300; linha de colisão sobe FACE_GAP=32px acima =
# 268. Crusher em repouso: centro rest_y=348.0, altura 96 → topo em repouso =
# 348-48=300, ou seja 32px ABAIXO (y maior = mais perto do chão) da linha de
# colisão do teto (268 < 300) — sem overlap, folga real de 32px, confirmado
# contra os números reais escritos em _build_zone2 (rest_y/travel), não os do
# plano.
#
# Clearance vs. Z3_RubbleWall (_build_zone3, Task 9): parede em x=8700, cai no
# span da entrada "Z2" acima (7296→10496 faz parte de [4096,10496], sem
# entrada "Z3" própria — mesmo fallback cross-zone documentado no comentário
# acima). Topo da parede: wall_cy=640.0, wall_h=320.0 → topo=640-160=480.
# Linha de colisão do teto nesse trecho = 268 (mesma superfície de Z2, ver
# acima). 480 > 268 com folga de 212px — bem abaixo da linha de colisão, sem
# risco de clipar mesmo com a altura não-padrão (320px em vez de 192px) da
# parede, exigida pela análise de wall-jump encadeado no comentário de
# _build_zone3.
func _build_zone_ceilings08() -> void:
	for zk: String in _CEIL08_SEGS:
		var body := StaticBody2D.new()
		body.name = "%sCeilSegs" % zk
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
		for s: Array in _CEIL08_SEGS[zk]:
			var cs := CollisionShape2D.new()
			var sh := SegmentShape2D.new()
			sh.a = Vector2(s[0], (s[2] as float) - _CEIL08_FACE_GAP)
			sh.b = Vector2(s[1], (s[2] as float) - _CEIL08_FACE_GAP)
			cs.shape = sh
			body.add_child(cs)

func _ceil08_surface_at(zk: String, wx: float) -> float:
	for s: Array in _CEIL08_SEGS[zk]:
		if wx >= (s[0] as float) and wx < (s[1] as float):
			return s[2]
	for zk2: String in _CEIL08_SEGS:
		if zk2 == zk:
			continue
		for s: Array in _CEIL08_SEGS[zk2]:
			if wx >= (s[0] as float) and wx < (s[1] as float):
				return s[2]
	return -1.0

func _ceil08_solid(zk: String, wx: float, y: float) -> bool:
	var yb := _ceil08_surface_at(zk, wx)
	return yb > 0.0 and y < yb

func _draw() -> void:
	super._draw()
	_draw_zone_ceilings08()

func _draw_zone_ceilings08() -> void:
	var ts := float(_TS)
	for zk: String in _CEIL08_SEGS:
		var segs: Array = _CEIL08_SEGS[zk]
		var tex := _cached_override_tex(_zone_tile_path(_CEIL08_TEX[zk] as String))
		if tex == null:
			continue
		var sts := TileAtlas.cell_size(tex)   # 64 na V06, 32 no legado
		var x0f: float = segs[0][0]
		var x1f: float = segs[segs.size() - 1][1]
		var x := x0f
		while x < x1f:
			var yb := _ceil08_surface_at(zk, x)
			var y := _CEIL08_TOP
			while y < yb:
				var ed := not _ceil08_solid(zk, x, y + ts)
				var el := not _ceil08_solid(zk, x - ts, y)
				var er := not _ceil08_solid(zk, x + ts, y)
				var tile: Vector2i
				if   ed and el: tile = Vector2i(0, 2)
				elif ed and er: tile = Vector2i(3, 3)
				elif ed:        tile = Vector2i(1, 2)
				elif el:        tile = Vector2i(1, 0)
				elif er:        tile = Vector2i(3, 2)
				elif not _ceil08_solid(zk, x - ts, y + ts): tile = Vector2i(2, 2)
				elif not _ceil08_solid(zk, x + ts, y + ts): tile = Vector2i(3, 1)
				else:           tile = Vector2i(2, 1)
				draw_texture_rect_region(tex, Rect2(x, y, ts, ts),
					Rect2(float(tile.x) * sts, float(tile.y) * sts, sts, sts))
				y += ts
			x += ts
