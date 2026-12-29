extends Zael
class_name Nyxal

# Nyxal — personagem jogável. Arte em PIXEL ART MODULAR: 4 camadas de armadura
# (pernas, torso, capacete, braços), cada uma com versão base e equipada, que
# somadas dão as 16 combinações. Ver `nyxal_sheet.gd` (grade/tabela de anims) e
# `nyxal_rig.gd` (sincronia das camadas).
#
# `extends Zael` direto (não `extends Kawagael`): consts não são polimórficas em
# GDScript, então sobrescrever tabelas aqui não seria enxergado por métodos
# herdados — duplicar o pipeline é o jeito que funciona.
#
# Nada aqui mexe em física, hitbox, dano, cadência, carga ou progressão: o
# trabalho é visual. As únicas sobrescritas de comportamento são de ANIMAÇÃO
# (fases do pulo) e da POSIÇÃO VISUAL de saída do projétil.

# Arte antiga (PNGs individuais em `anims/`) preservada no disco até a validação.
const _LEGACY_ANIMS_DIR := "res://characters/ranged/nyxal/anims/"

# Saída do railgun, em coordenadas do nó, medida na própria arte (ponta opaca do
# braço nos quadros de tiro, convertida de célula para nó com SPRITE_SCALE).
# x é para a FRENTE (multiplicado pela direção do tiro).
const MUZZLE_GROUND := Vector2(39.0, 32.0)   # attack  (em pé)
const MUZZLE_RUN    := Vector2(44.0, 31.0)   # run_shoot
const MUZZLE_AIR    := Vector2(36.0, 19.0)   # jump_shoot
const MUZZLE_DASH   := Vector2(46.0, 54.0)   # dash_shoot
# Avanço extra por nível de carga: o projétil L2/L3 é maior (BULLET_SCALE), e
# sem isso ele nasceria sobreposto ao braço. Visual apenas.
const MUZZLE_LEVEL_PAD := [0.0, 2.0, 10.0, 22.0]

# Limiar de velocidade vertical que separa subida / ápice / queda no pulo.
const JUMP_APEX_VY := 150.0

# FSM de run: idle → starting → cycle → stopping → idle
var _run_phase: String = "idle"

var rig: NyxalRig = null

func _ready() -> void:
	# O relógio é o próprio AnimatedSprite2D, que avança no processamento
	# interno dele. Prioridade alta põe o _process da Nyxal DEPOIS do das
	# camadas no mesmo frame, então rig.sync() copia o estado já avançado —
	# sem isso as camadas ficariam um quadro atrás do relógio.
	process_priority = 100
	rig = NyxalRig.new()
	super._ready()                       # chama _setup_sprite_frames()
	rig.apply_armor(GameManager.get_active_armor())
	if not GameManager.armor_changed.is_connected(_on_armor_changed):
		GameManager.armor_changed.connect(_on_armor_changed)

func _exit_tree() -> void:
	if GameManager.armor_changed.is_connected(_on_armor_changed):
		GameManager.armor_changed.disconnect(_on_armor_changed)

func _on_armor_changed(_armor: Dictionary) -> void:
	refresh_armor()

## Reaplica a aparência a partir do GameManager. Chamado ao pegar peça (sinal),
## ao entrar na fase / renascer / carregar save / começar jogo novo (via _ready,
## já que a Nyxal é instanciada de novo nesses casos) e pela cena de testes.
func refresh_armor() -> void:
	if rig != null:
		rig.apply_armor(GameManager.get_active_armor())

## Monta as camadas e o SpriteFrames. Substitui o loader por PNGs individuais.
func _setup_sprite_frames() -> void:
	rig.setup(self, _sprite)
	rig.apply_armor(GameManager.get_active_armor())
	_sprite.play("idle")
	rig.sync()

func _process(_delta: float) -> void:
	# Depois de qualquer coisa que tenha mexido no relógio neste frame.
	if rig != null:
		rig.sync()

# ── FSM de corrida ──────────────────────────────────────────────────────────

## Testing helper: replica o passo da FSM que _update_animation faria,
## sem exigir mundo físico.
func _advance_run_fsm_for_testing(on_floor: bool, moving: bool) -> void:
	_advance_run_fsm(on_floor, moving)

func _notify_run_start_finished() -> void:
	if _run_phase == "starting":
		_run_phase = "cycle"

func _notify_run_stop_finished() -> void:
	if _run_phase == "stopping":
		_run_phase = "idle"

func _advance_run_fsm(on_floor: bool, moving: bool) -> void:
	if not on_floor:
		return  # ar → outras rotinas de anim tomam conta
	match _run_phase:
		"idle":
			if moving:
				_run_phase = "starting"
		"starting":
			pass  # aguarda _notify_run_start_finished
		"cycle":
			if not moving:
				_run_phase = "stopping"
		"stopping":
			if moving:
				_run_phase = "starting"

func _on_animation_finished() -> void:
	super._on_animation_finished()
	match _sprite.animation:
		"run_start":
			_notify_run_start_finished()
		"run_stop":
			_notify_run_stop_finished()

# ── Animação ────────────────────────────────────────────────────────────────

## Troca de animação PRESERVANDO quadro e progresso. Usado nos pares que são
## 1:1 por índice (run↔run_shoot, jump↔jump_shoot, dash↔dash_shoot): atirar
## durante a corrida/pulo/dash não pode reiniciar o ciclo nem travar os pés.
func _play_keeping_phase(anim: String) -> void:
	if _sprite.animation == anim:
		if not _sprite.is_playing():
			_sprite.play(anim)
		return
	var f := _sprite.frame
	var p := _sprite.frame_progress
	var n := _sprite.sprite_frames.get_frame_count(anim)
	_sprite.play(anim)
	if n > 0:
		_sprite.set_frame_and_progress(f % n, p)

## Quadro do pulo pela fase física: 0/1 agachamento, 2 subida, 3 ápice,
## 4 queda, 5 pouso. A linha `jump` e a `jump_shoot` têm os mesmos 6 papéis.
func _jump_phase_frame() -> int:
	if _jump_squat_timer >= 0.0:
		return 0 if _jump_squat_timer < _SQUAT_DURATION * 0.5 else 1
	if _landing_timer > 0.0:
		return 5
	if velocity.y < -JUMP_APEX_VY:
		return 2
	if velocity.y <= JUMP_APEX_VY:
		return 3
	return 4

func _set_jump_frame(anim: String) -> void:
	if _sprite.animation != anim:
		_sprite.animation = anim
	_sprite.stop()
	_sprite.frame = _jump_phase_frame()

## Override do Zael. Mantém exatamente os mesmos ESTADOS; só escolhe quadros
## melhores agora que há arte para subida/ápice/queda e trata os pares de tiro
## sem reiniciar ciclo.
func _update_animation() -> void:
	if not _is_shooting and not is_dead and not _is_hurt:
		_sprite.flip_h = not facing_right

	if is_dead or _is_hurt:
		_run_phase = "idle"
		return  # death/hurt não podem ser interrompidas

	if _jump_squat_timer >= 0.0:
		_run_phase = "idle"
		if not _is_shooting:
			_set_jump_frame("jump")
		return

	if _is_dashing:
		_run_phase = "idle"
		_play_keeping_phase("dash_shoot" if _is_shooting else "dash")
		return

	if not is_on_floor():
		_run_phase = "idle"
		if _is_wall_sliding:
			# Pose de agarre, encarando o lado OPOSTO à parede (estilo MMX).
			_sprite.animation = "wall_slide"
			_sprite.stop()
			_sprite.frame = 0
			_sprite.flip_h = _wall_normal.x < 0.0
		elif _is_shooting:
			if _sprite.animation not in ["shoot_1", "shoot_2", "shoot_3"]:
				_set_jump_frame("jump_shoot")
		else:
			_set_jump_frame("jump")
		return

	if _landing_timer > 0.0:
		_run_phase = "idle"
		if not _is_shooting:
			_set_jump_frame("jump")
		return

	# No chão, sem hurt/dead/squat/dash.
	var moving := velocity.x != 0.0

	if _is_shooting:
		_run_phase = "cycle" if moving else "idle"
		if moving:
			_play_keeping_phase("run_shoot")
		# parado: shoot_1/2/3 já está tocando
		return

	_advance_run_fsm(true, moving)
	match _run_phase:
		"starting":
			if _sprite.animation != "run_start":
				_sprite.play("run_start")
		"cycle":
			_play_keeping_phase("run")
		"stopping":
			if _sprite.animation != "run_stop":
				_sprite.play("run_stop")
		"idle":
			if _sprite.animation != "idle":
				_sprite.play("idle")

# ── Saída do projétil ───────────────────────────────────────────────────────

## Offset da ponta do railgun no estado visual atual.
func muzzle_offset(level: int = 1) -> Vector2:
	var m := MUZZLE_GROUND
	if _is_dashing:
		m = MUZZLE_DASH
	elif not is_on_floor():
		m = MUZZLE_AIR
	elif velocity.x != 0.0:
		m = MUZZLE_RUN
	var pad: float = MUZZLE_LEVEL_PAD[clampi(level, 0, MUZZLE_LEVEL_PAD.size() - 1)]
	return Vector2(m.x + pad, m.y)

## Reposiciona o projétil na saída do railgun. Só a POSIÇÃO muda: dano,
## velocidade, vida, pierce, escala, tint e cadência continuam do Zael.
func _spawn_bullet(level: int, dir: float, shot: String,
		aim: Vector2 = Vector2.ZERO) -> ZaelBullet:
	var bullet := super._spawn_bullet(level, dir, shot, aim)
	if bullet != null:
		var m := muzzle_offset(level)
		bullet.global_position = global_position + Vector2(m.x * dir, m.y)
	return bullet

# ── Loader legado (arte antiga em `anims/`) ─────────────────────────────────
# A pipeline de produção agora é a das folhas modulares acima. Estes helpers
# ficam porque a arte antiga segue no disco até a validação completa e os
# testes do loader ainda os exercitam.

## Carrega N frames de `dir` como `dir/f{i:02d}.png`.
## Explicit-count porque DirAccess.get_files() em res:// retorna vazio no PCK.
func _add_anim_by_count(frames: SpriteFrames, anim_name: String,
		dir: String, count: int, speed: float, loop: bool) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_loop(anim_name, loop)
	frames.set_animation_speed(anim_name, speed)
	for i in count:
		var path := dir + "f%02d.png" % i
		var tex := _load_frame_texture(path)
		if tex:
			frames.add_frame(anim_name, tex)
		else:
			push_warning("nyxal: frame missing %s" % path)

## Carrega todos os *.png de `dir` (ordem alfabética). Usado só em TESTES com
## fixtures em user:// (onde DirAccess funciona).
func _add_anim_from_frames(frames: SpriteFrames, anim_name: String,
		dir: String, speed: float, loop: bool) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_loop(anim_name, loop)
	frames.set_animation_speed(anim_name, speed)
	var da := DirAccess.open(dir)
	if da == null:
		push_warning("nyxal: missing anim dir %s" % dir)
		return
	var files: Array[String] = []
	for f in da.get_files():
		if f.ends_with(".png"):
			files.append(f)
	files.sort()
	for f in files:
		var tex := _load_frame_texture(dir + f)
		if tex:
			frames.add_frame(anim_name, tex)

## `load()` requer asset importado (res://). Aceita res:// e user://.
static func _load_frame_texture(path: String) -> Texture2D:
	if path.begins_with("res://"):
		var t := load(path) as Texture2D
		if t: return t
	var img := Image.new()
	if img.load(path) == OK:
		return ImageTexture.create_from_image(img)
	return null
