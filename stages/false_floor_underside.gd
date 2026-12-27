# Faixa sob a laje de um piso falso (`SecretChamber` kind "false_floor"): quem está
# preso no poço com a laje já recomposta a reabre encostando nela por baixo.
# Sonda a cada quadro (e não `body_entered`): o jogador pode já estar na faixa
# quando a laje volta, e aí não haveria entrada nova.
extends Area2D

var slab: Node = null

func _physics_process(_delta: float) -> void:
	if slab == null or not slab.has_method("touched"):
		return
	for b in get_overlapping_bodies():
		if b is CharacterBase:
			slab.call("touched")
			return
