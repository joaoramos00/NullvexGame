# tests/bot/debug_boot.gd — autoload "DebugBoot"
extends Node

var bot_enabled: bool = false
var no_enemies:  bool = false
var white_bg:    bool = false   # fundo branco de debug (?whitebg=1) — só pra visualizar tiles
var z3debug:     bool = false   # marcadores de debug na zona 3 (?z3debug=1) — bordas de pisos/curso da plataforma
var hitbox_debug: bool = false  # contorno dos hitboxes de ataque de boss (?hitbox=1)
# As mecânicas que o player MONTA pra atravessar ficam VIVAS durante o run do bot
# (plataforma móvel, câmara de empuxo). O padrão é congelá-las — valida o layout, não
# o timing —, mas numa fase cujo abismo só se cruza com elas isso a torna
# intransponível: na 03 o vão de 1000px vira um salto de 440px e na 04 os vãos da Z2
# têm 560px, contra os ~450px de alcance de um dash-jump. Perigo (esmagador, poço de
# gravidade, trilho) segue parado: o bot verifica travessia, não timing de dano.
# O bot liga este flag sozinho quando o caminho tem segmento "board" ou "rides".
var bot_rides: bool = false
var stage_id:    int  = -1
var zone:        int  = -1   # spawna direto numa zona da fase (debug). -1 = início normal
var active_char: String = "nyxal"
var abilities:   PackedStringArray = []   # habilidades de boss desbloqueadas no boot (?ability=galerix,ignarath)
var _booted: bool = false

static func parse_params(query: String) -> Dictionary:
	var out := {}
	var q := query.lstrip("?")
	if q == "":
		return out
	for pair in q.split("&", false):
		var kv := pair.split("=", true, 1)
		var key: String = kv[0]
		var val: String = kv[1] if kv.size() > 1 else ""
		if key != "":
			out[key] = val
	return out

func _ready() -> void:
	var params := parse_params(_get_query_string())
	if not params.has("stage"):
		return  # inerte — jogo inicia normal pelo título
	stage_id    = int(params.get("stage", "-1"))
	bot_enabled = params.get("bot", "0") == "1"
	no_enemies  = params.get("noenemies", "0") == "1"
	white_bg     = params.get("whitebg", "0") == "1"
	z3debug      = params.get("z3debug", "0") == "1"
	hitbox_debug = params.get("hitbox", "0") == "1"
	active_char = params.get("char", "nyxal")
	if params.has("ability"):
		abilities = params["ability"].split(",", false)
	# zona: aceita "zone=3" e também o formato-flag "zone01"/"zone3"
	zone = int(params.get("zone", "-1"))
	if zone < 0:
		for k: String in params:
			if k.begins_with("zone") and k.substr(4).is_valid_int():
				zone = int(k.substr(4))
				break
	call_deferred("_boot")

func _get_query_string() -> String:
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("window.location.search", true))
	var parts := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		parts.append(arg.lstrip("-"))
	return "&".join(parts)

func _boot() -> void:
	if _booted or stage_id < 0:
		return
	_booted = true
	GameManager.reset()
	GameManager.set_active_character(active_char)
	for a in abilities:
		GameManager.unlock_ability(a)
	StageManager.current_stage_id = stage_id
	var path := "res://stages/stage_%02d/stage_%02d.tscn" % [stage_id, stage_id]
	if not ResourceLoader.exists(path):
		push_error("DebugBoot: cena inexistente %s" % path)
		return
	get_tree().change_scene_to_file(path)
