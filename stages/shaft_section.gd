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
#  · Desenho, áreas de câmera e detecção de topo — próxima tarefa; os sinais já
#    ficam declarados aqui para a interface não mudar depois.
class_name ShaftSection
extends Node2D

const _CRUMBLE_SCRIPT := preload("res://stages/stage_01/crumbling_ledge.gd")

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

# ─── Visual ───────────────────────────────────────────────────────────────────
@export var tileset:   Texture2D  ## rocha do shaft (paredes, baffles, saliências)
@export var spike_tex: Texture2D  ## PNG dos espinhos (tips apontando pra cima)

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
signal camera_lock_requested(center: Vector2, zoom: float)
signal shaft_mode_requested(active: bool)
signal checkpoint_triggered(respawn: Vector2, index: int)
signal player_reached_top

var _player: CharacterBase = null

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

## Vão do teto efetivo (x inicial, x final), já resolvendo o default pela boca.
func effective_ceiling_gap() -> Vector2:
	if ceiling_gap != Vector2.ZERO:
		return ceiling_gap
	return Vector2(mouth_rect.position.x, mouth_rect.end.x)

# ─── Setup ────────────────────────────────────────────────────────────────────

func setup(player: CharacterBase) -> void:
	_player = player
	_build_collision()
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
	# Recuo de meio tile no canto EXTERNO (o tile de ponta é ~50% transparente;
	# sem recuo a tira vaza além da rocha visível). A folga extra fica do lado da
	# parede — zona de montaria.
	var s0: float = x0 + STRIP_INSET if side == "R" \
			else x0 + plat_depth - STRIP_W - STRIP_INSET
	_add_spikes_under(n + "Spikes", s0, s0 + STRIP_W, top_y + STRIP_DROP)

# Tira de espinhos pendurada na base de um baffle, apontando pra baixo.
func _add_spikes_under(n: String, x0: float, x1: float, top_y: float) -> void:
	_add_kill_area(n + "Hurt", Vector2((x0 + x1) * 0.5, top_y + STRIP_D * 0.5),
		Vector2(x1 - x0, STRIP_D))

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
