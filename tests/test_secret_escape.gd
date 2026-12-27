# tests/test_secret_escape.gd
# Gate de ESCAPABILIDADE de QUALQUER segredo do registro 1 (const `SECRETS`).
#
# Por que este gate existe: o projeto já teve três cópias à mão de uma alcova, e
# uma carregava um soft-lock (porta de saída de 32px para um corpo de 80px: o
# jogador entrava, não saía, e sem hazard lá dentro nem morrer ele podia). O
# segredo é, por desenho, um cômodo FECHADO que o jogador abre de propósito — se
# o interior prende, a fase inteira prende. E as peças de entrada somem sob
# `DebugBoot.bot_enabled`, então o bot não vê o interior pelo lado do jogador:
# este teste é a ÚNICA rede.
#
# O gate mede o que a fase CONSTRUIU, não o que a tabela promete: para cada
# sujeito ele instancia o script da fase, chama `SECRET_CONTEXT` (o terreno ao
# redor) e `_build_secrets`, e então lê os StaticBody2D de verdade. O piso de FORA
# vem da fase (nunca da linha da tabela), e os sólidos construídos são comparados
# com `SecretChamber.geometry()` — a mesma função de que `build()` constrói.
# Nenhum número de fase é redigitado aqui.
#
# Modelo físico (medido, ver CLAUDE.md):
#  · corpo do player = 80px de altura;
#  · pulo simples sobe 117.6px (pés) e alcança 196px na horizontal;
#  · todo topo de colisão ≡ 32 (mod 64); vão livre >= 192px; larguras múltiplas de 64.
# A saída é `geometry()["exit"] = {rect, direction}` com direction lateral|up|down:
# um kind novo acrescenta um ramo em `_exit_column`, não um verificador paralelo.
extends Node

const _STAGE_01 := preload("res://stages/stage_01/stage_01_scene.gd")
const _STAGE_02 := preload("res://stages/stage_02/stage_02_scene.gd")
const _STAGE_05 := preload("res://stages/stage_05/stage_05_scene.gd")
const _STAGE_06 := preload("res://stages/stage_06/stage_06_scene.gd")
const _STAGE_03 := preload("res://stages/stage_03/stage_03_scene.gd")
const _STAGE_04 := preload("res://stages/stage_04/stage_04_scene.gd")
const _STAGE_07 := preload("res://stages/stage_07/stage_07_scene.gd")
const _STAGE_08 := preload("res://stages/stage_08/stage_08_scene.gd")

const JUMP_RISE   := 117.6   # altura de pulo medida (pés)
const BODY_H      := 80.0    # altura do corpo do player
const SAMPLE_STEP := 32.0    # amostragem dos pontos interiores
const TILE        := 64.0
const MIN_SPAN    := 192.0   # vão livre mínimo (da rota OBRIGATÓRIA; ver a exceção do kind `ceiling_crack` abaixo)
const MIN_WIDTH   := 128.0   # interior: a fresta de 64 + ao menos 1 tile coberto
# Poço de piso falso (saída "up"): a subida é a laje (64) + o vão (>= 192) = >= 256,
# mais que um pulo (117.6) — o corpo sai por WALL KICK nas duas faces, então o poço não
# pode ser mais largo que o que o player real transpõe SEMPRE. Medido com o player real
# (policy de kick, 14 pontos de partida por largura, poço aberto e poço com a laje
# fechada): 128 passa em todos; 192 e 256 falham em partidas isoladas. 128 é, portanto,
# a única largura provada. `tests/test_stage_02_secret.gd` dirige o player real a 128 (a
# largura da fase) mas NÃO afirma limite de largura: o limite é só deste gate.
# Com MIN_WIDTH = 128 (piso) e este teto, 128 é a ÚNICA largura legal de piso falso.
const KICK_SHAFT_MAX_W := 128.0
# Fresta no teto (saída "down"): o corpo sobe da lasca de fora até o piso do interior por um pulo
# até a fresta (a cabeça tem de ENTRAR nela por SecretChamber.CRACK_ENTER_MIN) e wall kick nas faces. Medido com
# o player real (`tests/test_stage_01_secret.gd`, pulo único e limpo, poço de 128, laje de 128,
# 6 partidas por altura): lasca a 160 abaixo da base da laje sobe 6/6; a 192 sobe 4/6 (a cabeça só
# entra 9px); a 224 sobe 0/6. O limite do gate é a aritmética do pulo medido, e ele cai entre
# 160 (6/6) e 192 (4/6) — recusa o que o drive real já mostrou que não é confiável.
# EXCEÇÃO FORÇADA, não concedida: a distância lasca→base da laje da fresta não pode ser >= 192. O gate
# exige (`_check_escape_down`) que ela seja <= 165.6px (um pulo de 117.6 + corpo de 80 deixam a cabeça
# 32px dentro da fresta), e na grade de 64 só existem 96 e 160 abaixo disso. 160 é o máximo do kind.
# Quem escrever uma fresta nova e honrar os 192 recebe "fresta fora de alcance": a causa é esta.
const KINDS       := ["brittle", "false_floor", "ceiling_crack", "covered_alcove"]
const REQUIRED_KEYS := ["zone", "kind", "x_in", "x_end", "interior_top",
	"interior_bottom", "piece", "clue"]

# ─── Sujeitos ─────────────────────────────────────────────────────────────────
# Fases novas: declare `SECRETS` e `SECRET_CONTEXT` no script da cena e acrescente
# o script aqui.

const _STAGE_SCRIPTS := [
	["stage_01", _STAGE_01],
	["stage_02", _STAGE_02],
	["stage_03", _STAGE_03],
	["stage_04", _STAGE_04],
	["stage_05", _STAGE_05],
	["stage_06", _STAGE_06],
	["stage_07", _STAGE_07],
	["stage_08", _STAGE_08],
]

func _subjects() -> Array:
	var out: Array = []
	for entry: Array in _STAGE_SCRIPTS:
		for spec: Dictionary in entry[1].SECRETS:
			out.append({"name": "%s %s" % [entry[0], spec["piece"]], "spec": spec,
				"script": entry[1]})
	return out

## A fase como script puro (sem a árvore: `_ready` não roda, mas `_floor_seg`,
## `_build_zoneN` e `SecretChamber.build` são os DE VERDADE).
func build_stage(script: GDScript) -> Node2D:
	var stage: Node2D = script.new()
	for m: String in script.SECRET_CONTEXT:
		stage.call(m)
	stage.call("_build_secrets")
	return stage

## Sólidos retangulares construídos na fase: [{name, rect, node}].
func built_solids(stage: Node) -> Array:
	var out: Array = []
	for c in stage.get_children():
		if not (c is StaticBody2D):
			continue
		for cc in c.get_children():
			if cc is CollisionShape2D and (cc as CollisionShape2D).shape is RectangleShape2D:
				var sz: Vector2 = ((cc as CollisionShape2D).shape as RectangleShape2D).size
				var ctr: Vector2 = (c as Node2D).position + (cc as Node2D).position
				out.append({"name": String(c.name), "rect": Rect2(ctr - sz * 0.5, sz), "node": c})
				break
	return out

# ─── API do gate ──────────────────────────────────────────────────────────────

## Violações da entrada `e` já CONSTRUÍDA em `stage`; vazio = ok. A tabela é
## checada primeiro (independe do kind); só depois o kind é recusado se não há modelo.
func check(stage: Node, e: Dictionary) -> Array[String]:
	var out := check_table(e)
	if not out.is_empty() and out[0].begins_with("decl:"):
		return out
	if not SecretChamber.MODELED_KINDS.has(e["kind"]):
		out.append("kind: '%s' sem modelo de escape no gate — não aprovo o que não medi" % e["kind"])
		return out
	out.append_array(check_built(stage, e))
	return out

## Checagens da TABELA, independentes de kind e de fase construída.
func check_table(e: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in REQUIRED_KEYS:
		if not e.has(key):
			out.append("decl: entrada sem a chave '%s'" % key)
	if not out.is_empty():
		return out
	if not KINDS.has(e["kind"]):
		out.append("kind: '%s' não é um dos %s" % [e["kind"], str(KINDS)])
	if String(e["clue"]).strip_edges() == "":
		out.append("clue: segredo sem pista visual declarada (a pista é vinculante)")
	if String(e["piece"]).strip_edges() == "":
		out.append("decl: segredo sem nome de peça")
	var t: float = e["interior_top"]
	var b: float = e["interior_bottom"]
	if b - t < MIN_SPAN - 0.001:
		out.append("span: vão livre %.0f < %.0f (interior_top %.0f, interior_bottom %.0f)"
			% [b - t, MIN_SPAN, t, b])
	for key: String in ["interior_top", "interior_bottom"]:
		if not _on_grid(e[key]):
			out.append("grid: %s = %.0f não ≡32 (mod 64)" % [key, e[key]])
	if absf(e["x_end"] - e["x_in"]) < MIN_WIDTH - 0.001:
		out.append("width: interior de %.0fpx, menos que %.0f" % [absf(e["x_end"] - e["x_in"]), MIN_WIDTH])
	for key: String in ["x_in", "x_end"]:
		if not is_zero_approx(fposmod(e[key], TILE)):
			out.append("grid: %s = %.0f não é múltiplo de %.0f" % [key, e[key], TILE])
	return out

## Nomes dos sólidos que são PEÇA da câmara (o que não é: o terreno da fase em volta).
func _chamber_names(names: Dictionary) -> Array:
	var out: Array = []
	for key: String in ["roof", "back", "floor", "left", "right", "wall", "floor_l", "floor_r"]:
		if names.has(key):
			out.append(names[key])
	return out

func _on_grid(top: float) -> bool:
	return is_equal_approx(fposmod(top, TILE), 32.0)

## Checagens sobre o CONSTRUÍDO.
func check_built(stage: Node, e: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var g := SecretChamber.geometry(e)
	var names := SecretChamber.node_names(e)
	var all := built_solids(stage)
	out.append_array(_check_matches_geometry(stage, all, g, names))
	out.append_array(check_face_contrast(stage, e))
	# O que o jogador enfrenta DEPOIS de derrubar a peça de entrada.
	var world: Array = all.filter(func(s: Dictionary) -> bool: return s["name"] != names["wall"])
	out.append_array(_check_solid_grid(all, names))
	out.append_array(_check_brittle_parts(stage, e, g, names))
	out.append_array(_check_false_floor_parts(stage, e, g, names))
	out.append_array(_check_covered_parts(stage, e, g, names))
	out.append_array(_check_reveal(stage, e, g, names))
	out.append_array(_check_cover_parts(stage, g, names))
	out.append_array(_check_ceiling_segments(stage, g, world, names))
	out.append_array(_check_floor_continuous(world, g))
	out.append_array(_check_headroom(world, g))
	out.append_array(_check_escape(world, g, names))
	return out

## A face da parede é a PISTA: o tile RESOLVIDO dela (`face_zone`) tem de diferir do
## da rocha em volta (`zone`). Compara caminhos resolvidos pela própria fase, não
## nomes de zona — cada fase mapeia nomes para arquivos à sua maneira.
func check_face_contrast(stage: Node, e: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var face := String(stage.call("_zone_tile_path", SecretChamber.face_zone(e)))
	var rock := String(stage.call("_zone_tile_path", e["zone"]))
	if face == rock:
		out.append("face: a face da parede (face_zone '%s') resolve para o mesmo tile da rocha ('%s' → %s) — sem pista; declare `face_zone` diferente"
			% [SecretChamber.face_zone(e), e["zone"], face.get_file()])
	return out

# O construído tem de ser o que `geometry()` descreve: cada sólido, a peça de
# entrada e a cobertura.
func _check_matches_geometry(stage: Node, all: Array, g: Dictionary, names: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var want: Array = (g["solids"] as Array).duplicate()
	if g.get("wall_solid", true):
		want.append({"name": "wall", "rect": g["wall_rect"]})
	for w: Dictionary in want:
		var node_name: String = names[w["name"]]
		var got: Variant = _find(all, node_name)
		if got == null:
			out.append("built: %s não foi construído" % node_name)
			continue
		var r: Rect2 = got["rect"]
		var wr: Rect2 = w["rect"]
		if not r.position.is_equal_approx(wr.position) or not r.size.is_equal_approx(wr.size):
			out.append("built: %s em %s, geometry() diz %s" % [node_name, r, wr])
	if stage.get_node_or_null(names["cover"]) == null:
		out.append("built: segredo sem cobertura (o interior ficaria à vista inteiro)")
	return out

func _find(all: Array, node_name: String) -> Variant:
	for s: Dictionary in all:
		if s["name"] == node_name:
			return s
	return null

# Todo topo de sólido construído da CÂMARA ≡ 32 (mod 64): o desenho por tiles
# espera isso. (O terreno de fora tem as suas próprias regras.)
func _check_solid_grid(all: Array, names: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in all:
		if not (s["name"] in _chamber_names(names)):
			continue
		var top: float = (s["rect"] as Rect2).position.y
		if not _on_grid(top):
			out.append("grid: sólido %s tem topo %.0f, não ≡32 (mod 64)" % [s["name"], top])
	return out

# O piso tem de ser CONTÍNUO sob todo o interior.
func _check_floor_continuous(world: Array, g: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var inn: Rect2 = g["interior"]
	var gap: Array = g.get("floor_gap", [])
	var x := inn.position.x
	while x < inn.end.x - 0.001:
		var x1 := minf(x + SAMPLE_STEP, inn.end.x)
		if gap.size() == 2 and x >= float(gap[0]) - 0.001 and x1 <= float(gap[1]) + 0.001:
			x += SAMPLE_STEP   # a fresta: aqui o piso NÃO existe, de propósito (a saída)
			continue
		if not _has_floor(world, x, x1, inn.end.y):
			out.append("floor: sem piso em topo %.0f na coluna x[%.0f-%.0f]" % [inn.end.y, x, x1])
		x += SAMPLE_STEP
	return out

func _has_floor(world: Array, x0: float, x1: float, floor_top: float) -> bool:
	for s: Dictionary in world:
		var r: Rect2 = s["rect"]
		if is_equal_approx(r.position.y, floor_top) \
				and r.position.x <= x0 + 0.001 and r.end.x >= x1 - 0.001:
			return true
	return false

# De pé em QUALQUER ponto do piso do interior, e a cada altura de pés amostrada, o
# corpo de 80px cabe (o corpo no ar também não pode estar dentro de sólido).
func _check_headroom(world: Array, g: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var inn: Rect2 = g["interior"]
	var x := inn.position.x
	while x < inn.end.x - 0.001:
		var x1 := minf(x + SAMPLE_STEP, inn.end.x)
		var feet := inn.end.y
		while feet - BODY_H >= inn.position.y - 0.001:
			var hit := _box_blocked(world, x, x1, feet - BODY_H, feet)
			if hit != "":
				out.append("headroom: corpo de %.0fpx não cabe com os pés em y%.0f, x[%.0f-%.0f] (bate em %s)"
					% [BODY_H, feet, x, x1, hit])
				break
			feet -= SAMPLE_STEP
		x += SAMPLE_STEP
	return out

## O piso de FORA, lido da FASE: o sólido construído (que não é peça da câmara)
## sob a coluna de saída, o de topo mais alto abaixo do topo da saída. -INF = nenhum.
func outside_floor_top(world: Array, g: Dictionary, names: Dictionary) -> float:
	var ex: Rect2 = (g["exit"] as Dictionary)["rect"]
	# saída "down": o piso de fora fica ABAIXO da base da laje (do vão da fresta para baixo). Um
	# sólido DENTRO do vão não é piso de fora, é obstrução — a coluna de saída é que o acusa.
	var from_y := ex.end.y if (g["exit"] as Dictionary)["direction"] == SecretChamber.EXIT_DOWN else ex.position.y
	var best := INF
	for s: Dictionary in world:
		if s["name"] in _chamber_names(names):
			continue
		var r: Rect2 = s["rect"]
		if r.position.x < ex.end.x - 0.001 and r.end.x > ex.position.x + 0.001 \
				and r.position.y >= from_y - 0.001:
			best = minf(best, r.position.y)
	return best if best != INF else -INF

# A FUGA: de CADA ponto do piso o corpo anda até a coluna de saída sem sólido no
# caminho, a coluna está livre, e o piso de fora está a no máximo um pulo medido
# do piso do interior (mais baixo não conta: cai-se).
func _check_escape(world: Array, g: Dictionary, names: Dictionary) -> Array[String]:
	if (g["exit"] as Dictionary)["direction"] == SecretChamber.EXIT_UP:
		return _check_escape_up(world, g, names)
	if (g["exit"] as Dictionary)["direction"] == SecretChamber.EXIT_DOWN:
		return _check_escape_down(world, g, names)
	var out: Array[String] = []
	var inn: Rect2 = g["interior"]
	var floor_top := inn.end.y
	var out_top := outside_floor_top(world, g, names)
	if out_top == -INF:
		out.append("escape: não há piso de fora sob a coluna de saída (a fase não construiu a saída)")
		return out
	var lift := floor_top - out_top
	# (só o lado ACIMA é limitado: um piso de fora MAIS BAIXO que o do interior não prende — sai-se caindo.
	# É a diferença deliberada do ramo "down", onde o piso de fora fica sempre abaixo e quem limita é o pulo.)
	if lift > JUMP_RISE + 0.001:
		out.append("escape: o piso de fora fica %.0fpx acima do interior, o pulo sobe %.1fpx" % [lift, JUMP_RISE])
		return out
	var ex: Dictionary = g["exit"]
	var col := _exit_column(ex, floor_top, out_top)
	var hit := _box_blocked(world, col.position.x, col.end.x, col.position.y, col.end.y)
	if hit != "":
		out.append("escape: coluna de saída %s bloqueada por %s" % [col, hit])
		return out
	# caminhada de cada ponto do interior até a saída, na altura do corpo
	var x := inn.position.x
	while x < inn.end.x - 0.001:
		var x1 := minf(x + SAMPLE_STEP, inn.end.x)
		var h := _box_blocked(world, x, x1, floor_top - BODY_H, floor_top)
		if h != "":
			out.append("escape: caminho até a saída bloqueado em x[%.0f-%.0f] por %s" % [x, x1, h])
			break
		x += SAMPLE_STEP
	return out

# SAÍDA "up" (piso falso): o corpo sobe pelo vão da laje até o topo da rota. O piso de
# FORA é o piso da rota que a FASE construiu rente ao topo da laje, dos dois lados do
# poço (sem ele não há para onde subir). Subida > 1 pulo: só se sai por WALL KICK, e o
# que o gate mede é o que o kick exige — poço estreito, as duas faces SÓLIDAS e
# AGARRÁVEIS (fora do grupo `no_wall_grab`) do piso do poço ao topo da rota, e a laje
# reabrível por baixo (senão quem fica preso com ela recomposta não sai). Que o corpo
# de fato suba é provado com o player real em `tests/test_stage_02_secret.gd`.
func _check_escape_up(world: Array, g: Dictionary, names: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var inn: Rect2 = g["interior"]
	var ex: Dictionary = g["exit"]
	var out_top: float = g["out_top"]
	var floor_top := inn.end.y
	var slab_r: Rect2 = ex["rect"]
	if not is_equal_approx(slab_r.position.y, out_top):
		out.append("escape: a laje (topo %.0f) não está rente ao topo da rota (%.0f)" % [slab_r.position.y, out_top])
	# a rota que a fase construiu, dos dois lados, rente ao topo da laje
	var flank: Array = g["flank_x"]
	var left_ok := false
	var right_ok := false
	for s: Dictionary in world:
		if s["name"] in _chamber_names(names):
			continue
		var r: Rect2 = s["rect"]
		if not is_equal_approx(r.position.y, out_top):
			continue
		if r.position.x < float(flank[0]) - 0.001 and r.end.x >= float(flank[0]) - 0.001:
			left_ok = true
		if r.end.x > float(flank[1]) + 0.001 and r.position.x <= float(flank[1]) + 0.001:
			right_ok = true
	if not left_ok:
		out.append("escape: a fase não construiu o piso da rota (topo %.0f) à esquerda do poço, até x%.0f" % [out_top, flank[0]])
	if not right_ok:
		out.append("escape: a fase não construiu o piso da rota (topo %.0f) à direita do poço, a partir de x%.0f" % [out_top, flank[1]])
	var col := _exit_column(ex, floor_top, out_top)
	var hit := _box_blocked(world, col.position.x, col.end.x, col.position.y, col.end.y)
	if hit != "":
		out.append("escape: coluna de saída %s bloqueada por %s" % [col, hit])
	# caminhada do piso do poço: sem sólido na altura do corpo, de ponta a ponta
	var h := _box_blocked(world, inn.position.x, inn.end.x, floor_top - BODY_H, floor_top)
	if h != "":
		out.append("escape: o piso do poço está bloqueado na altura do corpo por %s" % h)
	# (a subida é sempre > JUMP_RISE: laje 64 + vão >= 192; não há ramo de "um pulo")
	if inn.size.x > KICK_SHAFT_MAX_W + 0.001:
		out.append("escape: poço de %.0fpx de largura, o wall kick só o transpõe até %.0f" % [inn.size.x, KICK_SHAFT_MAX_W])
	for face_x: float in [inn.position.x, inn.end.x]:
		var y := out_top
		while y < floor_top - 0.001:
			var probe_x := face_x - 2.0 if is_equal_approx(face_x, inn.position.x) else face_x + 2.0
			var wall: Variant = _solid_at(world, Vector2(probe_x, y + 16.0))
			if wall == null:
				out.append("escape: a face x%.0f do poço tem fresta em y%.0f (sem parede para o kick)" % [face_x, y])
				break
			if (wall["node"] as Node).is_in_group("no_wall_grab"):
				out.append("escape: a face x%.0f do poço é no_wall_grab em y%.0f (o kick não engata)" % [face_x, y])
				break
			y += SAMPLE_STEP
	return out

# SAÍDA "down" (fresta no teto): o jogador ENTRA por baixo. `lift = piso do interior − piso de
# fora` é sempre NEGATIVO aqui, então a checagem de altura das saídas laterais não vê nada:
# uma fresta podia largar o jogador num abismo ou numa subida impossível com o gate verde. Este
# ramo mede o que a subida exige, sobre o CONSTRUÍDO: (1) há piso de fora sob a fresta e ele a
# COBRE de ponta a ponta (quem desce por ela tem onde pousar: sob a Z1 é lava); (2) de pé nele o
# corpo cabe sob a laje; (3) um pulo leva a cabeça PARA DENTRO da fresta por SecretChamber.CRACK_ENTER_MIN — a
# fresta fora de alcance é o soft-lock que o drive real mede; (4) a fresta não passa de
# KICK_SHAFT_MAX_W; (5) as duas faces são sólidas e agarráveis da base da laje ao piso do
# interior; (6) a coluna do corpo da lasca ao interior está livre.
func _check_escape_down(world: Array, g: Dictionary, names: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var inn: Rect2 = g["interior"]
	var ex: Dictionary = g["exit"]
	var crack: Rect2 = ex["rect"]
	var floor_top := inn.end.y
	var under := crack.end.y
	var out_top := outside_floor_top(world, g, names)
	if out_top == -INF:
		out.append("escape: não há piso de fora sob a fresta (a fase não construiu a lasca): quem desce por ela cai no abismo")
		return out
	var covers := false
	for s: Dictionary in world:
		if s["name"] in _chamber_names(names):
			continue
		var r: Rect2 = s["rect"]
		if is_equal_approx(r.position.y, out_top) and r.position.x <= crack.position.x + 0.001 \
				and r.end.x >= crack.end.x - 0.001:
			covers = true
	if not covers:
		out.append("escape: o piso de fora (topo %.0f) não cobre a fresta x[%.0f-%.0f]: quem desce por ela pode errar o pouso" % [out_top, crack.position.x, crack.end.x])
	var clear := out_top - under
	if clear < BODY_H - 0.001:
		out.append("escape: de pé no piso de fora (topo %.0f) o corpo de %.0fpx não cabe sob a laje (base %.0f, vão %.0f)" % [out_top, BODY_H, under, clear])
	# O QUE A GRADE FORÇA AQUI (não é concessão, é aritmética): a condição abaixo é
	#   out_top - 117.6 - 80 <= under - 32   <=>   out_top - under <= 165.6
	# (a lasca, `out_top`, no máximo 165.6px abaixo da base da laje, `under`). Os dois topos estão na grade
	# de 64 (≡32 e ≡0 mod 64 entre lasca e base), então a diferença só pode ser 96 ou 160 — 192 é a
	# próxima, e passa de 165.6. 160 é, portanto, o MÁXIMO que este kind admite, e o vão >= 192 da rota
	# obrigatória é INALCANÇÁVEL por construção (a fresta é rota OPCIONAL: ver MIN_SPAN). As fases 01 e 06
	# estão em 160 porque têm de estar; medido com o player real: 6/6 a 160, 4/6 a 192, 0/6 a 224.
	var head := out_top - JUMP_RISE - BODY_H
	if head > under - SecretChamber.CRACK_ENTER_MIN + 0.001:
		out.append("escape: de pé no piso de fora (topo %.0f) um pulo leva a cabeça a y%.0f, a fresta começa em y%.0f: entra %.0fpx, o wall kick pede >= %.0f — fresta fora de alcance"
			% [out_top, head, under, under - head, SecretChamber.CRACK_ENTER_MIN])
	# a largura da fresta é lida dos DOIS pisos CONSTRUÍDOS que a ladeiam (`crack` sai de geometry(), que a
	# constrói de uma constante: medi-la ali nunca falharia)
	var fl: Variant = _find(world, names["floor_l"])
	var fr: Variant = _find(world, names["floor_r"])
	if fl != null and fr != null:
		var built_w: float = (fr["rect"] as Rect2).position.x - (fl["rect"] as Rect2).end.x
		if built_w > KICK_SHAFT_MAX_W + 0.001:
			out.append("escape: fresta construída de %.0fpx de largura, o wall kick só a transpõe até %.0f" % [built_w, KICK_SHAFT_MAX_W])
	var col := _exit_column(ex, floor_top, out_top)
	var hit := _box_blocked(world, col.position.x, col.end.x, col.position.y, col.end.y)
	if hit != "":
		out.append("escape: coluna da fresta %s bloqueada por %s" % [col, hit])
	for face_x: float in [crack.position.x, crack.end.x]:
		var y := floor_top
		while y < under - 0.001:
			var probe_x := face_x - 2.0 if is_equal_approx(face_x, crack.position.x) else face_x + 2.0
			var wall: Variant = _solid_at(world, Vector2(probe_x, y + 16.0))
			if wall == null:
				out.append("escape: a face x%.0f da fresta tem fresta em y%.0f (sem parede para o kick)" % [face_x, y])
				break
			if (wall["node"] as Node).is_in_group("no_wall_grab"):
				out.append("escape: a face x%.0f da fresta é no_wall_grab em y%.0f (o kick não engata)" % [face_x, y])
				break
			y += SAMPLE_STEP
	return out

## O teto de colisão de uma fase é de `SegmentShape2D` (invisível a `built_solids`, que só lê
## retângulos). Um segmento dentro do interior é piso fantasma (o corpo fica em pé dentro de rocha
## desenhada), e um segmento sobre a SAÍDA a sela. Vale para TODO kind: a fresta e a câmara (kind
## `ceiling_crack`, que tem `footprint`), ou o interior e a coluna do corpo ao sair (os outros três —
## `outside_floor_top` lê o piso de fora do construído, como o resto do gate). Varre os segmentos do
## CONSTRUÍDO (eixo-alinhados, como os da fase). A fase tem de montar o teto em `SECRET_CONTEXT`:
## sem ele não há segmento para ver, e o gate passaria à toa.
func _check_ceiling_segments(stage: Node, g: Dictionary, world: Array, names: Dictionary) -> Array[String]:
	var out: Array[String] = []
	# [rótulo, retângulo, toque na borda conta?]
	var regions: Array = []
	if g.has("footprint"):
		regions.append(["a fresta", g["crack"], true])
		regions.append(["a câmara", g["footprint"], true])
	else:
		regions.append(["a câmara", g["interior"], false])
		var out_top: float = g["out_top"] if g.has("out_top") else outside_floor_top(world, g, names)
		if out_top != -INF:
			regions.append(["a saída", _exit_column(g["exit"], (g["interior"] as Rect2).end.y, out_top), false])
	for c in stage.get_children():
		if not (c is StaticBody2D):
			continue
		for cc in c.get_children():
			if not (cc is CollisionShape2D and (cc as CollisionShape2D).shape is SegmentShape2D):
				continue
			var sh := (cc as CollisionShape2D).shape as SegmentShape2D
			var org: Vector2 = (c as Node2D).position + (cc as Node2D).position
			var a := org + sh.a
			var b := org + sh.b
			var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y))
			var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
			for reg: Array in regions:
				var r: Rect2 = reg[1]
				var edge := 0.001 if reg[2] else -0.001   # borda inclusa (fresta/footprint) ou estrita
				if lo.x < r.end.x - 0.001 and hi.x > r.position.x + 0.001 \
						and lo.y <= r.end.y + edge and hi.y >= r.position.y - edge:
					out.append("escape: segmento de teto %s [%s → %s] atravessa %s" % [c.name, a, b, reg[0]])
					break
	return out

## A peça de entrada do `brittle` tem de ser QUEBRÁVEL, lida do NÓ construído: uma `BrittleWall`
## (não um `StaticBody2D` qualquer: uma parede que nada quebra sela o Coração para sempre, com o
## resto do gate verde), com `hits_required >= 1`, um `HitDetector` na máscara do ataque do player
## que cubra a parede, e a cobertura ligada a `wall_destroyed` (senão a rocha desenhada fica
## depois de a parede cair).
func _check_brittle_parts(stage: Node, e: Dictionary, g: Dictionary, names: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if e["kind"] != "brittle":
		return out
	var wall := stage.get_node_or_null(names["wall"])
	if wall == null:
		return out   # `_check_matches_geometry` já gritou
	if not (wall is BrittleWall):
		out.append("parts: a peça de entrada %s não é uma BrittleWall (%s): nada a quebra, o Coração fica selado para sempre" % [names["wall"], wall.get_class()])
		return out
	var bw := wall as BrittleWall
	if bw.hits_required < 1:
		out.append("parts: %s com hits_required %d — nunca quebra" % [names["wall"], bw.hits_required])
	var det := bw.get_node_or_null("HitDetector") as Area2D
	if det == null:
		out.append("parts: %s sem HitDetector — nenhum ataque a atinge" % names["wall"])
	else:
		if det.collision_mask != SecretChamber.DETECTOR_LAYER:
			out.append("parts: HitDetector na máscara %d, o ataque do player está na %d" % [det.collision_mask, SecretChamber.DETECTOR_LAYER])
		var cs := det.get_child(0) as CollisionShape2D if det.get_child_count() > 0 else null
		if cs == null or not (cs.shape is RectangleShape2D):
			out.append("parts: HitDetector sem retângulo de colisão")
		else:
			var sz := (cs.shape as RectangleShape2D).size
			var box := Rect2(bw.position + cs.position - sz * 0.5, sz)
			if not box.encloses(g["wall_rect"]):
				out.append("parts: o HitDetector %s não cobre a parede %s — golpe na parte descoberta não a quebra" % [box, g["wall_rect"]])
	if bw.wall_destroyed.get_connections().is_empty():
		out.append("parts: nada escuta wall_destroyed em %s — a cobertura ficaria depois de a parede cair" % names["wall"])
	return out

## O sensor que revela o interior ao entrar (kinds com poço/fresta/boca; o `brittle` revela por
## `wall_destroyed`): na máscara do player e COBRINDO o interior inteiro — um sensor menor deixa
## quem entra pelo canto dentro da rocha desenhada.
func _check_reveal(stage: Node, e: Dictionary, g: Dictionary, names: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if e["kind"] == "brittle":
		return out
	var inn: Rect2 = g["interior"]
	var reveal := stage.get_node_or_null(names["reveal"]) as Area2D
	if reveal == null:
		out.append("parts: sem %s — o interior ficaria coberto com o jogador dentro" % names["reveal"])
		return out
	if reveal.collision_mask != SecretChamber.PLAYER_MASK:
		out.append("parts: %s na máscara %d, o player está na %d" % [names["reveal"], reveal.collision_mask, SecretChamber.PLAYER_MASK])
	var cs := reveal.get_child(0) as CollisionShape2D if reveal.get_child_count() > 0 else null
	if cs == null or not (cs.shape is RectangleShape2D):
		out.append("parts: %s sem retângulo de colisão" % names["reveal"])
	else:
		var sz := (cs.shape as RectangleShape2D).size
		var box := Rect2(reveal.position + cs.position - sz * 0.5, sz)
		if not box.encloses(inn):
			out.append("parts: o sensor %s não cobre o interior %s — quem entra pelo canto fica dentro da rocha desenhada" % [box, inn])
	return out

## A cobertura (todo kind) é só DESENHO sobre espaço aberto — e é isso que a torna honesta: uma
## cobertura com colisão seria arte que mente sobre colisão (e prenderia quem entra). Verifica, lendo o
## NÓ construído: nenhum corpo/área/forma de colisão nela nem acima dela; `z_index` por cima do cenário
## (2D não tem oclusão: sem isso a rocha não cobre os coletáveis, nós irmãos); e que ela cobre o interior
## INTEIRO exceto a fresta de olhar (amostrado a cada `SAMPLE_STEP`, sobre os `rects` construídos).
func _check_cover_parts(stage: Node, g: Dictionary, names: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var cover := stage.get_node_or_null(names["cover"]) as Node2D
	if cover == null:
		return out   # `_check_matches_geometry` já gritou
	if cover is CollisionObject2D:
		out.append("parts: a cobertura %s é um corpo de colisão (%s) — arte que mente sobre colisão" % [names["cover"], cover.get_class()])
	for n: Node in cover.find_children("*", "", true, false):
		if n is CollisionObject2D or n is CollisionShape2D or n is CollisionPolygon2D:
			out.append("parts: a cobertura %s carrega colisão (%s %s)" % [names["cover"], n.get_class(), n.name])
			break   # uma só violação por cobertura (o corpo e a forma dele são a mesma falta)
	if cover.z_index < SecretChamber.COVER_Z:
		out.append("parts: a cobertura com z_index %d, abaixo do cenário da câmara (%d) — coletáveis e inimigos a atravessam à vista" % [cover.z_index, SecretChamber.COVER_Z])
	var rects_v: Variant = cover.get("rects")
	if not (rects_v is Array):
		out.append("parts: a cobertura %s não tem `rects`" % names["cover"])
		return out
	var rects: Array = rects_v
	var inn: Rect2 = g["interior"]
	var gap: Rect2 = g["gap_rect"]
	var y := inn.position.y
	while y < inn.end.y - 0.001:
		var x := inn.position.x
		while x < inn.end.x - 0.001:
			var p := Vector2(x + SAMPLE_STEP * 0.5, y + SAMPLE_STEP * 0.5)
			var covered := false
			for r: Rect2 in rects:
				if r.has_point(p):
					covered = true
					break
			if not covered and not gap.has_point(p):
				out.append("parts: a cobertura não cobre o ponto %s do interior %s — o interior fica à vista fora da fresta %s" % [p, inn, gap])
				return out
			x += SAMPLE_STEP
		y += SAMPLE_STEP
	for r: Rect2 in rects:
		if r.intersects(gap):
			out.append("parts: a cobertura %s tampa a fresta de olhar %s — sem pista" % [r, gap])
		if g.has("mouth") and r.intersects(g["mouth"]):
			out.append("parts: a cobertura %s tampa a boca %s — a rocha desenhada onde o jogador entra, sem entalhe à vista" % [r, g["mouth"]])
	return out

## A alcova coberta não tem peça própria além do que `_check_reveal` e `_check_cover_parts` medem para
## todo kind (sensor, cobertura, fresta, boca); fica o gancho para o que só ela tem.
func _check_covered_parts(_stage: Node, e: Dictionary, g: Dictionary, _names: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if e["kind"] != "covered_alcove":
		return out
	if g.get("wall_solid", true) or not g.has("mouth"):
		out.append("parts: a alcova coberta tem de ter uma boca VÃO (wall_solid false, `mouth`)")
	return out

func _solid_at(world: Array, p: Vector2) -> Variant:
	for s: Dictionary in world:
		if (s["rect"] as Rect2).has_point(p):
			return s
	return null

## O que o piso falso tem de ter ALÉM da geometria: a laje é uma `CrumblingLedge` que
## cede por cima e se reabre por baixo, e o interior se revela ao entrar.
func _check_false_floor_parts(stage: Node, e: Dictionary, g: Dictionary, names: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if e["kind"] != "false_floor":
		return out
	var slab := stage.get_node_or_null(names["wall"]) as StaticBody2D
	if slab == null:
		return out   # `_check_matches_geometry` já gritou
	if not slab.has_method("touched"):
		out.append("parts: a laje %s não é uma CrumblingLedge (sem touched())" % names["wall"])
	for key: String in ["land", "underside"]:
		var area := slab.get_node_or_null(names[key]) as Area2D
		if area == null:
			out.append("parts: a laje não tem %s — o piso falso não %s" % [names[key], "cede" if key == "land" else "reabre por baixo"])
			continue
		if area.collision_mask != SecretChamber.PLAYER_MASK:
			out.append("parts: %s na máscara %d, o player está na %d" % [names[key], area.collision_mask, SecretChamber.PLAYER_MASK])
		var cs := area.get_child(0) as CollisionShape2D
		var wsz: float = ((cs.shape as RectangleShape2D).size.x) if cs != null and cs.shape is RectangleShape2D else 0.0
		if wsz < (g["wall_rect"] as Rect2).size.x - 0.001:
			out.append("parts: %s cobre %.0fpx, a laje tem %.0f" % [names[key], wsz, (g["wall_rect"] as Rect2).size.x])
		if key == "underside" and cs != null and cs.shape is RectangleShape2D:
			# ALCANCE: a faixa tem de ser tocável por quem está no piso do poço. Um pulo
			# leva a cabeça a (piso − JUMP_RISE − BODY_H); a base da faixa (lida do NÓ
			# construído) tem de estar abaixo disso. Sem este limite um poço fundo passaria
			# no gate com a reabertura fora de alcance: soft-lock.
			var band_bottom: float = slab.position.y + area.position.y + cs.position.y + ((cs.shape as RectangleShape2D).size.y * 0.5)
			var head: float = (g["interior"] as Rect2).end.y - JUMP_RISE - BODY_H
			if head > band_bottom + 0.001:
				out.append("parts: a faixa de baixo da laje termina em y%.0f e a cabeça de quem pula do piso do poço (y%.0f) só chega a y%.0f — fora de alcance, quem fica preso com a laje fechada não a reabre"
					% [band_bottom, (g["interior"] as Rect2).end.y, head])
	return out

# A caixa que o corpo ocupa ao sair, por direção. Kind novo = ramo novo aqui.
func _exit_column(ex: Dictionary, floor_top: float, out_top: float) -> Rect2:
	var r: Rect2 = ex["rect"]
	match ex["direction"]:
		"lateral":
			# sai-se ao nível do MAIS ALTO dos dois pisos (se o de fora é mais alto, pula-se
			# até ele; se é mais baixo, cai-se): o corpo precisa de 80px livres acima dele
			var level := minf(floor_top, out_top)
			return Rect2(r.position.x, level - BODY_H, r.size.x, BODY_H)
		"up":
			return Rect2(r.position.x, out_top - BODY_H, r.size.x, floor_top - out_top + BODY_H)
		"down":
			return Rect2(r.position.x, floor_top - BODY_H, r.size.x, out_top - floor_top + BODY_H)
	push_error("direção de saída desconhecida: %s" % ex["direction"])
	return Rect2()

## Nome do primeiro sólido que invade a caixa aberta x[x0,x1] × y[y0,y1]; "" = livre.
func _box_blocked(world: Array, x0: float, x1: float, y0: float, y1: float) -> String:
	for s: Dictionary in world:
		var r: Rect2 = s["rect"]
		if r.position.x < x1 - 0.001 and r.end.x > x0 + 0.001 \
				and r.position.y < y1 - 0.001 and r.end.y > y0 + 0.001:
			return s["name"]
	return ""

# ─── Testes ───────────────────────────────────────────────────────────────────

var _fails := 0

func _ready() -> void:
	_test_subjects_clean()
	_test_good_entry_is_clean()
	_test_todo_ponto_interior_escapa()
	_test_vao_livre_minimo()
	_test_topos_na_grade()
	_test_toda_entrada_declara_pista()
	_test_kind_sem_modelo_e_recusado_depois_da_tabela()
	_test_built_low_roof_is_caught()
	_test_built_floor_hole_is_caught()
	_test_built_high_outside_floor_is_caught()
	_test_built_blocked_exit_column_is_caught()
	_test_built_missing_outside_floor_is_caught()
	_test_exit_directions()
	_test_up_exit_baseline_is_clean()
	_test_up_exit_missing_route_floor_is_caught()
	_test_up_exit_blocked_shaft_is_caught()
	_test_up_exit_smooth_face_is_caught()
	_test_up_exit_face_gap_is_caught()
	_test_up_exit_wide_shaft_is_caught()
	_test_up_exit_missing_underside_is_caught()
	_test_up_exit_underside_out_of_reach_is_caught()
	_test_face_sem_contraste_e_recusada()
	_test_down_exit_baseline_is_clean()
	_test_down_exit_lift_is_inert_so_the_branch_has_its_own_check()
	_test_down_exit_ledge_out_of_reach_is_caught()
	_test_down_exit_missing_ledge_is_caught()
	_test_down_exit_ledge_not_covering_the_crack_is_caught()
	_test_down_exit_segment_over_crack_is_caught()
	_test_down_exit_segment_inside_chamber_is_caught()
	_test_down_exit_blocked_column_is_caught()
	_test_down_exit_smooth_face_is_caught()
	_test_down_exit_missing_reveal_is_caught()
	_test_covered_baseline_is_clean()
	_test_covered_exit_is_lateral_with_an_open_mouth()
	_test_covered_high_sill_is_caught()
	_test_covered_missing_sill_is_caught()
	_test_covered_closed_mouth_is_caught()
	_test_covered_floor_hole_is_caught()
	_test_covered_low_roof_is_caught()
	_test_covered_missing_reveal_is_caught()
	_test_covered_small_reveal_is_caught()
	_test_covered_gap_covered_is_caught()
	_test_covered_mouth_covered_is_caught()
	_test_stage_08_sill()
	_test_brittle_entrance_must_be_a_breakable_brittle_wall()
	_test_every_kind_cover_has_no_collision_and_covers_the_interior()
	_test_every_kind_reveal_sensor_is_deep_checked()
	_test_every_kind_ceiling_segments_are_scanned()
	_test_crack_width_is_measured_on_the_built_floors()
	if _fails > 0:
		get_tree().quit(1)
		return
	print("ALL TESTS PASSED")
	get_tree().quit(0)

func _fail(msg: String) -> void:
	_fails += 1
	print("FAIL: %s" % msg)

# A lista de sujeitos não pode estar vazia e CADA entrada, CONSTRUÍDA, passa inteira.
func _test_subjects_clean() -> void:
	var subjects := _subjects()
	if subjects.is_empty():
		_fail("lista de sujeitos vazia — o gate passaria à toa")
		return
	for subj: Dictionary in subjects:
		var stage := build_stage(subj["script"])
		var v := check(stage, subj["spec"])
		stage.free()
		if v.is_empty():
			print("PASS: %s — passa em todas as checagens do gate (sobre o construído)" % subj["name"])
		for msg: String in v:
			_fail("%s: %s" % [subj["name"], msg])

# Escapabilidade de todo ponto interior, medida no construído.
func _test_todo_ponto_interior_escapa() -> void:
	for subj: Dictionary in _subjects():
		var spec: Dictionary = subj["spec"]
		var stage := build_stage(subj["script"])
		var v := check_built(stage, spec)
		stage.free()
		if v.is_empty():
			var inn: Rect2 = SecretChamber.geometry(spec)["interior"]
			print("PASS: %s — escapável de todo ponto interior (%d colunas de %.0fpx, corpo %.0fpx, pulo %.1fpx)"
				% [subj["name"], int(ceil(inn.size.x / SAMPLE_STEP)), SAMPLE_STEP, BODY_H, JUMP_RISE])
		for msg: String in v:
			_fail("%s: %s" % [subj["name"], msg])

# ─── Tabela (entrada sintética, sã e provada) ─────────────────────────────────

# Entrada SINTÉTICA só para os negativos de TABELA: eles provam que o gate morde e
# não podem depender de nenhuma fase.
func _good_entry() -> Dictionary:
	return {"zone": "z1", "kind": "brittle", "x_in": 0.0, "x_end": -384.0,
		"interior_top": 608.0, "interior_bottom": 800.0, "piece": "Sintetico",
		"clue": "sintetica"}

func _test_good_entry_is_clean() -> void:
	var v := check_table(_good_entry())
	if v.is_empty():
		print("PASS: entrada sintética dos negativos de tabela passa limpa")
	else:
		_fail("a entrada sintética não está limpa: %s" % str(v))

func _test_vao_livre_minimo() -> void:
	for subj: Dictionary in _subjects():
		var spec: Dictionary = subj["spec"]
		var span: float = spec["interior_bottom"] - spec["interior_top"]
		if span < MIN_SPAN - 0.001:
			_fail("%s: vão livre %.0f < %.0f" % [subj["name"], span, MIN_SPAN])
		else:
			print("PASS: %s — vão livre %.0f >= %.0f" % [subj["name"], span, MIN_SPAN])
	var e := _good_entry()
	e["interior_top"] = e["interior_bottom"] - 128.0
	var v := check_table(e)
	if v.size() == 1 and _count(v, "span:") == 1:
		print("PASS: vão de 128px ⇒ exatamente 1 violação de span")
	else:
		_fail("vão de 128px: esperava exatamente 1 violação 'span:', veio %s" % str(v))

func _test_topos_na_grade() -> void:
	for subj: Dictionary in _subjects():
		var spec: Dictionary = subj["spec"]
		for key: String in ["interior_top", "interior_bottom"]:
			if not is_zero_approx(fposmod(spec[key] - 32.0, TILE)):
				_fail("%s: %s = %.0f fora da grade (≡32 mod 64)" % [subj["name"], key, spec[key]])
		print("PASS: %s — topos na grade" % subj["name"])
	# -16: o vão CRESCE para 208, então só a grade pode acusar.
	var e := _good_entry()
	e["interior_top"] = e["interior_top"] - 16.0
	var v := check_table(e)
	if v.size() == 1 and _count(v, "grid:") == 1:
		print("PASS: interior_top -16 ⇒ exatamente 1 violação de grade (%s)" % v[0])
	else:
		_fail("interior_top fora da grade: esperava exatamente 1 violação 'grid:', veio %s" % str(v))

func _test_toda_entrada_declara_pista() -> void:
	for subj: Dictionary in _subjects():
		var spec: Dictionary = subj["spec"]
		if String(spec.get("clue", "")).strip_edges() == "":
			_fail("%s: sem pista visual (clue vazia)" % subj["name"])
		else:
			print("PASS: %s — pista declarada: %s" % [subj["name"], spec["clue"]])
	var e := _good_entry()
	e["clue"] = "   "
	var v := check_table(e)
	if v.size() == 1 and _count(v, "clue:") == 1:
		print("PASS: clue em branco ⇒ exatamente 1 violação de pista")
	else:
		_fail("clue em branco: esperava exatamente 1 violação 'clue:', veio %s" % str(v))

# A tabela é checada ANTES do kind: um kind sem modelo não pode esconder span/grade/pista. Com os
# quatro kinds modelados, "sem modelo" só alcança um kind que não existe na lista; e todo kind da
# lista TEM de ter modelo (um kind novo declarado sem geometria seria aprovado por omissão).
func _test_kind_sem_modelo_e_recusado_depois_da_tabela() -> void:
	for k: String in KINDS:
		if not SecretChamber.MODELED_KINDS.has(k):
			_fail("kind '%s' está em KINDS mas não tem modelo em SecretChamber.MODELED_KINDS" % k)
	var e := _good_entry()
	e["kind"] = "inexistente"
	e["clue"] = ""
	e["interior_top"] = e["interior_bottom"] - 128.0
	var v := check(null, e)
	if _count(v, "clue:") == 1 and _count(v, "span:") == 1 and _count(v, "kind:") >= 1:
		print("PASS: kind sem modelo ⇒ tabela checada E kind recusado (%d violações)" % v.size())
	else:
		_fail("kind sem modelo: esperava clue+span+kind, veio %s" % str(v))
	e = _good_entry()
	e["kind"] = "inexistente"
	v = check_table(e)
	if _count(v, "kind:") == 1:
		print("PASS: kind inexistente ⇒ recusado")
	else:
		_fail("kind inexistente: esperava 1 violação 'kind:', veio %s" % str(v))

# ─── Negativos sobre o CONSTRUÍDO: move-se um nó da fase, não um número ───────

## O sujeito de uma fase pelo nome ("stage_03"): os negativos de parede frágil rodam na
## fase 03 e os de piso falso na 02 — nunca por posição na lista.
func _subject(who: String) -> Dictionary:
	for subj: Dictionary in _subjects():
		if String(subj["name"]).begins_with(who + " "):
			return subj
	_fail("sujeito '%s' não existe na lista do gate" % who)
	return {}

# Constrói a fase 03 de verdade, confere que está limpa (senão o negativo "falharia"
# por já estar sujo), aplica `mutate` a um nó construído e devolve as violações.
func _mutated(mutate: Callable, who: String = "stage_03") -> Array[String]:
	var subj: Dictionary = _subject(who)
	var spec: Dictionary = subj["spec"]
	var stage := build_stage(subj["script"])
	var base := check_built(stage, spec)
	if not base.is_empty():
		_fail("negativo sobre fase suja (baseline): %s" % str(base))
	mutate.call(stage, SecretChamber.node_names(spec))
	var v := check_built(stage, spec)
	stage.free()
	return v

# Laje 128px mais baixa: o corpo de 80px não cabe.
func _test_built_low_roof_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		(stage.get_node(names["roof"]) as Node2D).position.y += 128.0)
	if _count(v, "headroom:") > 0 and _count(v, "floor:") == 0:
		print("PASS: laje construída 128px mais baixa ⇒ %d violações de headroom" % _count(v, "headroom:"))
	else:
		_fail("laje baixa: esperava violações de headroom, veio %s" % str(v))

# Piso da câmara deslocado 128px: furo sob o interior.
func _test_built_floor_hole_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		(stage.get_node(names["floor"]) as Node2D).position.x += 128.0)
	if _count(v, "floor:") > 0:
		print("PASS: piso construído deslocado 128px ⇒ %d violações de continuidade" % _count(v, "floor:"))
	else:
		_fail("furo no piso: esperava violações 'floor:', veio %s" % str(v))

# Piso de FORA 128px acima do interior (> pulo 117.6): entra e não sai. É o terreno
# da fase, não a linha da tabela, que decide.
func _test_built_high_outside_floor_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		var outside := _outside_node(stage, names)
		outside.position.y -= 128.0)
	if _count(v, "escape:") >= 1:
		print("PASS: piso de fora construído 128px acima ⇒ violação de escape (%s)" % v[0])
	else:
		_fail("piso de fora alto: esperava violação 'escape:', veio %s" % str(v))
	# Lado bom: 64px acima (< pulo) passa; senão o gate negaria tudo.
	v = _mutated(func(stage: Node, names: Dictionary) -> void:
		_outside_node(stage, names).position.y -= 64.0)
	if _count(v, "escape:") == 0:
		print("PASS: piso de fora construído 64px acima (< pulo) ⇒ sem violação de escape")
	else:
		_fail("piso de fora a 64px devia escapar, veio %s" % str(v))

# O fundo da câmara empurrado para dentro da coluna de saída: a saída fica bloqueada.
func _test_built_blocked_exit_column_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		var back := stage.get_node(names["back"]) as Node2D
		back.position.x = (stage.get_node(names["wall"]) as Node2D).position.x)
	if _count(v, "escape:") >= 1:
		print("PASS: sólido construído na coluna de saída ⇒ violação de escape (%s)" % v[0])
	else:
		_fail("saída bloqueada: esperava violação 'escape:', veio %s" % str(v))

# A fase não construiu piso de fora: o gate tem de gritar, não aprovar por omissão.
func _test_built_missing_outside_floor_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		var outside := _outside_node(stage, names)
		stage.remove_child(outside)
		outside.free())
	if _count(v, "escape:") == 1:
		print("PASS: sem piso de fora construído ⇒ violação de escape (%s)" % v[0])
	else:
		_fail("sem piso de fora: esperava 1 violação 'escape:', veio %s" % str(v))

# O nó construído que é o piso de FORA da saída (o que `outside_floor_top` lê).
func _outside_node(stage: Node, names: Dictionary) -> Node2D:
	var g := SecretChamber.geometry(_subject("stage_03")["spec"])
	var world: Array = built_solids(stage).filter(
		func(s: Dictionary) -> bool: return s["name"] != names["wall"])
	var top := outside_floor_top(world, g, names)
	for s: Dictionary in world:
		if is_equal_approx((s["rect"] as Rect2).position.y, top) \
				and not (s["name"] in [names["roof"], names["back"], names["floor"], names["wall"]]):
			var r: Rect2 = s["rect"]
			var ex: Rect2 = (g["exit"] as Dictionary)["rect"]
			if r.position.x < ex.end.x and r.end.x > ex.position.x:
				return s["node"]
	_fail("piso de fora não encontrado no construído")
	return Node2D.new()

# As três direções de saída existem no gate (kinds futuros só ganham a geometria).
func _test_exit_directions() -> void:
	var ex := {"rect": Rect2(0, 608, 64, 192), "direction": "lateral"}
	var lat := _exit_column(ex, 800.0, 800.0)
	ex["direction"] = "up"
	var up := _exit_column(ex, 800.0, 736.0)
	ex["direction"] = "down"
	var down := _exit_column(ex, 800.0, 864.0)
	if lat == Rect2(0.0, 800.0 - BODY_H, 64.0, BODY_H) \
			and up == Rect2(0.0, 736.0 - BODY_H, 64.0, 800.0 - 736.0 + BODY_H) \
			and down == Rect2(0.0, 800.0 - BODY_H, 64.0, 864.0 - 800.0 + BODY_H):
		print("PASS: colunas de saída lateral/up/down calculadas por direção")
	else:
		_fail("colunas de saída erradas: %s %s %s" % [lat, up, down])

# ─── Piso falso (saída "up"): negativos sobre o CONSTRUÍDO da fase 02 ──────────

const _UP := "stage_02"

# Sem isto os negativos abaixo poderiam "passar" por já partirem sujos.
func _test_up_exit_baseline_is_clean() -> void:
	var v := _mutated(func(_stage: Node, _names: Dictionary) -> void: pass, _UP)
	if v.is_empty():
		print("PASS: fase 02 construída, sem mutação ⇒ limpa (base dos negativos do poço)")
	else:
		_fail("fase 02 sem mutação devia estar limpa: %s" % str(v))

# O piso da rota que a FASE constrói dos dois lados do poço: sem ele não há onde pousar.
func _test_up_exit_missing_route_floor_is_caught() -> void:
	var spec: Dictionary = _subject(_UP)["spec"]
	var flank: Array = SecretChamber.geometry(spec)["flank_x"]
	for side: int in [0, 1]:
		var v := _mutated(func(stage: Node, _names: Dictionary) -> void:
			for s: Dictionary in built_solids(stage):
				var r: Rect2 = s["rect"]
				var on_side := (r.end.x <= float(flank[0]) + 0.001) if side == 0 else (r.position.x >= float(flank[1]) - 0.001)
				if on_side and is_equal_approx(r.position.y, SecretChamber.geometry(spec)["out_top"]):
					(s["node"] as Node).get_parent().remove_child(s["node"])
					(s["node"] as Node).free()
					break, _UP)
		var word := "esquerda" if side == 0 else "direita"
		# o piso da rota é também a face de cima do poço: a ausência dele acusa DUAS vezes
		var named := v.filter(func(m: String) -> bool: return m.begins_with("escape: a fase não construiu") and m.contains(word))
		if named.size() == 1:
			print("PASS: sem o piso da rota à %s do poço ⇒ violação nomeada (%s)" % [word, named[0]])
		else:
			_fail("sem piso da rota à %s: esperava 1 violação 'a fase não construiu … %s', veio %s" % [word, word, str(v)])

# Um sólido na ESPESSURA da laje (entre o topo da rota e o topo do interior): o vão por
# onde se sobe, que a laje ocupa mas está fora do interior (a checagem de cabeça não o
# vê) e fora da coluna lateral. Só a coluna "up" de `_exit_column` o enxerga — é o que
# prova que o ramo "up" morde.
func _test_up_exit_blocked_shaft_is_caught() -> void:
	var g := SecretChamber.geometry(_subject(_UP)["spec"])
	var slab: Rect2 = g["wall_rect"]
	var v := _mutated(func(stage: Node, _names: Dictionary) -> void:
		var b := StaticBody2D.new()
		b.name = "Intruso"
		b.position = Vector2(slab.get_center().x, slab.position.y + 24.0)
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(32.0, 16.0)
		cs.shape = sh
		b.add_child(cs)
		stage.add_child(b), _UP)
	if _count(v, "escape: coluna de saída") == 1 and _count(v, "headroom:") == 0:
		print("PASS: sólido na espessura da laje ⇒ só a coluna de saída 'up' acusa (%s)" % v[0])
	else:
		_fail("sólido na laje: esperava 1 'escape: coluna de saída' e nenhum headroom, veio %s" % str(v))

# Face do poço lisa (no_wall_grab): o kick não engata.
func _test_up_exit_smooth_face_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		stage.get_node(names["left"]).add_to_group("no_wall_grab"), _UP)
	if _count(v, "escape: a face") == 1 and v[0].contains("no_wall_grab"):
		print("PASS: face esquerda lisa ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("face lisa: esperava 1 'escape: a face … no_wall_grab', veio %s" % str(v))

# Face com fresta (a parede do poço mais curta que a subida): sem onde agarrar.
func _test_up_exit_face_gap_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		var left := stage.get_node(names["left"]) as Node2D
		left.position.y += 192.0, _UP)
	if _count(v, "escape: a face") >= 1 and _count(v, "built:") == 1:
		print("PASS: parede do poço deslocada ⇒ fresta na face + divergência do construído (%s)" % v[0])
	else:
		_fail("fresta na face: esperava 'escape: a face' e 1 'built:', veio %s" % str(v))

# Poço mais largo que o provado: a largura vem da geometria; o construído é
# consistente com ela (só a largura acusa). Constrói-se a fase com a entrada alargada.
func _test_up_exit_wide_shaft_is_caught() -> void:
	var subj := _subject(_UP)
	var spec: Dictionary = (subj["spec"] as Dictionary).duplicate()
	spec["x_end"] = float(spec["x_end"]) + 64.0
	var stage: Node2D = (subj["script"] as GDScript).new()
	var flank_l: float = spec["x_in"]
	stage.call("_step_up", "Z1", 4200.0, flank_l)
	stage.call("_step_up", "Z1", spec["x_end"], 4700.0)
	SecretChamber.build(stage, spec)
	var v := check_built(stage, spec)
	stage.free()
	if _count(v, "escape: poço") == 1 and v.size() == 1:
		print("PASS: poço de %.0fpx (> %.0f provado) ⇒ exatamente 1 violação (%s)" % [spec["x_end"] - spec["x_in"], KICK_SHAFT_MAX_W, v[0]])
	else:
		_fail("poço largo: esperava exatamente 1 'escape: poço', veio %s" % str(v))

# Sem a faixa de baixo, quem fica preso com a laje recomposta não sai.
func _test_up_exit_missing_underside_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		var u := stage.get_node(names["wall"]).get_node(names["underside"])
		u.get_parent().remove_child(u)
		u.free(), _UP)
	if _count(v, "parts:") == 1 and v.size() == 1:
		print("PASS: laje sem a faixa de baixo ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("sem underside: esperava exatamente 1 'parts:', veio %s" % str(v))

# Poço fundo demais: o vão passa do mínimo (192) e do resto do gate, mas a faixa de baixo
# da laje (y800..824) fica fora do alcance de um pulo do piso. Constrói-se a fase com o
# poço aprofundado (o construído é consistente com a geometria; só o alcance acusa).
func _test_up_exit_underside_out_of_reach_is_caught() -> void:
	var subj := _subject(_UP)
	var base: Dictionary = subj["spec"]
	for extra: float in [64.0, 128.0]:
		var spec: Dictionary = base.duplicate()
		spec["interior_bottom"] = float(spec["interior_bottom"]) + extra
		var stage: Node2D = (subj["script"] as GDScript).new()
		stage.call("_step_up", "Z1", 4200.0, spec["x_in"])
		stage.call("_step_up", "Z1", spec["x_end"], 4700.0)
		SecretChamber.build(stage, spec)
		var v := check_built(stage, spec)
		stage.free()
		var head: float = float(spec["interior_bottom"]) - JUMP_RISE - BODY_H
		var reach := _count(v, "parts: a faixa de baixo")
		# o baseline (piso 992, cabeça 794 <= 824) alcança; +64 (cabeça 858) e +128 (922) não
		var expect_out := head > float(base["interior_top"]) + SecretChamber.UNDERSIDE_H
		if reach == (1 if expect_out else 0) and v.size() == reach:
			print("PASS: poço %.0fpx mais fundo (cabeça %.0f vs base da faixa %.0f) ⇒ %s" % [extra, head, float(base["interior_top"]) + SecretChamber.UNDERSIDE_H, "1 violação de alcance" if expect_out else "limpo (ainda alcança)"])
		else:
			_fail("poço +%.0f: esperava %d violação de alcance e mais nada, veio %s" % [extra, 1 if expect_out else 0, str(v)])

func _count(violations: Array[String], prefix: String) -> int:
	var n := 0
	for msg: String in violations:
		if msg.begins_with(prefix):
			n += 1
	return n

# Face igual à rocha = chamber sem pista: o gate recusa (a regressão que a fase 07
# encontrou — o default `z2` caía no mesmo arquivo da rocha z2).
func _test_face_sem_contraste_e_recusada() -> void:
	var subjects := _subjects()
	if subjects.is_empty():
		_fail("sem sujeitos para o teste de contraste")
		return
	for subj: Dictionary in subjects:
		var stage: Node2D = (subj["script"] as GDScript).new()
		var spec: Dictionary = (subj["spec"] as Dictionary).duplicate()
		var ok := check_face_contrast(stage, subj["spec"])
		spec["face_zone"] = spec["zone"]
		var bad := check_face_contrast(stage, spec)
		stage.free()
		if ok.is_empty() and bad.size() == 1:
			print("PASS: %s — face contrasta com a rocha; face_zone = zone ⇒ exatamente 1 violação" % subj["name"])
		else:
			_fail("%s: contraste — real %s, face=zone %s" % [subj["name"], str(ok), str(bad)])

# ─── Fresta no teto (saída "down"): negativos sobre o CONSTRUÍDO da fase 01 ───

const _DOWN := "stage_01"

func _test_down_exit_baseline_is_clean() -> void:
	var v := _mutated(func(_stage: Node, _names: Dictionary) -> void: pass, _DOWN)
	if v.is_empty():
		print("PASS: fase 01 construída, sem mutação ⇒ limpa (base dos negativos da fresta)")
	else:
		_fail("fase 01 sem mutação devia estar limpa: %s" % str(v))

## O nó que a fase construiu como piso de FORA sob a fresta (o retângulo que `geometry()` declara).
func _down_ledge(stage: Node) -> Node2D:
	var g := SecretChamber.geometry(_subject(_DOWN)["spec"])
	for s: Dictionary in built_solids(stage):
		var r: Rect2 = s["rect"]
		if r.position.is_equal_approx((g["ledge"] as Rect2).position) and r.size.is_equal_approx((g["ledge"] as Rect2).size):
			return s["node"]
	_fail("o piso de fora (lasca) não foi construído com o retângulo de geometry()['ledge']")
	return Node2D.new()

# A razão de o ramo "down" existir: com a lasca 64px mais baixa a fresta sai de alcance, e a
# checagem de altura das saídas laterais (`lift > JUMP_RISE`) NÃO ACUSA — o lift é negativo.
func _test_down_exit_lift_is_inert_so_the_branch_has_its_own_check() -> void:
	var spec: Dictionary = _subject(_DOWN)["spec"]
	var g := SecretChamber.geometry(spec)
	var stage := build_stage(_subject(_DOWN)["script"])
	_down_ledge(stage).position.y += 64.0
	var world: Array = built_solids(stage)
	var names := SecretChamber.node_names(spec)
	var out_top := outside_floor_top(world, g, names)
	var lift: float = (g["interior"] as Rect2).end.y - out_top
	var v := check_built(stage, spec)
	stage.free()
	if lift < 0.0 and lift <= JUMP_RISE and _count(v, "escape:") == 1:
		print("PASS: lasca 64px mais baixa ⇒ lift %.0f (negativo: a checagem lateral calaria) e o ramo down acusa (%s)" % [lift, v[0]])
	else:
		_fail("lasca baixa: lift %.0f, esperava lift<0 e exatamente 1 'escape:', veio %s" % [lift, str(v)])

# Lasca mais longe da fresta: fora de alcance. +32 (vão 192) já acusa (a cabeça só entra 9.6px,
# o drive real sobe 4 de 6); +64 também. Lado bom: 32px mais perto passa.
func _test_down_exit_ledge_out_of_reach_is_caught() -> void:
	for dy: float in [32.0, 64.0]:
		var v := _mutated(func(stage: Node, _names: Dictionary) -> void:
			_down_ledge(stage).position.y += dy, _DOWN)
		if _count(v, "escape:") == 1 and v[0].contains("fora de alcance") and v.size() == 1:
			print("PASS: lasca construída %.0fpx mais baixa ⇒ exatamente 1 violação (%s)" % [dy, v[0]])
		else:
			_fail("lasca +%.0f: esperava exatamente 1 'fora de alcance', veio %s" % [dy, str(v)])
	var ok := _mutated(func(stage: Node, _names: Dictionary) -> void:
		_down_ledge(stage).position.y -= 32.0, _DOWN)
	if ok.is_empty():
		print("PASS: lasca 32px mais perto da fresta (vão 128) ⇒ limpa (o gate não nega tudo)")
	else:
		_fail("lasca 32px mais perto devia passar, veio %s" % str(ok))

func _test_down_exit_missing_ledge_is_caught() -> void:
	var v := _mutated(func(stage: Node, _names: Dictionary) -> void:
		var n := _down_ledge(stage)
		stage.remove_child(n)
		n.free(), _DOWN)
	if _count(v, "escape:") == 1 and v[0].contains("não há piso de fora"):
		print("PASS: sem a lasca ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("sem lasca: esperava 1 'não há piso de fora', veio %s" % str(v))

# A lasca deslocada 64px: ainda sob metade da fresta, mas não a cobre — quem desce erra o pouso.
func _test_down_exit_ledge_not_covering_the_crack_is_caught() -> void:
	var v := _mutated(func(stage: Node, _names: Dictionary) -> void:
		_down_ledge(stage).position.x -= 64.0, _DOWN)
	if _count(v, "escape:") == 1 and v[0].contains("não cobre") and v.size() == 1:
		print("PASS: lasca deslocada 64px ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("lasca deslocada: esperava 1 'não cobre', veio %s" % str(v))

func _ceiling_body(stage: Node) -> Node:
	for c in stage.get_children():
		if c is StaticBody2D:
			for cc in c.get_children():
				if cc is CollisionShape2D and (cc as CollisionShape2D).shape is SegmentShape2D:
					return c
	_fail("a fase não construiu nenhum corpo de teto de segmentos")
	return Node.new()

func _add_segment(body: Node, a: Vector2, b: Vector2) -> void:
	var cs := CollisionShape2D.new()
	var sh := SegmentShape2D.new()
	sh.a = a
	sh.b = b
	cs.shape = sh
	body.add_child(cs)

# O teto original da Z1 (448..1024 @544) devolvido: fecha a fresta. É invisível a `built_solids`.
func _test_down_exit_segment_over_crack_is_caught() -> void:
	var g := SecretChamber.geometry(_subject(_DOWN)["spec"])
	var crack: Rect2 = g["crack"]
	var v := _mutated(func(stage: Node, _names: Dictionary) -> void:
		_add_segment(_ceiling_body(stage), Vector2(crack.position.x - 64.0, crack.position.y), Vector2(crack.end.x + 64.0, crack.position.y)), _DOWN)
	if _count(v, "escape: segmento de teto") == 1 and v[0].contains("a fresta") and v.size() == 1:
		print("PASS: segmento de teto sobre a fresta ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("segmento sobre a fresta: esperava 1 'atravessa a fresta', veio %s" % str(v))

func _test_down_exit_segment_inside_chamber_is_caught() -> void:
	var g := SecretChamber.geometry(_subject(_DOWN)["spec"])
	var inn: Rect2 = g["interior"]
	var v := _mutated(func(stage: Node, _names: Dictionary) -> void:
		var y := inn.position.y + 40.0
		_add_segment(_ceiling_body(stage), Vector2(inn.end.x - 128.0, y), Vector2(inn.end.x + 256.0, y)), _DOWN)
	if _count(v, "escape: segmento de teto") == 1 and v[0].contains("a câmara") and v.size() == 1:
		print("PASS: segmento de teto dentro da câmara ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("segmento na câmara: esperava 1 'atravessa a câmara', veio %s" % str(v))

# Um sólido no vão da fresta (entre o piso do interior e a lasca), fora do interior: só a
# coluna "down" de `_exit_column` o enxerga.
func _test_down_exit_blocked_column_is_caught() -> void:
	var g := SecretChamber.geometry(_subject(_DOWN)["spec"])
	var crack: Rect2 = g["crack"]
	var v := _mutated(func(stage: Node, _names: Dictionary) -> void:
		var b := StaticBody2D.new()
		b.name = "Intruso"
		b.position = crack.get_center()
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(32.0, 16.0)
		cs.shape = sh
		b.add_child(cs)
		stage.add_child(b), _DOWN)
	if _count(v, "escape: coluna da fresta") == 1 and _count(v, "headroom:") == 0 and v.size() == 1:
		print("PASS: sólido no vão da fresta ⇒ só a coluna 'down' acusa (%s)" % v[0])
	else:
		_fail("sólido na fresta: esperava 1 'escape: coluna da fresta' e nada mais, veio %s" % str(v))

func _test_down_exit_smooth_face_is_caught() -> void:
	for key: String in ["floor_l", "floor_r"]:
		var v := _mutated(func(stage: Node, names: Dictionary) -> void:
			stage.get_node(names[key]).add_to_group("no_wall_grab"), _DOWN)
		if _count(v, "escape: a face") == 1 and v[0].contains("no_wall_grab") and v.size() == 1:
			print("PASS: face %s lisa ⇒ exatamente 1 violação (%s)" % [key, v[0]])
		else:
			_fail("face %s lisa: esperava 1 'escape: a face … no_wall_grab', veio %s" % [key, str(v)])

func _test_down_exit_missing_reveal_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		var r := stage.get_node(names["reveal"])
		stage.remove_child(r)
		r.free(), _DOWN)
	if _count(v, "parts:") == 1 and v.size() == 1:
		print("PASS: sem o sensor de revelar ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("sem reveal: esperava exatamente 1 'parts:', veio %s" % str(v))

# ─── Alcova coberta (saída "lateral" por uma boca ABERTA): negativos sobre o CONSTRUÍDO da fase 04 ──

const _OPEN := "stage_04"

func _test_covered_baseline_is_clean() -> void:
	var v := _mutated(func(_stage: Node, _names: Dictionary) -> void: pass, _OPEN)
	if v.is_empty():
		print("PASS: fase 04 construída, sem mutação ⇒ limpa (base dos negativos da alcova coberta)")
	else:
		_fail("fase 04 sem mutação devia estar limpa: %s" % str(v))

# O que separa a alcova coberta do "brittle": a boca é VÃO (sem nó) e a saída é lateral. Confere no
# modelo e no construído que não há nó da peça, e que o ramo lateral é o que se aplica.
func _test_covered_exit_is_lateral_with_an_open_mouth() -> void:
	var spec: Dictionary = _subject(_OPEN)["spec"]
	var g := SecretChamber.geometry(spec)
	var stage := build_stage(_subject(_OPEN)["script"])
	var names := SecretChamber.node_names(spec)
	var ok := true
	if (g["exit"] as Dictionary)["direction"] != SecretChamber.EXIT_LATERAL or g.get("wall_solid", true):
		_fail("a alcova coberta devia sair pelo ramo lateral com boca sem sólido: %s wall_solid=%s" % [str(g["exit"]["direction"]), str(g.get("wall_solid", true))]); ok = false
	for s: Dictionary in built_solids(stage):
		if (s["rect"] as Rect2).intersects(g["mouth"], false) and not _is_sill_or_wall_piece(s):
			_fail("sólido %s %s dentro da boca %s" % [s["name"], s["rect"], g["mouth"]]); ok = false
	if stage.get_node_or_null(names["wall"]) != null:
		_fail("a boca tem um nó (%s): é um vão" % names["wall"]); ok = false
	stage.free()
	if ok:
		print("PASS: alcova coberta sai pelo ramo lateral, a boca %s é vão (sem nó nem sólido dentro)" % str(g["mouth"]))

## A boca encosta (não invade) a parede cortada: o que a toca por cima/baixo é o corte da calha.
func _is_sill_or_wall_piece(s: Dictionary) -> bool:
	return String(s["name"]).begins_with("Z2_ShaftChuteR")

## A soleira: a metade de baixo da parede cortada pela boca (o piso de fora que `outside_floor_top` lê).
func _sill(stage: Node) -> Node2D:
	return stage.get_node("Z2_ShaftChuteR_Base") as Node2D

# Soleira 128px acima do piso da câmara (> pulo 117.6): entra-se por cima e não se sai.
func _test_covered_high_sill_is_caught() -> void:
	var v := _mutated(func(stage: Node, _names: Dictionary) -> void:
		_sill(stage).position.y -= 128.0, _OPEN)
	if _count(v, "escape:") >= 1 and v[0].contains("acima"):
		print("PASS: soleira construída 128px acima ⇒ violação de escape (%s)" % v[0])
	else:
		_fail("soleira alta: esperava 'escape: ... acima', veio %s" % str(v))
	var ok := _mutated(func(stage: Node, _names: Dictionary) -> void:
		_sill(stage).position.y -= 64.0, _OPEN)
	if _count(ok, "escape:") == 0:
		print("PASS: soleira 64px acima (< pulo) ⇒ sem violação de escape")
	else:
		_fail("soleira a 64px devia escapar, veio %s" % str(ok))

# Sem soleira (a fase não construiu a metade de baixo): quem sai da boca cai, e o gate tem de dizê-lo.
func _test_covered_missing_sill_is_caught() -> void:
	var v := _mutated(func(stage: Node, _names: Dictionary) -> void:
		var n := _sill(stage)
		stage.remove_child(n)
		n.free(), _OPEN)
	if _count(v, "escape:") == 1 and v[0].contains("não há piso de fora"):
		print("PASS: sem a soleira ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("sem soleira: esperava 1 'não há piso de fora', veio %s" % str(v))

# A boca fechada (um sólido do tamanho dela, como a peça de entrada do "brittle"): a alcova viraria uma
# sala selada. O gate lateral lê o sólido na boca como piso de fora (topo na base do teto, 192 acima
# do piso da câmara) e acusa que o pulo não chega.
func _test_covered_closed_mouth_is_caught() -> void:
	var mouth: Rect2 = SecretChamber.geometry(_subject(_OPEN)["spec"])["mouth"]
	var v := _mutated(func(stage: Node, _names: Dictionary) -> void:
		var b := StaticBody2D.new()
		b.name = "BocaFechada"
		b.position = mouth.get_center()
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = mouth.size
		cs.shape = sh
		b.add_child(cs)
		stage.add_child(b), _OPEN)
	if _count(v, "escape:") == 1 and v[0].contains("acima") and v.size() == 1:
		print("PASS: boca fechada por um sólido ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("boca fechada: esperava 1 'escape: ... acima', veio %s" % str(v))

func _test_covered_floor_hole_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		(stage.get_node(names["floor"]) as Node2D).position.x += 128.0, _OPEN)
	if _count(v, "floor:") > 0:
		print("PASS: piso da alcova deslocado 128px ⇒ %d violações de continuidade" % _count(v, "floor:"))
	else:
		_fail("furo no piso da alcova: esperava 'floor:', veio %s" % str(v))

func _test_covered_low_roof_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		(stage.get_node(names["roof"]) as Node2D).position.y += 128.0, _OPEN)
	if _count(v, "headroom:") > 0:
		print("PASS: laje da alcova 128px mais baixa ⇒ %d violações de headroom" % _count(v, "headroom:"))
	else:
		_fail("laje baixa: esperava 'headroom:', veio %s" % str(v))

func _test_covered_missing_reveal_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		var r := stage.get_node(names["reveal"])
		stage.remove_child(r)
		r.free(), _OPEN)
	if _count(v, "parts:") == 1 and v.size() == 1:
		print("PASS: sem o sensor de revelar ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("sem reveal: esperava exatamente 1 'parts:', veio %s" % str(v))

# Um sensor menor que o interior: o canto fica de fora e quem entra por lá segue dentro da rocha.
func _test_covered_small_reveal_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		var r := stage.get_node(names["reveal"]) as Area2D
		((r.get_child(0) as CollisionShape2D).shape as RectangleShape2D).size.x -= 32.0, _OPEN)
	if _count(v, "parts: o sensor") == 1 and v.size() == 1:
		print("PASS: sensor 32px mais estreito que o interior ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("sensor curto: esperava 1 'parts: o sensor', veio %s" % str(v))

# A cobertura estendida sobre a fresta de olhar: o segredo ficaria sem pista.
# A cobertura estendida sobre a boca: a entrada ficaria desenhada como parede sólida, sem entalhe.
func _test_covered_mouth_covered_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		var cover := stage.get_node(names["cover"])
		var rects: Array = (cover.get("rects") as Array).duplicate()
		rects.append(SecretChamber.geometry(_subject(_OPEN)["spec"])["mouth"])
		cover.set("rects", rects), _OPEN)
	if _count(v, "parts: a cobertura") == 1 and v[0].contains("a boca") and v.size() == 1:
		print("PASS: cobertura sobre a boca ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("boca tampada: esperava 1 'parts: a cobertura ... a boca', veio %s" % str(v))

func _test_covered_gap_covered_is_caught() -> void:
	var v := _mutated(func(stage: Node, names: Dictionary) -> void:
		var cover := stage.get_node(names["cover"])
		var rects: Array = (cover.get("rects") as Array).duplicate()
		rects.append(SecretChamber.geometry(_subject(_OPEN)["spec"])["gap_rect"])
		cover.set("rects", rects), _OPEN)
	if _count(v, "parts: a cobertura") == 1 and v.size() == 1:
		print("PASS: cobertura sobre a fresta de olhar ⇒ exatamente 1 violação (%s)" % v[0])
	else:
		_fail("fresta tampada: esperava 1 'parts: a cobertura', veio %s" % str(v))

# ─── Fase 08 (alcova coberta no cume): a soleira é o piso de fora, lida do CONSTRUÍDO ────────────

func _test_stage_08_sill() -> void:
	var base := _mutated(func(_stage: Node, _names: Dictionary) -> void: pass, "stage_08")
	var raised := _mutated(func(stage: Node, _names: Dictionary) -> void:
		(stage.get_node("Z3_SummitSill") as Node2D).position.y -= 128.0, "stage_08")
	var gone := _mutated(func(stage: Node, _names: Dictionary) -> void:
		var n := stage.get_node("Z3_SummitSill")
		stage.remove_child(n)
		n.free(), "stage_08")
	if base.is_empty() and _count(raised, "escape:") == 1 and raised[0].contains("acima") \
			and _count(gone, "escape:") == 1 and gone[0].contains("não há piso de fora"):
		print("PASS: fase 08 limpa; soleira 128px acima ⇒ 1 violação (%s); sem soleira ⇒ 1 violação (%s)" % [raised[0], gone[0]])
	else:
		_fail("fase 08: base %s, soleira alta %s, sem soleira %s" % [str(base), str(raised), str(gone)])

# ─── Simetria entre kinds (revisão final do Plano 19): peça de entrada, cobertura, sensor, teto ──────────

## Um sujeito por kind, para os negativos que valem a todos.
const _BY_KIND := [["brittle", "stage_03"], ["false_floor", "stage_02"], ["ceiling_crack", "stage_01"],
	["covered_alcove", "stage_04"]]

# O pior resultado que o plano reconhece: o Coração SELADO PARA SEMPRE com o gate verde. Uma entrada
# `brittle` que fosse um `StaticBody2D` comum passava todas as checagens de geometria. Aqui se muta o
# CONSTRUÍDO: troca-se a BrittleWall por um corpo comum de mesma forma; e, mantida a classe, zera-se
# o que a torna quebrável.
func _test_brittle_entrance_must_be_a_breakable_brittle_wall() -> void:
	for who: String in ["stage_03", "stage_07"]:
		var plain := _mutated(func(stage: Node, names: Dictionary) -> void:
			var w := stage.get_node(names["wall"]) as Node2D
			var p := StaticBody2D.new()
			p.name = names["wall"]
			p.collision_layer = 1
			p.position = w.position
			for c in w.get_children():
				if c is CollisionShape2D:
					p.add_child(c.duplicate())
			stage.remove_child(w)
			w.free()
			stage.add_child(p), who)
		var no_hits := _mutated(func(stage: Node, names: Dictionary) -> void:
			(stage.get_node(names["wall"]) as BrittleWall).hits_required = 0, who)
		var no_det := _mutated(func(stage: Node, names: Dictionary) -> void:
			var d := stage.get_node(names["wall"]).get_node("HitDetector")
			d.get_parent().remove_child(d)
			d.free(), who)
		var bad_mask := _mutated(func(stage: Node, names: Dictionary) -> void:
			(stage.get_node(names["wall"]).get_node("HitDetector") as Area2D).collision_mask = 2, who)
		var small_det := _mutated(func(stage: Node, names: Dictionary) -> void:
			var d := stage.get_node(names["wall"]).get_node("HitDetector") as Area2D
			var sh := RectangleShape2D.new()
			sh.size = Vector2(16.0, 16.0)
			(d.get_child(0) as CollisionShape2D).shape = sh, who)
		var deaf := _mutated(func(stage: Node, names: Dictionary) -> void:
			var w := stage.get_node(names["wall"]) as BrittleWall
			for c in w.wall_destroyed.get_connections():
				w.wall_destroyed.disconnect(c["callable"]), who)
		var cases := {"corpo comum": plain, "hits_required 0": no_hits, "sem HitDetector": no_det,
			"máscara errada": bad_mask, "detector pequeno": small_det, "sem ouvinte": deaf}
		var ok := true
		for label: String in cases:
			var v: Array[String] = cases[label]
			if not (_count(v, "parts:") == 1 and v.size() == 1):
				_fail("%s brittle (%s): esperava exatamente 1 'parts:', veio %s" % [who, label, str(v)])
				ok = false
		if ok:
			print("PASS: %s — entrada brittle: corpo comum ⇒ %s" % [who, (plain[0] as String)])
			print("PASS: %s — entrada brittle: hits 0 / sem detector / máscara / detector pequeno / sem ouvinte ⇒ exatamente 1 violação cada" % who)

# A cobertura é só DESENHO (premissa da ruling 21: desenhada sobre espaço aberto, não é arte que mente
# sobre colisão). Muta-se o construído de um sujeito por kind: um corpo com forma pendurado nela; o
# z_index abaixo do cenário; um retângulo dela removido (o interior ficaria à vista).
func _test_every_kind_cover_has_no_collision_and_covers_the_interior() -> void:
	for pair: Array in _BY_KIND:
		var who: String = pair[1]
		var with_body := _mutated(func(stage: Node, names: Dictionary) -> void:
			var b := StaticBody2D.new()
			var cs := CollisionShape2D.new()
			cs.shape = RectangleShape2D.new()
			b.add_child(cs)
			stage.get_node(names["cover"]).add_child(b), who)
		var low_z := _mutated(func(stage: Node, names: Dictionary) -> void:
			(stage.get_node(names["cover"]) as Node2D).z_index = 0, who)
		var hole := _mutated(func(stage: Node, names: Dictionary) -> void:
			var cover := stage.get_node(names["cover"])
			var rects: Array = (cover.get("rects") as Array).duplicate()
			rects.remove_at(0)
			cover.set("rects", rects), who)
		var solid_cover := _mutated(func(stage: Node, names: Dictionary) -> void:
			var cover := stage.get_node(names["cover"]) as Node2D
			var b := StaticBody2D.new()
			b.name = cover.name
			b.set_script(null)
			stage.remove_child(cover)
			cover.free()
			stage.add_child(b), who)
		if _count(with_body, "parts: a cobertura") == 1 and with_body[0].contains("carrega colisão") and with_body.size() == 1 \
				and _count(low_z, "parts: a cobertura") == 1 and low_z.size() == 1 \
				and _count(hole, "parts: a cobertura não cobre") == 1 and hole.size() == 1 \
				and _count(solid_cover, "parts: a cobertura") >= 1:
			print("PASS: %s (%s) — cobertura com corpo ⇒ %s" % [who, pair[0], with_body[0]])
			print("PASS: %s (%s) — z_index 0 ⇒ %s" % [who, pair[0], low_z[0]])
			print("PASS: %s (%s) — retângulo da cobertura removido ⇒ %s" % [who, pair[0], hole[0]])
			print("PASS: %s (%s) — cobertura trocada por um corpo sólido ⇒ %s" % [who, pair[0], solid_cover[0]])
		else:
			_fail("%s (%s): cobertura — corpo %s, z %s, buraco %s, sólida %s" % [who, pair[0], str(with_body), str(low_z), str(hole), str(solid_cover)])

# O sensor de revelar, nos três kinds que o têm: máscara do player e cobrindo o interior inteiro.
func _test_every_kind_reveal_sensor_is_deep_checked() -> void:
	for pair: Array in _BY_KIND:
		if pair[0] == "brittle":
			continue   # revela por wall_destroyed (checado em `_check_brittle_parts`)
		var who: String = pair[1]
		var small := _mutated(func(stage: Node, names: Dictionary) -> void:
			var r := stage.get_node(names["reveal"]) as Area2D
			((r.get_child(0) as CollisionShape2D).shape as RectangleShape2D).size.x -= 32.0, who)
		var wrong_mask := _mutated(func(stage: Node, names: Dictionary) -> void:
			(stage.get_node(names["reveal"]) as Area2D).collision_mask = 8, who)
		if _count(small, "parts: o sensor") == 1 and small.size() == 1 \
				and _count(wrong_mask, "parts:") == 1 and wrong_mask.size() == 1:
			print("PASS: %s (%s) — sensor 32px mais estreito ⇒ %s" % [who, pair[0], small[0]])
			print("PASS: %s (%s) — sensor na máscara errada ⇒ %s" % [who, pair[0], wrong_mask[0]])
		else:
			_fail("%s (%s): sensor — estreito %s, máscara %s" % [who, pair[0], str(small), str(wrong_mask)])

# O teto de colisão é de `SegmentShape2D`: a varredura vale para TODO kind e TODO sujeito (a fase 07 passa
# a 20px: câmara 288 contra a linha 268 — isso agora é lido do construído). Um segmento atravessando o
# interior, e um segmento a selar a coluna do corpo ao sair, mutados em cada fase.
func _test_every_kind_ceiling_segments_are_scanned() -> void:
	var seen := 0
	for subj: Dictionary in _subjects():
		var who: String = String(subj["name"]).split(" ")[0]
		var spec: Dictionary = subj["spec"]
		var g := SecretChamber.geometry(spec)
		var inn: Rect2 = g["interior"]
		var across := _mutated(func(stage: Node, _names: Dictionary) -> void:
			var y := inn.position.y + 40.0
			_add_segment(_ceiling_body(stage), Vector2(inn.position.x + 8.0, y), Vector2(inn.end.x - 8.0, y)), who)
		if _count(across, "escape: segmento de teto") == 1 and across[0].contains("a câmara") and across.size() == 1:
			print("PASS: %s (%s) — segmento de teto no interior ⇒ %s" % [who, spec["kind"], across[0]])
		else:
			_fail("%s: segmento no interior — esperava 1 'atravessa a câmara', veio %s" % [who, str(across)])
		if spec["kind"] == "ceiling_crack":
			seen += 1
			continue   # a saída dele é a fresta: `_test_down_exit_segment_over_crack_is_caught`
		var sealed := _mutated(func(stage: Node, names: Dictionary) -> void:
			var world: Array = built_solids(stage).filter(
				func(s: Dictionary) -> bool: return s["name"] != names["wall"])
			var out_top: float = g["out_top"] if g.has("out_top") else outside_floor_top(world, g, names)
			var col := _exit_column(g["exit"], inn.end.y, out_top)
			var y := col.position.y + 20.0
			_add_segment(_ceiling_body(stage), Vector2(col.position.x + 8.0, y), Vector2(col.end.x - 8.0, y)), who)
		if _count(sealed, "escape: segmento de teto") == 1 and sealed[0].contains("a saída") and sealed.size() == 1:
			print("PASS: %s (%s) — segmento de teto selando a saída ⇒ %s" % [who, spec["kind"], sealed[0]])
		else:
			_fail("%s: segmento na saída — esperava 1 'atravessa a saída', veio %s" % [who, str(sealed)])
		seen += 1
	if seen != _subjects().size():
		_fail("a varredura de teto não cobriu todos os sujeitos (%d de %d)" % [seen, _subjects().size()])

# A largura da fresta é medida nos DOIS pisos CONSTRUÍDOS que a ladeiam, não em `geometry()["crack"]` (que sai
# de uma constante e nunca poderia falhar): o piso direito 64px mais longe ⇒ fresta de 192, que o kick não transpõe.
func _test_crack_width_is_measured_on_the_built_floors() -> void:
	for who: String in ["stage_01", "stage_06"]:
		var v := _mutated(func(stage: Node, names: Dictionary) -> void:
			(stage.get_node(names["floor_r"]) as Node2D).position.x += 64.0, who)
		if _count(v, "escape: fresta construída") == 1:
			print("PASS: %s — piso direito da fresta 64px adiante ⇒ %s (e %s)" % [who, v.filter(func(m: String) -> bool: return m.begins_with("escape: fresta construída"))[0], "built: FloorR fora de geometry()" if _count(v, "built:") >= 1 else "sem violação de forma"])
		else:
			_fail("%s: fresta larga — esperava 1 'escape: fresta construída', veio %s" % [who, str(v)])
