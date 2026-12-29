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

## O menu roda em PROCESS_MODE_ALWAYS — sem isso ele congelaria junto com a
## árvore que acabou de pausar e não daria para despausar.
func test_menu_keeps_processing_while_paused() -> void:
    var menu := await _spawn()
    check_eq(menu.process_mode, Node.PROCESS_MODE_ALWAYS,
            "o menu processa mesmo com a árvore pausada")
    menu.queue_free()
