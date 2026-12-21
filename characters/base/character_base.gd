extends CharacterBody2D
class_name CharacterBase

signal died
signal damaged(amount: int)
signal hp_changed(current: int, maximum: int)

const GRAVITY := 980.0
const SPEED := 200.0
const JUMP_VELOCITY := -480.0
const DASH_SPEED := 720.0
const KILL_Y := 1500.0  # default; stages override via `kill_y` (see stage_scene._apply_kill_plane)
const DASH_DURATION := 0.22
const DASH_COOLDOWN := 0.4
const DOUBLE_TAP_WINDOW := 0.25
const COYOTE_TIME := 0.12
const INVINCIBILITY_DURATION := 1.5
const AIR_WALK_DURATION := 0.3
const WALL_SLIDE_SPEED := 60.0
const WALL_JUMP_H := 300.0
const WALL_JUMP_V := -500.0
const WALL_JUMP_LOCK := 0.20  # trava o air-control horizontal após o wall-jump → arco diagonal (MMX)
const WALL_JUMP_H_DASH := 460.0  # segurando dash no wall jump → salto mais longo (= _DASH_JUMP_SPEED do Zael)
const WALL_JUMP_LOCK_DASH := 0.26
const WALL_GRAB_MAX_RISE := 160.0  # agarra a parede mesmo subindo até esta velocidade → encadeia parede→parede
const WALL_COYOTE_TIME := 0.15  # janela pós-soltar da parede em que o wall jump ainda vale (travessia)
const WALL_CLING_TIME := 0.18
const JUMP_BUFFER_TIME := 0.10
const WALL_JUMP_DIAGONAL_V := -560.0
const WALL_JUMP_DIAGONAL_H := 140.0
const ICE_ACCEL := 420.0
const ICE_FRICTION := 180.0
const ICE_DASH_START_SPEED := 320.0
const ICE_DASH_MAX_SPEED := 560.0
const ICE_DASH_ACCEL := 1800.0

@export var max_hp: int = 100
var current_hp: int = 100
var is_dead: bool = false
var is_invincible: bool = false
var active_ability: String = ""
var facing_right: bool = true
var gravity_scale: float = 1.0
var kill_y: float = KILL_Y  # world-space Y below which the player dies; set per-stage

var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_speed_current: float = DASH_SPEED
var _coyote_timer: float = 0.0
var _invincibility_timer: float = 0.0
var _air_walk_timer: float = 0.0
var _dash_direction: float = 1.0
var _double_tap_timer: float = 0.0
var _double_tap_dir: float = 0.0
var _is_wall_sliding := false
var _wall_normal := Vector2.ZERO
var _wall_cling_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _wall_jump_lock_timer: float = 0.0
var _wall_jump_dash_speed: float = 0.0  # >0 = wall jump com dash: air-control mantém esta velocidade até pousar/agarrar
var _wall_coyote_timer: float = 0.0
var _wall_dash_available: bool = false
var _was_wall_sliding: bool = false
var _stage_ice_contacts: int = 0
var _stage_on_ice: bool = false
var door_walk_speed: float = 0.0
var door_locked: bool = false
var is_stunned: bool = false
var _stun_timer: float = 0.0

func _ready() -> void:
	max_hp = GameManager.max_hp
	current_hp = max_hp
	queue_redraw()

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if global_position.y > kill_y:
		_die()
		return
	_handle_ability_switch()
	_tick_timers(delta)
	_update_wall_slide()
	_apply_gravity(delta)
	_handle_dash(delta)
	_handle_movement(delta)
	_handle_jump()
	move_and_slide()
	_update_facing()

# Troca de habilidade em tempo real (Q/E, estilo Mega Man X) — não passa pelo
# menu de pausa. Só roda quando o jogo não está pausado (o próprio menu de
# pausa trata Q/E enquanto pausado, via _unhandled_input em pause_menu.gd).
func _handle_ability_switch() -> void:
	if Input.is_action_just_pressed("ability_prev"):
		GameManager.cycle_ability(-1)
	elif Input.is_action_just_pressed("ability_next"):
		GameManager.cycle_ability(1)

# Paralisa o player (sem mover/pular/dashar) por `duration` segundos — usado
# pelo Smash do Terragor quando o impacto pega o player no chão/na parede.
func stun(duration: float) -> void:
	is_stunned = true
	_stun_timer = duration
	velocity = Vector2.ZERO

func _tick_timers(delta: float) -> void:
	if _stun_timer > 0.0:
		_stun_timer -= delta
		if _stun_timer <= 0.0:
			is_stunned = false
	if _invincibility_timer > 0.0:
		_invincibility_timer -= delta
		if _invincibility_timer <= 0.0:
			is_invincible = false
	if is_invincible:
		modulate.a = 0.35 if int(Time.get_ticks_msec() / 80) % 2 == 0 else 1.0
	else:
		modulate.a = 1.0
	if _dash_cooldown_timer > 0.0:
		_dash_cooldown_timer -= delta
	if _air_walk_timer > 0.0:
		_air_walk_timer -= delta
	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer -= delta
	if _wall_jump_lock_timer > 0.0:
		_wall_jump_lock_timer -= delta
	if _wall_cling_timer > 0.0:
		_wall_cling_timer -= delta
	if _wall_coyote_timer > 0.0:
		_wall_coyote_timer -= delta
	if is_on_floor():
		_coyote_timer = COYOTE_TIME
		_wall_jump_dash_speed = 0.0
		_wall_coyote_timer = 0.0
	elif _coyote_timer > 0.0:
		_coyote_timer -= delta

func _update_wall_slide() -> void:
	_was_wall_sliding = _is_wall_sliding
	if _is_dashing or is_on_floor():
		_is_wall_sliding = false
		_wall_cling_timer = 0.0
		return
	var dir := Input.get_axis("move_left", "move_right")
	# velocity.y >= -WALL_GRAB_MAX_RISE: agarra ainda subindo (final do arco) pra encadear
	# parede→parede sem esperar cair; o limite evita grudar no começo do pulo (sobe a 480)
	if is_on_wall() and dir != 0.0 and velocity.y >= -WALL_GRAB_MAX_RISE:
		if _touching_no_grab_wall():
			_is_wall_sliding = false
			_wall_cling_timer = 0.0
			return
		if not _was_wall_sliding:
			_wall_cling_timer = WALL_CLING_TIME
			_wall_dash_available = true
			_wall_jump_dash_speed = 0.0
			_on_wall_grabbed()
		_is_wall_sliding = true
		_wall_normal = get_wall_normal()
	else:
		if _was_wall_sliding:
			_wall_coyote_timer = WALL_COYOTE_TIME  # soltou sem pular → janela de travessia
		_is_wall_sliding = false

func _touching_no_grab_wall() -> bool:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var n := col.get_normal()
		var collider := col.get_collider()
		if abs(n.x) > abs(n.y) and is_instance_valid(collider) and collider.is_in_group("no_wall_grab"):
			return true
	return false

func _apply_gravity(delta: float) -> void:
	if _is_dashing:
		return
	if _air_walk_timer > 0.0:
		velocity.y = 0.0
		return
	if not is_on_floor():
		if _wall_cling_timer > 0.0:
			velocity.y = 0.0
			return
		velocity.y += GRAVITY * gravity_scale * delta
		if _is_wall_sliding and velocity.y > WALL_SLIDE_SPEED:
			velocity.y = WALL_SLIDE_SPEED

func _handle_movement(delta: float) -> void:
	if door_locked or is_stunned:
		_is_dashing = false
		velocity.x = 0.0
		return
	if _is_dashing:
		_apply_dash_movement(delta)
		return
	if door_walk_speed != 0.0:
		velocity.x = door_walk_speed
		return
	if _wall_jump_lock_timer > 0.0:
		return  # preserva o impulso diagonal do wall-jump (arco MMX) antes do air-control
	var direction := Input.get_axis("move_left", "move_right")
	_apply_horizontal_movement(direction, delta, is_on_floor())

func _apply_horizontal_movement(direction: float, delta: float, on_floor: bool) -> void:
	if direction != 0.0:
		if _stage_on_ice and on_floor:
			velocity.x = move_toward(velocity.x, direction * SPEED, ICE_ACCEL * delta)
		elif not on_floor and _wall_jump_dash_speed > 0.0:
			velocity.x = direction * _wall_jump_dash_speed
		else:
			velocity.x = direction * SPEED
	else:
		var friction := ICE_FRICTION * delta if _stage_on_ice and on_floor else SPEED
		velocity.x = move_toward(velocity.x, 0.0, friction)

func _apply_dash_movement(delta: float) -> void:
	if _stage_on_ice:
		_dash_speed_current = move_toward(_dash_speed_current, ICE_DASH_MAX_SPEED, ICE_DASH_ACCEL * delta)
	else:
		_dash_speed_current = DASH_SPEED
	velocity.x = _dash_speed_current * _dash_direction

func set_stage_ice(value: bool) -> void:
	if value:
		_stage_ice_contacts += 1
	else:
		_stage_ice_contacts = maxi(0, _stage_ice_contacts - 1)
	_stage_on_ice = _stage_ice_contacts > 0

func apply_stage_wind(force_delta: Vector2) -> void:
	velocity += force_delta

func _apply_wall_jump() -> void:
	# MMX: chuta sempre na diagonal pra cima e pra LONGE da parede. O lockout
	# (ver _handle_movement) segura o impulso horizontal por um instante pro arco
	# diagonal acontecer — sem ele, o air-control zerava o empurrão e subia reto.
	# Segurando dash: kick mais longo (arco esticado) e o air-control preserva a velocidade.
	var dash_held := Input.is_action_pressed("dash")
	var h: float = WALL_JUMP_H_DASH if dash_held else WALL_JUMP_H
	velocity.x = _wall_normal.x * h
	velocity.y = WALL_JUMP_V
	_wall_jump_dash_speed = h if dash_held else 0.0
	AudioManager.play_sfx(AudioLibrary.sfx_wall_jump)
	_wall_jump_lock_timer = WALL_JUMP_LOCK_DASH if dash_held else WALL_JUMP_LOCK
	_is_wall_sliding = false
	_wall_coyote_timer = 0.0
	_wall_cling_timer = 0.0
	_jump_buffer_timer = 0.0
	_double_tap_timer = 0.0
	_double_tap_dir = 0.0
	_on_wall_jumped()

func _can_wall_jump() -> bool:
	# Slide ativo, ou acabou de soltar da parede (coyote) e está no ar.
	# No chão o timer é zerado em _tick_timers, então pulo de chão mantém prioridade.
	return _is_wall_sliding or (_wall_coyote_timer > 0.0 and not is_on_floor())

func _handle_jump() -> void:
	if _is_dashing or door_walk_speed != 0.0 or door_locked or is_stunned:
		return
	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = JUMP_BUFFER_TIME
	if _jump_buffer_timer <= 0.0:
		return
	if _can_wall_jump():
		_apply_wall_jump()
		return
	if is_on_floor() or _coyote_timer > 0.0:
		velocity.y = JUMP_VELOCITY
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		AudioManager.play_sfx(AudioLibrary.sfx_jump)

func _handle_dash(delta: float) -> void:
	if door_walk_speed != 0.0 or door_locked or is_stunned:
		return
	if _is_dashing:
		_dash_timer -= delta
		if _dash_timer <= 0.0:
			_is_dashing = false
		return
	if _double_tap_timer > 0.0:
		_double_tap_timer -= delta
	var on_ground := is_on_floor() or _coyote_timer > 0.0
	if Input.is_action_just_pressed("dash") and _dash_cooldown_timer <= 0.0:
		if on_ground:
			_start_dash()
			return
		# (wall-dash removido: dashar na parede corria pra fora dela e atrapalhava o wall-jump)
	if _dash_cooldown_timer <= 0.0 and on_ground:
		for dir in [[1.0, "move_right"], [-1.0, "move_left"]]:
			if Input.is_action_just_pressed(dir[1]):
				if _double_tap_dir == dir[0] and _double_tap_timer > 0.0:
					_double_tap_timer = 0.0
					_double_tap_dir = 0.0
					_start_dash(dir[0])
				else:
					_double_tap_dir = dir[0]
					_double_tap_timer = DOUBLE_TAP_WINDOW

func _start_dash(dir: float = 0.0) -> void:
	_is_dashing = true
	AudioManager.play_sfx(AudioLibrary.sfx_dash)
	_dash_timer = DASH_DURATION
	_dash_cooldown_timer = DASH_COOLDOWN
	_dash_direction = dir if dir != 0.0 else (1.0 if facing_right else -1.0)
	_dash_speed_current = ICE_DASH_START_SPEED if _stage_on_ice else DASH_SPEED
	velocity.y = 0.0

func _update_facing() -> void:
	if velocity.x > 0.0:
		facing_right = true
	elif velocity.x < 0.0:
		facing_right = false

func _on_wall_grabbed() -> void:
	pass

func _on_wall_jumped() -> void:
	AudioManager.play_sfx(AudioLibrary.sfx_jump)

func take_damage(amount: int, _source_id: String = "") -> void:
	if is_invincible or is_dead:
		return
	current_hp = max(0, current_hp - amount)
	is_invincible = true
	_invincibility_timer = INVINCIBILITY_DURATION
	AudioManager.play_sfx(AudioLibrary.sfx_player_damage)
	damaged.emit(amount)
	hp_changed.emit(current_hp, max_hp)
	if current_hp == 0:
		_die()

func kill() -> void:
	# Instant death that ignores i-frames and armor — used by hazards like lava.
	if is_dead:
		return
	current_hp = 0
	hp_changed.emit(current_hp, max_hp)
	_die()

func _die() -> void:
	is_dead = true
	velocity = Vector2.ZERO
	AudioManager.play_sfx(AudioLibrary.sfx_player_death)
	_play_death_animation()

func _play_death_animation() -> void:
	died.emit()

func respawn(position: Vector2) -> void:
	global_position = position
	current_hp = GameManager.max_hp
	is_dead = false
	is_invincible = false
	_invincibility_timer = 0.0
	velocity = Vector2.ZERO
	hp_changed.emit(current_hp, max_hp)

func heal(amount: int) -> void:
	current_hp = min(current_hp + amount, max_hp)
	hp_changed.emit(current_hp, max_hp)

func activate_air_walk(duration: float = AIR_WALK_DURATION) -> void:
	_air_walk_timer = duration
