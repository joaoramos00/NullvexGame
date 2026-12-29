extends Control

# Visualizador da Nyxal — cena exclusiva para inspecionar a arte nova.
#
#   godot4 --path . res://tests/nyxal_viewer.tscn
#
# Permite: trocar entre as 16 combinações de armadura, escolher a animação,
# pausar e avançar quadro a quadro, mudar a velocidade, espelhar na horizontal
# e ver o alinhamento dos pés e a cápsula de colisão.
#
# Teclado: ←/→ combinação · ↑/↓ animação · Espaço pausa · ,/. quadro a quadro ·
#          -/+ velocidade · F espelha · G grade · C colisão · R reinicia a anim.
#
# A lista de animações sai de NyxalSheet.ANIMS, então `death` (Desligamento, os
# 8 quadros da linha 17) aparece sozinha — e o painel mostra fps, duração e se
# repete, que é o que prova os 0,60s sem loop quadro a quadro.

const _NYXAL := "res://characters/ranged/nyxal/nyxal.tscn"

var _nyxal: Node2D
var _sprite: AnimatedSprite2D
var _stage: Control
var _overlay: Control

var _combo := 0
var _anim_idx := 0
var _speed := 1.0
var _paused := false
var _flip := false
var _zoom := 4.0
var _show_grid := true
var _show_collision := true

var _anim_names: Array[String] = []

var _combo_label: Label
var _anim_label: Label
var _frame_label: Label
var _speed_label: Label
var _combo_option: OptionButton
var _anim_option: OptionButton

func _ready() -> void:
	process_priority = 2000   # lê o estado já sincronizado pelo rig
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_spawn_nyxal()
	_apply_combo()
	_apply_anim()

# ── Montagem ────────────────────────────────────────────────────────────────

func _spawn_nyxal() -> void:
	var scene := load(_NYXAL) as PackedScene
	_nyxal = scene.instantiate()
	# só a arte: nada de gravidade, input, tiro ou colisão nesta cena
	_nyxal.set_physics_process(false)
	_nyxal.set_process_input(false)
	_stage.add_child(_nyxal)
	_sprite = _nyxal.get_node("AnimatedSprite2D")
	for a in NyxalSheet.ANIMS:
		_anim_names.append(String(a[0]))
	for n in _anim_names:
		_anim_option.add_item(n)
	_reposition()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.09, 0.13)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)

	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(360, 0)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Nyxal — visualizador de armadura"
	box.add_child(title)

	_combo_option = OptionButton.new()
	for i in 16:
		_combo_option.add_item("%s" % NyxalSheet.combo_name(i))
	_combo_option.item_selected.connect(func(i: int) -> void:
		_combo = i
		_apply_combo())
	box.add_child(_combo_option)

	_anim_option = OptionButton.new()
	_anim_option.item_selected.connect(func(i: int) -> void:
		_anim_idx = i
		_apply_anim())
	box.add_child(_anim_option)

	var row := HBoxContainer.new()
	box.add_child(row)
	row.add_child(_button("<< quadro", func() -> void: _step(-1)))
	row.add_child(_button("pausa", func() -> void: _toggle_pause()))
	row.add_child(_button("quadro >>", func() -> void: _step(1)))

	var row2 := HBoxContainer.new()
	box.add_child(row2)
	row2.add_child(_button("- vel", func() -> void: _set_speed(_speed / 1.5)))
	row2.add_child(_button("+ vel", func() -> void: _set_speed(_speed * 1.5)))
	row2.add_child(_button("espelhar", func() -> void:
		_flip = not _flip
		_sprite.flip_h = _flip
		_nyxal.rig.sync()))

	var row3 := HBoxContainer.new()
	box.add_child(row3)
	row3.add_child(_button("- zoom", func() -> void: _set_zoom(_zoom - 1.0)))
	row3.add_child(_button("+ zoom", func() -> void: _set_zoom(_zoom + 1.0)))
	row3.add_child(_button("grade", func() -> void: _show_grid = not _show_grid))
	row3.add_child(_button("colisao", func() -> void: _show_collision = not _show_collision))

	_combo_label = Label.new(); box.add_child(_combo_label)
	_anim_label = Label.new();  box.add_child(_anim_label)
	_frame_label = Label.new(); box.add_child(_frame_label)
	_speed_label = Label.new(); box.add_child(_speed_label)

	var help := Label.new()
	help.text = "←/→ combo · ↑/↓ anim · Espaco pausa · ,/. quadro\n-/+ velocidade · F espelha · G grade · C colisao"
	help.add_theme_font_size_override("font_size", 12)
	box.add_child(help)

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	return b

# ── Controle ────────────────────────────────────────────────────────────────

func _apply_combo() -> void:
	var armor := NyxalSheet.armor_from_combo(_combo)
	for piece in armor:
		GameManager.set_zael_armor(piece, bool(armor[piece]))
	_nyxal.refresh_armor()
	_combo_option.selected = _combo

func _apply_anim() -> void:
	var anim := _anim_names[_anim_idx]
	_paused = false
	_sprite.play(anim)
	_sprite.set_frame_and_progress(0, 0.0)
	_sprite.speed_scale = 0.0 if _paused else _speed
	_sprite.flip_h = _flip
	_anim_option.selected = _anim_idx
	_nyxal.rig.sync()

func _toggle_pause() -> void:
	_paused = not _paused
	_sprite.speed_scale = 0.0 if _paused else _speed

func _set_speed(v: float) -> void:
	_speed = clampf(v, 0.05, 4.0)
	if not _paused:
		_sprite.speed_scale = _speed

func _step(delta: int) -> void:
	_paused = true
	_sprite.speed_scale = 0.0
	var n := _sprite.sprite_frames.get_frame_count(_sprite.animation)
	if n > 0:
		_sprite.set_frame_and_progress((_sprite.frame + delta + n) % n, 0.0)
	_nyxal.rig.sync()

func _set_zoom(v: float) -> void:
	_zoom = clampf(v, 1.0, 10.0)
	_reposition()

func _reposition() -> void:
	_nyxal.scale = Vector2(_zoom, _zoom)
	_nyxal.position = Vector2(size.x * 0.62, size.y * 0.80)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).keycode:
		KEY_RIGHT: _combo = (_combo + 1) % 16; _apply_combo()
		KEY_LEFT:  _combo = (_combo + 15) % 16; _apply_combo()
		KEY_DOWN:  _anim_idx = (_anim_idx + 1) % _anim_names.size(); _apply_anim()
		KEY_UP:    _anim_idx = (_anim_idx - 1 + _anim_names.size()) % _anim_names.size(); _apply_anim()
		KEY_SPACE: _toggle_pause()
		KEY_COMMA: _step(-1)
		KEY_PERIOD: _step(1)
		KEY_MINUS: _set_speed(_speed / 1.5)
		KEY_EQUAL, KEY_PLUS: _set_speed(_speed * 1.5)
		KEY_F:
			_flip = not _flip
			_sprite.flip_h = _flip
			_nyxal.rig.sync()
		KEY_R: _apply_anim()      # reinicia do quadro 1 (útil em death)
		KEY_G: _show_grid = not _show_grid
		KEY_C: _show_collision = not _show_collision
		KEY_ESCAPE: get_tree().quit()

func _process(_delta: float) -> void:
	if _nyxal == null:
		return
	_reposition()
	_combo_label.text = "Combinacao %d — %s" % [_combo, NyxalSheet.combo_name(_combo)]
	var sync := "OK" if _nyxal.rig.is_in_sync() else "DESSINCRONIZADO"
	_anim_label.text = "Anim: %s   camadas: %s" % [_sprite.animation, sync]
	var total: int = _sprite.sprite_frames.get_frame_count(_sprite.animation)
	var fps: float = _sprite.sprite_frames.get_animation_speed(_sprite.animation)
	var loops: bool = _sprite.sprite_frames.get_animation_loop(_sprite.animation)
	_frame_label.text = "Quadro %d/%d (progresso %.2f) — %.2f fps, %.2fs, %s" % [
		_sprite.frame + 1, total, _sprite.frame_progress, fps,
		(float(total) / fps) if fps > 0.0 else 0.0,
		"em loop" if loops else "uma vez"]
	_speed_label.text = "Velocidade %.2fx%s   zoom %.0fx   %s" % [
		_speed, "  [PAUSADO]" if _paused else "",
		_zoom, "espelhado" if _flip else "normal"]
	_overlay.queue_redraw()

# ── Guias de alinhamento ────────────────────────────────────────────────────

func _draw_overlay() -> void:
	if _nyxal == null:
		return
	var o := _nyxal.position
	var z := _zoom
	if _show_grid:
		# linha do chão: onde o pé TEM de encostar
		var floor_y: float = o.y + 82.0 * z
		_overlay.draw_line(Vector2(0, floor_y), Vector2(size.x, floor_y),
				Color(0.3, 1.0, 0.45, 0.9), 2.0)
		# eixo vertical do corpo
		_overlay.draw_line(Vector2(o.x, 0), Vector2(o.x, size.y),
				Color(0.4, 0.7, 1.0, 0.35), 1.0)
		# moldura da célula de 128x120
		var cell := Rect2(
			o.x - 64.0 * NyxalSheet.SPRITE_SCALE * z,
			o.y + (NyxalSheet.SPRITE_Y - 60.0 * NyxalSheet.SPRITE_SCALE) * z,
			128.0 * NyxalSheet.SPRITE_SCALE * z,
			120.0 * NyxalSheet.SPRITE_SCALE * z)
		_overlay.draw_rect(cell, Color(1.0, 0.85, 0.3, 0.45), false, 1.0)
	if _show_collision:
		var col: CollisionShape2D = _nyxal.get_node("CollisionShape2D")
		var shape := col.shape as CapsuleShape2D
		var r := Rect2(
			o.x - shape.radius * z,
			o.y + (col.position.y - shape.height * 0.5) * z,
			shape.radius * 2.0 * z,
			shape.height * z)
		_overlay.draw_rect(r, Color(1.0, 0.35, 0.35, 0.8), false, 2.0)
