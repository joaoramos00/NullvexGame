extends RefCounted
class_name NyxalRig

# Mantém as 4 camadas de sprite da Nyxal em sincronia a partir de UMA fonte de
# controle só — o AnimatedSprite2D que a cena já tinha.
#
# Por que assim:
#   * `zael.gd` mexe em `_sprite` (play/stop/animation/frame/flip_h) em ~20
#     pontos. Manter esse nó como o relógio deixa o Zael intocado.
#   * `animation_finished` só dispara no relógio, que é onde o Zael escuta.
#   * As outras 3 camadas ficam em pause() e NUNCA avançam sozinhas: copiam
#     animation + frame + frame_progress. Assim não existe deriva possível.
#
# Ordem de desenho (fundo → frente) = ordem na árvore: Pernas (o relógio),
# Torso, Capacete, Bracos. É a ordem exigida pelo pacote de arte.
#
# Memória: só as 4 folhas da combinação atual ficam carregadas (≈43 MB sem
# compressão). Trocar uma peça carrega 1 folha e solta a outra.

var driver: AnimatedSprite2D          # camada Pernas — a fonte de controle
var layers: Array[AnimatedSprite2D] = []  # as 4, na ordem de NyxalSheet.LAYERS
var combo: int = -1                   # combinação montada no momento (0..15)

var _frames_cache: Array = []         # SpriteFrames por camada (índice = camada)

## Monta as camadas dentro de `owner_node`, usando `base_sprite` (o
## AnimatedSprite2D já existente na cena) como camada Pernas e relógio.
func setup(owner_node: Node2D, base_sprite: AnimatedSprite2D) -> void:
	driver = base_sprite
	layers.clear()
	_frames_cache.resize(NyxalSheet.LAYERS.size())

	_configure(driver)
	driver.name = "AnimatedSprite2D"   # nome preservado: $AnimatedSprite2D
	layers.append(driver)

	for i in range(1, NyxalSheet.LAYERS.size()):
		var s := AnimatedSprite2D.new()
		s.name = String(NyxalSheet.LAYERS[i]["name"])
		_configure(s)
		owner_node.add_child(s)
		# depois do relógio na árvore → desenha por cima, na ordem do pacote
		owner_node.move_child(s, owner_node.get_child_count() - 1)
		layers.append(s)

func _configure(s: AnimatedSprite2D) -> void:
	s.position = Vector2(0.0, NyxalSheet.SPRITE_Y)
	s.scale = Vector2(NyxalSheet.SPRITE_SCALE, NyxalSheet.SPRITE_SCALE)
	s.centered = true
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED

## (Re)monta as folhas para a combinação de `armor` (formato zael_armor).
## Só recarrega as camadas que realmente mudaram, e preserva a animação em
## curso (nome, quadro e progresso) para a troca não dar solavanco.
func apply_armor(armor: Dictionary) -> void:
	var want := NyxalSheet.combo_from_armor(armor)
	if want == combo and not _frames_cache.is_empty() and _frames_cache[0] != null:
		return

	var anim := ""
	var frame_i := 0
	var progress := 0.0
	var playing := false
	if driver != null and driver.sprite_frames != null:
		anim = driver.animation
		frame_i = driver.frame
		progress = driver.frame_progress
		playing = driver.is_playing()

	for i in layers.size():
		var bit: int = int(NyxalSheet.LAYERS[i]["bit"])
		var equipped := (want & bit) != 0
		var had: bool = combo >= 0 and ((combo & bit) != 0)
		if combo >= 0 and had == equipped and _frames_cache[i] != null:
			continue  # camada inalterada: não recarrega a folha
		var sf := NyxalSheet.build_layer_frames(i, equipped)
		if sf == null:
			continue
		_frames_cache[i] = sf
		layers[i].sprite_frames = sf

	combo = want

	# Restaura o estado da animação: trocar sprite_frames zera animation/frame.
	if anim != "" and driver.sprite_frames != null \
			and driver.sprite_frames.has_animation(anim):
		if playing:
			driver.play(anim)
		else:
			driver.animation = anim
			driver.stop()
		driver.set_frame_and_progress(frame_i, progress)
	elif driver.sprite_frames != null and driver.sprite_frames.has_animation("idle"):
		driver.play("idle")
	sync()

## Copia o estado do relógio para as outras camadas. Chamar uma vez por frame,
## DEPOIS de qualquer coisa que mexa no relógio.
func sync() -> void:
	if driver == null:
		return
	var anim := driver.animation
	var frame_i := driver.frame
	var progress := driver.frame_progress
	var flip := driver.flip_h
	var speed := driver.speed_scale
	for i in range(1, layers.size()):
		var s := layers[i]
		if s.sprite_frames == null or not s.sprite_frames.has_animation(anim):
			continue
		if s.animation != anim:
			s.animation = anim
		s.flip_h = flip
		s.speed_scale = speed
		s.pause()     # nunca avança sozinha: o relógio é o driver
		s.set_frame_and_progress(frame_i, progress)

## True quando as 4 camadas estão no mesmo quadro/anim/flip do relógio.
## Usado pelos testes.
func is_in_sync() -> bool:
	if driver == null:
		return false
	for i in range(1, layers.size()):
		var s := layers[i]
		if s.animation != driver.animation: return false
		if s.frame != driver.frame: return false
		if s.flip_h != driver.flip_h: return false
		if not is_equal_approx(s.frame_progress, driver.frame_progress): return false
	return true
