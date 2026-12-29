extends Node

# Grade das folhas modulares da Nyxal: confere a fórmula de recorte contra os
# 106 `rect` do JSON que veio no pacote, a soma de bits das 16 combinações e a
# tabela de animações.

const _MAP := "res://characters/ranged/nyxal/sheets/mapa_referencia.json"

func _ready() -> void:
	test_rects_match_shipped_json()
	test_row_counts_sum_to_106()
	test_all_sheets_load_and_have_expected_size()
	test_combo_bits_round_trip()
	test_combo_names_match_package_index()
	test_anim_table_resolves()
	test_shoot_pairs_are_index_aligned()
	test_sprite_scale_puts_feet_on_collision_floor()
	print("=== All NyxalSheet tests passed ===")
	get_tree().quit()

func _load_map() -> Dictionary:
	var f := FileAccess.open(_MAP, FileAccess.READ)
	assert(f != null, "mapa_referencia.json ausente em %s" % _MAP)
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	assert(data is Dictionary, "mapa_referencia.json inválido")
	return data

## O ponto crítico: a fórmula derivada tem de bater com TODOS os 106 rects do
## pacote. Se bater, não precisamos de JSON nem de DirAccess em runtime.
func test_rects_match_shipped_json() -> void:
	var m := _load_map()
	var rows: Array = m["rows"]
	assert(rows.size() == NyxalSheet.ROWS,
			"esperava %d linhas, JSON tem %d" % [NyxalSheet.ROWS, rows.size()])
	var checked := 0
	for ri in rows.size():
		var row: Dictionary = rows[ri]
		var row_name: String = row["name"]
		assert(row_name == String(NyxalSheet.SHEET_ROWS[ri][0]),
				"linha %d: nome %s != %s" % [ri, row_name, NyxalSheet.SHEET_ROWS[ri][0]])
		var frames: Array = row["frames"]
		assert(frames.size() == NyxalSheet.row_count(row_name),
				"linha %s: %d quadros no JSON, %d na tabela"
				% [row_name, frames.size(), NyxalSheet.row_count(row_name)])
		for ci in frames.size():
			var want: Array = frames[ci]["rect"]
			var got := NyxalSheet.frame_rect(row_name, ci)
			assert(got.position.x == int(want[0]) and got.position.y == int(want[1])
					and got.size.x == int(want[2]) and got.size.y == int(want[3]),
					"rect divergente em %s[%d]: %s != %s" % [row_name, ci, got, want])
			checked += 1
	assert(checked == 106, "esperava 106 quadros conferidos, foram %d" % checked)
	print("PASS: test_rects_match_shipped_json (%d rects)" % checked)

func test_row_counts_sum_to_106() -> void:
	var total := 0
	for r in NyxalSheet.SHEET_ROWS:
		total += int(r[1])
	assert(total == 106, "total de quadros = %d, esperado 106" % total)
	print("PASS: test_row_counts_sum_to_106")

func test_all_sheets_load_and_have_expected_size() -> void:
	for i in NyxalSheet.LAYERS.size():
		for equipped in [false, true]:
			var path := NyxalSheet.layer_path(i, equipped)
			var tex := load(path) as Texture2D
			assert(tex != null, "folha ausente: %s" % path)
			assert(tex.get_width() == NyxalSheet.COLUMNS * NyxalSheet.CELL.x,
					"%s: largura %d" % [path, tex.get_width()])
			assert(tex.get_height() == NyxalSheet.ROWS * NyxalSheet.CELL.y,
					"%s: altura %d" % [path, tex.get_height()])
	print("PASS: test_all_sheets_load_and_have_expected_size (8 folhas 1408x1920)")

func test_combo_bits_round_trip() -> void:
	for combo in 16:
		var armor := NyxalSheet.armor_from_combo(combo)
		assert(NyxalSheet.combo_from_armor(armor) == combo,
				"round-trip falhou para %d (%s)" % [combo, armor])
	# soma explícita do LEIA-ME: braços(4) + pernas(8) = 12
	assert(NyxalSheet.combo_from_armor(
			{"helmet": false, "torso": false, "arms": true, "legs": true}) == 12,
			"braços+pernas devem dar 12")
	assert(NyxalSheet.combo_from_armor(
			{"helmet": true, "torso": true, "arms": true, "legs": true}) == 15,
			"armadura completa deve dar 15")
	print("PASS: test_combo_bits_round_trip (16 combinações)")

func test_combo_names_match_package_index() -> void:
	var m := _load_map()
	var want: Array = m["combinations"]
	for combo in 16:
		assert(NyxalSheet.combo_name(combo) == String(want[combo]),
				"nome da combinação %d: %s != %s"
				% [combo, NyxalSheet.combo_name(combo), want[combo]])
	print("PASS: test_combo_names_match_package_index")

func test_anim_table_resolves() -> void:
	for a in NyxalSheet.ANIMS:
		var anim_name: String = a[0]
		var frames := NyxalSheet.anim_frames(anim_name)
		assert(frames.size() > 0, "anim %s sem quadros" % anim_name)
		for rc in frames:
			# frame_rect faz assert se linha/coluna forem inválidas
			NyxalSheet.frame_rect(String(rc[0]), int(rc[1]))
	print("PASS: test_anim_table_resolves (%d anims)" % NyxalSheet.ANIMS.size())

## run/run_shoot, jump/jump_shoot e dash/dash_shoot são 1:1 por índice — é o
## que permite atirar sem reiniciar o ciclo da passada.
func test_shoot_pairs_are_index_aligned() -> void:
	for pair in [["run", "run_shoot"], ["jump", "jump_shoot"], ["dash", "dash_shoot"]]:
		var a := NyxalSheet.anim_frames(String(pair[0])).size()
		var b := NyxalSheet.anim_frames(String(pair[1])).size()
		assert(a == b, "%s(%d) e %s(%d) precisam ter o mesmo número de quadros"
				% [pair[0], a, pair[1], b])
	print("PASS: test_shoot_pairs_are_index_aligned")

## O pé (FOOT_Y na célula) tem de cair no fundo da cápsula de colisão da Nyxal.
func test_sprite_scale_puts_feet_on_collision_floor() -> void:
	var scene := load("res://characters/ranged/nyxal/nyxal.tscn") as PackedScene
	var n: Node = scene.instantiate()
	var col: CollisionShape2D = n.get_node("CollisionShape2D")
	var shape := col.shape as CapsuleShape2D
	var floor_y: float = col.position.y + shape.height * 0.5
	var feet_y: float = NyxalSheet.SPRITE_Y \
			+ (NyxalSheet.FOOT_Y - NyxalSheet.CELL_CENTER.y) * NyxalSheet.SPRITE_SCALE
	assert(is_equal_approx(feet_y, floor_y),
			"pé em y=%.2f mas o chão da colisão é y=%.2f" % [feet_y, floor_y])
	n.free()
	print("PASS: test_sprite_scale_puts_feet_on_collision_floor (y=%.1f)" % floor_y)
