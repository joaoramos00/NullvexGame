extends RefCounted
class_name PlayerCharged

# Versões carregadas das habilidades de boss (segurar Z com a habilidade
# equipada + armadura de Braços). Cada uma reaproveita a arte do próprio boss.
# O leque de kunais (Umbraex) usa PlayerShadowKunai com `aim`.

const DAMAGE := 6

# Inimigos ou bosses (os únicos que levam dano das carregadas).
static func is_foe(n: Node) -> bool:
	return n is EnemyBase or n is BossBase

# Projéteis hostis que o Escudo Solar e o Buraco Negro anulam.
static func is_hostile_projectile(a: Node) -> bool:
	if not a is Area2D or a.is_in_group("player_bullet"):
		return false
	var s: Script = a.get_script()
	if s == null:
		return false
	var n := String(s.get_global_name())
	return n.ends_with("Projectile") or n == "StoneBolt"

static func hit(target: Node, dmg: int, source_id: String) -> void:
	if is_foe(target) and target.has_method("take_damage"):
		target.take_damage(dmg, source_id)


# ── Base: Area2D de ataque do player com dano 1x por alvo ────────────────────
class ChargedArea extends Area2D:
	var source_id := ""
	var damage := PlayerCharged.DAMAGE
	var lifetime := 1.0
	var _hit_targets: Array = []

	func _init() -> void:
		collision_layer = 8   # player_attack (quebra entulho / paredes rachadas)
		collision_mask = 4    # enemy

	func _add_rect(size: Vector2, offset := Vector2.ZERO) -> void:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = size
		cs.shape = sh
		cs.position = offset
		add_child(cs)

	func _add_circle(radius: float) -> void:
		var cs := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = radius
		cs.shape = sh
		add_child(cs)

	func _strike_overlaps() -> void:
		for b in get_overlapping_bodies():
			if PlayerCharged.is_foe(b) and not _hit_targets.has(b):
				_hit_targets.append(b)
				PlayerCharged.hit(b, damage, source_id)

	func _tick_life(delta: float) -> bool:
		lifetime -= delta
		if lifetime <= 0.0:
			queue_free()
			return false
		return true


# ── Ignarath: Investida de Chamas (filho do player durante o dash) ───────────
class FlameDash extends ChargedArea:
	const TEX := preload("res://characters/bosses/ignarath/fx_ground_burst.png")
	const FRAMES := 9
	var _t := 0.0

	func _ready() -> void:
		source_id = "ignarath"
		_add_rect(Vector2(96, 96), Vector2(0, 24))

	func _physics_process(delta: float) -> void:
		_t += delta
		_strike_overlaps()
		queue_redraw()
		_tick_life(delta)

	func _draw() -> void:
		var fw := TEX.get_width() / FRAMES
		var f := int(_t * 18.0) % FRAMES
		var src := Rect2(f * fw, 0, fw, TEX.get_height())
		draw_texture_rect_region(TEX, Rect2(-64, -40, 128, 128), src, Color(1, 1, 1, 0.9))


# ── Cryovex: Bloco de Gelo (plataforma temporária) ───────────────────────────
class IceBlock extends StaticBody2D:
	const TILE := preload("res://stages/stage_02/Stage_02T_z1.png")
	const SIZE := Vector2(128, 64)
	var lifetime := 4.0

	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = SIZE
		cs.shape = sh
		add_child(cs)
		# Dano só no instante em que o bloco surge (esmaga quem estiver ali).
		var dmg := ChargedArea.new()
		dmg._add_rect(SIZE + Vector2(16, 16))
		add_child(dmg)
		dmg.body_entered.connect(func(b: Node) -> void: PlayerCharged.hit(b, PlayerCharged.DAMAGE, "cryovex"))
		get_tree().create_timer(0.15).timeout.connect(dmg.queue_free)

	func _physics_process(delta: float) -> void:
		lifetime -= delta
		if lifetime <= 0.0:
			queue_free()
			return
		visible = lifetime > 1.0 or int(lifetime * 10.0) % 2 == 0

	func _draw() -> void:
		var half := SIZE * 0.5
		for i in 2:   # tile FILL (2,1) do gelo da fase 02, um por coluna
			draw_texture_rect_region(TILE, Rect2(-half.x + i * 64, -half.y, 64, 64),
				Rect2(64, 32, 32, 32), Color(0.85, 0.97, 1.0))
		draw_rect(Rect2(-half, SIZE), Color(0.75, 0.95, 1.0, 0.9), false, 2.0)


# ── Voltrix: Tempestade (raio em cada inimigo visível) ───────────────────────
class Storm extends Node2D:
	const ORB_FMT := "res://characters/bosses/voltrix_fx/fx_thunder_orb_f%02d.png"
	var _strikes: Array[Vector2] = []
	var _t := 0.35
	var _top_y := 0.0
	var _orb: Texture2D

	func _ready() -> void:
		z_index = 20
		_orb = load(ORB_FMT % 4)
		var vp := get_viewport()
		var view := vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
		_top_y = view.position.y
		_scan(get_tree().current_scene, view)

	func _scan(node: Node, view: Rect2) -> void:
		for c in node.get_children():
			if PlayerCharged.is_foe(c) and view.has_point((c as Node2D).global_position):
				PlayerCharged.hit(c, PlayerCharged.DAMAGE, "voltrix")
				_strikes.append((c as Node2D).global_position)
			elif c.get_child_count() > 0 and not c is CanvasLayer:
				_scan(c, view)

	func _process(delta: float) -> void:
		_t -= delta
		if _t <= 0.0:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var a := clampf(_t / 0.35, 0.0, 1.0)
		for p in _strikes:
			var local := to_local(p)
			var top := Vector2(local.x, to_local(Vector2(p.x, _top_y)).y)
			var pts := PackedVector2Array([top])
			var steps := 6
			for i in range(1, steps):
				var y := lerpf(top.y, local.y, float(i) / steps)
				pts.append(Vector2(local.x + randf_range(-14, 14), y))
			pts.append(local)
			draw_polyline(pts, Color(1.0, 0.95, 0.4, a), 4.0)
			draw_polyline(pts, Color(1, 1, 1, a), 1.5)
			if _orb:
				draw_texture(_orb, local - _orb.get_size() * 0.5, Color(1, 1, 1, a))


# ── Gravitus: Buraco Negro (puxa inimigos, anula projéteis) ─────────────────
class BlackHole extends Area2D:
	const TEX := preload("res://characters/bosses/gravitus/fx_satellite_blackhole.png")
	const FRAMES := 17
	const RADIUS := 160.0
	var dir := 1.0
	var _t := 0.0
	var _tick := 0.0
	var _life := 3.0

	func _ready() -> void:
		collision_layer = 8
		collision_mask = 0xFFFF   # filtra em código: inimigos + projéteis hostis
		var cs := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = RADIUS
		cs.shape = sh
		add_child(cs)

	func _physics_process(delta: float) -> void:
		_t += delta
		if _t < 0.5:
			global_position.x += dir * 260.0 * delta
		for a in get_overlapping_areas():
			if PlayerCharged.is_hostile_projectile(a):
				a.queue_free()
		_tick -= delta
		var do_dmg := _tick <= 0.0
		if do_dmg:
			_tick = 0.35
		for b in get_overlapping_bodies():
			if not PlayerCharged.is_foe(b):
				continue
			if b is EnemyBase:
				var n := b as Node2D
				n.global_position = n.global_position.move_toward(global_position, 140.0 * delta)
			if do_dmg:
				PlayerCharged.hit(b, 2, "gravitus")
		queue_redraw()
		_life -= delta
		if _life <= 0.0:
			queue_free()

	func _draw() -> void:
		var fw := TEX.get_width() / FRAMES
		# Loop nos frames centrais (buraco aberto); encolhe nos últimos 0.4s.
		var f := 4 + int(_t * 12.0) % 8
		if _life < 0.4:
			f = mini(FRAMES - 1, 12 + int((0.4 - _life) * 12.0))
		var s := 2.0
		var h := float(TEX.get_height())
		draw_texture_rect_region(TEX, Rect2(-fw * s * 0.5, -h * s * 0.5, fw * s, h * s),
			Rect2(f * fw, 0, fw, h))


# ── Galerix: Tornado (coluna de vento + super pulo) ──────────────────────────
class Tornado extends ChargedArea:
	const TEX := preload("res://characters/bosses/galerix/fx_wind_slash.png")
	const FRAMES := 9
	const H := 288.0
	var _t := 0.0

	func _ready() -> void:
		source_id = "galerix"
		lifetime = 1.0
		_add_rect(Vector2(96, H), Vector2(0, -H * 0.5 + 48))

	func _physics_process(delta: float) -> void:
		_t += delta
		_strike_overlaps()
		queue_redraw()
		_tick_life(delta)

	func _draw() -> void:
		var fw := TEX.get_width() / FRAMES
		var fh := float(TEX.get_height())
		var a := clampf(lifetime / 0.3, 0.0, 1.0)
		for i in 5:
			var f := (int(_t * 28.0) + i * 2) % FRAMES
			var y := 48.0 - i * 60.0 - fmod(_t * 240.0, 60.0)
			var w := 64.0 + i * 10.0
			draw_texture_rect_region(TEX, Rect2(-w * 0.5, y - 32, w, 64),
				Rect2(f * fw, 0, fw, fh), Color(0.8, 1.0, 0.9, 0.85 * a))


# ── Luxar: Escudo Solar (3 orbes orbitando o player) ─────────────────────────
class SolarShield extends Node2D:
	const TEX := preload("res://characters/bosses/luxar/luxar_solar_orb.png")
	const FRAMES := 7
	const ORBIT := 64.0
	var lifetime := 6.0
	var _t := 0.0
	var _orbs: Array[Area2D] = []
	var _cooldown: Dictionary = {}

	func _ready() -> void:
		z_index = 5
		for i in 3:
			var o := Area2D.new()
			o.collision_layer = 8
			o.collision_mask = 0xFFFF
			var cs := CollisionShape2D.new()
			var sh := CircleShape2D.new()
			sh.radius = 14.0
			cs.shape = sh
			o.add_child(cs)
			add_child(o)
			_orbs.append(o)

	func _physics_process(delta: float) -> void:
		_t += delta
		lifetime -= delta
		if lifetime <= 0.0:
			queue_free()
			return
		for k in _cooldown.keys():
			_cooldown[k] -= delta
			if _cooldown[k] <= 0.0:
				_cooldown.erase(k)
		for i in _orbs.size():
			var ang := _t * 4.0 + TAU * i / _orbs.size()
			_orbs[i].position = Vector2(cos(ang), sin(ang)) * ORBIT + Vector2(0, 24)
			for a in _orbs[i].get_overlapping_areas():
				if PlayerCharged.is_hostile_projectile(a):
					a.queue_free()
			for b in _orbs[i].get_overlapping_bodies():
				if PlayerCharged.is_foe(b) and not _cooldown.has(b):
					_cooldown[b] = 0.5
					PlayerCharged.hit(b, 3, "luxar")
		queue_redraw()

	func _draw() -> void:
		var fw := TEX.get_width() / FRAMES
		var fh := float(TEX.get_height())
		var f := int(_t * 12.0) % FRAMES
		var a := 1.0 if lifetime > 1.0 else (0.4 + 0.6 * float(int(lifetime * 10.0) % 2))
		for o in _orbs:
			draw_texture_rect_region(TEX, Rect2(o.position - Vector2(24, 24), Vector2(48, 48)),
				Rect2(f * fw, 0, fw, fh), Color(1, 1, 1, a))


# ── Terragor: Terremoto (onda de pedra pelo chão) ────────────────────────────
class StoneQuake extends ChargedArea:
	const TEX := preload("res://characters/bosses/terragor/fx_rock_fragment_idle.png")
	var dir := 1.0
	var breaks_rubble := true
	var _t := 0.0

	func _ready() -> void:
		source_id = "terragor"
		lifetime = 1.1
		_add_rect(Vector2(48, 56))

	func _physics_process(delta: float) -> void:
		_t += delta
		var step := dir * 380.0 * delta
		# Para na parede (raycast à meia altura — o piso embaixo não conta).
		var q := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(step + dir * 24.0, 0), 1)
		var hit := get_world_2d().direct_space_state.intersect_ray(q)
		if hit:
			var wall: Object = hit.collider
			if wall is Node and (wall as Node).is_in_group("rubble_wall"):
				wall.call("_on_hit", self)
			queue_free()
			return
		global_position.x += step
		_strike_overlaps()
		queue_redraw()
		_tick_life(delta)

	func _draw() -> void:
		var tw := float(TEX.get_height())   # fragmento quadrado; 1º frame da tira
		for i in 3:
			var h := 18.0 + 10.0 * absf(sin(_t * 14.0 + i))
			draw_texture_rect_region(TEX, Rect2(-24 + i * 14 - 8, 28 - h - 12, 24, 24),
				Rect2(0, 0, tw, tw), Color(0.9, 0.8, 0.65))
