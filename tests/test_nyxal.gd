extends Node

const EXPECTED_ANIMS := [
	"idle", "run_start", "run", "run_stop", "jump",
	"shoot_1", "shoot_2", "shoot_3", "dash", "wall_slide",
	"hurt", "death", "run_shoot", "jump_shoot", "dash_shoot",
]

# Contagens das anims montadas das folhas modulares (ver NyxalSheet.ANIMS).
# Se mudar a tabela de anims, ajustar aqui — não no montador.
const EXPECTED_FRAMES := {
	"idle": 5, "run_start": 2, "run": 11, "run_stop": 2, "jump": 6,
	"shoot_1": 3, "shoot_2": 4, "shoot_3": 6, "dash": 4, "wall_slide": 2,
	"hurt": 5, "death": 6, "run_shoot": 11, "jump_shoot": 6, "dash_shoot": 4,
}

# Linhas da folha registradas mesmo sem estado da FSM ligado a elas.
const EXPECTED_EXTRA_ANIMS := [
	"teleport", "arrival", "attack", "climb", "kneel", "air_attack",
	"portraits", "projectiles", "hurt_flash",
]

func _ready() -> void:
	await test_nyxal_instantiates()
	await test_nyxal_is_zael_subclass()
	await test_nyxal_has_all_animations()
	await test_nyxal_frame_counts()
	await test_nyxal_registers_extra_sheet_rows()
	print("=== All Nyxal tests passed ===")
	get_tree().quit()

func _new_nyxal() -> Node:
	var scene := load("res://characters/ranged/nyxal/nyxal.tscn") as PackedScene
	var n = scene.instantiate()
	add_child(n)
	await get_tree().process_frame  # let _ready() run
	return n

func test_nyxal_instantiates() -> void:
	var scene := load("res://characters/ranged/nyxal/nyxal.tscn") as PackedScene
	assert(scene != null, "nyxal.tscn missing")
	var n = scene.instantiate()
	assert(n != null, "instantiate() failed")
	n.free()
	print("PASS: test_nyxal_instantiates")

func test_nyxal_is_zael_subclass() -> void:
	var n = await _new_nyxal()
	assert(n is Zael, "Nyxal must inherit Zael (needed for is-checks across the code)")
	n.queue_free()
	print("PASS: test_nyxal_is_zael_subclass")

func test_nyxal_has_all_animations() -> void:
	var n = await _new_nyxal()
	var sprite: AnimatedSprite2D = n.get_node("AnimatedSprite2D")
	var got: PackedStringArray = sprite.sprite_frames.get_animation_names()
	for anim in EXPECTED_ANIMS:
		assert(anim in got, "missing animation: %s (got %s)" % [anim, got])
	n.queue_free()
	print("PASS: test_nyxal_has_all_animations")

func test_nyxal_frame_counts() -> void:
	var n = await _new_nyxal()
	var sprite: AnimatedSprite2D = n.get_node("AnimatedSprite2D")
	for anim in EXPECTED_ANIMS:
		var got: int = sprite.sprite_frames.get_frame_count(anim)
		var want: int = EXPECTED_FRAMES[anim]
		assert(got == want, "anim %s: expected %d frames, got %d" % [anim, want, got])
	n.queue_free()
	print("PASS: test_nyxal_frame_counts")

## As linhas do pacote que ainda não têm estado na FSM ficam registradas para
## uso futuro (e para a cena de visualização), sem mudar mecânica nenhuma.
func test_nyxal_registers_extra_sheet_rows() -> void:
	var n = await _new_nyxal()
	var sprite: AnimatedSprite2D = n.get_node("AnimatedSprite2D")
	var got: PackedStringArray = sprite.sprite_frames.get_animation_names()
	for anim in EXPECTED_EXTRA_ANIMS:
		assert(anim in got, "missing sheet row animation: %s (got %s)" % [anim, got])
	n.queue_free()
	print("PASS: test_nyxal_registers_extra_sheet_rows")
