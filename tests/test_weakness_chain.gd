extends Node
# Cada habilidade de boss (projétil do player) deve causar dano dobrado no boss
# cuja fraqueza é aquele boss — cadeia do CLAUDE.md.

const PAIRS := {   # projétil -> boss fraco a ele
	"player_fire_wave": "cryovex",
	"player_ice_arrow": "terragor",
	"player_thunder_bolt": "umbraex",
	"player_gravity_missile": "galerix",
	"player_wind_gust": "ignarath",
	"player_shadow_kunai": "luxar",
	"player_solar_corona": "gravitus",
	"player_stone_shard": "voltrix",
}

func _ready() -> void:
	var fail := false
	for proj: String in PAIRS:
		var p: Node = (load("res://characters/ranged/%s.gd" % proj) as GDScript).new()
		var sid: String = p.get("source_id")
		p.free()
		var boss: BossBase = load("res://characters/bosses/%s.tscn" % PAIRS[proj]).instantiate()
		var ok := sid == boss.weakness_id
		print(("PASS: " if ok else "FAIL: ") + "%s (source_id=%s) → %s (weakness=%s)" % [proj, sid, PAIRS[proj], boss.weakness_id])
		boss.free()
		fail = fail or not ok
	print("ALL TESTS PASSED" if not fail else "TESTS FAILED")
	get_tree().quit(1 if fail else 0)
