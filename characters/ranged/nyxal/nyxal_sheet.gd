extends RefCounted
class_name NyxalSheet

# Tabela de quadros e montador de SpriteFrames das folhas modulares da Nyxal.
#
# As folhas vivem em `sheets/`: 8 PNGs de 1408x1920 (uma versão `base` e uma
# `armadura` por peça). Compor as 4 camadas na mesma origem reproduz, PIXEL A
# PIXEL, qualquer uma das 16 folhas prontas do pacote original — logo nada se
# perde ao usar camadas, e só 4 folhas ficam residentes em vez de 16.
#
# GRADE: 11 colunas x 17 linhas de células de 128x120. Cada linha tem um número
# diferente de quadros e fica CENTRALIZADA na folha, então o x inicial varia:
#     rect = [ (11 - n) * 64 + coluna * 128 , linha * 120 , 128 , 120 ]
# Essa fórmula reproduz exatamente os 114 `rect` de `sheets/mapa_referencia.json`
# (há teste que confere os 114). Por isso NÃO lemos JSON em runtime e NÃO usamos
# DirAccess: ambos são frágeis em build exportada (PCK).
#
# `reference_rect` do JSON é a posição na referência original — NUNCA usado aqui.

const SHEET_DIR := "res://characters/ranged/nyxal/sheets/"
const CELL := Vector2i(128, 120)
const COLUMNS := 11
const ROWS := 17

# Linha do chão dentro da célula: todos os quadros apoiados têm o pé em y=110.
const FOOT_Y := 110.0
# Centro da célula (a AtlasTexture é desenhada centrada no nó).
const CELL_CENTER := Vector2(64.0, 60.0)

# Escala de desenho. 1.0 = escala INTEIRA: nearest neighbour sem pixel irregular
# e sem tremor sub-pixel. Com ela o corpo em pé mede 95px (célula y15..110).
# Para casar com o tamanho renderizado da arte antiga (~117px) use 1.25 — mas aí
# 1 pixel em cada 4 é duplicado e a arte "ondula" ao andar.
const SPRITE_SCALE := 1.0
# Y do nó de sprite dentro da Nyxal. Escolhido para o pé (FOOT_Y) cair no fundo
# da cápsula de colisão (y=82 = centro 42 + metade de 80), ou seja: pé no chão.
const SPRITE_Y := 82.0 - (FOOT_Y - CELL_CENTER.y) * SPRITE_SCALE

# (nome_da_linha, quantidade_de_quadros) na ordem da folha. Índice = linha.
const SHEET_ROWS := [
	["teleport", 8], ["arrival", 7], ["idle", 5], ["jump", 6],
	["jump_shoot", 6], ["run", 11], ["run_shoot", 11], ["dash", 4],
	["dash_shoot", 4], ["attack", 6], ["climb", 8], ["hurt", 6],
	["kneel", 5], ["air_attack", 8], ["portraits", 5], ["projectiles", 6],
	# Linha 17 (quadros 107-114), acrescentada pelo pacote Desligamento. Os 106
	# quadros anteriores ficaram nas MESMAS coordenadas e com os mesmos pixels
	# (conferido folha a folha antes da troca).
	["death", 8],
]

# Camadas, da mais FUNDA para a mais PRÓXIMA (ordem de desenho exigida pelo
# pacote): pernas, torso, capacete, braços. `bit` é o valor da peça na soma que
# dá o número da combinação (capacete=1, torso=2, braços=4, pernas=8) e `piece`
# é a chave em GameManager.zael_armor.
const LAYERS := [
	{"name": "Pernas",   "piece": "legs",   "bit": 8, "file": "pernas"},
	{"name": "Torso",    "piece": "torso",  "bit": 2, "file": "torso"},
	{"name": "Capacete", "piece": "helmet", "bit": 1, "file": "capacete"},
	{"name": "Bracos",   "piece": "arms",   "bit": 4, "file": "bracos"},
]

# ── Animações ───────────────────────────────────────────────────────────────
# (nome, linha_de_origem, lista_de_indices_ou_[] para a linha inteira, fps, loop)
#
# Nomes que a FSM do Zael/Nyxal já usa saem com o MESMO nome da linha quando há
# equivalente direto. `run`/`run_shoot`, `jump`/`jump_shoot` e `dash`/`dash_shoot`
# são 1:1 por índice (mesmo instante da passada), o que deixa trocar entre eles
# sem reiniciar o ciclo — basta carregar frame + frame_progress.
#
# fps derivados da jogabilidade, não do GIF de referência:
#   dash      4 quadros / DASH_DURATION (0.22s)      = 18.2
#   shoot_1   3 quadros / _SHOOT_DURATIONS[0] (0.10) = 30
#   shoot_2   4 quadros / _SHOOT_DURATIONS[1] (0.20) = 20
#   shoot_3   6 quadros / _SHOOT_DURATIONS[2] (0.30) = 20
const ANIMS := [
	# ── usadas pela máquina de estados ──
	["idle",        "idle",       [],              8.0,  true],
	["run",         "run",        [],             18.0,  true],
	["run_shoot",   "run_shoot",  [],             18.0,  true],
	# entrada/saída da corrida: subconjunto da própria passada (sem arte própria).
	["run_start",   "run",        [0, 1],         20.0, false],
	["run_stop",    "run",        [1, 0],         18.0, false],
	["jump",        "jump",       [],             12.0, false],
	["jump_shoot",  "jump_shoot", [],             12.0, false],
	["dash",        "dash",       [],             18.2, false],
	["dash_shoot",  "dash_shoot", [],             18.2, false],
	["shoot_1",     "attack",     [0, 1, 2],      30.0, false],
	["shoot_2",     "attack",     [0, 1, 2, 3],   20.0, false],
	["shoot_3",     "attack",     [],             20.0, false],
	# wall slide: pose de agarre da linha climb (a FSM congela no quadro 0).
	["wall_slide",  "climb",      [0, 6],          6.0,  true],
	# hurt: a linha tem 6 quadros, mas o 6º (índice 5) é a SILHUETA de flash,
	# que não pode entrar no recuo — vira anim própria.
	["hurt",        "hurt",       [0,1,2,3,4],    15.0, false],
	["hurt_flash",  "hurt",       [5],            10.0, false],
	# death ("Desligamento"): 8 quadros originais em 0,60s — impacto, recuo,
	# braços cedem, perda de equilíbrio, joelho no chão, canhão de apoio, perda
	# de energia, visor apagado. Mesma duração da morte provisória anterior
	# (6 quadros a 10fps). Nunca interrompida: `_update_animation` sai cedo
	# enquanto `is_dead`, e `died` sai no `animation_finished`.
	["death",       "death",      [],      8.0 / 0.60, false],
	# ── registradas e disponíveis, NÃO ligadas a mecânica nenhuma ──
	["teleport",    "teleport",   [],             12.0, false],
	["arrival",     "arrival",    [],             12.0, false],
	["attack",      "attack",     [],             20.0, false],
	["climb",       "climb",      [],             12.0,  true],
	["kneel",       "kneel",      [],             12.0, false],
	["air_attack",  "air_attack", [],             14.0, false],
	["portraits",   "portraits",  [],              4.0, false],
	["projectiles", "projectiles",[],             14.0,  true],
]

# ── Grade ───────────────────────────────────────────────────────────────────

## Índice da linha com esse nome, ou -1.
static func row_index(row_name: String) -> int:
	for i in SHEET_ROWS.size():
		if SHEET_ROWS[i][0] == row_name:
			return i
	return -1

## Quantidade de quadros da linha.
static func row_count(row_name: String) -> int:
	var i := row_index(row_name)
	return 0 if i < 0 else int(SHEET_ROWS[i][1])

## Retângulo do quadro `column` da linha `row_name`, em pixels da folha.
static func frame_rect(row_name: String, column: int) -> Rect2i:
	var i := row_index(row_name)
	assert(i >= 0, "linha desconhecida: " + row_name)
	var n: int = int(SHEET_ROWS[i][1])
	assert(column >= 0 and column < n,
			"coluna %d fora da linha %s (%d quadros)" % [column, row_name, n])
	return Rect2i((COLUMNS - n) * 64 + column * CELL.x, i * CELL.y, CELL.x, CELL.y)

# ── Camadas / combinações ───────────────────────────────────────────────────

## Caminho da folha de uma camada. `equipped` escolhe base ou armadura.
static func layer_path(layer_index: int, equipped: bool) -> String:
	var l: Dictionary = LAYERS[layer_index]
	return SHEET_DIR + "%s_%s.png" % [l["file"], "armadura" if equipped else "base"]

## Número da combinação (0..15) a partir de um dicionário de armadura no formato
## de GameManager.zael_armor.
static func combo_from_armor(armor: Dictionary) -> int:
	var n := 0
	for l in LAYERS:
		if bool(armor.get(l["piece"], false)):
			n |= int(l["bit"])
	return n

## Inverso de combo_from_armor: dicionário de armadura a partir de 0..15.
static func armor_from_combo(combo: int) -> Dictionary:
	var out := {}
	for l in LAYERS:
		out[l["piece"]] = (combo & int(l["bit"])) != 0
	return out

## Nome legível da combinação, como no índice do pacote (ex.: "05_capacete_bracos").
static func combo_name(combo: int) -> String:
	var parts: Array[String] = []
	# ordem do índice do pacote: capacete, torso, bracos, pernas
	for key in [[1, "capacete"], [2, "torso"], [4, "bracos"], [8, "pernas"]]:
		if combo & int(key[0]):
			parts.append(String(key[1]))
	return "%02d_%s" % [combo, "base" if parts.is_empty() else "_".join(parts)]

# ── Montagem de SpriteFrames ────────────────────────────────────────────────

## Lista [[linha, coluna], ...] dos quadros de uma anim.
static func anim_frames(anim_name: String) -> Array:
	for a in ANIMS:
		if a[0] != anim_name:
			continue
		var row: String = a[1]
		var idx: Array = a[2]
		var out: Array = []
		if idx.is_empty():
			for c in row_count(row):
				out.append([row, c])
		else:
			for c in idx:
				out.append([row, int(c)])
		return out
	return []

## Monta o SpriteFrames completo (todas as anims de ANIMS) para UMA folha.
## Usa AtlasTexture, então os 106 quadros não custam memória extra: todos
## apontam para a mesma textura da folha.
static func build_sprite_frames(sheet: Texture2D) -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	for a in ANIMS:
		var anim_name: String = a[0]
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, float(a[3]))
		frames.set_animation_loop(anim_name, bool(a[4]))
		for rc in anim_frames(anim_name):
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(frame_rect(String(rc[0]), int(rc[1])))
			atlas.filter_clip = true
			frames.add_frame(anim_name, atlas)
	return frames

## Carrega a folha de uma camada e devolve o SpriteFrames pronto.
static func build_layer_frames(layer_index: int, equipped: bool) -> SpriteFrames:
	var tex := load(layer_path(layer_index, equipped)) as Texture2D
	if tex == null:
		push_error("nyxal: folha ausente %s" % layer_path(layer_index, equipped))
		return null
	return build_sprite_frames(tex)
