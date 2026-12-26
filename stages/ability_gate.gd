class_name AbilityGate
extends StaticBody2D
# Portão destrutível que só abre com o projétil de UMA habilidade de boss.
# Generaliza stages/stage_02/ice_gate.gd (que abre com qualquer tiro).
#
# Detecção: o HitDetector (Area2D) fica na máscara 8 e vê qualquer projétil na
# layer 8 (projéteis do player). Cada projétil traz `source_id` = id do boss.
# `try_destroy` é público para quem preferir chamar direto.

signal gate_destroyed

const PROJECTILE_LAYER := 8

@export var required_ability: String = "ignarath"
@export var size: Vector2 = Vector2(64.0, 128.0)   # usado só se a cena não trouxer shapes

var _destroying := false

func _ready() -> void:
	add_to_group("ability_gate")
	if DebugBoot.bot_enabled:
		call_deferred("queue_free")   # bot não tem habilidades; o portão nunca bloqueia o caminho do boss
		return
	_ensure_shapes()
	var detector := get_node_or_null("HitDetector") as Area2D
	if detector != null:
		detector.collision_layer = 0
		detector.collision_mask = PROJECTILE_LAYER
		# Guarda: quem monta em código (SecretAlcove) já pode ter ligado o detector
		# antes de o nó entrar na árvore.
		if not detector.area_entered.is_connected(_on_hit):
			detector.area_entered.connect(_on_hit)

func _ensure_shapes() -> void:
	if get_node_or_null("CollisionShape2D") == null:
		var cs := CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var r := RectangleShape2D.new()
		r.size = size
		cs.shape = r
		add_child(cs)
	if get_node_or_null("HitDetector") == null:
		var det := Area2D.new()
		det.name = "HitDetector"
		var dcs := CollisionShape2D.new()
		dcs.name = "CollisionShape2D"
		var dr := RectangleShape2D.new()
		dr.size = size + Vector2(16.0, 16.0)   # um pouco maior: pega o projétil antes dele estilhaçar
		dcs.shape = dr
		det.add_child(dcs)
		add_child(det)

func _on_hit(area: Area2D) -> void:
	var sid = area.get("source_id")
	if sid is String:
		try_destroy(sid)

func try_destroy(source_id: String) -> bool:
	if _destroying:
		return false
	if source_id != required_ability:
		return false
	if not GameManager.boss_abilities_unlocked.has(required_ability):
		return false
	_destroying = true
	gate_destroyed.emit()
	queue_free()
	return true
