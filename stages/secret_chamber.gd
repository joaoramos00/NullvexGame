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

# kind "ceiling_crack": câmara SUSPENSA numa rocha de teto, com piso-laje de `slab_h`
# (default `CRACK_SLAB_H`) e uma FRESTA de `CRACK_W` (128) no piso, na ponta de x_in, por onde
# se sobe vindo de BAIXO (saída "down": o jogador entra pela fresta e sai por ela). Não há
# peça a derrubar: `wall_rect` é o vão da fresta e `wall_solid` é false. A subida é por
# WALL KICK nas duas faces da fresta (a laje + o vão de baixo somam mais que um pulo), a
# partir de um piso de fora que a FASE constrói sob a fresta (`ledge_top`, a cabeça do
# jogador de pé nele tem de entrar >= `CRACK_ENTER_MIN` na fresta com um pulo). Opcionais da
# tabela: `roof_h` (default W), `slab_h` (default `CRACK_SLAB_H`), `ledge_top`.
# O vão entre a lasca (`ledge_top`) e a base da laje (`crack.end.y`) é FORÇADO a 160 (ou 96): o gate pede
# que a cabeça de quem pula da lasca entre >= `CRACK_ENTER_MIN` na fresta, ou seja vão <= 117.6 + 80 - 32 =
# 165.6px, e a grade de 64 só admite 96 ou 160 abaixo disso. 192 (a regra de vão >= 192 da rota obrigatória)
# é inalcançável por construção — não "conserte" um 160 para 192. A fresta é rota opcional.
# `footprint` = o retângulo que a câmara ocupa: a fase tem de ABRIR o teto dela ali (colisão
# e desenho) — é de `geometry()` que sai, não de número na fase.

# kind "covered_alcove": alcova ABERTA — sala de piso, laje e fundo (como a do "brittle") mas SEM peça
# a derrubar: a entrada é um vão permanente (`wall_rect`, `wall_solid` false) por onde se anda para
# dentro (saída "lateral", o mesmo caminho de volta). O que a esconde é só a cobertura desenhada,
# com uma fresta de 64x64 no canto de BAIXO junto à boca, onde se vê o piso de `face_zone` (a pista).
# Como nada nela some sob o bot, a abertura é geometria permanente e não muda a travessia. A cobertura
# some quando o jogador entra no interior (sensor `reveal`). Quem a monta passa a BOCA como vão
# na parede/rocha em volta; o piso de fora sob a boca (a soleira) é da fase.

const _COVER := preload("res://stages/secret_cover.gd")
const _CRUMBLE := preload("res://stages/crumbling_ledge.gd")
const _UNDERSIDE := preload("res://stages/false_floor_underside.gd")

const W := 64.0                      # espessura de laje/fundo/parede
const GAP := 64.0                    # lado da fresta
const DEFAULT_FACE_ZONE := "z2"
const MODELED_KINDS := ["brittle", "false_floor", "ceiling_crack", "covered_alcove"]
const DETECTOR_LAYER := 8            # layer "player_attack"
const PLAYER_MASK := 2               # layer do player (LandDetector / underside / reveal)
const COVER_Z := 7                   # z_index da cobertura: por cima do cenário e dos nós irmãos
const LAND_H := 16.0                 # espessura do LandDetector sobre a laje
const UNDERSIDE_H := 24.0            # faixa sob a laje que reabre o poço por baixo
const EXIT_LATERAL := "lateral"      # direções de saída: lateral | up | down
const EXIT_UP := "up"
const EXIT_DOWN := "down"
const CRACK_W := 128.0               # largura da fresta: o wall kick só transpõe 128 (ver o gate)
const CRACK_SLAB_H := 128.0          # espessura do piso-laje: as faces da fresta que o kick agarra
const CRACK_ENTER_MIN := 32.0        # o quanto a cabeça, no pulo, tem de entrar na fresta
const CRACK_LEDGE_H := 32.0          # espessura do piso de fora (a mesma das plataformas da Z1)

## Geometria em coordenadas de mundo. `solids` = [{name, rect}] SEM a peça de
## entrada (que o jogador derruba); `wall_rect` = a peça; `exit` = {rect,
## direction} por onde se sai; `cover_rects` = rocha desenhada sobre o interior
## (o que sobra é a fresta, `gap_rect`).
static func geometry(e: Dictionary) -> Dictionary:
	assert(MODELED_KINDS.has(e["kind"]), "SecretChamber: kind sem geometria: %s" % e["kind"])
	if e["kind"] == "false_floor":
		return _geometry_false_floor(e)
	if e["kind"] == "ceiling_crack":
		return _geometry_ceiling_crack(e)
	if e["kind"] == "covered_alcove":
		return _geometry_covered_alcove(e)
	return _geometry_room(e)

## A sala lateral (kind "brittle", base do "covered_alcove"): roof/back/floor, a peça de entrada
## `wall_rect` encostada em `x_in` do lado de FORA, cobertura com a fresta no canto de cima.
static func _geometry_room(e: Dictionary) -> Dictionary:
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

## `covered_alcove`: a mesma sala do "brittle" SEM peça sólida na entrada. `wall_rect` é a BOCA (vão,
## sem nó: `wall_solid` false) e `exit` = {boca, "lateral"}. A fresta de olhar é o canto de BAIXO junto
## à boca (se vê o piso), não o de cima: pela boca aberta o canto de cima é só ar.
static func _geometry_covered_alcove(e: Dictionary) -> Dictionary:
	var g := _geometry_room(e)
	var inn: Rect2 = g["interior"]
	var dir: float = g["dir"]
	var x_in: float = g["x_in"]
	var gap_x := x_in - GAP if dir < 0.0 else x_in
	var main_x := inn.position.x if dir < 0.0 else x_in + GAP
	g["wall_solid"] = false
	g["mouth"] = g["wall_rect"]
	g["gap_rect"] = Rect2(gap_x, inn.end.y - GAP, GAP, GAP)
	g["cover_rects"] = [
		Rect2(main_x, inn.position.y, inn.size.x - GAP, inn.size.y),
		Rect2(gap_x, inn.position.y, GAP, inn.size.y - GAP),
	]
	return g

## `false_floor`: `solids` = left/right/floor (o poço), `wall_rect` = a laje (peça de
## entrada), `exit` = {rect da laje, "up"}. `out_top` = topo da rota (= topo da laje):
## é onde o corpo tem de chegar. `flank_x` = [x_in, x_end]: o piso da rota que a fase
## constrói termina/começa aí.
static func _geometry_false_floor(e: Dictionary) -> Dictionary:
	var t: float = e["interior_top"]
	var b: float = e["interior_bottom"]
	var x_in: float = e["x_in"]
	var x_end: float = e["x_end"]
	assert(x_end > x_in, "SecretChamber: false_floor exige x_end > x_in")
	var inn := Rect2(x_in, t, x_end - x_in, b - t)
	var slab := Rect2(x_in, t - W, inn.size.x, W)
	var gap := Rect2(x_in, t, GAP, GAP)
	return {
		"dir": 1.0,
		"x_in": x_in,
		"interior": inn,
		"wall_rect": slab,
		"exit": {"rect": slab, "direction": EXIT_UP},
		"out_top": slab.position.y,
		"flank_x": [x_in, x_end],
		"gap_rect": gap,
		"cover_rects": [
			Rect2(x_in + GAP, t, inn.size.x - GAP, inn.size.y),
			Rect2(x_in, t + GAP, GAP, inn.size.y - GAP),
		],
		"solids": [
			{"name": "left",  "rect": Rect2(x_in - W, t, W, b - t)},
			{"name": "right", "rect": Rect2(x_end, t, W, b - t)},
			{"name": "floor", "rect": Rect2(x_in - W, b, inn.size.x + 2.0 * W, W)},
		],
	}

## `ceiling_crack`: `solids` = roof/left/right/floor_l/floor_r; `wall_rect` = a fresta (vão,
## SEM nó: `wall_solid` false); `exit` = {rect da fresta, "down"}; `floor_gap` = x da fresta,
## por onde o piso do interior NÃO é contínuo; `footprint` = o que a câmara ocupa.
static func _geometry_ceiling_crack(e: Dictionary) -> Dictionary:
	var t: float = e["interior_top"]
	var b: float = e["interior_bottom"]
	var x_in: float = e["x_in"]
	var x_end: float = e["x_end"]
	assert(x_end > x_in, "SecretChamber: ceiling_crack exige x_end > x_in")
	var roof_h: float = float(e.get("roof_h", W))
	var slab_h: float = float(e.get("slab_h", CRACK_SLAB_H))
	var inn := Rect2(x_in, t, x_end - x_in, b - t)
	var crack := Rect2(x_in, b, CRACK_W, slab_h)
	var foot := Rect2(x_in - W, t - roof_h, inn.size.x + 2.0 * W, roof_h + (b - t) + slab_h)
	var g := {
		"dir": 1.0,
		"x_in": x_in,
		"interior": inn,
		"wall_rect": crack,
		"wall_solid": false,
		"crack": crack,
		"exit": {"rect": crack, "direction": EXIT_DOWN},
		"floor_gap": [crack.position.x, crack.end.x],
		"footprint": foot,
		"gap_rect": Rect2(x_in, b - GAP, GAP, GAP),
		"cover_rects": [
			Rect2(x_in + GAP, t, inn.size.x - GAP, inn.size.y),
			Rect2(x_in, t, GAP, inn.size.y - GAP),
		],
		"solids": [
			{"name": "roof",    "rect": Rect2(foot.position.x, foot.position.y, foot.size.x, roof_h)},
			{"name": "left",    "rect": Rect2(x_in - W, t, W, b - t)},
			{"name": "right",   "rect": Rect2(x_end, t, W, b - t)},
			{"name": "floor_l", "rect": Rect2(x_in - W, b, W, slab_h)},
			{"name": "floor_r", "rect": Rect2(x_in + CRACK_W, b, x_end - x_in - CRACK_W + W, slab_h)},
		],
	}
	if e.has("ledge_top"):
		# o piso de fora que a fase constrói sob a fresta: cobre a fresta e a margem W à esquerda
		g["ledge"] = Rect2(x_in - W, float(e["ledge_top"]), CRACK_W + W, CRACK_LEDGE_H)
	return g

static func face_zone(e: Dictionary) -> String:
	return String(e.get("face_zone", DEFAULT_FACE_ZONE))

## Nomes dos nós construídos (é por eles que o gate acha a geometria construída).
static func node_names(e: Dictionary) -> Dictionary:
	if e["kind"] == "ceiling_crack":
		return {
			"roof": "%s_Roof" % e["piece"],
			"left": "%s_Left" % e["piece"],
			"right": "%s_Right" % e["piece"],
			"floor_l": "%s_FloorL" % e["piece"],
			"floor_r": "%s_FloorR" % e["piece"],
			"wall": e["piece"],          # a fresta: só um nome, não há nó
			"cover": "%sCover" % e["piece"],
			"reveal": "%s_Reveal" % e["piece"],
		}
	if e["kind"] == "false_floor":
		return {
			"left": "%s_Left" % e["piece"],
			"right": "%s_Right" % e["piece"],
			"floor": "%s_Floor" % e["piece"],
			"wall": e["piece"],
			"cover": "%sCover" % e["piece"],
			"underside": "UndersideDetector",
			"land": "LandDetector",
			"reveal": "%s_Reveal" % e["piece"],
		}
	if e["kind"] == "covered_alcove":
		return {
			"roof": "%s_Roof" % e["piece"],
			"back": "%s_Back" % e["piece"],
			"floor": "%s_Floor" % e["piece"],
			"wall": e["piece"],          # a boca: só um nome, não há nó
			"cover": "%sCover" % e["piece"],
			"reveal": "%s_Reveal" % e["piece"],
		}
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
## peça de entrada (a `BrittleWall`, ou a laje que cede).
static func build(stage: Node2D, e: Dictionary) -> StaticBody2D:
	if e["kind"] == "false_floor":
		return _build_false_floor(stage, e)
	if e["kind"] == "ceiling_crack":
		return _build_ceiling_crack(stage, e)
	if e["kind"] == "covered_alcove":
		return _build_covered_alcove(stage, e)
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
	cover.z_index = COVER_Z
	cover.set("rects", g["cover_rects"])
	stage.add_child(cover)
	wall.wall_destroyed.connect(func() -> void:
		if is_instance_valid(cover):
			cover.queue_free())
	return wall

## `covered_alcove`: roof/back na rocha (`zone`), o piso em `face_zone` (a pista: pálido contra a
## rocha, é o que a fresta de 64x64 mostra), a cobertura e o sensor que a tira ao entrar. Devolve
## null: a boca é um vão, não há peça a derrubar.
static func _build_covered_alcove(stage: Node2D, e: Dictionary) -> StaticBody2D:
	var g := geometry(e)
	var names := node_names(e)
	var zone: String = e["zone"]
	var face_path: String = stage.call("_zone_tile_path", face_zone(e))
	if face_path == String(stage.call("_zone_tile_path", zone)):
		push_error("SecretChamber: o piso (%s) resolve para o MESMO tile da rocha (%s) — sem pista; declare `face_zone`" % [face_zone(e), zone])
	for key: String in ["roof", "back"]:
		_block(stage, names[key], zone, _rect_of(g, key))
	_block(stage, names["floor"], face_zone(e), _rect_of(g, "floor"))
	var cover: Node2D = _COVER.new()
	cover.name = names["cover"]
	cover.set("tex", stage.call("_cached_override_tex", stage.call("_zone_tile_path", zone)))
	cover.z_index = COVER_Z
	cover.set("rects", g["cover_rects"])
	stage.add_child(cover)
	var inn: Rect2 = g["interior"]
	var reveal := _area(names["reveal"], Rect2(Vector2.ZERO, inn.size))
	reveal.position = inn.get_center()
	reveal.get_child(0).position = Vector2.ZERO
	reveal.body_entered.connect(func(b: Node) -> void:
		if b is CharacterBase and is_instance_valid(cover):
			cover.queue_free())
	stage.add_child(reveal)
	return null

## `ceiling_crack`: os cinco sólidos, a cobertura (com a fresta de 64x64 no canto) e o
## sensor que a tira ao entrar. A face da laje (`face_zone`) é a PISTA: tile de outra cor.
## Devolve null: não há peça de entrada a derrubar.
static func _build_ceiling_crack(stage: Node2D, e: Dictionary) -> StaticBody2D:
	var g := geometry(e)
	var names := node_names(e)
	var zone: String = e["zone"]
	var face_path: String = stage.call("_zone_tile_path", face_zone(e))
	if face_path == String(stage.call("_zone_tile_path", zone)):
		push_error("SecretChamber: a laje (%s) resolve para o MESMO tile da rocha (%s) — sem pista; declare `face_zone`" % [face_zone(e), zone])
	for key: String in ["roof", "left", "right"]:
		_block(stage, names[key], zone, _rect_of(g, key))
	for key: String in ["floor_l", "floor_r"]:
		_block(stage, names[key], face_zone(e), _rect_of(g, key))
	var cover: Node2D = _COVER.new()
	cover.name = names["cover"]
	cover.set("tex", stage.call("_cached_override_tex", stage.call("_zone_tile_path", zone)))
	cover.z_index = COVER_Z
	cover.set("rects", g["cover_rects"])
	stage.add_child(cover)
	var inn: Rect2 = g["interior"]
	var reveal := _area(names["reveal"], Rect2(Vector2.ZERO, inn.size))
	reveal.position = inn.get_center()
	reveal.get_child(0).position = Vector2.ZERO
	reveal.body_entered.connect(func(b: Node) -> void:
		if b is CharacterBase and is_instance_valid(cover):
			cover.queue_free())
	stage.add_child(reveal)
	return null

static func _build_false_floor(stage: Node2D, e: Dictionary) -> StaticBody2D:
	var g := geometry(e)
	var names := node_names(e)
	var zone: String = e["zone"]
	for key: String in ["left", "right", "floor"]:
		_block(stage, names[key], zone, _rect_of(g, key))
	var sr: Rect2 = g["wall_rect"]
	var slab := StaticBody2D.new()
	slab.name = names["wall"]
	slab.set_script(_CRUMBLE)
	slab.collision_layer = 1
	slab.collision_mask = 0
	slab.position = sr.get_center()
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = sr.size
	cs.shape = sh
	slab.add_child(cs)
	# o desenho da laje: a crosta de piso de OUTRO tile (a pista) — `lava_override` é o
	# modo do piso da rota, então a laje lê como piso, só que de outra cor.
	var face_path: String = stage.call("_zone_tile_path", face_zone(e))
	if face_path == String(stage.call("_zone_tile_path", zone)):
		push_error("SecretChamber: a laje (%s) resolve para o MESMO tile da rocha (%s) — sem pista; declare `face_zone`" % [face_zone(e), zone])
	slab.set_meta("lava_override", face_path)
	# por cima: o pouso (cede) e, por baixo, o toque que a reabre a quem ficou preso
	slab.add_child(_area(names["land"], Rect2(-sr.size.x * 0.5, -sr.size.y * 0.5 - LAND_H, sr.size.x, LAND_H)))
	(slab.get_node(names["land"]) as Area2D).body_entered.connect(func(b: Node) -> void:
		if b is CharacterBase:
			slab.call("touched"))
	var under := Area2D.new()
	under.set_script(_UNDERSIDE)
	under.name = names["underside"]
	under.collision_layer = 0
	under.collision_mask = PLAYER_MASK
	var ucs := CollisionShape2D.new()
	var ush := RectangleShape2D.new()
	ush.size = Vector2(sr.size.x, UNDERSIDE_H)
	ucs.shape = ush
	ucs.position = Vector2(0.0, sr.size.y * 0.5 + UNDERSIDE_H * 0.5)
	under.add_child(ucs)
	under.set("slab", slab)
	slab.add_child(under)
	stage.add_child(slab)
	# cobertura com fresta; some quando o jogador entra no poço
	var cover: Node2D = _COVER.new()
	cover.name = names["cover"]
	cover.set("tex", stage.call("_cached_override_tex", stage.call("_zone_tile_path", zone)))
	cover.z_index = COVER_Z
	cover.set("rects", g["cover_rects"])
	stage.add_child(cover)
	var inn: Rect2 = g["interior"]
	var reveal := _area(names["reveal"], Rect2(Vector2.ZERO, inn.size))
	reveal.position = inn.get_center()
	reveal.get_child(0).position = Vector2.ZERO
	reveal.body_entered.connect(func(b: Node) -> void:
		if b is CharacterBase and is_instance_valid(cover):
			cover.queue_free())
	stage.add_child(reveal)
	return slab

## Area2D do player com um retângulo `r` (relativo ao pai) — o `CollisionShape2D` é o 1º filho.
static func _area(n: String, r: Rect2) -> Area2D:
	var a := Area2D.new()
	a.name = n
	a.collision_layer = 0
	a.collision_mask = PLAYER_MASK
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = r.size
	cs.shape = sh
	cs.position = r.get_center()
	a.add_child(cs)
	return a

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
