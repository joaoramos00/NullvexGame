class_name SecretAlcove
extends RefCounted
# ALCOVA DE PORTÃO — peça única e verificada.
#
# Câmara sob o piso que guarda o prêmio OPCIONAL da fase (1UP, sub-tank), selada
# por um portão que só a habilidade certa abre. A alcova nunca esconde saída,
# checkpoint nem arena: o caminho da fase segue inteiro por cima dela.
#
# POR QUE ISTO É UMA PEÇA SÓ: a alcova nasceu copiada à mão em três fases, com
# duas assinaturas, e a cópia carregou junto um soft-lock — a porta de saída
# media 32px de vão para um corpo de 80px, e como não há hazard lá dentro o
# jogador nem morria para escapar. Não dá para achar isso com o bot: tanto
# `AbilityGate` quanto `ice_gate` somem sob `DebugBoot.bot_enabled`, então a
# corrida de bot entra na alcova sem portão e sai por cima, sem nunca exercitar
# a saída do jogador. O gate é `tests/test_secret_alcove.gd`.
#
# GEOMETRIA (relativa a `x_in`, com FLOOR_Y = 800 — a da fase 03 pós-correção):
#
#            x_in   +64                         x_end-64  x_end
#   800 ──────┐      ╔════ laje 800..832 ═══════════╗╔═══════╗
#             │ cº   ╚═══════════════════════════════╝║ selo  ║
#   864 ══╗   ├──────┐                                ║ 800.. ║
#   piso  ║ portão   │   interior (vão livre 96px)     ║  992  ║
#   entr. ║ 864..928 │                                ║       ║
#   928 ══╩══════════╧════════ chão da alcova ════════╩═══════╝
#
#  · `cº` = COLUNA DO PORTÃO, sem laje em cima. É a fuga: dos pés em 928 o pulo
#    medido (117.6px) leva os pés a 810, abaixo do topo do piso de entrada (864),
#    e o alcance horizontal (196px) cobre os 64px até a borda. Pôr laje aqui é
#    exatamente o soft-lock antigo.
#  · laje de 32px ⇒ vão livre de 96px sob ela (928−832) para um corpo de 80px.
#  · o vão entre o topo do portão (864) e a base da laje (832) mede 32px: menos
#    que o corpo, então NÃO dá para entrar por cima do portão.
#  · todos os topos ≡ 32 (mod 64).
#
# USO (a fase declara a alcova numa const e CONSTRÓI dessa const — é a mesma
# tabela que o teste lê):
#
#   const SECRET_ALCOVES := [
#       {"zone": "z1", "x_in": 3100.0, "x_end": 3400.0,
#        "gate": "Z1_TerragorGate", "required": "terragor",
#        "entry_top": FLOOR_Y + 64.0, "gate_script": null},
#   ]
#   ...
#   _floor_seg("Z1", 2900.0, 3100.0, a["entry_top"])   # catch do poço = entrada
#   SecretAlcove.build(self, a["zone"], a["x_in"], a["x_end"], a["gate"],
#       a["required"], a["gate_script"])
#
# `gate_script` = null ⇒ `AbilityGate` (só abre com o projétil DAQUELA habilidade).
# Um script ⇒ portão legado `stages/stage_02/ice_gate.gd` (abre com qualquer tiro
# desde que a habilidade esteja desbloqueada) — as fases 02 e 04 seguem nele de
# propósito: a geometria é compartilhada, o comportamento do portão não muda.

const _COVER := preload("res://stages/secret_cover.gd")

const FLOOR_Y       := 800.0    # topo do piso da fase (as fases 02-04 usam 800)
const COLUMN_W      := 64.0     # coluna do portão, sem laje em cima
const SEAL_W        := 64.0     # selo no fim do vão
const ROOF_T        := 32.0     # espessura da laje de teto
const FLOOR_DY      := 128.0    # chão da alcova = FLOOR_Y + 128
const GATE_DY       := 64.0     # topo do portão = FLOOR_Y + 64
const GATE_SIZE     := Vector2(64.0, 64.0)
const DETECTOR_SIZE := Vector2(192.0, 192.0)
const PROJECTILE_LAYER := 8     # layer dos projéteis do player

## Geometria da alcova, em coordenadas de mundo. É a ÚNICA fonte: `build()`
## constrói daqui e `tests/test_secret_alcove.gd` mede daqui.
## `solids` = [{name, rect}] (nomes dos nós construídos: `node_names`); `walk_x` = faixa de x caminhável (x do chão,
## sem o selo); `gate_rect` = retângulo do portão.
## `floor_y` é USADO dentro da função (alimenta `floor_top`, `gate_rect`,
## `cover_rect` e os sólidos), mas TODO chamador usa o default e nenhum deve passar
## outro valor: o resto da peça assume piso em y800 (`FLOOR_Y`). Passar outro
## valor é NÃO SUPORTADO e produz uma alcova que `tests/test_secret_alcove.gd` não
## cobre. A altura do piso não é configurável — é o mesmo limite que obrigou a
## alcova da fase 05 a ficar na Z1, antes da subida (só a Z1 tem piso em y800).
static func geometry(x_in: float, x_end: float, floor_y: float = FLOOR_Y) -> Dictionary:
	var floor_top := floor_y + FLOOR_DY
	return {
		"x_in": x_in,
		"x_end": x_end,
		"floor_top": floor_top,
		"walk_x": Vector2(x_in, x_end - SEAL_W),
		"gate_rect": Rect2(x_in, floor_y + GATE_DY, GATE_SIZE.x, GATE_SIZE.y),
		"cover_rect": Rect2(x_in + COLUMN_W, floor_y + ROOF_T,
			x_end - x_in - COLUMN_W - SEAL_W, floor_top - floor_y - ROOF_T),
		"solids": [
			# Laje de teto: começa em x_in+COLUMN_W — a coluna do portão fica ABERTA.
			{"name": "roof",
			 "rect": Rect2(x_in + COLUMN_W, floor_y, x_end - x_in - COLUMN_W, ROOF_T)},
			{"name": "floor",
			 "rect": Rect2(x_in, floor_top, x_end - x_in, 64.0)},
			{"name": "seal",
			 "rect": Rect2(x_end - SEAL_W, floor_y, SEAL_W, 192.0)},
		],
	}

## Monta a alcova em `stage` (um script de cena que estenda `stages/stage_scene.gd`:
## usa os `_floor_seg`/`_solid_block`/`_zone_tile_path` DELE, para o desenho sair
## igual ao do resto da fase). Devolve o portão, já no grupo "ability_gate" quando
## é `AbilityGate`.
static func build(stage: Node2D, zone: String, x_in: float, x_end: float,
		gate_name: String, required: String, gate_script: Script = null) -> StaticBody2D:
	var g := geometry(x_in, x_end)
	var names := _node_names(zone, g, gate_name)

	var roof: Rect2 = _rect_of(g, "roof")
	stage.call("_solid_block", zone, names["roof"],
		roof.get_center().x, roof.get_center().y, roof.size.x, roof.size.y)
	for key: String in ["floor", "seal"]:
		var r: Rect2 = _rect_of(g, key)
		stage.call("_floor_seg", zone, r.position.x, r.end.x, r.position.y,
			int(r.size.y / 64.0))

	# ORDEM IMPORTA: o portão só entra na árvore DEPOIS de ter corpo, detector e
	# shapes. `ice_gate.gd` (fases 02/04) só liga `area_entered` se o HitDetector
	# JÁ existir no `_ready` — e `add_child` dispara `_ready` na hora. Montar o
	# detector depois do add_child deixava o portão da fase 04 INDESTRUTÍVEL
	# (detector sem ninguém escutando, prêmio inalcançável) com a geometria
	# perfeita. `_wire_detector` ainda liga explicitamente, para a ligação não
	# depender de QUANDO o nó entra na árvore (é o que o teste consegue medir).
	var gate := _make_gate(stage, gate_name, required, gate_script)
	var gr: Rect2 = g["gate_rect"]
	gate.position = gr.get_center()
	gate.set("size", gr.size)
	_fit_rect_shape(gate, gr.size)
	_wire_detector(gate)
	gate.set_meta("lava_override", stage.call("_zone_tile_path", zone))
	if gate.get_parent() == null:
		stage.add_child(gate)

	# Cobertura: rocha desenhada sobre o interior até o portão cair (senão o
	# "segredo" fica à vista pela abertura da coluna).
	var cover: Node2D = _COVER.new()
	cover.name = "%sCover" % gate_name
	cover.set("tex", stage.call("_cached_override_tex", stage.call("_zone_tile_path", zone)))
	cover.z_index = 7
	cover.set("rects", [g["cover_rect"]])
	stage.add_child(cover)
	gate.connect("gate_destroyed", func() -> void:
		if is_instance_valid(cover):
			cover.queue_free())
	return gate

## Nomes dos nós construídos, na convenção de `_floor_seg`/`_solid_block` da fase
## (é por eles que o teste encontra a geometria construída).
static func _node_names(zone: String, g: Dictionary, gate_name: String) -> Dictionary:
	return {
		"roof": "%s_Roof" % gate_name,
		"floor": "%s_Floor_%d" % [zone, int((_rect_of(g, "floor") as Rect2).position.x)],
		"seal": "%s_Floor_%d" % [zone, int((_rect_of(g, "seal") as Rect2).position.x)],
	}

## Mesmos nomes, para quem mede de fora (o teste).
static func node_names(zone: String, x_in: float, x_end: float, gate_name: String) -> Dictionary:
	return _node_names(zone, geometry(x_in, x_end), gate_name)

# O portão pode já existir como nó da .tscn da fase (caso da 02, que o traz com o
# script e o `required_ability` do editor): reaproveitar preserva o comportamento
# dele, só a geometria passa a vir daqui.
static func _make_gate(stage: Node2D, gate_name: String, required: String,
		gate_script: Script) -> StaticBody2D:
	var gate := stage.get_node_or_null(gate_name) as StaticBody2D
	if gate == null:
		if gate_script == null:
			gate = AbilityGate.new()
		else:
			gate = StaticBody2D.new()
			gate.set_script(gate_script)
		gate.name = gate_name
		# SEM add_child aqui: quem constrói termina o nó antes de pôr na árvore.
	gate.set("required_ability", required)
	gate.collision_layer = 1
	gate.collision_mask = 0
	return gate

## Detector de projétil do portão: Area2D "HitDetector" na máscara dos projéteis
## do player, com shape próprio, LIGADO ao `_on_hit` do portão. A ligação é feita
## aqui (e não só no `_ready` do portão) porque um portão sem ela é um portão
## indestrutível — prêmio da fase inalcançável, sem erro nenhum em tempo de jogo,
## e invisível para o bot (o portão some sob `DebugBoot.bot_enabled`).
static func _wire_detector(gate: StaticBody2D) -> void:
	var det := gate.get_node_or_null("HitDetector") as Area2D
	if det == null:
		det = Area2D.new()
		det.name = "HitDetector"
		gate.add_child(det)
	det.collision_layer = 0
	det.collision_mask = PROJECTILE_LAYER
	det.position = Vector2.ZERO
	_fit_rect_shape(det, DETECTOR_SIZE)
	if not gate.has_method("_on_hit"):
		push_error("SecretAlcove: portão %s sem _on_hit — não há como destruí-lo" % gate.name)
		return
	var cb := Callable(gate, "_on_hit")
	if not det.area_entered.is_connected(cb):
		det.area_entered.connect(cb)

# Shape SEMPRE novo: a .tscn da fase 02 compartilha um RectangleShape2D entre o
# corpo e o detector dos dois portões — mutar o shape mexeria nos dois.
static func _fit_rect_shape(owner_node: CollisionObject2D, size: Vector2) -> void:
	var cs := owner_node.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null:
		cs = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		owner_node.add_child(cs)
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	cs.position = Vector2.ZERO

static func _rect_of(g: Dictionary, n: String) -> Rect2:
	for s: Dictionary in g["solids"]:
		if s["name"] == n:
			return s["rect"]
	push_error("SecretAlcove: sólido '%s' não existe na geometria" % n)
	return Rect2()
