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
# O gate anda sobre uma LISTA DE SUJEITOS: cada fase declara os seus segredos na
# const `SECRETS` do próprio script de cena, e é DELA que a fase constrói. Uma
# fase entra no gate só por existir em `_STAGE_SCRIPTS`; nenhum número de fase é
# redigitado aqui (redigitar aprovaria um layout diferente do construído — o modo
# de falha que `tests/test_secret_alcove.gd` foi escrito para impedir).
#
# `model()` é a ÚNICA descrição da geometria de um segredo a partir da entrada da
# tabela; os testes de fase (ex.: `test_stage_03_secret.gd`) comparam o que a fase
# CONSTRUIU com esse modelo.
#
# Modelo físico (medido, ver CLAUDE.md):
#  · corpo do player = 80px de altura;
#  · pulo simples sobe 117.6px (pés) e alcança 196px na horizontal;
#  · todo topo de colisão ≡ 32 (mod 64); vão livre >= 192px; larguras múltiplas de 64.
# Convenção da tabela: `x_end < x_in` = interior à esquerda da entrada; o piso do
# interior (`interior_bottom`) é RENTE ao piso de fora (sobe-se 0px para sair).
extends Node

const _STAGE_03 := preload("res://stages/stage_03/stage_03_scene.gd")

const JUMP_RISE   := 117.6   # altura de pulo medida (pés)
const BODY_H      := 80.0    # altura do corpo do player
const SAMPLE_STEP := 32.0    # amostragem dos pontos interiores
const TILE        := 64.0
const MIN_SPAN    := 192.0   # vão livre mínimo
const KINDS       := ["brittle", "false_floor", "ceiling_crack", "covered_alcove"]
# Kinds que o gate sabe medir hoje. Um kind novo entra aqui junto com o seu
# modelo — antes disso o gate GRITA em vez de aprovar o que não mediu.
const MODELED_KINDS := ["brittle"]
const REQUIRED_KEYS := ["zone", "kind", "x_in", "x_end", "interior_top",
	"interior_bottom", "piece", "clue"]

# ─── Sujeitos ─────────────────────────────────────────────────────────────────
# Fases novas: declare `SECRETS` no script da cena e acrescente o script aqui.

const _STAGE_SCRIPTS := [
	["stage_03", _STAGE_03],
]

func _subjects() -> Array:
	var out: Array = []
	for entry: Array in _STAGE_SCRIPTS:
		for spec: Dictionary in entry[1].SECRETS:
			out.append({"name": "%s %s" % [entry[0], spec["piece"]], "spec": spec})
	return out

# ─── Modelo ───────────────────────────────────────────────────────────────────

## Geometria do segredo "brittle" em coordenadas de mundo, derivada SÓ da entrada.
## `solids` = [{name, rect}] DEPOIS que a parede frágil caiu (é assim que o
## jogador sai); `wall_rect` = a parede frágil; `interior` = o vão livre;
## `outside_floor_top` = topo do piso de FORA, na saída.
func model(e: Dictionary) -> Dictionary:
	var t: float = e["interior_top"]
	var b: float = e["interior_bottom"]
	var x_in: float = e["x_in"]
	var x_end: float = e["x_end"]
	var dir := signf(x_end - x_in)
	var w := TILE
	var back_outer := x_end + dir * w
	var wall_x0 := x_in if dir < 0.0 else x_in - w
	var back_x0 := minf(back_outer, x_end)
	var lo := minf(back_outer, x_in)
	var hi := maxf(back_outer, x_in)
	var roof_x0 := minf(back_x0, wall_x0)
	var roof_x1 := maxf(back_x0, wall_x0) + w
	return {
		"dir": dir,
		"x_in": x_in,
		"interior": Rect2(minf(x_in, x_end), t, absf(x_end - x_in), b - t),
		"wall_rect": Rect2(wall_x0, t, w, b - t),
		"outside_floor_top": b,
		"solids": [
			{"name": "roof",  "rect": Rect2(roof_x0, t - w, roof_x1 - roof_x0, w)},
			{"name": "back",  "rect": Rect2(back_x0, t, w, b - t)},
			{"name": "floor", "rect": Rect2(lo, b, hi - lo, w)},
		],
	}

# ─── API do gate ──────────────────────────────────────────────────────────────

## Violações da entrada `e`; vazio = ok.
func check(e: Dictionary) -> Array[String]:
	var out: Array[String] = []
	out.append_array(_check_declaration(e))
	if not out.is_empty():
		return out
	out.append_array(_check_table_dims(e))
	out.append_array(check_model(model(e), e))
	return out

func _check_declaration(e: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in REQUIRED_KEYS:
		if not e.has(key):
			out.append("decl: entrada sem a chave '%s'" % key)
	if not out.is_empty():
		return out
	if not KINDS.has(e["kind"]):
		out.append("kind: '%s' não é um dos %s" % [e["kind"], str(KINDS)])
	elif not MODELED_KINDS.has(e["kind"]):
		out.append("kind: '%s' ainda sem modelo de escape no gate — não aprovo o que não medi" % e["kind"])
	if String(e["clue"]).strip_edges() == "":
		out.append("clue: segredo sem pista visual declarada (a pista é vinculante)")
	if String(e["piece"]).strip_edges() == "":
		out.append("decl: segredo sem nome de peça")
	return out

# Dimensões e grade lidas da TABELA: vão livre >= 192, topos ≡ 32 (mod 64).
func _check_table_dims(e: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var t: float = e["interior_top"]
	var b: float = e["interior_bottom"]
	if b - t < MIN_SPAN - 0.001:
		out.append("span: vão livre %.0f < %.0f (interior_top %.0f, interior_bottom %.0f)"
			% [b - t, MIN_SPAN, t, b])
	for key: String in ["interior_top", "interior_bottom"]:
		if not _on_grid(e[key]):
			out.append("grid: %s = %.0f não ≡32 (mod 64)" % [key, e[key]])
	if absf(e["x_end"] - e["x_in"]) < TILE:
		out.append("width: interior de %.0fpx, menos que 1 tile" % absf(e["x_end"] - e["x_in"]))
	for key: String in ["x_in", "x_end"]:
		if not is_zero_approx(fposmod(e[key], TILE)):
			out.append("grid: %s = %.0f não é múltiplo de %.0f" % [key, e[key], TILE])
	return out

## Mesma checagem sobre um modelo já montado (os testes negativos o deformam).
func check_model(m: Dictionary, e: Dictionary) -> Array[String]:
	var out: Array[String] = []
	out.append_array(_check_solid_grid(m))
	out.append_array(_check_floor_continuous(m))
	out.append_array(_check_headroom(m))
	out.append_array(_check_escape(m))
	return out

func _on_grid(top: float) -> bool:
	return is_equal_approx(fposmod(top, TILE), 32.0)

# Todo topo de sólido do modelo ≡ 32 (mod 64): é o que o desenho por tiles espera.
func _check_solid_grid(m: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in m["solids"]:
		var top: float = (s["rect"] as Rect2).position.y
		if not _on_grid(top):
			out.append("grid: sólido %s tem topo %.0f, não ≡32 (mod 64)" % [s["name"], top])
	return out

# O piso tem de ser CONTÍNUO sob todo o interior.
func _check_floor_continuous(m: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var inn: Rect2 = m["interior"]
	var floor_top: float = inn.end.y
	var x := inn.position.x
	while x < inn.end.x - 0.001:
		var x1 := minf(x + SAMPLE_STEP, inn.end.x)
		if not _has_floor(m, x, x1, floor_top):
			out.append("floor: sem piso em topo %.0f na coluna x[%.0f-%.0f]" % [floor_top, x, x1])
		x += SAMPLE_STEP
	return out

func _has_floor(m: Dictionary, x0: float, x1: float, floor_top: float) -> bool:
	for s: Dictionary in m["solids"]:
		var r: Rect2 = s["rect"]
		if is_equal_approx(r.position.y, floor_top) \
				and r.position.x <= x0 + 0.001 and r.end.x >= x1 - 0.001:
			return true
	return false

# De pé em QUALQUER ponto do piso do interior o corpo de 80px cabe; e o mesmo vale
# em cada altura de pés amostrada (um corpo no ar também não pode estar dentro de
# sólido).
func _check_headroom(m: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var inn: Rect2 = m["interior"]
	var x := inn.position.x
	while x < inn.end.x - 0.001:
		var x1 := minf(x + SAMPLE_STEP, inn.end.x)
		var feet := inn.end.y
		while feet - BODY_H >= inn.position.y - 0.001:
			var hit := _box_blocked(m, x, x1, feet - BODY_H, feet)
			if hit != "":
				out.append("headroom: corpo de %.0fpx não cabe com os pés em y%.0f, x[%.0f-%.0f] (bate em %s)"
					% [BODY_H, feet, x, x1, hit])
				break
			feet -= SAMPLE_STEP
		x += SAMPLE_STEP
	return out

# A FUGA: de CADA ponto do piso, o corpo anda até a coluna de saída (a da parede
# frágil) sem sólido no caminho, e a saída está a no máximo um pulo medido acima
# dos pés. Piso de fora MAIS BAIXO que o do interior não conta (cai-se).
func _check_escape(m: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var inn: Rect2 = m["interior"]
	var floor_top: float = inn.end.y
	var lift := floor_top - (m["outside_floor_top"] as float)   # >0 = saída mais alta
	if lift > JUMP_RISE + 0.001:
		out.append("escape: a saída fica %.0fpx acima do piso do interior, o pulo sobe %.1fpx"
			% [lift, JUMP_RISE])
		return out
	# Coluna de saída: a faixa de 1 tile da parede frágil, do piso ao topo do corpo.
	var wr: Rect2 = m["wall_rect"]
	var hit := _box_blocked(m, wr.position.x, wr.end.x, floor_top - BODY_H, floor_top)
	if hit != "":
		out.append("escape: coluna de saída x[%.0f-%.0f] bloqueada por %s" % [wr.position.x, wr.end.x, hit])
		return out
	# Caminhada do ponto mais distante da saída até ela: cada passo livre na altura do corpo.
	var dir: float = m["dir"]
	var x_exit: float = m["x_in"]
	var x := inn.position.x
	while x < inn.end.x - 0.001:
		var x1 := minf(x + SAMPLE_STEP, inn.end.x)
		var h := _box_blocked(m, x, x1, floor_top - BODY_H, floor_top)
		if h != "":
			out.append("escape: caminho até a saída (x%.0f→%.0f, dir %+.0f) bloqueado por %s"
				% [x, x_exit, dir, h])
			break
		x += SAMPLE_STEP
	return out

## Nome do primeiro sólido que invade a caixa aberta x[x0,x1] × y[y0,y1]; "" = livre.
func _box_blocked(m: Dictionary, x0: float, x1: float, y0: float, y1: float) -> String:
	for s: Dictionary in m["solids"]:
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
	_test_kind_sem_modelo_e_recusado()
	_test_low_roof_is_caught()
	_test_floor_hole_is_caught()
	_test_high_exit_lip_is_caught()
	_test_blocked_exit_column_is_caught()
	if _fails > 0:
		get_tree().quit(1)
		return
	print("ALL TESTS PASSED")
	get_tree().quit(0)

func _fail(msg: String) -> void:
	_fails += 1
	print("FAIL: %s" % msg)

# A lista de sujeitos não pode estar vazia e CADA entrada tem de passar inteira.
func _test_subjects_clean() -> void:
	var subjects := _subjects()
	if subjects.is_empty():
		_fail("lista de sujeitos vazia — o gate passaria à toa")
		return
	for subj: Dictionary in subjects:
		var v := check(subj["spec"])
		if v.is_empty():
			print("PASS: %s — passa em todas as checagens do gate" % subj["name"])
		for msg: String in v:
			_fail("%s: %s" % [subj["name"], msg])

# Escapabilidade de todo ponto interior: o modelo da entrada, sem deformar, não
# produz NENHUMA violação de piso/headroom/escape.
func _test_todo_ponto_interior_escapa() -> void:
	for subj: Dictionary in _subjects():
		var spec: Dictionary = subj["spec"]
		var v := check_model(model(spec), spec)
		if v.is_empty():
			var inn: Rect2 = model(spec)["interior"]
			print("PASS: %s — escapável de todo ponto interior (%d colunas de %.0fpx, corpo %.0fpx, pulo %.1fpx)"
				% [subj["name"], int(ceil(inn.size.x / SAMPLE_STEP)), SAMPLE_STEP, BODY_H, JUMP_RISE])
		for msg: String in v:
			_fail("%s: %s" % [subj["name"], msg])

func _test_vao_livre_minimo() -> void:
	for subj: Dictionary in _subjects():
		var spec: Dictionary = subj["spec"]
		var span: float = spec["interior_bottom"] - spec["interior_top"]
		if span < MIN_SPAN - 0.001:
			_fail("%s: vão livre %.0f < %.0f" % [subj["name"], span, MIN_SPAN])
		else:
			print("PASS: %s — vão livre %.0f >= %.0f" % [subj["name"], span, MIN_SPAN])
	# O gate tem de MORDER o vão curto: 128 de vão ⇒ exatamente 1 violação 'span:'.
	var e: Dictionary = _good_entry()
	e["interior_top"] = e["interior_bottom"] - 128.0
	var v := _table_violations(e)
	if _count(v, "span:") == 1:
		print("PASS: vão de 128px ⇒ 1 violação de span")
	else:
		_fail("vão de 128px: esperava 1 violação 'span:', veio %s" % str(v))

func _test_topos_na_grade() -> void:
	for subj: Dictionary in _subjects():
		var spec: Dictionary = subj["spec"]
		for key: String in ["interior_top", "interior_bottom"]:
			if not is_zero_approx(fposmod(spec[key] - 32.0, TILE)):
				_fail("%s: %s = %.0f fora da grade (≡32 mod 64)" % [subj["name"], key, spec[key]])
		print("PASS: %s — topos na grade" % subj["name"])
	# Fora da grade por -16 (o vão CRESCE para 208, então só a grade pode acusar).
	var e: Dictionary = _good_entry()
	e["interior_top"] = e["interior_top"] - 16.0
	var v := _table_violations(e)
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
	var e: Dictionary = _good_entry()
	e["clue"] = "   "
	var v := check(e)
	if _count(v, "clue:") == 1:
		print("PASS: clue em branco ⇒ violação de pista")
	else:
		_fail("clue em branco: esperava 1 violação 'clue:', veio %s" % str(v))

# O gate não pode aprovar o que não sabe medir.
func _test_kind_sem_modelo_e_recusado() -> void:
	var e: Dictionary = _good_entry()
	e["kind"] = "false_floor"
	var v := check(e)
	if _count(v, "kind:") == 1:
		print("PASS: kind sem modelo ⇒ recusado (%s)" % v[0])
	else:
		_fail("kind sem modelo: esperava 1 violação 'kind:', veio %s" % str(v))
	e["kind"] = "inexistente"
	v = check(e)
	if _count(v, "kind:") == 1:
		print("PASS: kind inexistente ⇒ recusado")
	else:
		_fail("kind inexistente: esperava 1 violação 'kind:', veio %s" % str(v))

# Teto baixo: o corpo de 80px não cabe lá dentro (a laje desce 64px sobre o vão).
func _test_low_roof_is_caught() -> void:
	var spec: Dictionary = _good_entry()
	var m := model(spec)
	var roof := _solid_rect(m, "roof")
	_set_solid(m, "roof", Rect2(roof.position.x, roof.position.y + 128.0, roof.size.x, roof.size.y))
	var v := check_model(m, spec)
	# (a laje baixa também desce sobre a coluna de saída, então escape: acompanha — é real)
	if _count(v, "headroom:") > 0 and _count(v, "floor:") == 0:
		print("PASS: laje a 64px do piso ⇒ violações de headroom (%d)" % _count(v, "headroom:"))
	else:
		_fail("laje baixa: esperava violações de headroom, veio %s" % str(v))

# Furo no piso: a caminhada até a saída deixa de existir.
func _test_floor_hole_is_caught() -> void:
	var spec: Dictionary = _good_entry()
	var m := model(spec)
	var fl := _solid_rect(m, "floor")
	_set_solid(m, "floor", Rect2(fl.position.x + 128.0, fl.position.y, fl.size.x - 128.0, fl.size.y))
	var v := check_model(m, spec)
	if _count(v, "floor:") > 0:
		print("PASS: furo no piso ⇒ violações de continuidade (%d)" % _count(v, "floor:"))
	else:
		_fail("furo no piso: esperava violações 'floor:', veio %s" % str(v))

# Degrau de saída maior que o pulo: o jogador entra, não sai.
func _test_high_exit_lip_is_caught() -> void:
	var spec: Dictionary = _good_entry()
	var m := model(spec)
	m["outside_floor_top"] = (spec["interior_bottom"] as float) - 128.0
	var v := check_model(m, spec)
	if _count(v, "escape:") == 1 and v.size() == 1:
		print("PASS: saída 128px acima (> pulo %.1f) ⇒ 1 violação de escape" % JUMP_RISE)
	else:
		_fail("saída alta: esperava exatamente 1 violação de escape, veio %s" % str(v))
	# E o limite do lado bom: 64px acima (< pulo) tem de PASSAR, senão o gate nega tudo.
	m["outside_floor_top"] = (spec["interior_bottom"] as float) - 64.0
	v = check_model(m, spec)
	if v.is_empty():
		print("PASS: saída 64px acima (< pulo) ⇒ aprovada")
	else:
		_fail("saída a 64px devia passar, veio %s" % str(v))

# Sólido dentro da coluna de saída (a parede frágil caiu mas sobrou rocha).
func _test_blocked_exit_column_is_caught() -> void:
	var spec: Dictionary = _good_entry()
	var m := model(spec)
	var wr: Rect2 = m["wall_rect"]
	(m["solids"] as Array).append({"name": "rocha_na_saida",
		"rect": Rect2(wr.position.x, wr.position.y, wr.size.x, wr.size.y)})
	var v := check_model(m, spec)
	if _count(v, "escape:") >= 1:
		print("PASS: rocha na coluna de saída ⇒ violação de escape")
	else:
		_fail("saída bloqueada: esperava violação 'escape:', veio %s" % str(v))

# ─── Utilitários dos testes negativos ─────────────────────────────────────────

# Entrada SINTÉTICA e sã, só para os testes negativos: eles provam que o gate
# morde, e por isso não podem depender de nenhuma fase (uma fase quebrada
# arrastaria os negativos junto e esconderia o que cada um mede). Os números
# daqui valem para o gate, nunca para uma fase. `_test_good_entry_is_clean` prova
# que ela passa — sem isso um negativo poderia "falhar" por ela já estar suja.
func _good_entry() -> Dictionary:
	return {"zone": "z1", "kind": "brittle", "x_in": 0.0, "x_end": -384.0,
		"interior_top": 608.0, "interior_bottom": 800.0, "piece": "Sintetico",
		"clue": "sintetica"}

func _test_good_entry_is_clean() -> void:
	var v := check(_good_entry())
	if v.is_empty():
		print("PASS: entrada sintética dos negativos passa limpa")
	else:
		_fail("a entrada sintética dos negativos não está limpa: %s" % str(v))

# Só as checagens de tabela (sem as do modelo), para isolar o que cada mutação quebra.
func _table_violations(e: Dictionary) -> Array[String]:
	return _check_table_dims(e)

func _solid_rect(m: Dictionary, n: String) -> Rect2:
	for s: Dictionary in m["solids"]:
		if s["name"] == n:
			return s["rect"]
	_fail("sólido '%s' não existe no modelo" % n)
	return Rect2()

func _set_solid(m: Dictionary, n: String, r: Rect2) -> void:
	for s: Dictionary in m["solids"]:
		if s["name"] == n:
			s["rect"] = r
			return
	_fail("sólido '%s' não existe no modelo" % n)

func _count(violations: Array[String], prefix: String) -> int:
	var n := 0
	for msg: String in violations:
		if msg.begins_with(prefix):
			n += 1
	return n
