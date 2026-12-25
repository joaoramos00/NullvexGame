# tests/test_shaft_dims.gd
# Gate de dimensões de QUALQUER ShaftSection. Generaliza test_z4_shaft_dims.gd
# (que segue cobrindo o shaft da fase 01 lendo as constantes `_Z4_*` de lá).
#
# Este gate anda sobre uma LISTA DE SUJEITOS: cada fase que montar um
# ShaftSection acrescenta o seu em `_subjects()` e passa a ser coberta pelo mesmo
# gate — é isso que faz um ±32px futuro parar de quebrar uma subida em silêncio.
#
# Player limitante = Zael (caixa 40×80). Pulo: altura 118, alcance 196 (→192 no
# grid). O gate mede o vão livre horizontal nas faixas de y COM projeção, cada
# projeção com a própria profundidade: saliências 64px, espinhos 24px na parede L
# / 29px na R (embeds assimétricos de playtest — o kill Area2D é mais largo, mas
# isso não bloqueia passagem), baffles e tiras de espinho sob baffle `plat_depth`
# (a tira conta da parede até a borda interna, pois o corredor de montaria junto à
# parede não é passagem).
# Crumbles e plataformas avulsas ficam FORA do gate: são pousos transitórios no
# meio do vão (cai-se pelos dois lados; o modelo "vão a partir de uma parede" não
# os representa). Passo vertical ≤118 e folga ≥80 seguem checagem manual.
extends Node

const MIN_CLEAR_H := 192.0   # vão livre onde há projeção (= alcance de pulo no grid)
const MIN_PASS_W  := 96.0    # largura de passagem (player 40 + folga)

const _SAMPLE_STEP   := 32.0
const _SPIKE_DEPTH_L := 24.0
const _SPIKE_DEPTH_R := 29.0

# ─── Sujeitos ─────────────────────────────────────────────────────────────────
# Fases novas: acrescente `{"name": ..., "shaft": <ShaftSection montado>}` aqui.

func _subjects() -> Array:
	return [
		{"name": "stage_01_z4", "shaft": _stage_01_shaft()},
	]

# Fixture sintética com as tabelas playtestadas do shaft Z4 da fase 01
# (stage_01_scene.gd:138-206). Sintética de propósito: o gate não depende da
# cena da fase, e os valores servem de referência para as fases novas.
func _stage_01_shaft() -> ShaftSection:
	var s := ShaftSection.new()
	s.shaft_rect = Rect2(17424.0, -636.0, 448.0, 2844.0)   # interior 448
	s.mouth_rect = Rect2(17424.0, -1026.0, 96.0, 390.0)     # boca de 96
	s.plat_depth = 256.0
	s.wall_plats = [
		["Z4WallPlat1", "L", 1760.0, true],
		["Z4WallPlat2", "R", 1312.0, true],
		["Z4WallPlat3", "L",  800.0, false],
		["Z4WallPlat4", "R",  352.0, true],
		["Z4WallPlat5", "L", -160.0, false],
	]
	s.footholds = [
		["Z4Foot1", 17872.0, 1984.0, "R", 64.0],
		["Z4Foot2", 17872.0, -320.0, "R", 64.0],
		["Z4Foot3", 17872.0, 1088.0, "R", 64.0],
		["Z4Foot4", 17424.0,  576.0, "L", 64.0],
		["Z4Foot5", 17872.0,  128.0, "R", 64.0],
	]
	s.spikes = [
		["Z4SpikeR2", 17872.0, 1152.0, "R", 64.0],
		["Z4SpikeL3", 17424.0,  640.0, "L", 64.0],
		["Z4SpikeR3", 17872.0,  192.0, "R", 64.0],
		["Z4SpikeL4", 17424.0, -380.0, "L", 200.0],
		["Z4SpikeR4", 17872.0, -556.0, "R", 160.0],
	]
	s.crumbles = [
		["Z4Crumble1", 17592.0,   76.0, 128.0],
		["Z4Crumble2", 17648.0, -420.0, 128.0],
	]
	s.crumble_delay = 0.35
	return s

# ─── API do gate ──────────────────────────────────────────────────────────────

## Devolve as violações de `shaft`; vazio = ok.
func check(shaft: ShaftSection) -> Array[String]:
	var out: Array[String] = []
	out.append_array(_check_grid(shaft))
	out.append_array(_check_clearance(shaft))
	return out

# Topos SEMPRE ≡ 32 (mod 64): as células de junção caem exatas no grid da parede.
# Exceções deliberadas (herdadas da fase 01):
#  · espinho cujo topo é flush com o teto do shaft (não há junção a alinhar);
#  · crumbles — pousos transitórios, deslocados à mão por playtest.
func _check_grid(shaft: ShaftSection) -> Array[String]:
	var out: Array[String] = []
	var ceil_y := shaft.shaft_rect.position.y
	for bf in shaft.wall_plats:
		if not _on_grid(bf[2]):
			out.append("grid: baffle %s topo %.0f não ≡32 (mod 64)" % [bf[0], bf[2]])
	for f in shaft.footholds:
		var top: float = f[2] - (f[4] as float) * 0.5
		if not _on_grid(top):
			out.append("grid: saliência %s topo %.0f não ≡32 (mod 64)" % [f[0], top])
	for sp in shaft.spikes:
		var top: float = sp[2] - (sp[4] as float) * 0.5
		if is_equal_approx(top, ceil_y):
			continue   # flush no teto do shaft
		if not _on_grid(top):
			out.append("grid: espinho %s topo %.0f não ≡32 (mod 64)" % [sp[0], top])
	return out

func _on_grid(top: float) -> bool:
	return is_equal_approx(fposmod(top, 64.0), 32.0)

# Vão livre horizontal por faixa de y: varre em passos de 32px de y_top a y_bot
# (inclusive), calcula o vão livre em cada amostra COM projeção (largura do seg
# menos a profundidade de cada projeção que cobre aquele y) e usa o PIOR CASO.
# Falha se o mínimo < MIN_CLEAR_H. Amostras sem projeção não entram no pior caso —
# para elas vale só a largura de passagem do seg (≥ MIN_PASS_W).
func _check_clearance(shaft: ShaftSection) -> Array[String]:
	var out: Array[String] = []
	var projs := _projections(shaft)
	for rect: Rect2 in [shaft.shaft_rect, shaft.mouth_rect]:
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			continue
		var yt := rect.position.y
		var yb := rect.end.y
		var xl := rect.position.x
		var xr := rect.end.x
		if xr - xl < MIN_PASS_W:
			out.append("pass_w: largura %.0fpx < %.0f no seg y[%.0f-%.0f]"
				% [xr - xl, MIN_PASS_W, yt, yb])
		var worst_clear := INF
		var worst_y := yt
		var sample_y := yt
		while sample_y <= yb + 0.001:
			var left := xl
			var right := xr
			var covered := false
			for p in projs:
				var pcy: float = p[1]
				var ph: float  = p[2]
				if absf(pcy - sample_y) > ph * 0.5:
					continue   # projeção não cobre este y
				if p[0] < xl or p[0] > xr:
					continue   # projeção de outra parede (fora deste seg)
				covered = true
				if p[3] == "L":
					left = maxf(left, p[0] + (p[4] as float))
				else:
					right = minf(right, p[0] - (p[4] as float))
			var clear := right - left
			if covered and clear < worst_clear:
				worst_clear = clear
				worst_y = sample_y
			sample_y += _SAMPLE_STEP
		if worst_clear < MIN_CLEAR_H:
			out.append("clear: vão livre %.0fpx < %.0f no seg y[%.0f-%.0f] (pior em y=%.0f)"
				% [worst_clear, MIN_CLEAR_H, yt, yb, worst_y])
	return out

# Projeções: [wall_x, cy, h, side, depth]
func _projections(shaft: ShaftSection) -> Array:
	var projs: Array = []
	for f in shaft.footholds:
		projs.append([f[1], f[2], f[4], f[3], ShaftSection.FOOTHOLD_D])
	for sp in shaft.spikes:
		var depth: float = _SPIKE_DEPTH_L if sp[3] == "L" else _SPIKE_DEPTH_R
		projs.append([sp[1], sp[2], sp[4], sp[3], depth])
	for bf in shaft.wall_plats:
		var wall_x: float = shaft.wall_face_x(bf[1])
		# baffle: 64px de espessura (colisão [top, top+64])
		projs.append([wall_x, bf[2] + ShaftSection.PLAT_T * 0.5, ShaftSection.PLAT_T,
			bf[1], shaft.plat_depth])
		if bf[3]:
			# tira de espinhos sob a plat: 64px com base 1/4 tile embutida na
			# rocha (kill top+48..top+112)
			projs.append([wall_x, bf[2] + 80.0, 64.0, bf[1], shaft.plat_depth])
	return projs

# ─── Testes ───────────────────────────────────────────────────────────────────

var _fails := 0

func _ready() -> void:
	_test_subjects_clean()
	_test_closed_gap_is_caught()
	_test_off_grid_top_is_caught()
	if _fails > 0:
		get_tree().quit(1)
		return
	print("ALL TESTS PASSED")
	get_tree().quit(0)

func _fail(msg: String) -> void:
	_fails += 1
	print("FAIL: %s" % msg)

func _test_subjects_clean() -> void:
	var subjects := _subjects()
	if subjects.is_empty():
		_fail("lista de sujeitos vazia")
		return
	for subj in subjects:
		var shaft: ShaftSection = subj["shaft"]
		if shaft.wall_plats.is_empty() or shaft.footholds.is_empty():
			_fail("%s: tabelas do shaft vazias (layout não carregou?)" % subj["name"])
			continue
		var v := check(shaft)
		if not v.is_empty():
			for msg: String in v:
				_fail("%s: %s" % [subj["name"], msg])
			continue
		print("PASS: %s — vão livre ≥%.0fpx e topos no grid" % [subj["name"], MIN_CLEAR_H])
	for subj in subjects:
		(subj["shaft"] as ShaftSection).free()

# Baffle movido pra fechar o vão ⇒ exatamente uma violação de MIN_CLEAR_H.
# 192px (3 tiles) é o menor deslocamento que, nas tabelas da fase 01, põe um
# baffle na MESMA faixa de y de uma projeção da parede OPOSTA (aqui: WallPlat1
# desce até a banda do Z4Foot1) — 448 − 256 − 64 = 128px de vão.
func _test_closed_gap_is_caught() -> void:
	var shaft := _stage_01_shaft()
	var plats: Array = shaft.wall_plats.duplicate(true)
	plats[0][2] = (plats[0][2] as float) + 192.0
	shaft.wall_plats = plats
	var v := check(shaft)
	var clear_hits := 0
	for msg: String in v:
		if msg.begins_with("clear:"):
			clear_hits += 1
	if v.size() == 1 and clear_hits == 1:
		print("PASS: baffle fechando o vão ⇒ 1 violação de MIN_CLEAR_H (%s)" % v[0])
	else:
		_fail("baffle fechando o vão: esperava 1 violação de MIN_CLEAR_H, veio %s" % str(v))
	shaft.free()

# Topo fora de ≡32 (mod 64) ⇒ violação de grade.
func _test_off_grid_top_is_caught() -> void:
	var shaft := _stage_01_shaft()
	var plats: Array = shaft.wall_plats.duplicate(true)
	plats[0][2] = (plats[0][2] as float) + 32.0   # 1760 → 1792 (≡0, não ≡32)
	shaft.wall_plats = plats
	var v := check(shaft)
	var grid_hits := 0
	for msg: String in v:
		if msg.begins_with("grid:"):
			grid_hits += 1
	if v.size() == 1 and grid_hits == 1:
		print("PASS: topo fora do grid ⇒ 1 violação de grade (%s)" % v[0])
	else:
		_fail("topo fora do grid: esperava 1 violação de grade, veio %s" % str(v))
	shaft.free()
