extends Area2D
class_name ZaelBullet

const SPEED := 500.0

const _TEX_L1 := preload("res://assets/buster/buster_L1.png")
const _TEX_L2 := preload("res://assets/buster/buster_L2.png")
const _TEX_L3 := preload("res://assets/buster/buster_L3.png")

const _N_FRAMES    := 9
const _FPS         := 12.0
const _FRAME_SIZE  := 32.0

var damage: int = 5
var direction: float = 1.0
# Direção 2D opcional (Rapid em 8 direções). ZERO = usa `direction` no eixo X.
var aim: Vector2 = Vector2.ZERO
var speed: float = SPEED
# Alvos extras que o tiro atravessa antes de sumir (-1 = infinito: Nova Buster).
var pierce: int = 0
# Tempo de vida em segundos (Cannon = alcance curto). <= 0 mantém o Timer da cena.
var lifetime: float = 0.0
var tint: Color = Color.WHITE
var source_id: String = "single"
var level: int = 1
var _hit: bool = false
var _hit_targets: Array = []
var _deflected: bool = false
var _deflect_velocity: Vector2 = Vector2.ZERO
var _frame: int = 0
var _frame_timer: float = 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	modulate = tint
	add_to_group("player_bullet")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	if lifetime > 0.0:
		$Timer.wait_time = lifetime
		$Timer.start()
	$Timer.timeout.connect(queue_free)
	queue_redraw()

func _move_dir() -> Vector2:
	return aim.normalized() if aim != Vector2.ZERO else Vector2(direction, 0.0)

func _tex() -> Texture2D:
	match clampi(level, 1, 3):
		1: return _TEX_L1
		2: return _TEX_L2
		_: return _TEX_L3

func _process(delta: float) -> void:
	if _hit:
		return
	_frame_timer += delta
	if _frame_timer >= 1.0 / _FPS:
		_frame_timer -= 1.0 / _FPS
		_frame = (_frame + 1) % _N_FRAMES
		queue_redraw()

func _draw() -> void:
	var tex := _tex()
	if tex == null:
		return
	var half: float = _FRAME_SIZE * 0.5
	var src := Rect2(_frame * _FRAME_SIZE, 0.0, _FRAME_SIZE, _FRAME_SIZE)
	var dst := Rect2(-half, -half, _FRAME_SIZE, _FRAME_SIZE)
	# A arte aponta pra baixo; gira p/ a direção de movimento.
	draw_set_transform(Vector2.ZERO, _move_dir().angle() - PI / 2.0, Vector2.ONE)
	draw_texture_rect_region(tex, dst, src)

func _physics_process(delta: float) -> void:
	if _hit:
		return
	if _deflected:
		_deflect_velocity.y += 980.0 * delta
		global_position += _deflect_velocity * delta
	else:
		global_position += _move_dir() * speed * delta
	for area in get_overlapping_areas():
		_on_area_entered(area)
		if _hit:
			return
	for body in get_overlapping_bodies():
		_on_body_entered(body)
		if _hit:
			return

func deflect_upward() -> void:
	if _deflected:
		return
	_deflected = true
	source_id = "deflected"
	pierce = 0
	_deflect_velocity = Vector2(_move_dir().x * speed, -speed)

func _on_area_entered(area: Area2D) -> void:
	if _hit or not area.has_method("take_damage"):
		return
	_strike(area)

func _on_body_entered(body: Node) -> void:
	if _hit:
		return
	if body.has_method("take_damage"):
		_strike(body)
		return
	_hit = true
	AudioManager.play_sfx(AudioLibrary.sfx_shot_wall)
	$Timer.stop()
	queue_free()

func _strike(target: Node) -> void:
	# Hurtbox (Area2D) e corpo podem ser o mesmo inimigo: dedup pelo dono.
	var owner_node: Node = target.get_parent() if target is Area2D else target
	if _hit_targets.has(owner_node):
		return
	_hit_targets.append(owner_node)
	target.take_damage(damage, source_id)
	if pierce == 0:
		_hit = true
		$Timer.stop()
		queue_free()
	elif pierce > 0:
		pierce -= 1
