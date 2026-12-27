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

const _STAGE_03 := preload("res://stages/stage_03/stage_03_scene.gd")
const _STAGE_07 := preload("res://stages/stage_07/stage_07_scene.gd")

const JUMP_RISE   := 117.6   # altura de pulo medida (pés)
const BODY_H      := 80.0    # altura do corpo do player
const SAMPLE_STEP := 32.0    # amostragem dos pontos interiores
const TILE        := 64.0
const MIN_SPAN    := 192.0   # vão livre mínimo
const MIN_WIDTH   := 128.0   # interior: a fresta de 64 + ao menos 1 tile coberto
const KINDS       := ["brittle", "false_floor", "ceiling_crack", "covered_alcove"]
const REQUIRED_KEYS := ["zone", "kind", "x_in", "x_end", "interior_top",
	"interior_bottom", "piece", "clue"]

# ─── Sujeitos ─────────────────────────────────────────────────────────────────
# Fases novas: declare `SECRETS` e `SECRET_CONTEXT` no script da cena e acrescente
# o script aqui.

const _STAGE_SCRIPTS := [
	["stage_03", _STAGE_03],
	["stage_07", _STAGE_07],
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
		if not (s["name"] in [names["roof"], names["back"], names["floor"], names["wall"]]):
			continue
		var top: float = (s["rect"] as Rect2).position.y
		if not _on_grid(top):
			out.append("grid: sólido %s tem topo %.0f, não ≡32 (mod 64)" % [s["name"], top])
	return out

# O piso tem de ser CONTÍNUO sob todo o interior.
func _check_floor_continuous(world: Array, g: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var inn: Rect2 = g["interior"]
	var x := inn.position.x
	while x < inn.end.x - 0.001:
		var x1 := minf(x + SAMPLE_STEP, inn.end.x)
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
	var best := INF
	for s: Dictionary in world:
		if s["name"] in [names["roof"], names["back"], names["floor"]]:
			continue
		var r: Rect2 = s["rect"]
		if r.position.x < ex.end.x - 0.001 and r.end.x > ex.position.x + 0.001 \
				and r.position.y >= ex.position.y - 0.001:
			best = minf(best, r.position.y)
	return best if best != INF else -INF

# A FUGA: de CADA ponto do piso o corpo anda até a coluna de saída sem sólido no
# caminho, a coluna está livre, e o piso de fora está a no máximo um pulo medido
# do piso do interior (mais baixo não conta: cai-se).
func _check_escape(world: Array, g: Dictionary, names: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var inn: Rect2 = g["interior"]
	var floor_top := inn.end.y
	var out_top := outside_floor_top(world, g, names)
	if out_top == -INF:
		out.append("escape: não há piso de fora sob a coluna de saída (a fase não construiu a saída)")
		return out
	var lift := floor_top - out_top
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
	_test_face_sem_contraste_e_recusada()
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

# A tabela é checada ANTES do kind: um kind sem modelo não pode esconder span/grade/pista.
func _test_kind_sem_modelo_e_recusado_depois_da_tabela() -> void:
	var e := _good_entry()
	e["kind"] = "false_floor"
	e["clue"] = ""
	e["interior_top"] = e["interior_bottom"] - 128.0
	var v := check(null, e)
	if _count(v, "clue:") == 1 and _count(v, "span:") == 1 and _count(v, "kind:") == 1:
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

# Constrói a fase 03 de verdade, confere que está limpa (senão o negativo "falharia"
# por já estar sujo), aplica `mutate` a um nó construído e devolve as violações.
func _mutated(mutate: Callable) -> Array[String]:
	var subj: Dictionary = _subjects()[0]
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
	var g := SecretChamber.geometry(_subjects()[0]["spec"])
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
	if lat.size.y == BODY_H and up.size.y == 800.0 - 736.0 + BODY_H and down.end.y == 864.0:
		print("PASS: colunas de saída lateral/up/down calculadas por direção")
	else:
		_fail("colunas de saída erradas: %s %s %s" % [lat, up, down])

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
