extends RefCounted
class_name TerrainLinks

# Resolve a variante de junta de um terreno V06, com cache.
#
# Cada um dos 36 tilesets tem quatro variantes (R, L, D, U) que são a folha
# INTEIRA com um acabamento metálico nos 16 pixels da borda daquele lado. O
# resto da célula é idêntico à base — por isso trocar a textura de uma célula
# não mexe no índice nem no destino do recorte.
#
# Quem usa: `StageScene._linked_tex()`, uma vez por célula desenhada, com a
# textura já em cache. Nada aqui lê disco por quadro.

var _cache: Dictionary = {}        # caminho res:// → Texture2D
var _missing: Array[String] = []   # variantes que não carregaram (vão ao relatório)

## Textura de junta de `tex` no lado `side` ("R"/"L"/"D"/"U"), ou null quando
## este terreno não tem variante (legado de 32px, lava, vidro) ou o lado não
## existe. Null significa "desenhe a base" — nunca é erro fatal.
func variant(tex: Texture2D, side: String) -> Texture2D:
	if tex == null:
		return null
	var base := tex.resource_path
	if base.is_empty():
		return null
	var entry: Dictionary = TerrainLinkTable.VARIANTS.get(base, {})
	if entry.is_empty():
		return null
	var path: String = entry.get(side, "")
	if path.is_empty():
		return null
	return _load(path)

## True se este terreno participa do sistema de encaixes (é um dos 36 V06).
func has_links(tex: Texture2D) -> bool:
	return tex != null and TerrainLinkTable.VARIANTS.has(tex.resource_path)

## Rótulo legível do terreno ("Ignarath Z2"), ou o nome do arquivo.
func label(tex: Texture2D) -> String:
	if tex == null:
		return "—"
	return TerrainLinkTable.LABELS.get(tex.resource_path, tex.resource_path.get_file())

## Identidade do material: dois terrenos são "o mesmo" se a base é a mesma.
static func material_id(tex: Texture2D) -> String:
	return "" if tex == null else tex.resource_path

func missing_variants() -> Array[String]:
	return _missing

func _load(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null and not _missing.has(path):
		_missing.append(path)
	_cache[path] = tex
	return tex
