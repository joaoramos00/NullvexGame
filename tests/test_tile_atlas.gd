extends TestHarness

# Grade dos tilesets e alinhamento do pé.
#
# Trava o contrato que a V06 trouxe e que é invisível em runtime até alguém
# reclamar que a personagem flutua: a célula de origem passou de 32 para 64px,
# mas a meia célula DE MUNDO continua 32. Confundir os dois desloca todo piso
# do jogo em 32px de uma vez — foi por isso que `_SRC_TS` virou dois nomes.

const V06_DIR := "res://stages/"
const LINKS_JSON := "res://terrain_links/atlas.json"

func _ready() -> void:
	test_cell_size_reads_the_texture()
	test_region_scales_world_to_source()
	test_half_cell_never_scales()
	test_v06_atlases_are_256()
	test_legacy_atlases_still_work()
	test_surface_starts_at_24_and_feet_at_32()
	test_foot_lands_on_the_collision_top()
	test_link_table_matches_the_json()
	test_every_variant_loads()
	finish("TileAtlas")

func test_cell_size_reads_the_texture() -> void:
	var v06 := load("res://stages/stage_01/Stage_01T_z1.png") as Texture2D
	var legacy := load("res://stages/stage_01/stage_01_glass.png") as Texture2D
	check_eq(TileAtlas.cell_size(v06), 64.0, "V06: célula de origem 64 (256/4)")
	check_eq(TileAtlas.cell_size(legacy), 32.0, "legado: célula de origem 32 (128/4)")
	check(TileAtlas.is_v06(v06), "reconhece a V06")
	check(not TileAtlas.is_v06(legacy), "não confunde o legado com V06")

## O recorte converte comprimento de MUNDO em comprimento de ORIGEM pela razão
## da textura: 1:1 na V06, metade no legado.
func test_region_scales_world_to_source() -> void:
	var v06 := load("res://stages/stage_01/Stage_01T_z1.png") as Texture2D
	var legacy := load("res://stages/stage_01/stage_01_glass.png") as Texture2D
	check_eq(TileAtlas.region(v06, 3, 0, 64.0, 64.0), Rect2(192, 0, 64, 64),
			"V06: célula (3,0) inteira")
	check_eq(TileAtlas.region(legacy, 3, 0, 64.0, 64.0), Rect2(96, 0, 32, 32),
			"legado: a mesma célula, metade do tamanho na origem")
	# meia célula de mundo (32) → 32px na V06, 16px no legado
	check_eq(TileAtlas.region(v06, 2, 1, 32.0, 64.0, 32.0, 0.0), Rect2(160, 64, 32, 64),
			"V06: meia célula de mundo = 32px de origem, deslocada 32")
	check_eq(TileAtlas.region(legacy, 2, 1, 32.0, 64.0, 32.0, 0.0), Rect2(80, 32, 16, 32),
			"legado: a mesma meia célula = 16px de origem, deslocada 16")

## A armadilha central: WORLD_HALF é deslocamento, não resolução.
func test_half_cell_never_scales() -> void:
	check_eq(TileAtlas.WORLD_HALF, 32.0, "meia célula de mundo é 32, em qualquer geração")
	check_eq(TileAtlas.WORLD_TS, 64.0, "célula de mundo é 64, em qualquer geração")
	check_eq(TileAtlas.WORLD_HALF, TileAtlas.WORLD_TS / 2.0, "uma é metade da outra")

func test_v06_atlases_are_256() -> void:
	var n := 0
	for path: String in TerrainLinkTable.VARIANTS.keys():
		var tex := load(path) as Texture2D
		if not check(tex != null, "carrega %s" % path.get_file()):
			continue
		n += 1
		if tex.get_width() != 256 or tex.get_height() != 256:
			check(false, "%s deve ser 256×256, é %d×%d" % [path.get_file(), tex.get_width(), tex.get_height()])
	check_eq(n, 36, "são 36 tilesets de terreno")

## Vidro e afins continuam em 128×128 e têm de seguir desenhando igual.
func test_legacy_atlases_still_work() -> void:
	for i in 9:
		var path := "res://stages/stage_%02d/stage_%02d_glass.png" % [i, i]
		if not ResourceLoader.exists(path):
			continue
		var tex := load(path) as Texture2D
		check_eq(TileAtlas.cell_size(tex), 32.0, "%s segue com célula de 32" % path.get_file())

## O contrato visual da V06: a superfície do topo (3,0) começa em y=24 e o pé
## encosta em y=32 — 8px de piso ficam visíveis ATRÁS dos pés.
func test_surface_starts_at_24_and_feet_at_32() -> void:
	check_eq(TerrainLinkTable.BACK, 24, "a superfície começa em y=24")
	check_eq(TerrainLinkTable.FEET, 32, "o pé encosta em y=32")
	check_eq(TerrainLinkTable.FEET - TerrainLinkTable.BACK, 8,
			"sobram 8px de profundidade atrás dos pés")
	# mede na arte, não só na tabela
	var tex := load("res://stages/stage_01/Stage_01T_z1.png") as Texture2D
	var img := tex.get_image()
	var top := -1
	for y in 64:
		for x in 64:
			if img.get_pixel(192 + x, y).a > 0.5:
				top = y
				break
		if top >= 0:
			break
	check_eq(top, 24, "a massa opaca de (3,0) realmente começa em y=24")

## O desenho põe a célula meia altura acima da colisão (`dy = topo − 32`); com a
## superfície da V06 em y=24, a linha do pé (y=32 da célula) cai EXATAMENTE no
## topo da colisão, e a superfície aparece 8px acima dele.
func test_foot_lands_on_the_collision_top() -> void:
	var tex := load("res://stages/stage_01/Stage_01T_z1.png") as Texture2D
	var collision_top := 512.0
	var draw_y := collision_top - TileAtlas.WORLD_HALF
	var ratio := TileAtlas.ratio(tex)
	var feet_world := draw_y + float(TerrainLinkTable.FEET) / ratio
	var surface_world := draw_y + float(TerrainLinkTable.BACK) / ratio
	check_approx(feet_world, collision_top, "a linha do pé cai no topo da colisão")
	check_approx(surface_world, collision_top - 8.0,
			"a superfície desenhada começa 8px acima da colisão")

## A tabela GDScript é gerada do atlas.json; se alguém mexer num sem o outro,
## o jogo carrega variante errada em silêncio.
func test_link_table_matches_the_json() -> void:
	if not check(FileAccess.file_exists(LINKS_JSON), "atlas.json existe"):
		return
	var raw := FileAccess.get_file_as_string(LINKS_JSON)
	var data: Dictionary = JSON.parse_string(raw)
	if not check(data != null, "atlas.json é JSON válido"):
		return
	check_eq(int(data["tile_size"]), TerrainLinkTable.TILE_SIZE, "tile_size bate")
	check_eq(int(data["back"]), TerrainLinkTable.BACK, "back bate")
	check_eq(int(data["feet"]), TerrainLinkTable.FEET, "feet bate")
	var items: Array = data["tilesets"]
	check_eq(items.size(), TerrainLinkTable.VARIANTS.size(), "mesma quantidade de tilesets")
	for item: Dictionary in items:
		var base := "res://" + String(item["base"])
		if not check(TerrainLinkTable.VARIANTS.has(base), "tabela conhece %s" % base.get_file()):
			continue
		var entry: Dictionary = TerrainLinkTable.VARIANTS[base]
		for side: String in ["R", "L", "D", "U"]:
			check_eq(entry[side], "res://" + String(item[side]),
					"%s lado %s bate com o JSON" % [base.get_file(), side])

func test_every_variant_loads() -> void:
	var links := TerrainLinks.new()
	var n := 0
	for path: String in TerrainLinkTable.VARIANTS.keys():
		var base := load(path) as Texture2D
		for side: String in ["R", "L", "D", "U"]:
			var v := links.variant(base, side)
			if v == null:
				check(false, "variante %s de %s não carregou" % [side, path.get_file()])
				continue
			n += 1
			if v.get_width() != 256:
				check(false, "variante %s de %s não é 256 de largura" % [side, path.get_file()])
	check_eq(n, 144, "as 144 variantes carregam")
	check(links.missing_variants().is_empty(), "nenhuma variante faltando")
