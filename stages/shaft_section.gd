# stages/shaft_section.gd
# Shaft vertical reutilizável: subida OBRIGATÓRIA por wall-jump num envelope
# constante, com zigue-zague por baffles (parede+plats alternadas).
# Generalização do shaft Z4 da fase 01 (stage_01_scene.gd) — as tabelas abaixo
# têm EXATAMENTE o mesmo formato de linha das constantes `_Z4_*` de lá, para
# que os valores da fase 01 possam ser colados direto nos @export.
#
# A stage instancia, preenche os @export, chama setup(player) e conecta os sinais.
#
# FORA DA PEÇA de propósito:
#  · Lava ascendente — é temática do fogo (decisão 2 do desenho). Uma fase que
#    queira pressão de tempo monta a sua própria por cima deste envelope.
#  · Piso de entrada / escada de acesso — geometria de conexão, varia por fase.
#    A stage monta o fundo do envelope (ver Z4ShaftEntry na fase 01).
#  · Teto da fase: a peça só expõe `ceiling_gap`; quem desenha e abre o vão na
#    própria tabela `_CEILxx_SEGS` é a stage. A peça desenha SÓ o shaft.
#  · Chamar set_shaft_mode na câmera: a peça emite `shaft_mode_requested` e a
#    stage liga o sinal ao CameraController.
class_name ShaftSection
extends Node2D

const _CRUMBLE_SCRIPT := preload("res://stages/crumbling_ledge.gd")

# ─── Constantes de grid (ver comentários de cada elemento em _build_collision) ─
const WALL_T        := 64.0    # espessura das paredes laterais
const PLAT_T        := 64.0    # espessura do baffle = 2 fileiras de arte
const FOOTHOLD_D    := 64.0    # saliência projeta 1 tile pra dentro
const CAP_T         := 32.0    # tampa de teto (corpo de 32px: nunca lava_override)
const SPIKE_W       := 32.0    # bloco sólido do espinho de parede
const SPIKE_HURT_W  := 40.0    # kill mais largo que o sólido (ver nota em _add_spike_face)
const SPIKE_EMBED_L := 8.0     # embed assimétrico de playtest (parede esquerda)
const SPIKE_EMBED_R := 13.0    # idem (parede direita)
const STRIP_W       := 128.0   # tira de espinhos sob baffle = 4 clusters inteiros
const STRIP_D       := 32.0    # profundidade da tira (escala nativa 1x)
const STRIP_INSET   := 32.0    # meio tile de recuo no canto EXTERNO do baffle
const STRIP_DROP    := 57.0    # base embutida na rocha (offset de playtest)
const CRUMBLE_T     := 32.0    # espessura do crumble
const _TS           := 64.0    # tile no mundo
const _HALF         := TileAtlas.WORLD_HALF   # meia célula DE MUNDO (deslocamento)
const CAM_MARGIN_X  := 126.0   # área de câmera excede o envelope (700 vs 448 na fase 01)
const TOP_BAND_H    := 64.0    # faixa do detector de topo, no alto da boca
const FILL_OUTSIDE  := 320.0   # rocha de preenchimento fora das paredes externas
const MIN_GAP_W     := 96.0    # vão mínimo de saída no teto (= boca da fase 01)

# ─── Visual ───────────────────────────────────────────────────────────────────
@export var tileset:   Texture2D  ## rocha do shaft (paredes, baffles, saliências)
@export var spike_tex: Texture2D  ## PNG dos espinhos (tips apontando pra cima)
## Rocha de preenchimento desenhada FORA de cada parede externa. `FILL_OUTSIDE`
## (fase 01) serve a um shaft cavado numa massa de rocha. Shaft que atravessa o
## teto e sobe em céu aberto (fase 03) põe 0: ali fora não há rocha, e pintá-la
## cobriria a descida do outro lado com pedra que não existe na colisão.
@export var outside_fill: float = FILL_OUTSIDE

# ─── Envelope ─────────────────────────────────────────────────────────────────
## Corpo do shaft em coordenadas de mundo. Equivale à linha 0 de `_SHAFT_SEGS`
## da fase 01: [y_top, y_bot, x_l, x_r] → Rect2(x_l, y_top, x_r - x_l, y_bot - y_top).
## As faces x das paredes agarráveis são `position.x` (esquerda) e `end.x` (direita):
## é essa a convenção de `wall_x` nas tabelas de saliências e espinhos.
@export var shaft_rect: Rect2 = Rect2(17424.0, -636.0, 448.0, 2844.0)
## Boca estreita de saída no topo (linha 1 de `_SHAFT_SEGS`). Fica acima do corpo.
@export var mouth_rect: Rect2 = Rect2(17424.0, -1026.0, 96.0, 390.0)
## Vão que a fase abre no PRÓPRIO teto do corpo (x inicial, x final).
## Vector2.ZERO = deriva da boca (comportamento da fase 01: a boca É o vão).
@export var ceiling_gap: Vector2 = Vector2.ZERO

# ─── Zigue-zague ──────────────────────────────────────────────────────────────
## Profundidade do baffle. O vão livre no lado oposto é (interior − plat_depth);
## com interior 448 e profundidade 256 sobram 192px = alcance de pulo no grid.
@export var plat_depth: float = 256.0
## [nome, side ("L"/"R"), top_y, espinhos_embaixo?] — mesmo formato de `_Z4_WALL_PLATS`.
## Topos SEMPRE ≡ 32 (mod 64): as células de junção caem exatas no grid da parede.
## Cadência ~480px = rests principais da subida.
@export var wall_plats: Array = []

## [nome, wall_x (face real do envelope), cy, side ("L"/"R"), h] — `_Z4_FOOTHOLDS`.
## Apoios de respiro fora dos baffles; mecânica = wall-grab padrão (jamais
## `no_wall_grab`). Projetam 1 tile pra dentro do shaft.
@export var footholds: Array = []

## [nome, wall_x (face real), cy, side ("L"/"R"), h] — `_Z4_SPIKES`.
## Instant-kill nas FACES das paredes: negam a parede errada em cada trecho.
@export var spikes: Array = []

## [nome, cx, top_y, w] — `_Z4_CRUMBLES`. Pousos transitórios no meio do vão.
@export var crumbles: Array = []
@export var crumble_delay: float = 0.35   # reduzido de 0.5 por playtest

# ─── Sinais para a stage ──────────────────────────────────────────────────────
# SÓ estes dois. O `CorridorSection` também emite `camera_lock_requested` e
# `checkpoint_triggered`, mas esta peça NÃO: a câmera do shaft é modo (não lock)
# e o checkpoint do topo é decisão da fase (ela escolhe o respawn do lado de
# entrada). Declará-los aqui sem emitir deixava quem conectasse ouvindo silêncio.
signal shaft_mode_requested(active: bool)
signal player_reached_top

var _player: CharacterBase = null
var _reached_top: bool = false
var _crumble_bodies: Array[StaticBody2D] = []   # índice espelha `crumbles`
var _crumble_gone: Array[bool] = []

# ─── Faces e limites derivados ────────────────────────────────────────────────

func wall_face_x(side: String) -> float:
	return shaft_rect.position.x if side == "L" else shaft_rect.end.x

## Quanto um espinho de face do lado `side` avança pra DENTRO do shaft a partir da
## face da parede. Fonte única: o bloco de SPIKE_W é centrado em `wall_x ∓ embed`,
## logo ele projeta `embed + SPIKE_W/2`. O gate de dimensões deriva daqui — se os
## embeds mudarem, a checagem acompanha sozinha.
static func spike_depth(side: String) -> float:
	var embed: float = SPIKE_EMBED_L if side == "L" else SPIKE_EMBED_R
	return embed + SPIKE_W * 0.5

## Faixa de y ocupada pela tira de espinhos sob o baffle de topo `top_y`:
## [top_y + STRIP_DROP, top_y + STRIP_DROP + STRIP_D]. Devolve (cy, h) para o gate.
static func strip_band(top_y: float) -> Vector2:
	return Vector2(top_y + STRIP_DROP + STRIP_D * 0.5, STRIP_D)

## x inicial da tira de espinhos sob o baffle do lado `side` cujo CORPO começa em
## `x0` e tem profundidade `depth`. A tira cobre [strip_x0, strip_x0 + STRIP_W].
## Fonte única, como `spike_depth` e `strip_band`: `_add_wall_plat` constrói a
## partir daqui e o gate de dimensões mede a partir daqui — mudar o recuo move as
## duas coisas juntas.
static func strip_x0(side: String, x0: float, depth: float) -> float:
	# Recuo de meio tile no canto EXTERNO (o tile de ponta é ~50% transparente;
	# sem recuo a tira vaza além da rocha visível). A folga extra fica do lado da
	# parede — zona de montaria.
	return x0 + STRIP_INSET if side == "R" else x0 + depth - STRIP_W - STRIP_INSET

## Vão do teto efetivo (x inicial, x final), já resolvendo o default pela boca.
func effective_ceiling_gap() -> Vector2:
	if ceiling_gap != Vector2.ZERO:
		return ceiling_gap
	return Vector2(mouth_rect.position.x, mouth_rect.end.x)

## "" = ok. Texto = a configuração do teto SELA a subida: o player chega ao topo e
## não tem por onde sair. Sem boca (`mouth_rect` de altura/largura 0) e sem
## `ceiling_gap`, `effective_ceiling_gap` devolve (0,0) e `_build_ceiling` tampa o
## shaft inteiro — uma fase que saia de lado, e não pela boca, ganhava uma subida
## invencível sem um único erro. `setup()` grita (push_error) e o gate de dimensões
## (`tests/test_shaft_dims.gd`) reprova.
func ceiling_gap_error() -> String:
	if ceiling_gap == Vector2.ZERO and (mouth_rect.size.y <= 0.0 or mouth_rect.size.x <= 0.0):
		return "sem boca (mouth_rect vazio) e sem ceiling_gap: o teto sela a subida inteira"
	var gap := effective_ceiling_gap()
	if gap.y - gap.x < MIN_GAP_W:
		return "vão de teto de %.0fpx < %.0f: o player não passa" % [gap.y - gap.x, MIN_GAP_W]
	return ""

## true se algum baffle pendura tira de espinhos (coluna 3 de `wall_plats`).
func _has_spikes_under() -> bool:
	for bf in wall_plats:
		if bf[3]:
			return true
	return false

# ─── Setup ────────────────────────────────────────────────────────────────────

func setup(player: CharacterBase) -> void:
	_player = player
	# Falhas que, caladas, embarcam uma fase injogável ou um kill invisível.
	var gap_err := ceiling_gap_error()
	if gap_err != "":
		push_error("ShaftSection '%s': %s" % [name, gap_err])
	if spike_tex == null and (not spikes.is_empty() or _has_spikes_under()):
		push_error("ShaftSection '%s': tem espinhos mas spike_tex é null — kill area sem arte (morte instantânea invisível)" % name)
	_crumble_bodies.clear()
	_crumble_gone.clear()
	_build_collision()
	_build_areas()
	set_process(not crumbles.is_empty())
	queue_redraw()

# O crumble some e volta em tempo de jogo (skip_base_draw do crumbling_ledge), e
# o tile tem de sumir junto. Redesenhar o shaft inteiro por frame só para isso
# custaria paredes+preenchimento+baffles a 60Hz em sete fases: aqui o frame só
# compara os metas (nós em cache, sem get_node) e o queue_redraw sai apenas na
# MUDANÇA de estado — umas poucas vezes por ciclo de desmoronamento.
func _process(_delta: float) -> void:
	var dirty := false
	for i in _crumble_bodies.size():
		var body := _crumble_bodies[i]
		var gone: bool = is_instance_valid(body) and body.has_meta("skip_base_draw")
		if gone != _crumble_gone[i]:
			_crumble_gone[i] = gone
			dirty = true
	if dirty:
		queue_redraw()

func _build_collision() -> void:
	_build_side_walls()
	_build_ceiling()
	for bf in wall_plats:
		_add_wall_plat(bf[0], bf[1], bf[2], bf[3])
	for f in footholds:
		_add_foothold(f[0], f[1], f[2], f[3], f[4])
	for s in spikes:
		_add_spike_face(s[0], s[1], s[2], s[3], s[4])
	for c in crumbles:
		_add_crumble(c[0], c[1], c[2], c[3])

# As paredes laterais são JUSTAMENTE o que o player agarra: nunca entram no
# grupo "no_wall_grab" — isso desligaria wall grab/wall jump e mataria a peça.
func _build_side_walls() -> void:
	var b_top   := shaft_rect.position.y
	var b_bot   := shaft_rect.end.y
	var xl      := shaft_rect.position.x
	var xr      := shaft_rect.end.x
	var m_top   := mouth_rect.position.y
	# Face esquerda: se a boca é alinhada à esquerda (padrão da fase 01), a
	# parede segue reta pra dentro da boca — uma peça só, sem degrau.
	var l_aligned := is_equal_approx(mouth_rect.position.x, xl)
	var l_top: float = m_top if l_aligned else b_top
	_add_static("Shaft_Wall_L", Vector2(xl - WALL_T * 0.5, (l_top + b_bot) * 0.5),
		Vector2(WALL_T, b_bot - l_top))
	_add_static("Shaft_Wall_R", Vector2(xr + WALL_T * 0.5, (b_top + b_bot) * 0.5),
		Vector2(WALL_T, b_bot - b_top))
	# Parede direita da boca (envelope estreito acima do corpo).
	if mouth_rect.size.y > 0.0:
		_add_static("Mouth_Wall_R",
			Vector2(mouth_rect.end.x + WALL_T * 0.5, (m_top + b_top) * 0.5),
			Vector2(WALL_T, b_top - m_top))
		if not l_aligned:
			_add_static("Mouth_Wall_L",
				Vector2(mouth_rect.position.x - WALL_T * 0.5, (m_top + b_top) * 0.5),
				Vector2(WALL_T, b_top - m_top))

# Teto do corpo = faixa de CAP_T no topo, de xl a xr, MENOS o vão. Ao contrário
# das paredes, a tampa entra em "no_wall_grab": é teto, não superfície de escalada.
func _build_ceiling() -> void:
	var gap   := effective_ceiling_gap()
	var b_top := shaft_rect.position.y
	var cy    := b_top - CAP_T * 0.5
	var spans := [
		[shaft_rect.position.x, minf(gap.x, shaft_rect.end.x)],
		[maxf(gap.y, shaft_rect.position.x), shaft_rect.end.x],
	]
	var i := 0
	for s in spans:
		var x0: float = s[0]
		var x1: float = s[1]
		if x1 - x0 <= 0.0:
			continue
		i += 1
		var cap := _add_static("Shaft_TopCap%d" % i, Vector2((x0 + x1) * 0.5, cy),
			Vector2(x1 - x0, CAP_T))
		cap.add_to_group("no_wall_grab")

# Parede+plataforma do zigue-zague ("Parede+Plat" da skill new-wall-element):
# piso de switchback preso à parede `side`, deixando vão de (interior − plat_depth)
# no lado oposto. Com spikes_under vira o composto "Espinhos Plat": tira presa na
# parte INTERNA da base, mantendo a zona de montaria junto à parede limpa.
func _add_wall_plat(n: String, side: String, top_y: float, spikes_under: bool) -> void:
	var x0: float = shaft_rect.position.x if side == "L" else shaft_rect.end.x - plat_depth
	_add_static(n, Vector2(x0 + plat_depth * 0.5, top_y + PLAT_T * 0.5),
		Vector2(plat_depth, PLAT_T))
	if not spikes_under:
		return
	var s0 := strip_x0(side, x0, plat_depth)
	_add_spikes_under(n + "Spikes", s0, s0 + STRIP_W, top_y + STRIP_DROP)

# Tira de espinhos pendurada na base de um baffle, apontando pra baixo.
# A ARTE é obrigatória junto da colisão: um kill Area2D sem visual é morte
# instantânea invisível (mesmo defeito dos crumbles sem tile, já corrigido aqui).
func _add_spikes_under(n: String, x0: float, x1: float, top_y: float) -> void:
	var center := Vector2((x0 + x1) * 0.5, top_y + STRIP_D * 0.5)
	_add_kill_area(n + "Hurt", center, Vector2(x1 - x0, STRIP_D))
	# tips do PNG (pra cima) viram pra baixo; padrão simétrico, como em
	# `_z4_spikes_under` da fase 01.
	_add_spike_sprite(n + "Vis", center, x1 - x0, PI)

# Saliência agarrável (foothold): parede curta SEM "no_wall_grab" que se projeta
# 1 tile pra dentro do shaft a partir da face `wall_x`. "L" = parede à esquerda,
# projeta pra direita; "R" = à direita, projeta pra esquerda. Ver skill new-foothold.
func _add_foothold(n: String, wall_x: float, cy: float, side: String, h: float) -> StaticBody2D:
	var cx: float = wall_x + FOOTHOLD_D * 0.5 if side == "L" else wall_x - FOOTHOLD_D * 0.5
	return _add_static(n, Vector2(cx, cy), Vector2(FOOTHOLD_D, h))

# Espinho na FACE da parede: bloco sólido no_wall_grab + Area2D de kill sobreposta.
# `wall_x` é a FACE (mesma convenção da tabela); o centro do bloco sai daqui.
func _add_spike_face(n: String, wall_x: float, cy: float, side: String, h: float) -> void:
	# Embute na parede: o bevel/transparência do tile de face faz parecer que
	# sobra um vão se o bloco fica exatamente flush. Embeds assimétricos (playtest).
	var cx: float = wall_x + SPIKE_EMBED_L if side == "L" else wall_x - SPIKE_EMBED_R
	var body := _add_static(n, Vector2(cx, cy), Vector2(SPIKE_W, h))
	body.add_to_group("no_wall_grab")
	# Kill mais largo que o sólido: numa faixa fina de 32px o corpo sólido resolve
	# o encosto antes da Area2D registrar overlap real ("encostar não mata").
	# Alargar só o hurt (nunca o visual) garante sobreposição de verdade.
	_add_kill_area(n + "Hurt", Vector2(cx, cy), Vector2(SPIKE_HURT_W, h))
	# Visual: em Godot 2D rotação POSITIVA é horária (y pra baixo), logo +PI/2 vira
	# as tips pra DIREITA (parede "L") e -PI/2 pra ESQUERDA (parede "R"). O bloco
	# sólido NÃO desenha rocha (o shaft não desenha espinhos em `_draw`): o visual
	# do espinho é só este PNG, de fundo transparente.
	_add_spike_sprite(n + "Vis", Vector2(cx, cy), h, PI * 0.5 if side == "L" else -PI * 0.5)

# Visual dos espinhos (face de parede e tira sob baffle). Sprite2D em vez de
# `_draw`: o PNG precisa repetir ao longo do comprimento e girar, e Rect2 com
# tamanho NEGATIVO duplica/espelha o quad no web export — rect sempre positivo
# + `rotation` é o padrão já validado em `_z4_spike_face` da fase 01.
# `length` é o comprimento ao longo da parede; a profundidade é sempre 32 (escala
# nativa 1x do PNG).
func _add_spike_sprite(n: String, center: Vector2, length: float, rot: float) -> Sprite2D:
	var spr := Sprite2D.new()
	spr.name            = n
	spr.texture         = spike_tex
	spr.centered        = true
	spr.texture_repeat  = CanvasItem.TEXTURE_REPEAT_ENABLED
	spr.region_enabled  = true
	spr.region_rect     = Rect2(0.0, 0.0, length, STRIP_D)
	spr.rotation        = rot
	spr.position        = center
	spr.z_index         = 5
	add_child(spr)
	return spr

# Crumble: desmorona crumble_delay após o pouso, respawna depois (script da fase 01).
func _add_crumble(n: String, cx: float, top_y: float, w: float) -> void:
	var body := StaticBody2D.new()
	body.name = n
	body.set_script(_CRUMBLE_SCRIPT)
	body.set("crumble_delay", crumble_delay)
	body.collision_layer = 1
	body.collision_mask  = 0
	body.position = Vector2(cx, top_y + CRUMBLE_T * 0.5)
	body.add_child(_shape(Vector2(w, CRUMBLE_T)))
	var det := Area2D.new()
	det.name = "LandDetector"
	det.collision_layer = 0
	det.collision_mask  = 2
	var ds := _shape(Vector2(w, 16.0))
	ds.position = Vector2(0.0, -CRUMBLE_T * 0.5 - 8.0)
	det.add_child(ds)
	det.body_entered.connect(func(b: Node) -> void:
		if b is CharacterBase:
			body.call("touched"))
	body.add_child(det)
	add_child(body)
	_crumble_bodies.append(body)
	_crumble_gone.append(false)

# ─── Primitivas ───────────────────────────────────────────────────────────────

func _shape(size: Vector2) -> CollisionShape2D:
	var cs    := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	cs.shape   = shape
	return cs

func _add_static(n: String, center: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name            = n
	body.collision_layer = 1
	body.collision_mask  = 0
	body.position        = center
	body.add_child(_shape(size))
	add_child(body)
	return body

func _add_kill_area(n: String, center: Vector2, size: Vector2) -> Area2D:
	var hurt := Area2D.new()
	hurt.name            = n
	hurt.collision_layer = 0
	hurt.collision_mask  = 2   # camada do player
	hurt.position        = center
	hurt.add_child(_shape(size))
	hurt.add_to_group("shaft_hazard")
	hurt.body_entered.connect(func(b: Node) -> void:
		if b is CharacterBase:
			(b as CharacterBase).kill())
	add_child(hurt)
	return hurt

# ─── Câmera e topo ────────────────────────────────────────────────────────────

func _top_y() -> float:
	return mouth_rect.position.y if mouth_rect.size.y > 0.0 else shaft_rect.position.y

func _build_areas() -> void:
	# Área de modo-shaft: envelope inteiro (boca + corpo) com folga lateral.
	var top := _top_y()
	var cam_rect := Rect2(shaft_rect.position.x - CAM_MARGIN_X, top,
		shaft_rect.size.x + CAM_MARGIN_X * 2.0, shaft_rect.end.y - top)
	var cam := _add_player_area("Shaft_CamArea", cam_rect)
	cam.body_entered.connect(_on_cam_entered)
	cam.body_exited.connect(_on_cam_exited)
	# Detector de topo: faixa no alto da boca.
	var top_rect := Rect2(mouth_rect.position.x if mouth_rect.size.y > 0.0 else shaft_rect.position.x,
		top, mouth_rect.size.x if mouth_rect.size.y > 0.0 else shaft_rect.size.x, TOP_BAND_H)
	var topa := _add_player_area("Shaft_TopArea", top_rect)
	topa.body_entered.connect(_on_top_entered)
	topa.body_exited.connect(_on_top_exited)

func _add_player_area(n: String, r: Rect2) -> Area2D:
	var a := Area2D.new()
	a.name = n
	a.collision_layer = 0
	a.collision_mask  = 2
	a.position = r.get_center()
	a.add_child(_shape(r.size))
	add_child(a)
	return a

# Plain enter/exit pair: a single CamArea cannot re-enter without exiting. (Stage
# 01 counts only because TWO overlapping areas share one handler; this piece has one.)
func _on_cam_entered(body: Node2D) -> void:
	if body == _player and _player != null:
		shaft_mode_requested.emit(true)

func _on_cam_exited(body: Node2D) -> void:
	if body == _player and _player != null:
		shaft_mode_requested.emit(false)

# The top signal re-arms when the player leaves the small top band, NOT the cam
# area: any respawn below the top (even a checkpoint inside the shaft envelope)
# is outside the band, so a die-mid-climb never needs a stage-side contract.
func _on_top_exited(body: Node2D) -> void:
	if body == _player and _player != null:
		_reached_top = false

func _on_top_entered(body: Node2D) -> void:
	if body != _player or _player == null or _reached_top:
		return
	_reached_top = true
	player_reached_top.emit()

# ─── Desenho (só o shaft; o teto é da stage) ──────────────────────────────────
# Mesma arte e junções da fase 01 (_draw_z4_*), com paredes na face real do
# envelope: coluna de face a cavalo da colisão, miolo (2,1) por trás.

func _draw() -> void:
	if tileset == null:
		return
	_draw_outside_fill()
	_draw_walls()
	_draw_ceiling_cap()
	for f in footholds:
		_draw_foothold(f[1], f[2], f[3], f[4])
	for bf in wall_plats:
		_draw_wall_plat(bf[1], bf[2])
	_draw_crumbles()

# Tampa de teto do corpo. A colisão sai de `_build_ceiling`; sem este desenho a
# faixa de CAP_T no alto do shaft fica vazada (rocha sólida, arte nenhuma).
func _draw_ceiling_cap() -> void:
	var gap := effective_ceiling_gap()
	var y0: float = shaft_rect.position.y - CAP_T
	var spans := [
		[shaft_rect.position.x, minf(gap.x, shaft_rect.end.x)],
		[maxf(gap.y, shaft_rect.position.x), shaft_rect.end.x],
	]
	for sp in spans:
		var x0: float = sp[0]
		var x1: float = sp[1]
		if x1 - x0 <= 0.0:
			continue
		_fill_rect(Rect2(x0, y0, x1 - x0, CAP_T))

# Crumbles. A peça MONTA o crumble (_add_crumble), então tem de desenhá-lo: o
# passe genérico da stage só varre os filhos DIRETOS dela, e os corpos do shaft
# são filhos da peça. (Na fase 01 os crumbles são filhos da stage — é por isso
# que lá o `platform_override` basta.) O `skip_base_draw` que o crumbling_ledge
# liga ao desmoronar é respeitado aqui, igual ao passe da stage.
func _draw_crumbles() -> void:
	for i in crumbles.size():
		if i < _crumble_gone.size() and _crumble_gone[i]:
			continue
		var c: Array = crumbles[i]
		_draw_crumble_tiles(c[1], c[2], c[3])

# Uma fileira de crosta (32px de colisão, arte de 64 começando 32px acima — a
# mesma regra de offset do `_draw_wall_plat`), com ponta arredondada nos DOIS
# lados: o crumble é pouso avulso no meio do vão, sem parede atrás.
## Lado da célula na textura deste shaft: 64 na V06, 32 no legado.
## Era a const `_SRC = 32`, que misturava isto com a meia célula de MUNDO
## (`_HALF`, sempre 32). Ver stages/tile_atlas.gd.
func _src() -> float:
	return TileAtlas.cell_size(tileset)

func _draw_crumble_tiles(cx: float, top_y: float, w: float) -> void:
	var x0: float = cx - w * 0.5
	var cols: int = int(round(w / _TS))
	var dy: float = top_y - _HALF
	var straight := Vector2(3.0 * _src(), 0.0)
	var cap_left  := Vector2(1.0 * _src(), 3.0 * _src())   # = cap externo do baffle "R"
	var cap_right := Vector2(0.0, 0.0)                 # = cap externo do baffle "L"
	for c in cols:
		var dx: float = x0 + c * _TS
		var src_l: Vector2 = cap_left if c == 0 else straight
		draw_texture_rect_region(tileset, Rect2(dx, dy, _TS * 0.5, _TS),
			Rect2(src_l, Vector2(_src() * 0.5, _src())))
		var src_r: Vector2 = cap_right if c == cols - 1 else straight
		draw_texture_rect_region(tileset, Rect2(dx + _TS * 0.5, dy, _TS * 0.5, _TS),
			Rect2(src_r + Vector2(_src() * 0.5, 0.0), Vector2(_src() * 0.5, _src())))

func _draw_outside_fill() -> void:
	if outside_fill <= 0.0:
		return
	var top := _top_y()
	var h := shaft_rect.end.y - top
	_fill_rect(Rect2(shaft_rect.end.x + WALL_T, top, outside_fill, h))
	_fill_rect(Rect2(shaft_rect.position.x - WALL_T - outside_fill, top, outside_fill, h))

func _fill_rect(rect: Rect2) -> void:
	var y := rect.position.y
	while y < rect.end.y:
		var dh := minf(_TS, rect.end.y - y)
		var x := rect.position.x
		while x < rect.end.x:
			var dw := minf(_TS, rect.end.x - x)
			draw_texture_rect_region(tileset, Rect2(x, y, dw, dh),
				Rect2(2.0 * _src(), 1.0 * _src(), _src() * dw / _TS, _src() * dh / _TS))
			x += _TS
		y += _TS

func _draw_walls() -> void:
	var xl := shaft_rect.position.x
	var xr := shaft_rect.end.x
	var l_aligned := is_equal_approx(mouth_rect.position.x, xl)
	var l_top: float = _top_y() if l_aligned else shaft_rect.position.y
	_draw_wall_face(xl, l_top, shaft_rect.end.y, "L")
	_draw_wall_face(xr, shaft_rect.position.y, shaft_rect.end.y, "R")
	if mouth_rect.size.y > 0.0:
		_draw_wall_face(mouth_rect.end.x, mouth_rect.position.y, shaft_rect.position.y, "R")
		if not l_aligned:
			_draw_wall_face(mouth_rect.position.x, mouth_rect.position.y,
				shaft_rect.position.y, "L")

func _draw_wall_face(face_x: float, y0: float, y1: float, side: String) -> void:
	var face_src := Rect2(3.0 * _src(), 2.0 * _src(), _src(), _src()) if side == "L" \
			else Rect2(1.0 * _src(), 0.0, _src(), _src())
	var fx: float = face_x - _HALF
	var slice_x: float = face_x - _TS if side == "L" else face_x + _HALF
	# Células no grid global de 64, com clip nas pontas: junções (topos ≡ 32 mod 64)
	# caem exatas na grade.
	var yc: float = floorf(y0 / _TS) * _TS
	while yc < y1:
		var seg_top: float = maxf(yc, y0)
		var seg_bot: float = minf(yc + _TS, y1)
		if seg_bot > seg_top:
			var v0: float = (seg_top - yc) / _TS * _src()
			var sh: float = (seg_bot - seg_top) / _TS * _src()
			draw_texture_rect_region(tileset, Rect2(fx, seg_top, _TS, seg_bot - seg_top),
				Rect2(face_src.position + Vector2(0.0, v0), Vector2(_src(), sh)))
			draw_texture_rect_region(tileset, Rect2(slice_x, seg_top, _HALF, seg_bot - seg_top),
				Rect2(2.0 * _src() + _src() * 0.25, 1.0 * _src() + v0, _src() * 0.5, sh))
		yc += _TS

# Junção côncava substituindo o tile de face: esq (2,0)/(3,1); dir (1,1)/(2,2).
func _draw_wall_junction(face_x: float, side: String, top: float, bottom: float) -> void:
	var fx: float = face_x - _HALF
	var t_src := Vector2(2.0 * _src(), 0.0) if side == "L" else Vector2(1.0 * _src(), 1.0 * _src())
	var b_src := Vector2(3.0 * _src(), 1.0 * _src()) if side == "L" else Vector2(2.0 * _src(), 2.0 * _src())
	draw_texture_rect_region(tileset, Rect2(fx, top - _HALF, _TS, _TS), Rect2(t_src, Vector2(_src(), _src())))
	draw_texture_rect_region(tileset, Rect2(fx, bottom - _HALF, _TS, _TS), Rect2(b_src, Vector2(_src(), _src())))

func _draw_foothold(wall_x: float, cy: float, side: String, h: float) -> void:
	var x: float = wall_x if side == "L" else wall_x - FOOTHOLD_D
	var top: float = cy - h * 0.5
	_draw_foothold_tiles(Rect2(x, top, FOOTHOLD_D, h), side)
	_draw_wall_junction(wall_x, side, top, top + h)

# Nub de 1 tile em grade de meia-célula (32 mundo = 16 src), compondo quadrantes.
func _draw_foothold_tiles(rect: Rect2, side: String) -> void:
	var hs := 32.0
	var q  := 16.0
	var rows := int(round(rect.size.y / hs))
	var s_fill := Vector2(2 * 32 + 8, 1 * 32 + 8)
	var s_top_w: Vector2; var s_top_c: Vector2; var s_face: Vector2
	var s_bot_w: Vector2; var s_bot_c: Vector2
	if side == "L":
		s_top_w = Vector2(3 * 32, 16);  s_top_c = Vector2(0, 16)
		s_face  = Vector2(3 * 32, 2 * 32 + 8)
		s_bot_w = Vector2(1 * 32, 2 * 32);  s_bot_c = Vector2(3 * 32, 3 * 32)
	else:
		s_top_w = Vector2(3 * 32 + 16, 16);  s_top_c = Vector2(1 * 32 + 16, 3 * 32 + 16)
		s_face  = Vector2(1 * 32 + 16, 8)
		s_bot_w = Vector2(1 * 32 + 16, 2 * 32);  s_bot_c = Vector2(16, 2 * 32)
	var wall_col := 0 if side == "L" else 1
	for r in rows:
		for c in 2:
			var src: Vector2
			if r == 0:
				src = s_top_w if c == wall_col else s_top_c
			elif r == rows - 1:
				src = s_bot_w if c == wall_col else s_bot_c
			else:
				src = s_fill if c == wall_col else s_face
			draw_texture_rect_region(tileset,
				Rect2(rect.position.x + c * hs, rect.position.y + r * hs, hs, hs),
				Rect2(src, Vector2(q, q)))

# Baffle preso à parede: 2 fileiras de arte (A crosta, B fundo) com ponta
# arredondada só no lado externo; junção côncava na coluna de face.
func _draw_wall_plat(side: String, top: float) -> void:
	var xl := shaft_rect.position.x
	var xr := shaft_rect.end.x
	var x0: float = xl if side == "L" else xr - plat_depth
	var cols := int(plat_depth / _TS)
	for row in 2:
		var dy: float = top - _HALF + row * _TS
		var straight := Vector2(3.0 * _src(), 0.0) if row == 0 else Vector2(1.0 * _src(), 2.0 * _src())
		var cap: Vector2
		if side == "L":
			cap = Vector2(0.0, 0.0) if row == 0 else Vector2(3.0 * _src(), 3.0 * _src())
		else:
			cap = Vector2(1.0 * _src(), 3.0 * _src()) if row == 0 else Vector2(0.0, 2.0 * _src())
		for c in cols:
			var dx: float = x0 + c * _TS
			var outer: bool = (c == cols - 1) if side == "L" else (c == 0)
			if not outer:
				draw_texture_rect_region(tileset, Rect2(dx, dy, _TS, _TS),
					Rect2(straight, Vector2(_src(), _src())))
				continue
			if side == "L":
				draw_texture_rect_region(tileset, Rect2(dx, dy, _TS * 0.5, _TS),
					Rect2(straight + Vector2(_src() * 0.5, 0.0), Vector2(_src() * 0.5, _src())))
				draw_texture_rect_region(tileset, Rect2(dx + _TS * 0.5, dy, _TS * 0.5, _TS),
					Rect2(cap, Vector2(_src() * 0.5, _src())))
			else:
				draw_texture_rect_region(tileset, Rect2(dx - _TS * 0.5, dy, _TS, _TS),
					Rect2(cap, Vector2(_src(), _src())))
				draw_texture_rect_region(tileset, Rect2(dx + _TS * 0.5, dy, _TS * 0.5, _TS),
					Rect2(straight, Vector2(_src() * 0.5, _src())))
	_draw_wall_junction(xl if side == "L" else xr, side, top, top + PLAT_T)
