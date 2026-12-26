# tests/test_secret_alcove.gd
# Gate de ESCAPABILIDADE de QUALQUER alcova de portão (`SecretAlcove`).
#
# Por que este gate existe: a alcova nasceu copiada à mão em três fases, e a
# cópia trouxe junto um soft-lock — a porta de saída media 32px de vão para um
# corpo de 80px. O jogador entrava, não saía, e como não há hazard lá dentro não
# dava nem para morrer. Pior: `AbilityGate`/`ice_gate` somem sob
# `DebugBoot.bot_enabled`, então o bot ENTRA na alcova sem portão e mesmo assim
# nunca acha o defeito (ele não precisa sair por onde o jogador precisa). Este
# teste é a ÚNICA rede.
#
# O gate anda sobre uma LISTA DE SUJEITOS: cada fase declara as suas alcovas na
# const `SECRET_ALCOVES` do próprio script de cena, e é dessa const que a fase
# CONSTRÓI a alcova. Uma fase nova entra no gate só por existir na lista — e
# nenhum número é redigitado aqui (redigitar aprovaria um layout diferente do
# construído, que é exatamente o modo de falha a impedir).
#
# Modelo físico (medido, ver CLAUDE.md / task-1-brief):
#  · corpo do player = 80px de altura (cápsula r20 h80, offset (0,42));
#  · pulo simples sobe 117.6px (pés de `piso` a `piso-117.6`) e alcança 196px
#    na horizontal — a coluna de saída fica a 64px da borda, bem dentro;
#  · todo topo de colisão ≡ 32 (mod 64).
extends Node

const _STAGE_02 := preload("res://stages/stage_02/stage_02_scene.gd")
const _STAGE_03 := preload("res://stages/stage_03/stage_03_scene.gd")
const _STAGE_04 := preload("res://stages/stage_04/stage_04_scene.gd")
const _STAGE_05 := preload("res://stages/stage_05/stage_05_scene.gd")
const _STAGE_06 := preload("res://stages/stage_06/stage_06_scene.gd")
const _STAGE_07 := preload("res://stages/stage_07/stage_07_scene.gd")
const _STAGE_08 := preload("res://stages/stage_08/stage_08_scene.gd")

# Projétil de mentira: o `source_id` é o que `AbilityGate` lê do Area2D que
# entra no detector. Um Area2D pelado devolveria null e o portão ignoraria o tiro,
# então o stub precisa MESMO do campo.
class _StubProjectile extends Area2D:
	var source_id: String = ""

const JUMP_RISE   := 117.6   # altura de pulo medida (pés)
const BODY_H      := 80.0    # altura do corpo do player
const SAMPLE_STEP := 32.0    # amostragem dos pontos interiores
const TILE        := 64.0

# ─── Sujeitos ─────────────────────────────────────────────────────────────────
# Fases novas: declare `SECRET_ALCOVES` no script da cena e acrescente o script
# em `_STAGE_SCRIPTS`.

const _STAGE_SCRIPTS := [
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
		var specs: Array = entry[1].SECRET_ALCOVES
		for spec: Dictionary in specs:
			out.append({
				"name": "%s %s" % [entry[0], spec["gate"]],
				"spec": spec,
				"script": entry[1],
			})
	return out

# ─── API do gate ──────────────────────────────────────────────────────────────

## Devolve as violações da alcova descrita por `spec`; vazio = ok.
func check(spec: Dictionary) -> Array[String]:
	var g := SecretAlcove.geometry(spec["x_in"], spec["x_end"])
	return check_geometry(g, spec["entry_top"])

## Mesma checagem sobre uma geometria já montada (usada pelos testes negativos,
## que deformam a geometria de propósito).
func check_geometry(g: Dictionary, entry_top: float) -> Array[String]:
	var out: Array[String] = []
	out.append_array(_check_grid(g, entry_top))
	out.append_array(_check_floor_continuous(g))
	out.append_array(_check_headroom(g))
	out.append_array(_check_escape(g, entry_top))
	out.append_array(_check_sealed(g))
	return out

# Todo topo ≡ 32 (mod 64): as células de junção do marching-squares caem exatas
# no grid, e um topo fora do grid é meio tile de piso que some no desenho.
func _check_grid(g: Dictionary, entry_top: float) -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in g["solids"]:
		var top: float = (s["rect"] as Rect2).position.y
		if not _on_grid(top):
			out.append("grid: sólido %s tem topo %.0f, não ≡32 (mod 64)" % [s["name"], top])
	var gr: Rect2 = g["gate_rect"]
	if not _on_grid(gr.position.y):
		out.append("grid: portão tem topo %.0f, não ≡32 (mod 64)" % gr.position.y)
	if not _on_grid(g["floor_top"]):
		out.append("grid: piso da alcova tem topo %.0f, não ≡32 (mod 64)" % g["floor_top"])
	# O piso de ENTRADA não é da peça: é o catch do poço da fase (a 02 usa +96 em
	# todos os poços dela). Exige-se dele só a meia-célula — o que a peça controla,
	# e o que o marching-squares precisa, são os topos acima.
	if not is_zero_approx(fposmod(entry_top, 32.0)):
		out.append("grid: piso de entrada tem topo %.0f, fora da grade de 32px" % entry_top)
	return out

func _on_grid(top: float) -> bool:
	return is_equal_approx(fposmod(top, TILE), 32.0)

# O chão tem de ser CONTÍNUO da coluna de saída até o fundo: um furo deixa o
# jogador cair para fora do modelo (ou num vão sem volta).
func _check_floor_continuous(g: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var floor_top: float = g["floor_top"]
	var x := g["walk_x"].x as float
	var x_hi := g["walk_x"].y as float
	while x < x_hi - 0.001:
		var x1 := minf(x + SAMPLE_STEP, x_hi)
		if not _has_floor(g, x, x1, floor_top):
			out.append("floor: sem chão em topo %.0f na coluna x[%.0f-%.0f]"
				% [floor_top, x, x1])
		x += SAMPLE_STEP
	return out

func _has_floor(g: Dictionary, x0: float, x1: float, floor_top: float) -> bool:
	for s: Dictionary in g["solids"]:
		var r: Rect2 = s["rect"]
		if not is_equal_approx(r.position.y, floor_top):
			continue
		if r.position.x <= x0 + 0.001 and r.end.x >= x1 - 0.001:
			return true
	return false

# De pé em QUALQUER ponto interior, o corpo de 80px tem de caber: sem isto o
# jogador fica entalado (ou nem entra) — e a alcova é por onde ele anda até a
# coluna de saída, então um ponto entalado quebra a fuga de todos à direita dele.
func _check_headroom(g: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var floor_top: float = g["floor_top"]
	var x := g["walk_x"].x as float
	var x_hi := g["walk_x"].y as float
	while x < x_hi - 0.001:
		var x1 := minf(x + SAMPLE_STEP, x_hi)
		var hit := _box_blocked(g, x, x1, floor_top - BODY_H, floor_top)
		if hit != "":
			out.append("headroom: corpo de %.0fpx não cabe em x[%.0f-%.0f] (bate em %s)"
				% [BODY_H, x, x1, hit])
		x += SAMPLE_STEP
	return out

# A FUGA: de pé no chão da alcova, existe uma coluna em que o pulo medido leva o
# corpo inteiro até a altura do piso de ENTRADA (o catch do poço), sem teto no
# caminho. Sem ela a alcova é uma armadilha permanente.
func _check_escape(g: Dictionary, entry_top: float) -> Array[String]:
	var out: Array[String] = []
	var floor_top: float = g["floor_top"]
	var apex_feet := floor_top - JUMP_RISE
	if apex_feet > entry_top + 0.001:
		out.append("escape: pulo de %.1fpx leva os pés a %.1f, acima do piso de entrada %.0f"
			% [JUMP_RISE, apex_feet, entry_top])
		return out
	# Coluna de saída: encostada na borda de entrada (x_in), dentro de 1 tile —
	# o alcance horizontal do pulo (196px) cobre a travessia com folga.
	var x_in: float = g["x_in"]
	var found := ""
	var x := x_in
	while x < x_in + TILE - 0.001:
		# Da posição de pé até a altura de saída, a coluna tem de estar livre:
		# é o corpo subindo. `entry_top - BODY_H` é a cabeça lá em cima.
		var hit := _box_blocked(g, x, x + SAMPLE_STEP, entry_top - BODY_H, floor_top)
		if hit == "":
			found = "x%.0f" % x
			break
		x += SAMPLE_STEP
	if found == "":
		out.append("escape: nenhuma coluna de saída livre em x[%.0f-%.0f] para subir de %.0f a %.0f"
			% [x_in, x_in + TILE, floor_top, entry_top])
	return out

# O portão tem de SELAR: se dá para ficar em pé em cima dele e entrar por cima,
# o portão não guarda nada e a habilidade vira enfeite.
func _check_sealed(g: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var gate_top: float = (g["gate_rect"] as Rect2).position.y
	var x := g["x_in"] as float + TILE
	var x_hi := g["walk_x"].y as float
	var open_all := x < x_hi - 0.001
	while x < x_hi - 0.001:
		if _box_blocked(g, x, minf(x + SAMPLE_STEP, x_hi), gate_top - BODY_H, gate_top) != "":
			open_all = false
			break
		x += SAMPLE_STEP
	if open_all:
		out.append("seal: cabe um corpo de %.0fpx sobre o portão (topo %.0f) — dá para entrar por cima"
			% [BODY_H, gate_top])
	return out

## Nome do primeiro sólido que invade a caixa aberta x[x0,x1] × y[y0,y1]; "" = livre.
func _box_blocked(g: Dictionary, x0: float, x1: float, y0: float, y1: float) -> String:
	for s: Dictionary in g["solids"]:
		var r: Rect2 = s["rect"]
		if r.position.x < x1 - 0.001 and r.end.x > x0 + 0.001 \
				and r.position.y < y1 - 0.001 and r.end.y > y0 + 0.001:
			return s["name"]
	return ""

# ─── Testes ───────────────────────────────────────────────────────────────────

var _fails := 0

func _ready() -> void:
	_test_subjects_clean()
	_test_old_full_span_roof_is_caught()
	_test_low_roof_is_caught()
	_test_floor_hole_is_caught()
	_test_off_grid_top_is_caught()
	_test_bypassable_gate_is_caught()
	_test_built_geometry_matches_model()
	_test_built_gate_is_destructible()
	if _fails > 0:
		get_tree().quit(1)
		return
	print("ALL TESTS PASSED")
	get_tree().quit(0)

func _fail(msg: String) -> void:
	_fails += 1
	print("FAIL: %s" % msg)

func _test_subjects_clean() -> void:
	var subjects := _subjects()
	if subjects.is_empty():
		_fail("lista de sujeitos vazia — o gate passaria à toa")
		return
	for subj: Dictionary in subjects:
		var spec: Dictionary = subj["spec"]
		for key: String in ["zone", "x_in", "x_end", "gate", "required", "entry_top"]:
			if not spec.has(key):
				_fail("%s: spec sem a chave '%s'" % [subj["name"], key])
		var g := SecretAlcove.geometry(spec["x_in"], spec["x_end"])
		if (g["solids"] as Array).is_empty():
			_fail("%s: geometria sem sólidos — nada a medir" % subj["name"])
			continue
		var v := check(spec)
		if not v.is_empty():
			for msg: String in v:
				_fail("%s: %s" % [subj["name"], msg])
			continue
		print("PASS: %s — escapável de todo ponto interior (corpo %.0fpx, pulo %.1fpx)"
			% [subj["name"], BODY_H, JUMP_RISE])

# O DEFEITO HISTÓRICO: laje de teto cobrindo o vão inteiro (inclusive a coluna do
# portão) com 64px de espessura. O jogador entrava e a saída media 32px.
func _test_old_full_span_roof_is_caught() -> void:
	var spec: Dictionary = _subjects()[0]["spec"]
	var g := SecretAlcove.geometry(spec["x_in"], spec["x_end"])
	_set_solid(g, "roof", Rect2(spec["x_in"], 800.0, spec["x_end"] - spec["x_in"], 64.0))
	var v := check_geometry(g, spec["entry_top"])
	if _count(v, "escape:") == 1:
		print("PASS: teto do vão inteiro (geometria pré-correção) ⇒ violação de escape")
	else:
		_fail("teto do vão inteiro: esperava 1 violação de escape, veio %s" % str(v))

# Teto baixo demais: o corpo de 80px não cabe de pé lá dentro.
func _test_low_roof_is_caught() -> void:
	var spec: Dictionary = _subjects()[0]["spec"]
	var g := SecretAlcove.geometry(spec["x_in"], spec["x_end"])
	var floor_top: float = g["floor_top"]
	_set_solid(g, "roof", Rect2(spec["x_in"] + 64.0, floor_top - 64.0,
		spec["x_end"] - spec["x_in"] - 64.0, 32.0))
	var v := check_geometry(g, spec["entry_top"])
	if _count(v, "headroom:") > 0:
		print("PASS: teto a 64px do chão ⇒ violações de headroom")
	else:
		_fail("teto baixo: esperava violações de headroom, veio %s" % str(v))

# Furo no chão: a caminhada até a coluna de saída deixa de existir.
func _test_floor_hole_is_caught() -> void:
	var spec: Dictionary = _subjects()[0]["spec"]
	var g := SecretAlcove.geometry(spec["x_in"], spec["x_end"])
	var fl: Rect2 = _solid_rect(g, "floor")
	_set_solid(g, "floor", Rect2(fl.position.x + 128.0, fl.position.y, fl.size.x - 128.0, fl.size.y))
	var v := check_geometry(g, spec["entry_top"])
	if _count(v, "floor:") > 0:
		print("PASS: furo no chão ⇒ violações de continuidade de piso")
	else:
		_fail("furo no chão: esperava violações de floor, veio %s" % str(v))

func _test_off_grid_top_is_caught() -> void:
	var spec: Dictionary = _subjects()[0]["spec"]
	var g := SecretAlcove.geometry(spec["x_in"], spec["x_end"])
	var roof: Rect2 = _solid_rect(g, "roof")
	# +16: sai do grid sem baixar o teto a ponto de entalar o corpo.
	_set_solid(g, "roof", Rect2(roof.position.x, roof.position.y + 16.0, roof.size.x, roof.size.y))
	var v := check_geometry(g, spec["entry_top"])
	if v.size() == 1 and _count(v, "grid:") == 1:
		print("PASS: topo fora de ≡32 (mod 64) ⇒ 1 violação de grade (%s)" % v[0])
	else:
		_fail("topo fora do grid: esperava 1 violação de grade, veio %s" % str(v))

# Teto alto demais sobre o interior: dá para pousar em cima do portão e entrar
# por cima — o prêmio deixa de ser guardado pela habilidade.
func _test_bypassable_gate_is_caught() -> void:
	var spec: Dictionary = _subjects()[0]["spec"]
	var g := SecretAlcove.geometry(spec["x_in"], spec["x_end"])
	var roof: Rect2 = _solid_rect(g, "roof")
	_set_solid(g, "roof", Rect2(roof.position.x, 672.0, roof.size.x, roof.size.y))
	var v := check_geometry(g, spec["entry_top"])
	if v.size() == 1 and _count(v, "seal:") == 1:
		print("PASS: vão de %.0fpx sobre o portão ⇒ 1 violação de seal (%s)" % [BODY_H, v[0]])
	else:
		_fail("portão contornável: esperava 1 violação de seal, veio %s" % str(v))

# O MODELO tem de descrever o que `build()` realmente constrói. Sem isto o gate
# aprova uma geometria que a peça não monta — a falha que ele existe para impedir.
# A fase entra como script puro (sem a árvore): `_ready` não roda, mas
# `_floor_seg`/`_solid_block`/`_zone_tile_path` são os DE VERDADE.
func _test_built_geometry_matches_model() -> void:
	for subj: Dictionary in _subjects():
		var spec: Dictionary = subj["spec"]
		var stage: Node2D = (subj["script"] as GDScript).new()
		SecretAlcove.build(stage, spec["zone"], spec["x_in"], spec["x_end"],
			spec["gate"], spec["required"], spec["gate_script"])
		var g := SecretAlcove.geometry(spec["x_in"], spec["x_end"])
		var names := SecretAlcove.node_names(spec["zone"], spec["x_in"], spec["x_end"], spec["gate"])
		var ok := true
		for s: Dictionary in g["solids"]:
			ok = _expect_rect(stage, names[s["name"]], s["rect"], subj["name"]) and ok
		ok = _expect_rect(stage, spec["gate"], g["gate_rect"], subj["name"]) and ok
		var gate := stage.get_node_or_null(spec["gate"])
		if gate == null or not gate.has_signal("gate_destroyed"):
			_fail("%s: portão sem o sinal gate_destroyed" % subj["name"]); ok = false
		elif gate.get("required_ability") != spec["required"]:
			_fail("%s: portão exige '%s', spec diz '%s'"
				% [subj["name"], gate.get("required_ability"), spec["required"]]); ok = false
		if stage.get_node_or_null("%sCover" % spec["gate"]) == null:
			_fail("%s: alcova sem cobertura (o segredo ficaria à vista)" % subj["name"]); ok = false
		if ok:
			print("PASS: %s — geometria construída bate com o modelo" % subj["name"])
		stage.free()

# GEOMETRIA CERTA NÃO É PORTÃO FUNCIONANDO. Um portão cujo detector não está
# ligado a nada é INDESTRUTÍVEL: o prêmio da fase fica inalcançável, nada erra em
# tempo de jogo, e o bot não vê (o portão some sob `DebugBoot.bot_enabled`). Foi
# o que aconteceu com a fase 04 quando `build()` montava o detector DEPOIS do
# `add_child`: o `_ready` do `ice_gate` só liga o sinal se o detector já existir.
# Este teste é a única prova automatizada de que o portão abre.
func _test_built_gate_is_destructible() -> void:
	var saved_abilities: Array[String] = GameManager.boss_abilities_unlocked.duplicate()
	for subj: Dictionary in _subjects():
		var spec: Dictionary = subj["spec"]
		var stage: Node2D = (subj["script"] as GDScript).new()
		SecretAlcove.build(stage, spec["zone"], spec["x_in"], spec["x_end"],
			spec["gate"], spec["required"], spec["gate_script"])
		var gate := stage.get_node_or_null(spec["gate"]) as StaticBody2D
		if gate == null:
			_fail("%s: portão não foi construído" % subj["name"])
			stage.free()
			continue
		var det := gate.get_node_or_null("HitDetector") as Area2D
		if det == null:
			_fail("%s: portão sem HitDetector" % subj["name"])
			stage.free()
			continue
		var conns := det.area_entered.get_connections().size()
		if conns != 1:
			_fail("%s: HitDetector com %d ligações em area_entered (esperado 1) — portão indestrutível"
				% [subj["name"], conns])
		if det.collision_mask != SecretAlcove.PROJECTILE_LAYER:
			_fail("%s: HitDetector na máscara %d, projéteis do player estão na %d"
				% [subj["name"], det.collision_mask, SecretAlcove.PROJECTILE_LAYER])
		# Ponta a ponta: habilidade desbloqueada + projétil daquela habilidade no
		# detector ⇒ o portão emite gate_destroyed e some.
		GameManager.unlock_ability(spec["required"])
		var opened := [false]
		gate.connect("gate_destroyed", func() -> void: opened[0] = true)
		var shot := _StubProjectile.new()
		shot.source_id = spec["required"]
		det.area_entered.emit(shot)
		if opened[0] and gate.is_queued_for_deletion():
			print("PASS: %s — portão abre com a habilidade '%s' (detector ligado)"
				% [subj["name"], spec["required"]])
		else:
			_fail("%s: projétil de '%s' no detector não abriu o portão (emitiu=%s, sumiu=%s)"
				% [subj["name"], spec["required"], opened[0], gate.is_queued_for_deletion()])
		shot.free()
		stage.free()
	GameManager.boss_abilities_unlocked = saved_abilities

func _expect_rect(stage: Node2D, node_name: String, want: Rect2, subj: String) -> bool:
	var node := stage.get_node_or_null(node_name) as CollisionObject2D
	if node == null:
		_fail("%s: %s não foi construído" % [subj, node_name])
		return false
	var cs := node.get_child(0) as CollisionShape2D
	if cs == null or not (cs.shape is RectangleShape2D):
		_fail("%s: %s sem RectangleShape2D" % [subj, node_name])
		return false
	var size: Vector2 = (cs.shape as RectangleShape2D).size
	var center: Vector2 = node.position + cs.position
	var got := Rect2(center - size * 0.5, size)
	if not got.position.is_equal_approx(want.position) or not got.size.is_equal_approx(want.size):
		_fail("%s: %s em %s, modelo diz %s" % [subj, node_name, got, want])
		return false
	return true

# ─── Utilitários dos testes negativos ─────────────────────────────────────────

func _solid_rect(g: Dictionary, n: String) -> Rect2:
	for s: Dictionary in g["solids"]:
		if s["name"] == n:
			return s["rect"]
	_fail("sólido '%s' não existe na geometria" % n)
	return Rect2()

func _set_solid(g: Dictionary, n: String, r: Rect2) -> void:
	for s: Dictionary in g["solids"]:
		if s["name"] == n:
			s["rect"] = r
			return
	_fail("sólido '%s' não existe na geometria" % n)

func _count(violations: Array[String], prefix: String) -> int:
	var n := 0
	for msg: String in violations:
		if msg.begins_with(prefix):
			n += 1
	return n
