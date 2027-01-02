extends Node2D

const ZAEL_SCENE := preload("res://characters/ranged/zael.tscn")
const NYXAL_SCENE := preload("res://characters/ranged/nyxal/nyxal.tscn")

const _TS     := 64   # tamanho de destino no mundo (game units)
const _SRC_TS := 32   # LEGADO: célula de 32px (lava, vidro, efeitos que seguem em 128×128)
# Meia célula NO MUNDO. Era escrita como `_SRC_TS` porque os dois valiam 32; os
# tilesets V06 (célula de origem 64px) separaram os papéis. Ver stages/tile_atlas.gd.
const _HALF   := TileAtlas.WORLD_HALF

@export var platform_color: Color = Color(0.35, 0.35, 0.35)

var _player: CharacterBase
var _cam_ctrl: CameraController = null
var _zone_tilesets: Array[Texture2D] = []
# Override textures must be held by a persistent strong reference. Loading them
# per-frame inside _draw() drops the reference each frame; on web (WebGL2) the
# GPU re-upload can't keep up with that churn and the texture renders pure white.
var _override_tex_cache: Dictionary = {}
# Encaixes: catálogo (TerrainLinks) e o mapa célula→lados, montado uma vez.
var _links: TerrainLinks = null
var _link_sides: Dictionary = {}       # Vector2i(célula de mundo) → {"R": true, ...}
var _link_conflicts: Array = []        # células com mais de um lado (não tratadas)
var _link_unaligned: Array = []        # peças fora da grade de 64 (sem junta)
var _links_enabled: bool = true        # desligável para comparação A/B
var _link_hits: int = 0                # variantes entregues ao desenho (diagnóstico)
var _zone_min: float = 0.0
var _zone_max: float = 1.0
var _zone_use_y: bool = false
# Retângulo do backdrop (fundo branco temporário): calculado UMA VEZ, cobrindo toda a
# extensão da fase com margem generosa. Fixo (não acompanha a câmera por frame) — um
# rect recalculado a cada _process a partir de _cam_visible_rect ficava 1 frame
# dessincronizado do que a GPU efetivamente renderizava, deixando frestas escuras
# (o frame anterior "vazando") ao mover a câmera rápido. Mesmo padrão do fundo de
# debug de stage_00 (_draw_background: rect grande fixo cobrindo a fase inteira).
var _bg_rect := Rect2()
var _bg_rect_ready := false

func _ready() -> void:
	if StageManager.current_stage_id < 0:
		GameManager.reset()
		GameManager.set_active_character("nyxal")
	GameManager.refill_all_ability_ammo()
	_player = _spawn_player()
	_cam_ctrl = CameraController.new()
	_cam_ctrl.setup(_player, $Camera2D)
	for child in get_children():
		if DebugBoot.no_enemies and (child is EnemyBase or child is BossBase):
			child.queue_free()
			continue
		if child is BossBase:
			child.player = _player
			$HUD.connect_to_boss(child)
			child.boss_aggro.connect(func():
				_player.velocity = Vector2.ZERO
				_player.process_mode = Node.PROCESS_MODE_DISABLED)
			child.boss_intro_ended.connect(func():
				_player.process_mode = Node.PROCESS_MODE_INHERIT)
	# As fases chamam `super._ready()` ANTES de montar o próprio terreno (pisos,
	# alcovas, portões), então montar o mapa aqui o montaria numa árvore vazia —
	# foi o que fez a primeira versão reportar zero junta em todas as 12 fases.
	# `call_deferred` o joga para o fim do quadro, com tudo já no lugar.
	_build_terrain_links.call_deferred()
	_maybe_spawn_bot()
	$StageController.setup(_player)
	$HUD.connect_to_player(_player)
	StageManager.spawn_position = $PlayerSpawn.global_position
	_apply_debug_zone_spawn()
	# No modo bot, câmera mais afastada p/ enxergar o layout ao calibrar o caminho.
	$Camera2D.zoom = Vector2(1.3, 1.3) if DebugBoot.bot_enabled else Vector2(2.0, 2.0)
	AudioManager.play_bgm(AudioLibrary.get_stage_bgm(StageManager.current_stage_id))
	# Deferido de propósito: as subclasses constroem a geometria da fase DEPOIS de
	# `super._ready()` (stage_02 só cria o Poço de Gelo em `_build_zone4()`), então
	# medir aqui enxergaria apenas o que veio da .tscn. Era por isso que o fundo do
	# Poço de Gelo (base em y2080, checkpoint 3 em y1952) ficava ABAIXO do kill_y
	# calculado — 1760 — e matava quem descesse. O deferido roda ao fim do frame,
	# com a fase inteira montada.
	_apply_kill_plane.call_deferred()
	_load_zone_data()
	queue_redraw()

func _apply_kill_plane() -> void:
	if not is_instance_valid(_player):
		return
	# The kill plane must sit below the level's lowest floor. A fixed value would
	# kill the player on legitimately low platforms (e.g. the vertical shaft in
	# stage 01, whose ShaftP3 at y=1700 fell below the old hardcoded KILL_Y=1500).
	var lowest: float = -INF
	for child in get_children():
		if not (child is StaticBody2D or child is AnimatableBody2D):
			continue
		for sc in (child as Node).get_children():
			if sc is CollisionShape2D and (sc as CollisionShape2D).shape is RectangleShape2D:
				var size: Vector2 = ((sc as CollisionShape2D).shape as RectangleShape2D).size
				var bottom: float = (child as Node2D).position.y + (sc as Node2D).position.y + size.y * 0.5
				lowest = maxf(lowest, bottom)
	if lowest > -INF:
		_player.kill_y = maxf(CharacterBase.KILL_Y, lowest + 600.0)

func _process(delta: float) -> void:
	if is_instance_valid(_player) and _cam_ctrl != null:
		_cam_ctrl.update(delta)
		$Camera2D.global_position = Vector2(_cam_ctrl.target_x, _cam_ctrl.target_y)
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	# `is_action_just_pressed` NAO existe em InputEvent (so em Input): a chamada
	# errava em todo evento, inclusive movimento de mouse, e ESC nunca pausava.
	# `is_action_pressed` ja ignora repeticao de tecla, que e o que se queria.
	if event.is_action_pressed("pause"):
		$PauseMenu.toggle_pause()

func _spawn_player() -> CharacterBase:
	var scene: PackedScene
	match GameManager.active_character:
		"zael": scene = ZAEL_SCENE
		_:      scene = NYXAL_SCENE
	var p: CharacterBase = scene.instantiate()
	p.global_position = $PlayerSpawn.global_position
	add_child(p)
	# As portas de checkpoint (CorridorSection) abrem via TriggerArea que checa
	# is_in_group("player"); sem este grupo a porta nunca abre (bug stage 01).
	p.add_to_group("player")
	return p

func _load_zone_data() -> void:
	_zone_tilesets.clear()
	var id := StageManager.current_stage_id
	if id < 1 or id > 8:
		return
	for z in range(1, 5):
		var path := "res://stages/stage_%02d/Stage_%02dT_z%d.png" % [id, id, z]
		_zone_tilesets.append(load(path) as Texture2D if ResourceLoader.exists(path) else null)
	if _zone_tilesets.is_empty():
		return
	var min_x: float = INF
	var max_x: float = -INF
	var min_y: float = INF
	var max_y: float = -INF
	for child in get_children():
		if not child is StaticBody2D:
			continue
		var p: Vector2 = (child as Node2D).position
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
	_zone_use_y = (max_y - min_y) > (max_x - min_x)
	_zone_min = min_y if _zone_use_y else min_x
	_zone_max = max_y if _zone_use_y else max_x

func _get_zone_tileset(center: Vector2) -> Texture2D:
	if _zone_tilesets.is_empty():
		return null
	var span := _zone_max - _zone_min
	if span <= 0.0:
		return _zone_tilesets[0]  # may be null — caller handles it
	var t := (center.y - _zone_min) / span if _zone_use_y else (center.x - _zone_min) / span
	var idx := mini(maxi(0, int(t * _zone_tilesets.size())), _zone_tilesets.size() - 1)
	return _zone_tilesets[idx]  # may be null — caller handles it

func _cached_override_tex(path: String) -> Texture2D:
	if _override_tex_cache.has(path):
		return _override_tex_cache[path]
	var t: Texture2D = (load(path) as Texture2D) if ResourceLoader.exists(path) else null
	_override_tex_cache[path] = t
	return t

# Calcula UMA VEZ o retângulo do backdrop cobrindo toda a extensão construída da
# fase (com margem). Chamado lazy no primeiro _draw() — nesse ponto todos os nós
# dinâmicos (zonas construídas em _ready() de stage_01_scene.gd) já existem.
func _compute_bg_rect() -> void:
	_bg_rect_ready = true
	var min_x: float = INF
	var max_x: float = -INF
	var min_y: float = INF
	var max_y: float = -INF
	for child in get_children():
		if not (child is StaticBody2D or child is AnimatableBody2D or child is Area2D):
			continue
		var p: Vector2 = (child as Node2D).position
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
	if min_x == INF:
		return
	const PAD := 1000.0
	_bg_rect = Rect2(min_x - PAD, min_y - PAD, (max_x - min_x) + PAD * 2.0, (max_y - min_y) + PAD * 2.0)

func _draw() -> void:
	# Backdrop: fundo branco liso (temporário — substitui o preenchimento por
	# tileset). Elimina o vazio preto fora das paredes (shaft, laterais de
	# corredores, etc.). Ativo apenas para fases 1-8 (que têm zone_tilesets
	# carregados, usado só como sinal de que o backdrop deve existir).
	if not _zone_tilesets.is_empty():
		if not _bg_rect_ready:
			_compute_bg_rect()
		if _bg_rect.size.x > 0.0:
			draw_rect(_bg_rect, Color.WHITE)
	for child in get_children():
		if not child is StaticBody2D:
			continue
		if child.has_meta("skip_base_draw"):
			continue   # desenhado por um render dedicado (ex.: sala do boss unificada)
		if child.has_meta("fp_params"):
			_draw_fp_node(child)   # peça piso+plataforma (heightfield) — desenho próprio
			continue
		for shape_child in child.get_children():
			if not shape_child is CollisionShape2D:
				continue
			if not shape_child.shape is RectangleShape2D:
				continue
			var size: Vector2 = (shape_child.shape as RectangleShape2D).size
			var center: Vector2 = (child as Node2D).position + (shape_child as Node2D).position
			var rect := Rect2(center - size * 0.5, size)
			var tex: Texture2D = null
			var mode := "lava"   # default: estático sem meta = poça/floor de lava
			if child.has_meta("lava_override"):
				# textura custom desenhada como LAVA (topo tile (3,0) + corpo (2,1))
				tex = _cached_override_tex(child.get_meta("lava_override"))
				mode = "lava"
			elif child.has_meta("tileset_override"):
				tex = _cached_override_tex(child.get_meta("tileset_override"))
				mode = "fill"
			elif child.has_meta("platform_override"):
				tex = _cached_override_tex(child.get_meta("platform_override"))
				mode = "platform"
			if tex == null:
				tex = _get_zone_tileset(center)
			if tex != null:
				match mode:
					"fill":     _draw_fill_tiles(rect, tex)
					"platform": _draw_platform_tiles(rect, tex)
					_:          _draw_lava_tiles(rect, tex, child.get_meta("floor_holes", PackedFloat32Array()), child.get_meta("lava_skip_holes", PackedFloat32Array()))
			else:
				draw_rect(rect, platform_color)

# ─── Encaixes entre terrenos (terrain_links) ─────────────────────────────────
# Quando duas peças de MATERIAIS DIFERENTES se tocam, a célula de cada lado da
# divisão troca de textura pela variante de junta: A.R na última coluna de A e
# B.L na primeira de B (horizontal), A.D e B.U (vertical). A variante é a folha
# inteira — só a textura muda, o índice da célula e o destino continuam iguais.
#
# Estes quatro ganchos são o ÚNICO ponto onde isso entra no desenho. Cada um
# devolve a textura a usar naquela célula: a base, quando não há junta.
# O mapa de contatos é montado uma vez por fase (_build_terrain_links), nunca
# varrido por quadro.

func _lava_tex(tex: Texture2D, cell: Vector2i, dx: float, dy: float) -> Texture2D:
	return _linked_tex(tex, cell, dx, dy)

func _fill_tex(tex: Texture2D, dx: float, dy: float) -> Texture2D:
	return _linked_tex(tex, Vector2i(2, 1), dx, dy)

func _platform_tex(tex: Texture2D, cell: Vector2i, dx: float, dy: float) -> Texture2D:
	return _linked_tex(tex, cell, dx, dy)

func _room_tex(tex: Texture2D, cell: Vector2i, dx: float, dy: float) -> Texture2D:
	return _linked_tex(tex, cell, dx, dy)

func _fp_tex(tex: Texture2D, cell: Vector2i, dx: float, dy: float) -> Texture2D:
	return _linked_tex(tex, cell, dx, dy)

## Resolve a textura de uma célula desenhada em (dx,dy): devolve a variante de
## junta quando aquela célula fica na divisa com outro material, senão a base.
func _linked_tex(tex: Texture2D, _cell: Vector2i, dx: float, dy: float) -> Texture2D:
	if not _links_enabled:
		return tex
	if _links == null or _link_sides.is_empty():
		return tex
	# Busca tolerante a meia célula. Nas colunas de BORDA — que é onde toda junta
	# vive — os desenhistas empurram `dx` em ±32 para fechar o gap-fill, então a
	# posição que chega aqui não é a origem da célula que o mapa marcou. Exigir
	# igualdade exata fazia o mapa reportar 21 juntas na fase 09 enquanto a tela
	# não mudava um pixel.
	var entry: Dictionary = {}
	for off: float in [0.0, -_HALF, _HALF]:
		entry = _link_sides.get(Vector2i(roundi(dx + off), roundi(dy)), {})
		if not entry.is_empty():
			break
	if entry.is_empty():
		return tex
	# Uma célula só pode receber UMA variante. Quando o contato é em T, cruzado
	# ou pede dois lados ao mesmo tempo, o pacote não cobre o caso: fica a base
	# dos dois lados e a ocorrência vai para o relatório (_link_conflicts).
	if entry.size() > 1:
		return tex
	var side: String = entry.keys()[0]
	var variant := _links.variant(tex, side)
	if variant != null:
		_link_hits += 1   # contador simples; nada de formatar string por tile
		return variant
	return tex

## Monta o mapa de juntas entre terrenos DIFERENTES, uma vez por fase.
##
## O modelo é POR PEÇA, não por uma grade global do mundo: a regra do pacote é
## "A.R na última coluna de A, B.L na primeira coluna de B". Uma primeira versão
## deste código exigia que as peças caíssem numa grade de 64 alinhada em zero e
## por isso não achava junta NENHUMA — os pisos das fases não vivem nessa grade
## (os topos ficam em ≡32 mod 64 e os x saem de posições arbitrárias). O que
## importa é a borda COMPARTILHADA entre duas peças, não onde ela cai no mundo.
##
## A chave do mapa é a posição exata de DESENHO da célula, que é o que
## `_linked_tex` tem em mãos na hora de recortar.
func _build_terrain_links() -> void:
	_link_sides.clear()
	_link_conflicts.clear()
	_link_unaligned.clear()
	var pieces := _terrain_pieces()
	if pieces.size() < 2:
		return
	if _links == null:
		_links = TerrainLinks.new()
	const EPS := 1.0
	for i in pieces.size():
		for j in range(i + 1, pieces.size()):
			var a: Dictionary = pieces[i]
			var b: Dictionary = pieces[j]
			if TerrainLinks.material_id(a["tex"]) == TerrainLinks.material_id(b["tex"]):
				continue      # mesmo material: base dos dois lados
			if not (_links.has_links(a["tex"]) and _links.has_links(b["tex"])):
				continue      # legado (vidro, lava) não tem variante de junta
			var ra: Rect2 = a["rect"]
			var rb: Rect2 = b["rect"]
			# horizontal: quem está à esquerda recebe R, quem está à direita, L
			if absf(ra.end.x - rb.position.x) < EPS:
				_link_column(a, b, ra, rb, true)
			elif absf(rb.end.x - ra.position.x) < EPS:
				_link_column(b, a, rb, ra, true)
			# vertical: quem está em cima recebe D, quem está embaixo, U
			elif absf(ra.end.y - rb.position.y) < EPS:
				_link_column(a, b, ra, rb, false)
			elif absf(rb.end.y - ra.position.y) < EPS:
				_link_column(b, a, rb, ra, false)
	for child in get_children():
		if child is CorridorSection:
			(child as CorridorSection).set_link_resolver(terrain_link_variant)
	# O mapa é montado em `call_deferred`, ou seja DEPOIS do primeiro `_draw()`.
	# Sem repintar aqui, a fase inteira fica desenhada com o mapa vazio e a junta
	# nunca aparece — mesmo com mapa correto, gancho correto e variante correta.
	queue_redraw()

## Marca a junta entre `first` (esquerda/cima) e `second` (direita/baixo), só na
## faixa onde as duas peças realmente se sobrepõem no outro eixo — contato
## parcial não vira junta na extensão inteira.
func _link_column(first: Dictionary, second: Dictionary, rf: Rect2, rs: Rect2,
		horizontal: bool) -> void:
	var lo: float
	var hi: float
	if horizontal:
		lo = maxf(rf.position.y, rs.position.y)
		hi = minf(rf.end.y, rs.end.y)
	else:
		lo = maxf(rf.position.x, rs.position.x)
		hi = minf(rf.end.x, rs.end.x)
	if hi - lo <= 1.0:
		return        # só encostam de quina: não é contato
	var sides := ["R", "L"] if horizontal else ["D", "U"]
	_mark_edge(first, rf, sides[0], lo, hi, horizontal, true)
	_mark_edge(second, rs, sides[1], lo, hi, horizontal, false)

## Marca as células de borda de uma peça. `last` escolhe a borda: a última
## coluna/linha (lado que encosta no vizinho da direita/baixo) ou a primeira.
func _mark_edge(piece: Dictionary, rect: Rect2, side: String, lo: float, hi: float,
		horizontal: bool, last: bool) -> void:
	for cell: Dictionary in _piece_cells(piece, rect):
		var dx: float = cell["dx"]
		var dy: float = cell["dy"]
		var on_edge: bool
		if horizontal:
			on_edge = (cell["col"] == cell["cols"] - 1) if last else (cell["col"] == 0)
			if not on_edge or dy + _TS <= lo or dy >= hi:
				continue
		else:
			on_edge = (cell["row"] == cell["rows"] - 1) if last else (cell["row"] == 0)
			if not on_edge or dx + _TS <= lo or dx >= hi:
				continue
		_mark_link(Vector2i(roundi(dx), roundi(dy)), side)

## Células desenhadas de uma peça, com a posição EXATA que o desenhista usa.
func _piece_cells(piece: Dictionary, rect: Rect2) -> Array:
	var shifted: bool = piece["shifted"]
	var min_rows: int = piece["min_rows"]
	var cols := ceili(rect.size.x / _TS)
	var phys_rows := ceili(rect.size.y / _TS)
	# Espelha o desenhista: com deslocamento, `phys_rows + 1` (acima). Se
	# divergir, o mapa de juntas marca celulas que ninguem desenha.
	var rows := (maxi(phys_rows + 1, min_rows if phys_rows >= 2 else 0)
		if shifted else phys_rows)
	var out: Array = []
	for r in rows:
		for c in cols:
			out.append({
				"col": c, "row": r, "cols": cols, "rows": rows,
				"dx": rect.position.x + c * _TS,
				"dy": rect.position.y + r * _TS - (_HALF if shifted else 0.0),
			})
	return out

## Marca um lado numa célula de desenho. Uma célula só aceita UM lado: contato em
## T, cruzado ou que peça duas variantes ao mesmo tempo não é coberto pelo
## pacote, então fica a base dos dois lados e vai para `_link_conflicts`.
func _mark_link(key: Vector2i, side: String) -> void:
	var entry: Dictionary = _link_sides.get(key, {})
	entry[side] = true
	_link_sides[key] = entry
	if entry.size() > 1 and not _link_conflicts.has(key):
		_link_conflicts.append(key)

## As peças de terreno da fase, com o material e o modo de desenho de cada uma.
## Espelha a varredura de `_draw()`, MAIS o terreno dos corredores.
##
## Os `CorridorSection` são nós próprios, com `_draw` e corpos próprios — não
## filhos `StaticBody2D` da fase. Uma primeira versão só varria `get_children()`
## e por isso não via corredor nenhum; nas fases 09-11, onde TODO contato é
## sala↔corredor, isso dava zero junta. Como o corredor posiciona os corpos por
## `global_position` e fica ele mesmo na origem, local e mundo coincidem.
func _terrain_pieces() -> Array:
	var out: Array = []
	for child in get_children():
		if child is CorridorSection:
			_corridor_pieces(child as CorridorSection, out)
	for child in get_children():
		if not child is StaticBody2D:
			continue
		if child.has_meta("skip_base_draw"):
			continue
		if child.has_meta("fp_params"):
			continue        # heightfield: desenho próprio, fora do escopo da junta
		for shape_child in child.get_children():
			if not shape_child is CollisionShape2D:
				continue
			if not shape_child.shape is RectangleShape2D:
				continue
			var size: Vector2 = (shape_child.shape as RectangleShape2D).size
			var center: Vector2 = (child as Node2D).position + (shape_child as Node2D).position
			var tex := _terrain_tex_of(child, center)
			if tex == null:
				continue
			var shifted := not child.has_meta("tileset_override")
			out.append({
				"rect": Rect2(center - size * 0.5, size),
				"tex": tex,
				"shifted": shifted,
				"min_rows": 7 if shifted else 0,
				"name": String(child.name),
			})
	return out

## Terreno de um corredor: piso, teto e paredes, no tileset do próprio corredor.
## O vidro fica de fora — é legado (128×128), não tem variante de junta.
func _corridor_pieces(corr: CorridorSection, out: Array) -> void:
	if corr.tileset == null:
		return
	for body in corr.get_children():
		if not body is StaticBody2D:
			continue
		if String(body.name).begins_with("Glass"):
			continue
		for sc in body.get_children():
			if not sc is CollisionShape2D or not sc.shape is RectangleShape2D:
				continue
			var size: Vector2 = (sc.shape as RectangleShape2D).size
			var center: Vector2 = (body as Node2D).global_position + (sc as Node2D).position
			out.append({
				"rect": Rect2(center - size * 0.5, size),
				"tex": corr.tileset,
				"shifted": true,
				"min_rows": 0,   # o corredor desenha a altura exata; o fill é à parte
				"name": "%s/%s" % [corr.name, body.name],
			})

## Mesma escolha de material que `_draw()` faz para uma peça.
func _terrain_tex_of(child: Node, center: Vector2) -> Texture2D:
	if child.has_meta("lava_override"):
		return _cached_override_tex(child.get_meta("lava_override"))
	if child.has_meta("tileset_override"):
		return _cached_override_tex(child.get_meta("tileset_override"))
	if child.has_meta("platform_override"):
		return _cached_override_tex(child.get_meta("platform_override"))
	return _get_zone_tileset(center)

## Resolver público: quem desenha o próprio terreno fora desta classe (os
## `CorridorSection`, que são nós com `_draw` próprio) pergunta aqui qual textura
## usar numa célula. Devolve a base quando não há junta.
func terrain_link_variant(tex: Texture2D, dx: float, dy: float) -> Texture2D:
	return _linked_tex(tex, Vector2i.ZERO, dx, dy)

## Liga/desliga as juntas em runtime, para comparação lado a lado (o painel
## imgdebug e as capturas A/B usam isto). Desligado, todo tile volta à base.
func set_terrain_links_enabled(on: bool) -> void:
	_links_enabled = on
	queue_redraw()
	# Os corredores têm `_draw` próprio: sem redesenhá-los, o A/B mostrava a
	# fase alternando e o corredor congelado no primeiro desenho — o que fez a
	# primeira comparação da fase 09 dar diferença ZERO e parecer que a junta
	# não existia.
	for child in get_children():
		if child is CorridorSection:
			(child as CorridorSection).queue_redraw()

func terrain_links_enabled() -> bool:
	return _links_enabled

## Relatório: juntas aplicadas e casos deixados na base.
func terrain_link_report() -> Dictionary:
	return {
		"pieces": _terrain_pieces().size(),
		"cells_with_link": _link_sides.size() - _link_conflicts.size(),
		"conflicts": _link_conflicts.duplicate(),
		"missing_variants": [] if _links == null else _links.missing_variants(),
		"sides": _link_sides.duplicate(),
		"hits": _link_hits,
	}

func _draw_fill_tiles(rect: Rect2, tex: Texture2D) -> void:
	var ts     := _TS
	var cols := ceili(rect.size.x / ts)
	var rows := ceili(rect.size.y / ts)
	for row in rows:
		for col in cols:
			var dx := rect.position.x + col * ts
			var dy := rect.position.y + row * ts
			var dw := minf(ts, rect.position.x + rect.size.x - dx)
			var dh := minf(ts, rect.position.y + rect.size.y - dy)
			# A variante tem de ir no PRIMEIRO argumento (a textura desenhada).
			# Alimentar só o recorte com ela não muda um pixel — foi assim que a
			# primeira versão "aplicou" juntas sem nunca desenhar nenhuma.
			var t_fill := _fill_tex(tex, dx, dy)
			draw_texture_rect_region(t_fill, Rect2(dx, dy, dw, dh),
				TileAtlas.region(t_fill, 2, 1, dw, dh))

func _draw_lava_tiles(rect: Rect2, tex: Texture2D, holes: PackedFloat32Array = PackedFloat32Array(),
		skip_holes: PackedFloat32Array = PackedFloat32Array()) -> void:
	var ts     := _TS
	var cols := ceili(rect.size.x / ts)
	var phys_rows := ceili(rect.size.y / ts)
	# A arte sai em `topo - 32` (a meia celula que poe o pe do jogador no topo da
	# colisao, com os 8px de piso visiveis atras). Logo `phys_rows` linhas de 64
	# terminam em `topo + altura - 32`: SEMPRE 32px acima do fundo da caixa.
	# Dai o `+ 1`, com a ultima linha cortada no fundo da caixa. Isso era mais
	# gritante na peca de UMA celula, que o guarda `phys_rows >= 2` deixava com
	# uma linha so — meia laje de arte para uma caixa inteira — mas a falta de
	# 32px valia para toda peca cujo `rows` nao passava de `phys_rows`.
	var need := phys_rows + 1
	var rows := maxi(need, 7 if phys_rows >= 2 else 0)
	for row in rows:
		for col in cols:
			var dx := rect.position.x + col * ts
			var dy := rect.position.y + row * ts - TileAtlas.WORLD_HALF
			var dh := minf(float(ts), rect.position.y + rect.size.y - dy) \
				if row < need else float(ts)
			var dw := minf(float(ts), rect.position.x + rect.size.x - dx)
			var cxw := dx + ts * 0.5
			# skip_holes: corta a coluna por completo (lava de fundo) → fica VAZIO (fundo da cena).
			if _in_hole(cxw, skip_holes):
				continue
			# Buraco: poço 2×2 no piso. Célula do poço = tile da parede (interior transparente
			# = vazio). Abaixo das 2 linhas, o corpo do piso volta.
			var pit := _pit_tile_at(cxw, row, holes)
			if pit.x >= 0:
				var t_pit := _lava_tex(tex, pit, dx, dy)
				draw_texture_rect_region(t_pit, Rect2(dx, dy, dw, dh),
					TileAtlas.region_v(t_pit, pit, dw, dh))
				continue
			# piso normal: topo (3,0) na primeira linha, corpo (2,1) abaixo
			var cell := Vector2i(3, 0) if row == 0 else Vector2i(2, 1)
			# Gancho de junta. Faltava: este é o caminho que TODO piso das fases
			# 09-11 usa (`lava_override`), então sem ele o mapa reportava 21
			# juntas na fase 09 e a tela não mudava uma única vez.
			var t_cell := _lava_tex(tex, cell, dx, dy)
			draw_texture_rect_region(t_cell, Rect2(dx, dy, dw, dh),
				TileAtlas.region_v(t_cell, cell, dw, dh))

func _in_hole(cxw: float, holes: PackedFloat32Array) -> bool:
	for i in holes.size():
		if absf(cxw - holes[i]) < 64.0:
			return true
	return false

# Tile do poço numa coluna do buraco. Retorna (-1,-1) = não é poço (piso normal);
# senão Vector2i(col,row) do tile no tileset. Poço = só 2 linhas (rows 0-1); abaixo
# volta o corpo do piso (esconde a lava). col esq (cxw<hx): topo (0,0), baixo (2,0) |
# col dir (cxw>=hx): topo (1,3), baixo (1,1).
func _pit_tile_at(cxw: float, row: int, holes: PackedFloat32Array) -> Vector2i:
	if row > 1:
		return Vector2i(-1, -1)
	for i in holes.size():
		if absf(cxw - holes[i]) < 64.0:
			var left := cxw < holes[i]
			if row == 0:
				return Vector2i(0, 0) if left else Vector2i(1, 3)
			return Vector2i(2, 0) if left else Vector2i(1, 1)
	return Vector2i(-1, -1)

func _draw_platform_tiles(rect: Rect2, tex: Texture2D, min_rows: int = 7) -> void:
	var ts     := _TS
	var cols := ceili(rect.size.x / ts)
	var phys_rows := ceili(rect.size.y / ts)
	# A arte sai em `topo - 32` (a meia celula que poe o pe do jogador no topo da
	# colisao, com os 8px de piso visiveis atras). Logo `phys_rows` linhas de 64
	# terminam em `topo + altura - 32`: SEMPRE 32px acima do fundo da caixa.
	# Dai o `+ 1`, com a ultima linha cortada no fundo da caixa. Isso era mais
	# gritante na peca de UMA celula, que o guarda `phys_rows >= 2` deixava com
	# uma linha so — meia laje de arte para uma caixa inteira — mas a falta de
	# 32px valia para toda peca cujo `rows` nao passava de `phys_rows`.
	var need := phys_rows + 1
	var rows := maxi(need, min_rows if phys_rows >= 2 else 0)
	for row in rows:
		for col in cols:
			var tile := _tile_at(col, cols, row, rows)
			var dx := rect.position.x + col * ts
			var dy := rect.position.y + row * ts - TileAtlas.WORLD_HALF
			var dh := minf(float(ts), rect.position.y + rect.size.y - dy) \
				if row < need else float(ts)
			# Meia célula nas pontas tapa a costura entre peças vizinhas.
			# 32 e ts/2 aqui são MUNDO; TileAtlas converte para a origem certa.
			if cols > 1:
				var fill := _gap_fill_tile(row, rows)
				if col == 0:
					dx -= TileAtlas.WORLD_HALF
					draw_texture_rect_region(tex,
						Rect2(rect.position.x + ts / 2.0, dy, ts / 2.0, dh),
						TileAtlas.region_v(tex, fill, ts / 2.0, TileAtlas.WORLD_TS))
				elif col == cols - 1:
					dx += TileAtlas.WORLD_HALF
					draw_texture_rect_region(tex,
						Rect2(rect.position.x + (cols - 1) * ts, dy, ts / 2.0, dh),
						TileAtlas.region_v(tex, fill, ts / 2.0, TileAtlas.WORLD_TS,
							TileAtlas.WORLD_HALF, 0.0))
			var dw := minf(ts, rect.position.x + rect.size.x - dx)
			var t_plat := _platform_tex(tex, tile, dx, dy)
			draw_texture_rect_region(t_plat, Rect2(dx, dy, dw, dh),
				TileAtlas.region_v(t_plat, tile, dw, dh))

func _draw_room_tiles(rect: Rect2, piece_name: String, skip_bottom_corner: bool = false, override_tex: Texture2D = null) -> void:
	var ts     := _TS
	var tex: Texture2D = override_tex if override_tex != null else _get_zone_tileset(rect.get_center())
	if tex == null:
		return
	var base_xs := 0
	var base_ys := 0
	# Deslocamentos de MUNDO (meia célula), não de origem — ver TileAtlas.
	if   piece_name.ends_with("_Floor"):                                      base_ys = -_HALF
	elif piece_name.ends_with("_Ceil"):                                       base_ys =  _HALF
	elif piece_name.ends_with("_Wall_L") or piece_name.ends_with("LWall"):   base_xs =  _HALF
	elif piece_name.ends_with("_Wall_R") or piece_name.ends_with("RWall"):   base_xs = -_HALF
	var cols := ceili(rect.size.x / ts)
	var rows := ceili(rect.size.y / ts)
	for row in rows:
		for col in cols:
			var is_left   := col == cols - 1
			var is_right  := col == 0
			var is_top    := row == rows - 1 and not skip_bottom_corner
			var is_bottom := row == 0
			var tile: Vector2i
			if piece_name.ends_with("_Ceil"):
				# base_ys=+_HALF desloca row=1 para fora do rect (dh=0); só row=0 visível.
				if is_left:        tile = Vector2i(3, 3)   # canto inf-dir
				elif is_right:     tile = Vector2i(0, 2)   # canto inf-esq
				else:              tile = Vector2i(1, 2)   # face de teto
			elif piece_name.ends_with("_Wall_L") or piece_name.ends_with("LWall"):
				if is_bottom:      tile = Vector2i(2, 2)
				elif is_top:       tile = Vector2i(1, 1)
				else:              tile = Vector2i(1, 0)
			elif piece_name.ends_with("_Wall_R") or piece_name.ends_with("RWall"):
				if is_bottom:      tile = Vector2i(3, 1)
				elif is_top:       tile = Vector2i(2, 0)
				else:              tile = Vector2i(3, 2)
			else:  # _Floor
				tile = Vector2i(3, 0)
			var tx := base_xs
			var ty := base_ys
			if piece_name.ends_with("_Wall_L") or piece_name.ends_with("LWall"):
				if is_bottom:   ty =  _HALF
				elif is_top:    ty = -_HALF
			elif piece_name.ends_with("_Wall_R") or piece_name.ends_with("RWall"):
				if is_bottom:   ty =  _HALF
				elif is_top:    ty = -_HALF
			var dx := rect.position.x + col * ts + tx
			var dy := rect.position.y + row * ts + ty
			var dw := minf(ts, rect.position.x + rect.size.x - dx)
			var dh := minf(ts, rect.position.y + rect.size.y - dy)
			var t_room := _room_tex(tex, tile, dx, dy)
			draw_texture_rect_region(t_room, Rect2(dx, dy, dw, dh),
				TileAtlas.region_v(t_room, tile, dw, dh))

func _gap_fill_tile(row: int, rows: int) -> Vector2i:
	if row == 0:        return Vector2i(3, 0)  # TOP — linha visual superior
	if row == rows - 1: return Vector2i(1, 2)  # BOTTOM — linha visual inferior
	return Vector2i(2, 1)                       # FILL — interior

func _tile_at(col: int, cols: int, row: int, rows: int) -> Vector2i:
	var is_left   := col == cols - 1
	var is_right  := col == 0
	var is_top    := row == rows - 1
	var is_bottom := row == 0
	if cols == 1:
		if is_top:    return Vector2i(1, 2)
		if is_bottom: return Vector2i(3, 0)
		return Vector2i(2, 1)
	if rows == 1:
		if is_left:  return Vector2i(0, 0)
		if is_right: return Vector2i(1, 3)
		return Vector2i(3, 0)
	if is_top:
		if is_left:  return Vector2i(3, 3)
		if is_right: return Vector2i(0, 2)
		return Vector2i(1, 2)
	if is_bottom:
		if is_left:  return Vector2i(0, 0)
		if is_right: return Vector2i(1, 3)
		return Vector2i(3, 0)
	if is_left:  return Vector2i(3, 2)
	if is_right: return Vector2i(1, 0)
	return Vector2i(2, 1)

# ─── Peça "piso + plataforma" (heightfield) ──────────────────────────────────
# Piso reto + plataforma elevada (sem vão embaixo) + piso reto, como UM bloco só.
# Espelha _fp_solid/_fp_tile de ui/img_debug.gd (modo "Piso+Plat"). Parâmetros via
# meta "fp_params": {left_cols, plat_cols, right_cols, elev_rows, depth_rows,
# left_x, surface_y, tex_path}. Colisão = 2 retângulos (piso + plataforma).
func _fp_solid(c: int, r: int, lc: int, pc: int, er: int, total_c: int, total_r: int, hole: int) -> bool:
	if c < 0 or r < 0 or c >= total_c or r >= total_r:
		return false
	var in_plat: bool = c >= lc and c < lc + pc
	if in_plat:
		return true          # plataforma: sólida do topo (row 0) até a base
	if hole > 0 and c >= lc + pc:
		return false         # buraco à direita: piso direito é abismo (vazio total)
	if hole < 0 and c < lc:
		return false         # buraco à esquerda: piso esquerdo é abismo
	return r >= er           # piso lateral: sólido a partir da superfície (row = elev)

func _fp_tile(c: int, r: int, lc: int, pc: int, er: int, total_c: int, total_r: int, hole: int) -> Vector2i:
	var eu := not _fp_solid(c, r - 1, lc, pc, er, total_c, total_r, hole)
	var ed := not _fp_solid(c, r + 1, lc, pc, er, total_c, total_r, hole)
	var el := not _fp_solid(c - 1, r, lc, pc, er, total_c, total_r, hole)
	var er_x := not _fp_solid(c + 1, r, lc, pc, er, total_c, total_r, hole)
	if eu and el: return Vector2i(1, 3)   # canto sup-esq
	if eu and er_x: return Vector2i(0, 0)  # canto sup-dir
	if ed and el: return Vector2i(0, 2)   # canto inf-esq
	if ed and er_x: return Vector2i(3, 3)  # canto inf-dir
	if eu: return Vector2i(3, 0)          # TOP (superfície)
	if ed: return Vector2i(1, 2)          # BOTTOM
	if el: return Vector2i(1, 0)          # parede esquerda visual
	if er_x: return Vector2i(3, 2)        # parede direita visual
	if not _fp_solid(c - 1, r - 1, lc, pc, er, total_c, total_r, hole): return Vector2i(1, 1)  # entalhe sup-esq
	if not _fp_solid(c + 1, r - 1, lc, pc, er, total_c, total_r, hole): return Vector2i(2, 0)  # entalhe sup-dir
	return Vector2i(2, 1)                  # FILL

func _draw_fp_node(node: Node) -> void:
	var p: Dictionary = node.get_meta("fp_params")
	var tex: Texture2D = _cached_override_tex(p["tex_path"])
	if tex == null:
		return
	var lc: int = p["left_cols"]
	var pc: int = p["plat_cols"]
	var rc: int = p["right_cols"]
	var er: int = p["elev_rows"]
	var dr: int = p["depth_rows"]
	var hole: int = p.get("hole_dir", 0)
	var total_c: int = lc + pc + rc
	var total_r: int = er + dr
	var gx: float = p["left_x"]
	var gy: float = float(p["surface_y"]) - er * _TS   # topo da grade (topo da plataforma)
	var ts := _TS
	for r in total_r:
		for c in total_c:
			if not _fp_solid(c, r, lc, pc, er, total_c, total_r, hole):
				continue
			var t := _fp_tile(c, r, lc, pc, er, total_c, total_r, hole)
			var dx := gx + c * ts
			# meia célula de MUNDO: alinha a face sólida superior com a colisão
			var dy := gy + r * ts - _HALF
			var t_fp := _fp_tex(tex, t, dx, dy)
			draw_texture_rect_region(t_fp,
				Rect2(dx, dy, ts, ts),
				TileAtlas.region_v(t_fp, t, ts, ts))

# Debug: ?zone=N spawna o player direto no início de uma zona (calibração do bot).
# Cada cena define suas zonas em _zone_spawn(); base retorna ZERO (sem spawn).
func _apply_debug_zone_spawn() -> void:
	if DebugBoot.zone <= 0 or not is_instance_valid(_player):
		return
	var pos := _zone_spawn(DebugBoot.zone)
	if pos == Vector2.ZERO:
		return
	_player.global_position = pos
	StageManager.spawn_position = pos

func _zone_spawn(_zone: int) -> Vector2:
	return Vector2.ZERO

func _maybe_spawn_bot() -> void:
	if not DebugBoot.bot_enabled:
		return
	var bot := preload("res://tests/bot/stage_bot.gd").new()
	bot.name = "StageBot"
	add_child(bot)
