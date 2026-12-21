extends Node
# Bosses com anim por spritesheet devem nascer com a textura de IDLE configurada
# (antes: Sprite2D vazio + hframes=1 até o 1º aggro → boss invisível e
# "p_frame out of bounds" a cada frame).

func _ready() -> void:
	var fail := false
	for bname in ["galerix", "luxar"]:
		var b: Node = load("res://characters/bosses/%s.tscn" % bname).instantiate()
		add_child(b)
		var spr: Sprite2D = b.get_node("Sprite2D")
		var ok: bool = spr.texture != null and spr.hframes == b._frames_for(b._anim_state)
		print(("PASS: " if ok else "FAIL: ") + "%s nasce com sprite de idle (tex=%s hframes=%d)" % [bname, spr.texture != null, spr.hframes])
		fail = fail or not ok
	print("ALL TESTS PASSED" if not fail else "TESTS FAILED")
	get_tree().quit(1 if fail else 0)
