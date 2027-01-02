extends RefCounted
class_name TileAtlas

# Recorte de atlas de terreno, compartilhado por todo mundo que desenha tile.
#
# POR QUE ISTO EXISTE
#
# Os tilesets V06 passaram de 128×128 (célula de origem 32px, ampliada 2× no
# mundo) para 256×256 (célula de origem 64px, desenhada 1:1). Recursos legados
# — lava, vidro, efeitos — seguem em 32px. Os dois convivem.
#
# O código antigo espalhava `src_ts` (= 32) por dois papéis que só por acidente
# tinham o mesmo número:
#
#   1. tamanho da célula NA ORIGEM — vira 64 na V06;
#   2. meia célula NO MUNDO, usada como deslocamento de desenho
#      (`dy = ... - src_ts`) — continua 32, sempre, em qualquer resolução.
#
# Trocar `_SRC_TS` para 64 sem separar os dois teria deslocado todo piso do jogo
# em 32px. Por isso aqui são nomes diferentes: `cell_size()` é o primeiro,
# `WORLD_HALF` é o segundo. Nunca derive um do outro.

const GRID       := 4       # a grade é 4×4 nas duas gerações
const WORLD_TS   := 64.0    # lado da célula NO MUNDO (game units) — nunca muda
const WORLD_HALF := 32.0    # meia célula NO MUNDO — deslocamento, não resolução

## Lado da célula na textura: 64 na V06 (256/4), 32 no legado (128/4).
static func cell_size(tex: Texture2D) -> float:
	if tex == null:
		return WORLD_HALF
	return float(tex.get_width()) / float(GRID)

## Fator origem-por-unidade-de-mundo: 1.0 na V06, 0.5 no legado.
## É por este número que todo comprimento de destino vira comprimento de origem.
static func ratio(tex: Texture2D) -> float:
	return cell_size(tex) / WORLD_TS

## Recorte de origem da célula (col,row) para um destino de dw×dh unidades de
## mundo. `off_x`/`off_y` deslocam o recorte DENTRO da célula, também em unidades
## de mundo (é assim que a meia célula de 32 vira 32px na V06 e 16px no legado).
static func region(tex: Texture2D, col: int, row: int, dw: float, dh: float,
		off_x: float = 0.0, off_y: float = 0.0) -> Rect2:
	var s := cell_size(tex)
	var k := s / WORLD_TS
	return Rect2(float(col) * s + off_x * k, float(row) * s + off_y * k, dw * k, dh * k)

## Mesmo que region(), com a célula vinda de um Vector2i.
static func region_v(tex: Texture2D, cell: Vector2i, dw: float, dh: float,
		off_x: float = 0.0, off_y: float = 0.0) -> Rect2:
	return region(tex, cell.x, cell.y, dw, dh, off_x, off_y)

## True se a textura é V06 (célula de 64px na origem).
static func is_v06(tex: Texture2D) -> bool:
	return cell_size(tex) >= WORLD_TS
