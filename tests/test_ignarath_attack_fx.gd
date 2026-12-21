extends Node

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var ok := true
	ok = await _test_fire_beam_uses_modular_visuals() and ok
	ok = await _test_fire_wave_uses_ground_bursts() and ok
	if ok:
		print("PASS: ignarath attack fx (beam modular + wave ground bursts)")
		get_tree().quit(0)
	else:
		printerr("FAIL: ignarath attack fx (beam modular + wave ground bursts)")
		get_tree().quit(1)

func _test_fire_beam_uses_modular_visuals() -> bool:
	var beam: Node2D = load("res://characters/bosses/ignarath/fire_beam.gd").new()
	beam.origin = Vector2(100.0, 100.0)
	beam.floor_y = 260.0
	beam.sweep_time = 1.0
	add_child(beam)
	await get_tree().process_frame

	var origin_spr := beam.get_node_or_null("OriginSprite") as Sprite2D
	var body := beam.get_node_or_null("BodyLine") as Line2D
	var end_spr := beam.get_node_or_null("EndSprite") as Sprite2D

	var ok := true
	ok = _check(origin_spr != null, "fire_beam has OriginSprite") and ok
	ok = _check(body != null, "fire_beam has BodyLine") and ok
	ok = _check(end_spr != null, "fire_beam has EndSprite") and ok
	if origin_spr != null:
		ok = _check(origin_spr.texture != null, "OriginSprite texture loaded") and ok
		ok = _check(origin_spr.hframes == 2 and origin_spr.vframes == 2, "OriginSprite is 2x2 sheet") and ok
	if body != null:
		ok = _check(body.texture is AtlasTexture or body.default_color.r > 0.8, "BodyLine has fire appearance") and ok
		ok = _check(body.points.size() == 2, "BodyLine spans beam endpoints") and ok
		ok = _check(absf(body.width - beam.half_width * 2.0) < 0.1, "BodyLine width follows half_width") and ok
	if end_spr != null:
		ok = _check(end_spr.texture != null, "EndSprite texture loaded") and ok
		ok = _check(end_spr.hframes == 2 and end_spr.vframes == 2, "EndSprite is 2x2 sheet") and ok
	beam.queue_free()
	return ok

func _test_fire_wave_uses_ground_bursts() -> bool:
	# O visual modular (WaveStartSprite/WaveBodyLine/WaveEndSprite) foi removido
	# de propósito em cbb42c3 ("só ground bursts ficam"); b4d2fef tentou trazer
	# um corpo visual persistente de volta e 3aa35af reverteu. Hoje o sinal
	# visual da onda são os ground bursts spawnados ao longo do trajeto, e
	# _ready() já solta o primeiro para o hitbox nunca viajar sem aviso.
	var wave: Area2D = load("res://characters/bosses/ignarath/fire_wave.gd").new()
	wave.wave_w = 180.0
	wave.wave_h = 56.0
	wave.despawn_x = 10000.0
	add_child(wave)
	await get_tree().process_frame

	var collision := wave.get_node_or_null("CollisionShape2D") as CollisionShape2D

	var ok := true
	ok = _check(collision != null, "fire_wave keeps collision shape") and ok
	if collision != null:
		var rect := collision.shape as RectangleShape2D
		ok = _check(rect != null and rect.size == Vector2(wave.wave_w, wave.wave_h),
			"fire_wave hitbox segue wave_w/wave_h") and ok

	# Os bursts são irmãos da onda (add_child no get_parent()), não filhos.
	var burst: AnimatedSprite2D = null
	for child in get_children():
		if child is AnimatedSprite2D:
			burst = child as AnimatedSprite2D
			break
	ok = _check(burst != null, "fire_wave solta um ground burst já no _ready()") and ok
	if burst != null:
		var sf := burst.sprite_frames
		ok = _check(sf != null and sf.has_animation("burst"), "ground burst tem a animação 'burst'") and ok
		ok = _check(sf != null and sf.get_frame_count("burst") == 9, "ground burst tem 9 frames") and ok
		ok = _check(not sf.get_animation_loop("burst"), "ground burst não faz loop") and ok
		burst.queue_free()

	# Trava o design atual: os sprites modulares antigos não devem voltar sem
	# que este teste seja revisto junto.
	ok = _check(wave.get_node_or_null("WaveStartSprite") == null
		and wave.get_node_or_null("WaveBodyLine") == null
		and wave.get_node_or_null("WaveEndSprite") == null,
		"fire_wave não recria o visual modular antigo") and ok

	wave.queue_free()
	return ok

func _check(cond: bool, msg: String) -> bool:
	if cond:
		print("  PASS: " + msg)
	else:
		printerr("  FAIL: " + msg)
	return cond
