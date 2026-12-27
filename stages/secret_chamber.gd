class_name SecretChamber
extends RefCounted
# SALA SECRETA do registro 1 — peça única e verificada (molde de `SecretAlcove`).
#
# Cada fase declara os segredos na const `SECRETS` do próprio script de cena e
# CONSTRÓI desta tabela com `SecretChamber.build()`. `geometry()` é a ÚNICA fonte
# dos retângulos: `build()` constrói dela e `tests/test_secret_escape.gd` mede o
# que foi CONSTRUÍDO contra ela. Antes disto a fase e o gate derivavam a
# geometria cada um por si — e já divergiam (piso de 64 no modelo, 192 no nó).
#
# Convenção da tabela (uma entrada por segredo):
#   zone            zona do tileset/piso (chave de `_zone_tile_path`)
#   kind            "brittle" | "false_floor" | "ceiling_crack" | "covered_alcove"
#   x_in / x_end    x da ENTRADA e do FUNDO do interior; `x_end < x_in` = interior
#                   à ESQUERDA da entrada. A peça de entrada fica FORA do interior,
#                   do lado de x_in.
#   interior_top / interior_bottom   vão livre: topos ≡32 (mod 64), vão >= 192.
#                   `interior_bottom` é o piso, rente ao piso de fora.
#   face_zone       (opcional, default `DEFAULT_FACE_ZONE`) zona do tile da FACE da
#                   parede; o tile resolvido TEM de diferir do da rocha em volta
#                   (`zone`) — a face destoar é a pista. A comparação é entre os
#                   CAMINHOS resolvidos por `_zone_tile_path` (cada fase mapeia nomes
#                   para arquivos à sua maneira): `build()` grita e o gate falha.
#   piece           nome do nó da peça de entrada
#   clue            a pista visual REAL, em uma linha (a revisão confere que existe)
# A fase também declara `SECRET_CONTEXT`: os métodos que constroem o terreno ao
# redor (o piso de fora, de onde o gate lê a saída) — o gate os chama antes de
# `_build_secrets`.
#
# kind "brittle": sala fechada (piso, laje, fundo) com uma `BrittleWall` na
# entrada, coberta de rocha (`secret_cover.gd`) EXCETO por uma FRESTA de 64x64 no
# canto superior, junto à parede — a pista deliberada: um cantinho por onde se
# espia o interior. Sem a cobertura o interior seria visto inteiro do spawn.

const _COVER := preload("res://stages/secret_cover.gd")

const W := 64.0                      # espessura de laje/fundo/parede
const GAP := 64.0                    # lado da fresta
const DEFAULT_FACE_ZONE := "z2"
const MODELED_KINDS := ["brittle"]
const DETECTOR_LAYER := 8            # layer "player_attack"
const EXIT_LATERAL := "lateral"      # direções de saída: lateral | up | down

## Geometria em coordenadas de mundo. `solids` = [{name, rect}] SEM a peça de
## entrada (que o jogador derruba); `wall_rect` = a peça; `exit` = {rect,
## direction} por onde se sai; `cover_rects` = rocha desenhada sobre o interior
## (o que sobra é a fresta, `gap_rect`).
static func geometry(e: Dictionary) -> Dictionary:
	assert(MODELED_KINDS.has(e["kind"]), "SecretChamber: kind sem geometria: %s" % e["kind"])
	var t: float = e["interior_top"]
	var b: float = e["interior_bottom"]
	var x_in: float = e["x_in"]
	var x_end: float = e["x_end"]
	var dir := signf(x_end - x_in)
	var back_outer := x_end + dir * W
	var wall_x0 := x_in if dir < 0.0 else x_in - W
	var back_x0 := minf(back_outer, x_end)
	var lo := minf(back_outer, x_in)
	var hi := maxf(back_outer, x_in)
	var inn := Rect2(minf(x_in, x_end), t, absf(x_end - x_in), b - t)
	var wall := Rect2(wall_x0, t, W, b - t)
	# fresta: canto superior do interior encostado na entrada
	var gap_x := x_in - GAP if dir < 0.0 else x_in
	var gap := Rect2(gap_x, t, GAP, GAP)
	var main_x := inn.position.x if dir < 0.0 else x_in + GAP
	return {
		"dir": dir,
		"x_in": x_in,
		"interior": inn,
		"wall_rect": wall,
		"exit": {"rect": wall, "direction": EXIT_LATERAL},
		"gap_rect": gap,
		"cover_rects": [
			Rect2(main_x, t, inn.size.x - GAP, inn.size.y),
			Rect2(gap_x, t + GAP, GAP, inn.size.y - GAP),
		],
		"solids": [
			{"name": "roof",  "rect": Rect2(lo, t - W, hi - lo, W)},
			{"name": "back",  "rect": Rect2(back_x0, t, W, b - t)},
			{"name": "floor", "rect": Rect2(lo, b, hi - lo, W)},
		],
	}

static func face_zone(e: Dictionary) -> String:
	return String(e.get("face_zone", DEFAULT_FACE_ZONE))

## Nomes dos nós construídos (é por eles que o gate acha a geometria construída).
static func node_names(e: Dictionary) -> Dictionary:
	var g := geometry(e)
	var floor_r: Rect2 = _rect_of(g, "floor")
	return {
		"roof": "%s_Roof" % e["piece"],
		"back": "%s_Back" % e["piece"],
		"floor": "%s_Floor_%d" % [String(e["zone"]).to_upper(), int(floor_r.position.x)],
		"wall": e["piece"],
		"cover": "%sCover" % e["piece"],
	}

## Monta o segredo em `stage` (script de cena que estenda `stages/stage_scene.gd`:
## usa o `_floor_seg`/`_zone_tile_path`/`_cached_override_tex` DELE). Devolve a
## parede frágil.
static func build(stage: Node2D, e: Dictionary) -> BrittleWall:
	var g := geometry(e)
	var names := node_names(e)
	var zone: String = e["zone"]
	var fl := _rect_of(g, "floor")
	stage.call("_floor_seg", String(zone).to_upper(), fl.position.x, fl.end.x, fl.position.y,
		int(fl.size.y / 64.0))
	# laje e fundo: `tileset_override` (NÃO `lava_override`, que força 7 linhas de
	# tile e transborda para dentro do interior).
	for key: String in ["roof", "back"]:
		_block(stage, names[key], zone, _rect_of(g, key))
	var wr: Rect2 = g["wall_rect"]
	var wall := BrittleWall.new()
	wall.name = names["wall"]
	wall.hits_required = 3
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.position = wr.get_center()
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = wr.size
	cs.shape = sh
	wall.add_child(cs)
	var det := Area2D.new()
	det.name = "HitDetector"
	det.collision_layer = 0
	det.collision_mask = DETECTOR_LAYER
	var dcs := CollisionShape2D.new()
	dcs.shape = sh
	det.add_child(dcs)
	wall.add_child(det)
	# a face destoa da rocha em volta: tile de `face_zone` + o tingimento do BrittleWall
	var face_path: String = stage.call("_zone_tile_path", face_zone(e))
	if face_path == String(stage.call("_zone_tile_path", zone)):
		push_error("SecretChamber: a face da parede (%s) resolve para o MESMO tile da rocha (%s) — sem pista; declare `face_zone`" % [face_zone(e), zone])
	wall.set_meta("tileset_override", face_path)
	stage.add_child(wall)
	# cobertura com a fresta; some quando a parede cai
	var cover: Node2D = _COVER.new()
	cover.name = names["cover"]
	cover.set("tex", stage.call("_cached_override_tex", stage.call("_zone_tile_path", zone)))
	cover.z_index = 7
	cover.set("rects", g["cover_rects"])
	stage.add_child(cover)
	wall.wall_destroyed.connect(func() -> void:
		if is_instance_valid(cover):
			cover.queue_free())
	return wall

static func _block(stage: Node2D, n: String, zone: String, r: Rect2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = n
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = r.get_center()
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = r.size
	cs.shape = sh
	body.add_child(cs)
	body.set_meta("tileset_override", stage.call("_zone_tile_path", zone))
	stage.add_child(body)
	return body

static func _rect_of(g: Dictionary, key: String) -> Rect2:
	for s: Dictionary in g["solids"]:
		if s["name"] == key:
			return s["rect"]
	return Rect2()
