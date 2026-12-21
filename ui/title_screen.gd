extends Control

const _IMG_DEBUG_SCENE := preload("res://ui/img_debug.tscn")

var _debug_panel: Node = null

func _ready() -> void:
    $VBox/ContinueButton.disabled = not GameManager.has_save()
    $VBox/NewGameButton.pressed.connect(_on_new_game_pressed)
    $VBox/ContinueButton.pressed.connect(_on_continue_pressed)
    $VBox/QuitButton.pressed.connect(_on_quit_pressed)
    $VBox/ImgDebugButton.pressed.connect(_on_img_debug_pressed)
    for btn: Button in [$VBox/NewGameButton, $VBox/ContinueButton, $VBox/QuitButton, $VBox/ImgDebugButton]:
        btn.focus_entered.connect(func(): AudioManager.play_sfx(AudioLibrary.sfx_menu_move))
    _hide_dev_buttons_on_release_web()
    $VBox/NewGameButton.grab_focus()
    _maybe_deeplink()

## Deeplink de debug via URL query (só no build web).
## - ?stage_select  → pula direto pra res://ui/stage_select.tscn
## Limpa a query depois de consumir pra evitar loop se o usuário voltar.
func _maybe_deeplink() -> void:
    if not OS.has_feature("web"):
        return
    var search := str(JavaScriptBridge.eval("window.location.search", true))
    if search.is_empty():
        return
    if search.contains("stage_select"):
        JavaScriptBridge.eval("window.history.replaceState({}, '', window.location.pathname)", true)
        GameManager.reset()
        get_tree().change_scene_to_file.call_deferred("res://ui/stage_select.tscn")

## No export WEB de release o jogador não deve ver ferramenta de desenvolvimento,
## e `Quit` não tem sentido num navegador (get_tree().quit() só deixa um canvas
## morto na aba). Continuam visíveis no editor, em build de debug e no desktop,
## onde ambos são úteis e o Quit de fato fecha o jogo.
## Botão invisível sai da navegação por teclado sozinho, então o foco pula direto
## de Continue para New Game sem passar por item oculto.
func _hide_dev_buttons_on_release_web() -> void:
    if not (OS.has_feature("web") and not OS.is_debug_build()):
        return
    $VBox/ImgDebugButton.visible = false
    $VBox/QuitButton.visible = false

func _on_img_debug_pressed() -> void:
    AudioManager.play_sfx(AudioLibrary.sfx_menu_confirm)
    if is_instance_valid(_debug_panel):
        _debug_panel.queue_free()
        _debug_panel = null
    else:
        _debug_panel = _IMG_DEBUG_SCENE.instantiate()
        add_child(_debug_panel)

func _on_new_game_pressed() -> void:
    AudioManager.play_sfx(AudioLibrary.sfx_menu_confirm)
    GameManager.reset()
    GameManager.set_active_character("nyxal")
    StageManager.load_stage(0)

func _on_continue_pressed() -> void:
    AudioManager.play_sfx(AudioLibrary.sfx_menu_confirm)
    if GameManager.load_game():
        get_tree().change_scene_to_file("res://ui/stage_select.tscn")

func _on_quit_pressed() -> void:
    AudioManager.play_sfx(AudioLibrary.sfx_menu_confirm)
    get_tree().quit()
