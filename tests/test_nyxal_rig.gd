extends Node

# A sincronia das camadas acontece no _process da Nyxal (process_priority 100),
# DEPOIS que o AnimatedSprite2D-relógio avançou. `await get_tree().process_frame`
# acorda ANTES desse ponto, então observar ali pega o relógio já avançado e as
# camadas ainda não copiadas — um artefato do ponto de observação, não dessincronia.
# Por isso este nó roda em process_priority 1000 e `_end_of_frame()` espera o
# próprio _process: é o estado real no momento do desenho.

# Integração visual da Nyxal: 4 camadas, sincronia, 16 combinações, troca de
# peça no meio da animação, persistência via save/load e origem do projétil.

var _tick := 0

func _process(_delta: float) -> void:
	_tick += 1

## Espera o fim de um frame completo (depois do sync das camadas).
func _end_of_frame() -> void:
	var start := _tick
	set_process(true)
	while _tick <= start:
		await get_tree().process_frame
	set_process(false)

func _ready() -> void:
	process_priority = 1000
	set_process(false)
	await test_rig_builds_four_layers_in_draw_order()
	await test_all_sixteen_combos_build()
	await test_layers_stay_in_sync_while_playing()
	await test_armor_swap_mid_animation_keeps_phase()
	await test_armor_signal_updates_appearance()
	await test_appearance_follows_save_load()
	await test_shoot_pairs_keep_frame_index()
	await test_jump_phase_frames()
	await test_muzzle_moves_bullet_without_touching_stats()
	await test_no_legacy_frames_in_sprite_frames()
	print("=== All Nyxal rig tests passed ===")
	get_tree().quit()

func _new_nyxal() -> Node:
	var scene := load("res://characters/ranged/nyxal/nyxal.tscn") as PackedScene
	var n = scene.instantiate()
	add_child(n)
	await get_tree().process_frame
	return n

func _set_armor(helmet: bool, torso: bool, arms: bool, legs: bool) -> void:
	GameManager.set_zael_armor("helmet", helmet)
	GameManager.set_zael_armor("torso", torso)
	GameManager.set_zael_armor("arms", arms)
	GameManager.set_zael_armor("legs", legs)

func test_rig_builds_four_layers_in_draw_order() -> void:
	var n = await _new_nyxal()
	assert(n.rig != null, "rig não criado")
	assert(n.rig.layers.size() == 4, "esperava 4 camadas, veio %d" % n.rig.layers.size())
	assert(n.rig.driver == n.get_node("AnimatedSprite2D"),
			"o relógio tem de ser o AnimatedSprite2D da cena")
	# ordem na árvore = ordem de desenho: pernas, torso, capacete, braços
	var want := ["AnimatedSprite2D", "Torso", "Capacete", "Bracos"]
	for i in 4:
		var s: AnimatedSprite2D = n.rig.layers[i]
		assert(s.name == want[i], "camada %d chamada %s, esperado %s" % [i, s.name, want[i]])
		assert(s.sprite_frames != null, "camada %s sem SpriteFrames" % s.name)
		assert(s.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
				"camada %s não está em nearest neighbour" % s.name)
	for i in range(1, 4):
		assert(n.get_child(n.rig.layers[i].get_index()) == n.rig.layers[i])
		assert(n.rig.layers[i].get_index() > n.rig.layers[i - 1].get_index(),
				"camada %s desenha antes da anterior" % n.rig.layers[i].name)
	n.queue_free()
	print("PASS: test_rig_builds_four_layers_in_draw_order")

## As 16 combinações precisam montar e apontar para a folha certa de cada peça.
func test_all_sixteen_combos_build() -> void:
	var n = await _new_nyxal()
	for combo in 16:
		var armor := NyxalSheet.armor_from_combo(combo)
		_set_armor(armor["helmet"], armor["torso"], armor["arms"], armor["legs"])
		n.refresh_armor()
		assert(n.rig.combo == combo,
				"combo %d não aplicado (rig está em %d)" % [combo, n.rig.combo])
		for i in 4:
			var bit: int = int(NyxalSheet.LAYERS[i]["bit"])
			var want_path := NyxalSheet.layer_path(i, (combo & bit) != 0)
			var sf: SpriteFrames = n.rig.layers[i].sprite_frames
			var atlas := sf.get_frame_texture("idle", 0) as AtlasTexture
			assert(atlas != null, "quadro de idle não é AtlasTexture")
			assert(atlas.atlas.resource_path == want_path,
					"combo %d camada %s usa %s, esperado %s"
					% [combo, NyxalSheet.LAYERS[i]["name"],
					   atlas.atlas.resource_path, want_path])
	_set_armor(false, false, false, false)
	n.queue_free()
	print("PASS: test_all_sixteen_combos_build (16/16)")

func test_layers_stay_in_sync_while_playing() -> void:
	var n = await _new_nyxal()
	_set_armor(true, false, true, false)
	n.refresh_armor()
	# sem física: a FSM não sobrescreve a anim que estamos observando
	n.set_physics_process(false)
	for anim in ["idle", "run", "run_shoot", "jump", "dash", "hurt", "climb"]:
		n.get_node("AnimatedSprite2D").play(anim)
		for i in 4:
			await _end_of_frame()
			assert(n.rig.is_in_sync(),
					"camadas fora de sincronia em %s (quadro %d)"
					% [anim, n.get_node("AnimatedSprite2D").frame])
			assert(n.rig.layers[1].animation == anim,
					"camada parou em %s, relógio em %s" % [n.rig.layers[1].animation, anim])
	# espelhamento horizontal também é compartilhado
	n.get_node("AnimatedSprite2D").flip_h = true
	n.rig.sync()
	for i in range(1, 4):
		assert(n.rig.layers[i].flip_h, "camada %s não espelhou" % n.rig.layers[i].name)
	_set_armor(false, false, false, false)
	n.queue_free()
	print("PASS: test_layers_stay_in_sync_while_playing")

## Pegar uma peça no meio de uma corrida não pode fazer a animação pular.
func test_armor_swap_mid_animation_keeps_phase() -> void:
	var n = await _new_nyxal()
	_set_armor(false, false, false, false)
	n.refresh_armor()
	var sp: AnimatedSprite2D = n.get_node("AnimatedSprite2D")
	sp.play("run")
	sp.set_frame_and_progress(6, 0.5)
	GameManager.set_zael_armor("legs", true)   # camada do próprio relógio
	n.refresh_armor()
	assert(sp.animation == "run", "anim perdida na troca: %s" % sp.animation)
	assert(sp.frame == 6, "quadro perdido na troca: %d" % sp.frame)
	assert(is_equal_approx(sp.frame_progress, 0.5),
			"progresso perdido na troca: %f" % sp.frame_progress)
	assert(n.rig.is_in_sync(), "camadas dessincronizadas após a troca")
	_set_armor(false, false, false, false)
	n.queue_free()
	print("PASS: test_armor_swap_mid_animation_keeps_phase")

## Coletar uma peça atualiza a aparência sozinho, pelo sinal do GameManager.
func test_armor_signal_updates_appearance() -> void:
	var n = await _new_nyxal()
	_set_armor(false, false, false, false)
	n.refresh_armor()
	assert(n.rig.combo == 0, "esperava combo 0, veio %d" % n.rig.combo)
	GameManager.set_zael_armor("helmet", true)   # sem chamar refresh_armor()
	await _end_of_frame()
	assert(n.rig.combo == 1, "sinal armor_changed não atualizou (combo %d)" % n.rig.combo)
	_set_armor(false, false, false, false)
	n.queue_free()
	print("PASS: test_armor_signal_updates_appearance")

## Salvar/carregar não pode perder a aparência — e não pode criar um segundo
## sistema de persistência: o estado vem todo de GameManager.zael_armor.
func test_appearance_follows_save_load() -> void:
	var old_path: String = GameManager.save_path
	GameManager.save_path = "user://test_nyxal_rig_save.json"
	_set_armor(true, false, true, true)         # combo 13
	GameManager.save_game()
	_set_armor(false, false, false, false)
	var n = await _new_nyxal()
	assert(n.rig.combo == 0, "aparência não zerou antes do load")
	assert(GameManager.load_game(), "load_game falhou")
	await _end_of_frame()
	assert(n.rig.combo == 13,
			"após o load a aparência devia ser 13, está %d" % n.rig.combo)
	# e uma Nyxal nova (respawn / entrada de fase) nasce já com a aparência certa
	var m = await _new_nyxal()
	assert(m.rig.combo == 13, "respawn nasceu com combo %d" % m.rig.combo)
	n.queue_free()
	m.queue_free()
	GameManager.delete_save()
	GameManager.save_path = old_path
	_set_armor(false, false, false, false)
	print("PASS: test_appearance_follows_save_load")

## Atirar correndo/pulando/dando dash não reinicia o ciclo.
func test_shoot_pairs_keep_frame_index() -> void:
	var n = await _new_nyxal()
	var sp: AnimatedSprite2D = n.get_node("AnimatedSprite2D")
	for pair in [["run", "run_shoot"], ["dash", "dash_shoot"]]:
		sp.play(String(pair[0]))
		sp.set_frame_and_progress(2, 0.25)
		n._play_keeping_phase(String(pair[1]))
		assert(sp.animation == String(pair[1]), "não trocou para %s" % pair[1])
		assert(sp.frame == 2, "%s reiniciou o ciclo (quadro %d)" % [pair[1], sp.frame])
		assert(is_equal_approx(sp.frame_progress, 0.25),
				"%s perdeu o progresso do quadro" % pair[1])
	n.queue_free()
	print("PASS: test_shoot_pairs_keep_frame_index")

## Subida / ápice / queda saem de quadros diferentes da linha jump.
func test_jump_phase_frames() -> void:
	var n = await _new_nyxal()
	n._jump_squat_timer = -1.0
	n._landing_timer = 0.0
	n.velocity.y = -400.0
	assert(n._jump_phase_frame() == 2, "subida devia ser o quadro 2")
	n.velocity.y = 0.0
	assert(n._jump_phase_frame() == 3, "ápice devia ser o quadro 3")
	n.velocity.y = 400.0
	assert(n._jump_phase_frame() == 4, "queda devia ser o quadro 4")
	n._landing_timer = 0.1
	assert(n._jump_phase_frame() == 5, "pouso devia ser o quadro 5")
	n._landing_timer = 0.0
	n._jump_squat_timer = 0.0
	assert(n._jump_phase_frame() == 0, "agachamento inicial devia ser o quadro 0")
	n.queue_free()
	print("PASS: test_jump_phase_frames")

## A origem do projétil muda; dano, velocidade, pierce e escala NÃO.
func test_muzzle_moves_bullet_without_touching_stats() -> void:
	var n = await _new_nyxal()
	n.global_position = Vector2(100.0, 200.0)
	n.facing_right = true
	GameManager.zael_selected_shot = "single"
	var b: ZaelBullet = n._spawn_bullet(1, 1.0, "single")
	var m: Vector2 = n.muzzle_offset(1)
	assert(b.global_position.is_equal_approx(n.global_position + Vector2(m.x, m.y)),
			"projétil em %s, esperado %s"
			% [b.global_position, n.global_position + Vector2(m.x, m.y)])
	assert(b.damage == Zael.BULLET_DAMAGE[1], "dano alterado: %d" % b.damage)
	assert(is_equal_approx(b.speed, ZaelBullet.SPEED), "velocidade alterada")
	assert(b.pierce == 0, "pierce alterado")
	# espelha para a esquerda
	var b2: ZaelBullet = n._spawn_bullet(1, -1.0, "single")
	assert(is_equal_approx(b2.global_position.x, n.global_position.x - m.x),
			"saída não espelhou para a esquerda")
	b.queue_free()
	b2.queue_free()
	n.queue_free()
	print("PASS: test_muzzle_moves_bullet_without_touching_stats")

## A arte nova não pode vir dos PNGs antigos: todo quadro é AtlasTexture de
## uma das 8 folhas modulares.
func test_no_legacy_frames_in_sprite_frames() -> void:
	var n = await _new_nyxal()
	var valid: Array[String] = []
	for i in NyxalSheet.LAYERS.size():
		valid.append(NyxalSheet.layer_path(i, false))
		valid.append(NyxalSheet.layer_path(i, true))
	for layer in n.rig.layers:
		var sf: SpriteFrames = layer.sprite_frames
		for anim in sf.get_animation_names():
			for f in sf.get_frame_count(anim):
				var t := sf.get_frame_texture(anim, f) as AtlasTexture
				assert(t != null, "%s/%s[%d] não é AtlasTexture" % [layer.name, anim, f])
				assert(t.atlas.resource_path in valid,
						"%s/%s[%d] veio de %s" % [layer.name, anim, f, t.atlas.resource_path])
	n.queue_free()
	print("PASS: test_no_legacy_frames_in_sprite_frames")
