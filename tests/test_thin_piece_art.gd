extends TestHarness

# A arte de uma peca de terreno tem de cobrir a PROPRIA caixa de colisao.
#
# Peca de UMA celula (64px) caia num guarda — `maxi(phys_rows, min_rows) if
# phys_rows >= 2` — que a deixava com UMA linha. Como a arte e desenhada em
# `topo - 32` (a meia celula que poe o pe do jogador no topo da colisao, com os
# 8px de piso visiveis atras), essa unica linha terminava 32px ACIMA do fundo
# da caixa: 94 pecas em 11 fases com colisao invisivel por baixo.
#
# Este gate mede a BANDA DESENHADA contra a caixa, lendo as pecas da propria
# fase (`_terrain_pieces`), entao vale para qualquer peca nova — nao so as 94.

const _STAGES := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]

func _ready() -> void:
    for sid: int in _STAGES:
        await _check_stage(sid)
    _check_negativo()
    finish("ThinPieceArt")

## Banda vertical que o desenhista pinta para uma peca, nas MESMAS contas de
## `_draw_platform_tiles` / `_draw_lava_tiles`.
func _painted_band(r: Rect2, shifted: bool, min_rows: int) -> Vector2:
    var phys_rows := ceili(r.size.y / 64.0)
    var need := phys_rows + 1
    var rows: int = (maxi(need, min_rows if phys_rows >= 2 else 0)
            if shifted else phys_rows)
    var top: float = r.position.y - (32.0 if shifted else 0.0)
    var bottom := top
    for row in rows:
        var dy: float = top + float(row) * 64.0
        var dh: float = (minf(64.0, r.position.y + r.size.y - dy)
                if row < need else 64.0)
        bottom = maxf(bottom, dy + dh)
    return Vector2(top, bottom)

func _check_stage(sid: int) -> void:
    StageManager.current_stage_id = sid
    GameManager.reset()
    var path := "res://stages/stage_%02d/stage_%02d.tscn" % [sid, sid]
    if not ResourceLoader.exists(path):
        return
    var stage: Node = load(path).instantiate()
    add_child(stage)
    for i in 14:
        await get_tree().process_frame
    var furadas := 0
    var total := 0
    if stage.has_method("_terrain_pieces"):
        for p: Dictionary in stage.call("_terrain_pieces"):
            var r: Rect2 = p["rect"]
            total += 1
            var band := _painted_band(r, bool(p["shifted"]), int(p["min_rows"]))
            # a arte tem de alcancar o fundo da caixa (pode passar: sobra e de proposito)
            if band.y < r.position.y + r.size.y - 0.01:
                furadas += 1
                if furadas <= 3:
                    print("    %s x=%d y=%d alt=%d: arte ate %d, colisao ate %d"
                            % [String(p["name"]), int(r.position.x), int(r.position.y),
                               int(r.size.y), int(band.y), int(r.position.y + r.size.y)])
    check_eq(furadas, 0, "fase %02d: nenhuma das %d pecas tem colisao sem arte"
            % [sid, total])
    stage.queue_free()
    await get_tree().process_frame

## Negativo: com o guarda antigo (peca de uma celula = UMA linha) a mesma conta
## tem de acusar. Sem isto o gate passaria mesmo medindo a coisa errada.
func _check_negativo() -> void:
    var r := Rect2(0.0, 800.0, 128.0, 64.0)
    var antes := _painted_band_legado(r)
    check(antes.y < r.position.y + r.size.y,
            "negativo: a regra antiga deixa a caixa sem arte (arte ate %d, caixa ate %d)"
            % [int(antes.y), int(r.position.y + r.size.y)])
    var agora := _painted_band(r, true, 7)
    check_eq(agora.y, r.position.y + r.size.y,
            "a regra nova fecha a caixa exatamente")

func _painted_band_legado(r: Rect2) -> Vector2:
    var phys_rows := ceili(r.size.y / 64.0)
    var rows: int = maxi(phys_rows, 7) if phys_rows >= 2 else phys_rows
    var top := r.position.y - 32.0
    var bottom := top
    for row in rows:
        var dy: float = top + float(row) * 64.0
        var dh: float = minf(64.0, r.position.y + r.size.y - dy) if row < phys_rows else 64.0
        bottom = maxf(bottom, dy + dh)
    return Vector2(top, bottom)
