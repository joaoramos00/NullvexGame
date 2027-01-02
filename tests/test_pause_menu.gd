extends TestHarness

# Menu de pausa.
#
# O que mudou desde que esta suíte nasceu: o menu ganhou o botão ⏸ permanente
# na tela, então o `CanvasLayer` é SEMPRE visível — quem aparece e some é o
# painel (`_draw_panel`) e a barra de botões (`_button_bar`). As asserções
# antigas liam `menu.visible` e falhavam por medir a coisa errada.

func _ready() -> void:
    await test_starts_closed()
    await test_toggle_pauses_tree()
    await test_resume_unpauses()
    await test_menu_keeps_processing_while_paused()
    await test_esc_toggles()
    await test_mouse_motion_nao_trava_o_handler()
    await test_enter_toggles()
    test_nenhum_handler_de_fase_usa_o_metodo_inexistente()
    finish("PauseMenu")

func _spawn() -> CanvasLayer:
    var menu: CanvasLayer = load("res://ui/pause_menu.tscn").instantiate()
    add_child(menu)
    await get_tree().process_frame   # deixa o _ready do menu rodar
    return menu

## True quando o painel de pausa está aberto na tela.
func _panel_open(menu: CanvasLayer) -> bool:
    return menu._draw_panel.visible and menu._button_bar.visible

func test_starts_closed() -> void:
    var menu := await _spawn()
    check(not _panel_open(menu), "nasce com o painel fechado")
    check(menu.visible, "o CanvasLayer fica visível (o botão ⏸ vive nele)")
    check(not get_tree().paused, "nasce sem pausar a árvore")
    menu.queue_free()

func test_toggle_pauses_tree() -> void:
    var menu := await _spawn()
    check(not get_tree().paused, "árvore rodando antes do toggle")
    menu.toggle_pause()
    check(get_tree().paused, "toggle pausa a árvore")
    check(_panel_open(menu), "toggle abre o painel")
    menu.toggle_pause()
    check(not get_tree().paused, "2º toggle despausa")
    check(not _panel_open(menu), "2º toggle fecha o painel")
    menu.queue_free()

func test_resume_unpauses() -> void:
    var menu := await _spawn()
    menu.toggle_pause()
    check(get_tree().paused, "pausado antes do resume")
    menu._on_resume_pressed()
    check(not get_tree().paused, "resume despausa a árvore")
    check(not _panel_open(menu), "resume fecha o painel")
    menu.queue_free()

## Entrega um evento de tecla ao menu pela MESMA porta do jogo (`_input`).
## Toda suíte antiga chamava `toggle_pause()` direto, então nunca passou pela
## entrada — e foi por isso que `event.is_action_just_pressed("pause")`, um
## método que NÃO existe em InputEvent, sobreviveu com os testes verdes: a
## chamada errava, o erro abortava `_input` antes de qualquer toggle, e ESC
## simplesmente não pausava o jogo.
func _send_key(menu: CanvasLayer, code: Key, pressed: bool = true) -> void:
    var ev := InputEventKey.new()
    ev.keycode = code
    ev.physical_keycode = code
    ev.pressed = pressed
    menu._input(ev)
    await get_tree().process_frame

func test_esc_toggles() -> void:
    var menu := await _spawn()
    check(not get_tree().paused, "árvore rodando antes do ESC")
    await _send_key(menu, KEY_ESCAPE)
    check(get_tree().paused, "ESC pausa a árvore")
    check(_panel_open(menu), "ESC abre o painel")
    await _send_key(menu, KEY_ESCAPE)
    check(not get_tree().paused, "2º ESC despausa")
    menu.queue_free()

## Movimento de mouse não é ação nenhuma: tem de passar sem efeito E sem
## derrubar o handler. Com o defeito antigo este evento gerava erro de script a
## cada frame em que o mouse se movia sobre a janela.
func test_mouse_motion_nao_trava_o_handler() -> void:
    var menu := await _spawn()
    var mm := InputEventMouseMotion.new()
    mm.position = Vector2(10, 10)
    menu._input(mm)
    await get_tree().process_frame
    check(not get_tree().paused, "movimento de mouse não pausa")
    await _send_key(menu, KEY_ESCAPE)
    check(get_tree().paused, "ESC ainda funciona depois do movimento de mouse")
    await _send_key(menu, KEY_ESCAPE)
    menu.queue_free()

## O ENTER é a alternativa que vive DEPOIS da linha do defeito: com o erro
## abortando `_input`, ela nunca era alcançada.
func test_enter_toggles() -> void:
    var menu := await _spawn()
    await _send_key(menu, KEY_ENTER)
    check(get_tree().paused, "ENTER pausa a árvore")
    await _send_key(menu, KEY_ENTER)
    check(not get_tree().paused, "2º ENTER despausa")
    menu.queue_free()

## As fases têm o MESMO handler de pausa, mas ele é inalcançável no jogo: o
## `_input` do menu trata o ESC e marca o evento como tratado, então o
## `_unhandled_input` da fase nunca roda. Código morto não se testa pelo
## comportamento — por isso aqui é leitura de texto, dos dois arquivos exatos
## (sem varrer diretório, que não sobrevive ao PCK). Se um deles não puder ser
## lido, a checagem se declara pulada em vez de passar em silêncio.
func test_nenhum_handler_de_fase_usa_o_metodo_inexistente() -> void:
    for path: String in ["res://stages/stage_scene.gd",
            "res://stages/stage_00/stage_00_scene.gd"]:
        if not FileAccess.file_exists(path):
            print("  PULADA: %s não é legível aqui (export)" % path)
            continue
        var txt := FileAccess.get_file_as_string(path)
        check(not txt.contains("event.is_action_just_pressed"),
                "%s não chama is_action_just_pressed num InputEvent" % path)

## O menu roda em PROCESS_MODE_ALWAYS — sem isso ele congelaria junto com a
## árvore que acabou de pausar e não daria para despausar.
func test_menu_keeps_processing_while_paused() -> void:
    var menu := await _spawn()
    check_eq(menu.process_mode, Node.PROCESS_MODE_ALWAYS,
            "o menu processa mesmo com a árvore pausada")
    menu.queue_free()
