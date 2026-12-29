extends TestHarness

# Painel imgdebug.
#
# A _HitboxView foi reescrita desde que esta suíte nasceu: as linhas de botões
# (`_type_row`/`_stage_row`/`_entity_row`) viraram OptionButtons
# (`_type_opt`/`_stage_opt`/`_entity_opt`), `_select_entity_by_name()` sumiu em
# favor da seleção por índice da option, `_meta_label` deixou de existir (só
# sobrou `_name_label`) e a linha de frame trocou botões "Frame N" por
# `<` / `Frame N/M` / `>`. Cinco testes liam a API velha.
#
# Pior: `test_hitbox_view_projectile_row_tracks_stage02_release_frames` IMPRIMIA
# "PASS" sem ter verificado nada — o erro de função inexistente abortava o
# helper, a execução voltava pro teste e o print final rodava assim mesmo.

func _ready() -> void:
    test_sprite_data()
    test_tile_data()
    test_tile_descs_complete()
    test_tile_displays_populated()
    test_initial_state()
    test_char_change_resets_anim()
    test_frame_cycling()
    test_platform_tab_shows_panel()
    test_hitbox_section_exists()
    test_hitbox_catalog_loads_collision_scenes()
    test_hitbox_view_inspects_representative_entities()
    test_hitbox_view_controls_exist()
    test_hitbox_view_hierarchical_selectors()
    test_hitbox_view_frame_selector_updates_sprite_and_glacier_barrier()
    test_hitbox_view_projectile_row_tracks_stage02_release_frames()
    test_hitbox_view_has_floor()
    test_hitbox_view_draws_entities_above_floor_tiles()
    test_hitbox_view_aligns_character_collision_bottom_to_floor()
    test_hitbox_view_freezes_inspected_entities()
    test_img_debug_buttons_use_web_safe_text()
    test_movement_enemy_catalog_includes_stage02_enemies()
    test_debug_movement_scene_includes_stage02_enemies()
    test_floor_platform_tiles()
    test_floor_platform_hole_tiles()
    test_wall_platform_cols0_keeps_tip_tiles()
    finish("ImgDebug")

func test_sprite_data() -> void:
    # ZAEL: 9 anims, MINIBOSS: 5 = 14 total
    check(ImgDebug._SPRITES.size() == 14, "deve ter 14 sprites")
    check(ImgDebug._SPRITES[0].char == "ZAEL", "índice 0 deve ser ZAEL")
    check(ImgDebug._SPRITES[0].anim == "Idle", "índice 0 deve ser Idle")
    check(ImgDebug._SPRITES[0].frames == 8, "Idle deve ter 8 frames")
    check(ImgDebug._SPRITES[0].fps == 8.0, "Idle deve ter 8.0 fps")

func test_tile_data() -> void:
    # 2 (stage00) + 6 (stage01) + 5*7 (stages 02-08) = 43 tilesets
    check(ImgDebug._TILESETS.size() == 43, "deve ter 43 tilesets")
    check(ImgDebug._TILESETS[0].name == "Stage_00T", "índice 0 deve ser Stage_00T")
    check(ImgDebug._TILESETS[0].cols == 4, "Stage_00T deve ter 4 colunas")
    check(ImgDebug._TILESETS[0].rows == 4, "Stage_00T deve ter 4 linhas")
    check(ImgDebug._TILESETS[0].tile_size == 32, "Stage_00T tile_size deve ser 32")
    check(ImgDebug._TILESETS[1].name == "Stage_00_glass", "índice 1 deve ser Stage_00_glass")
    check(ImgDebug._TILE_DESCS.has("Stage_00T:0,0"), "deve ter desc Stage_00T:0,0")

func test_tile_descs_complete() -> void:
    # Stage_00T tem descs explícitas; zone tilesets usam _ZONE_TILE_DESCS como fallback
    for ts in ImgDebug._TILESETS:
        for row in ts.rows:
            for col in ts.cols:
                var full_key  := "%s:%d,%d" % [ts.name, col, row]
                var coord_key := "%d,%d" % [col, row]
                var ok := ImgDebug._TILE_DESCS.has(full_key) or ImgDebug._ZONE_TILE_DESCS.has(coord_key)
                check(ok, "faltando desc: " + full_key)

func test_tile_displays_populated() -> void:
    var panel = load("res://ui/img_debug.tscn").instantiate()
    add_child(panel)
    check(panel._tile_displays.size() == ImgDebug._TILESETS.size(),
        "_tile_displays deve ter uma entrada por tileset")
    for ts in ImgDebug._TILESETS:
        check(panel._tile_displays.has(ts.name),
            "_tile_displays deve conter " + ts.name)
    panel.queue_free()

func test_initial_state() -> void:
    var panel = load("res://ui/img_debug.tscn").instantiate()
    add_child(panel)
    check(panel._section == "SPRITES", "seção inicial deve ser SPRITES")
    check(panel._char == "ZAEL", "personagem inicial deve ser ZAEL")
    check(panel._anim_idx == 0, "anim_idx inicial deve ser 0")
    check(panel._frame == 0, "frame inicial deve ser 0")
    check(not panel._paused, "não deve iniciar pausado")
    panel.queue_free()

func test_char_change_resets_anim() -> void:
    var panel = load("res://ui/img_debug.tscn").instantiate()
    add_child(panel)
    panel._select_anim(2)
    check(panel._anim_idx == 2, "anim_idx deve ser 2")
    panel._select_char("MINIBOSS")
    check(panel._anim_idx == 0, "trocar personagem deve resetar anim_idx para 0")
    check(panel._frame == 0, "trocar personagem deve resetar frame para 0")
    panel.queue_free()

func test_frame_cycling() -> void:
    var panel = load("res://ui/img_debug.tscn").instantiate()
    add_child(panel)
    # Zael Idle: 8 frames, 8 fps → frame_dur = 0.125s
    panel._select_char("ZAEL")
    panel._select_anim(0)
    panel._frame = 7
    panel._paused = false
    panel._anim_timer = 0.126  # ligeiramente acima de 1/8
    panel._process(0.0)
    check(panel._frame == 0, "frame 7 deve ciclar para 0 (8 frames total)")
    panel.queue_free()

# Regressão: clicar na aba "Plataformas" deve tornar o painel visível e esconder
# os outros. Bug: show_section (lambda) capturava _plat_panel_ref como null por valor
# antes da atribuição → is_instance_valid() sempre false → aba abria em branco.
func test_platform_tab_shows_panel() -> void:
    var panel = load("res://ui/img_debug.tscn").instantiate()
    add_child(panel)
    panel._show_section("TILES")

    check(panel._plat_panel_ref != null, "_plat_panel_ref deve existir")
    check(panel._col_panel_ref != null, "_col_panel_ref deve existir")
    check(panel._plat_panel_ref.get_child_count() > 0,
        "painel Plataformas deve ter controles/tiles")

    var plat_btn := _find_button(panel, "Plataformas")
    check(plat_btn != null, "botão Plataformas deve existir")
    plat_btn.emit_signal("pressed")
    check(panel._plat_panel_ref.visible, "aba Plataformas deve ficar visível ao clicar")

    var col_btn := _find_button(panel, "Colisões")
    check(col_btn != null, "botão Colisões deve existir")
    col_btn.emit_signal("pressed")
    check(panel._col_panel_ref.visible, "aba Colisões deve ficar visível ao clicar")
    check(not panel._plat_panel_ref.visible, "Plataformas deve esconder ao trocar de aba")

    panel.queue_free()

func test_hitbox_section_exists() -> void:
    var panel = load("res://ui/img_debug.tscn").instantiate()
    add_child(panel)
    check(panel._section_btns.has("HITBOXES"), "ImgDebug deve ter seção HITBOXES")
    panel._show_section("HITBOXES")
    check(panel._hitboxes_box != null, "HITBOXES deve ter container")
    check(panel._hitboxes_box.visible, "HITBOXES deve ficar visível ao selecionar")
    panel.queue_free()

func test_hitbox_catalog_loads_collision_scenes() -> void:
    check(ImgDebug._HITBOX_ENTITIES.size() >= 8, "catálogo de hitboxes deve cobrir várias entidades")
    var groups := {}
    for entry in ImgDebug._HITBOX_ENTITIES:
        check(entry.has("name"), "entrada hitbox deve ter name")
        check(entry.has("path"), "entrada hitbox deve ter path")
        check(entry.has("group"), "entrada hitbox deve ter group")
        check(entry.has("kind"), "entrada hitbox deve ter kind")
        check(entry.has("stage"), "entrada hitbox deve ter stage")
        groups[entry.group] = true
        var scene := load(entry.path) as PackedScene
        check(scene != null, "cena hitbox deve carregar: " + entry.path)
        var inst := scene.instantiate()
        check(_has_collision_shape(inst), "cena hitbox deve ter CollisionShape2D: " + entry.path)
        inst.queue_free()
    for group_name in ["Personagens", "Inimigos", "Bosses", "Projeteis"]:
        check(groups.has(group_name), "catálogo hitbox deve incluir grupo " + group_name)

func test_hitbox_view_inspects_representative_entities() -> void:
    var view := ImgDebug._HitboxView.new()
    add_child(view)
    for group_name: String in ["Personagens", "Inimigos", "Bosses", "Projeteis"]:
        var idx := view._find_first_group(group_name)
        if not check(idx >= 0, "HitboxView deve encontrar grupo " + group_name):
            continue
        view._select_index(idx)
        check(view._current_instance != null, "HitboxView deve instanciar " + group_name)
        check(view._shape_infos.size() > 0, "HitboxView deve coletar shapes de " + group_name)
        # O painel perdeu o `_meta_label`; a identificacao agora vive no
        # `_name_label`, que mostra o nome da entidade do catalogo.
        var entry: Dictionary = ImgDebug._HITBOX_ENTITIES[idx]
        check_eq(view._name_label.text, String(entry.name),
                "o nome exibido é o da entidade selecionada em " + group_name)
    view.queue_free()

func test_hitbox_view_controls_exist() -> void:
    var panel = load("res://ui/img_debug.tscn").instantiate()
    add_child(panel)
    panel._show_section("HITBOXES")
    check(panel._hitbox_view != null, "ImgDebug deve guardar referencia da HitboxView")
    # Os grupos deixaram de ser botoes: sao itens do _type_opt.
    var groups: Array = _option_texts(panel._hitbox_view._type_opt)
    for text: String in ["Todos", "Personagens", "Inimigos", "Bosses", "Projeteis"]:
        check(groups.has(text), "o seletor de tipo deve oferecer " + text)
    # Estes dois seguem sendo botoes de alternancia.
    for text: String in ["Sprite ON", "Labels ON"]:
        check(_find_button(panel._hitbox_view, text) != null, "HitboxView deve ter botao " + text)
    _assert_buttons_without_fallback_symbols(panel._hitbox_view)
    panel.queue_free()

func test_hitbox_view_hierarchical_selectors() -> void:
    var view := ImgDebug._HitboxView.new()
    add_child(view)
    check(view._type_opt != null, "HitboxView deve ter seletor de tipos")
    check(view._stage_opt != null, "HitboxView deve ter seletor de stages")
    check(view._entity_opt != null, "HitboxView deve ter seletor de entidades")

    view._set_filter("Inimigos")
    var stages: Array = _option_texts(view._stage_opt)
    check(stages.has("Stage 00"), "Inimigos deve listar Stage 00")
    check(stages.has("Stage 02"), "Inimigos deve listar Stage 02")
    view._set_stage("Stage 02")
    var s02: Array = _option_texts(view._entity_opt)
    check(s02.has("Ice Grunt"), "Stage 02 deve listar Ice Grunt")
    check(s02.has("Glacier Shield"), "Stage 02 deve listar Glacier Shield")
    check(not s02.has("Zael"), "o filtro de stage nao deve vazar personagens")

    view._set_filter("Personagens")
    var chars: Array = _option_texts(view._entity_opt)
    check(chars.has("Zael"), "Personagens deve listar Zael")
    check(chars.has("Nyxal"), "Personagens deve listar Nyxal")
    check(not chars.has("Ice Grunt"), "Personagens nao deve listar inimigos")
    view.queue_free()

func test_hitbox_view_frame_selector_updates_sprite_and_glacier_barrier() -> void:
    var view := ImgDebug._HitboxView.new()
    add_child(view)
    view._set_filter("Inimigos")
    view._set_stage("Stage 02")
    _select_entity(view, "Glacier Shield")
    # A linha de frame trocou um botao por quadro pelo par < / > em volta de um
    # rotulo "Frame N/M" — o Glacier Shield tem 4 quadros.
    if check(view._frame_row != null, "HitboxView deve ter linha de frame"):
        check(view._frame_row.visible, "a linha de frame aparece em entidade multi-quadro")
        check_eq(view._frame_count, 4, "Glacier Shield expõe 4 quadros")
        check(_find_button(view._frame_row, "<") != null, "a linha de frame tem o botao anterior")
        check(_find_button(view._frame_row, ">") != null, "a linha de frame tem o botao proximo")
        check_eq(view._frame_lbl.text, "Frame 1/4", "o rotulo mostra o quadro atual")

    var sprite := view._current_instance.get_node_or_null("Sprite2D") as Sprite2D
    var barrier := view._current_instance.get_node_or_null("ShieldBarrier") as Area2D
    view._select_frame(1)
    check(sprite != null and sprite.frame == 1, "selecionar frame 2 deve atualizar Sprite2D.frame")
    check(barrier != null and barrier.position == Vector2(38, -52), "frame 2 deve baixar barreira do escudo em 4px")

    view._select_frame(2)
    check(sprite != null and sprite.frame == 2, "selecionar frame deve atualizar Sprite2D.frame")
    check(barrier != null and barrier.position == Vector2(38, -40), "frame do escudo baixo deve mover barreira para baixo")

    view._select_frame(0)
    check(sprite.frame == 0, "voltar frame deve atualizar Sprite2D.frame")
    check(barrier.position == Vector2(38, -56), "frame normal deve restaurar barreira")
    view.queue_free()

func test_hitbox_view_projectile_row_tracks_stage02_release_frames() -> void:
    var view := ImgDebug._HitboxView.new()
    add_child(view)
    view._set_filter("Inimigos")
    view._set_stage("Stage 02")

    _assert_projectile_preview_state(view, "Ice Archer", 3, false, "ice_arrow", false)
    _assert_projectile_preview_state(view, "Ice Archer", 4, true, "ice_arrow", false)
    _assert_projectile_preview_state(view, "Frost Turret", 2, false, "ice_cannonball", false)
    _assert_projectile_preview_state(view, "Frost Turret", 3, true, "ice_cannonball", false)
    _assert_projectile_preview_state(view, "Cryo Bomber", 3, true, "ice_ball", true)
    _assert_projectile_preview_state(view, "Glacier Shield", 2, true, "eye_beam", false)

    view.queue_free()

func test_hitbox_view_has_floor() -> void:
    var view := ImgDebug._HitboxView.new()
    add_child(view)
    check(view._overlay != null, "HitboxView deve ter overlay")
    check(view._scene_root != null, "HitboxView deve ter root de cena")
    check(view._camera != null, "HitboxView deve ter camera")
    check(view._camera.zoom.is_equal_approx(Vector2(2.0, 2.0)), "HitboxView deve aplicar zoom 2x na camera")
    # A camera passou a subir 100px (mais espaco acima da entidade):
    # _CAMERA_OFFSET_Y = 24 - 100 = -76. Antes o teste esperava +24.
    check(is_equal_approx(view._camera.position.y,
            view._overlay.ground_y + ImgDebug._HitboxView._CAMERA_OFFSET_Y),
            "a camera aplica _CAMERA_OFFSET_Y a partir do chao")
    check(view._overlay.floor_tex != null, "HitboxView deve carregar textura de piso")
    check(view._overlay.floor_tex.resource_path == "res://stages/stage_00/Stage_00T.png", "piso da HitboxView deve usar Stage_00T")
    check(view._overlay.get("floor_body_rows") == 1, "piso da HitboxView deve ser uma plataforma baixa")
    check(is_equal_approx(view._overlay.ground_y, 300.0), "piso deve alinhar com ground_y 300")
    view.queue_free()

func test_hitbox_view_draws_entities_above_floor_tiles() -> void:
    var view := ImgDebug._HitboxView.new()
    add_child(view)
    check(view._floor_overlay != null, "HitboxView deve ter overlay separado para piso")
    check(view._shape_overlay != null, "HitboxView deve ter overlay separado para hitboxes")
    check(view._floor_overlay.z_index < view._world_root.z_index, "piso deve ficar abaixo das entidades no eixo z")
    check(view._world_root.z_index < view._shape_overlay.z_index, "hitboxes devem continuar acima das entidades")
    view.queue_free()

func test_hitbox_view_aligns_character_collision_bottom_to_floor() -> void:
    var view := ImgDebug._HitboxView.new()
    add_child(view)
    var idx := view._find_first_group("Personagens")
    check(idx >= 0, "HitboxView deve encontrar personagem")
    view._select_index(idx)
    var bottom := _max_collision_shape_bottom(view._current_instance)
    check(is_equal_approx(bottom, view._overlay.ground_y), "fundo da hitbox do personagem deve alinhar ao piso")
    view.queue_free()

func test_hitbox_view_freezes_inspected_entities() -> void:
    var view := ImgDebug._HitboxView.new()
    add_child(view)
    var idx := view._find_first_group("Personagens")
    check(idx >= 0, "HitboxView deve encontrar personagem para congelar")
    view._select_index(idx)
    check(_all_processing_disabled(view._current_instance), "entidade inspecionada nao deve processar fisica ou cair")
    view.queue_free()

func test_img_debug_buttons_use_web_safe_text() -> void:
    var panel = load("res://ui/img_debug.tscn").instantiate()
    add_child(panel)
    panel._show_section("MOVIMENTOS")
    _assert_buttons_without_fallback_symbols(panel)
    panel._show_section("HITBOXES")
    _assert_buttons_without_fallback_symbols(panel)
    panel.queue_free()

    var scene := load("res://ui/debug_movement.tscn") as PackedScene
    check(scene != null, "debug_movement.tscn deve carregar")
    var movement_panel = scene.instantiate()
    add_child(movement_panel)
    _assert_buttons_without_fallback_symbols(movement_panel)
    movement_panel.queue_free()

func test_movement_enemy_catalog_includes_stage02_enemies() -> void:
    for enemy_name in ["Ice Grunt", "Ice Flyer", "Ice Archer", "Frost Turret", "Cryo Bomber", "Glacier Shield", "Ice Wisp", "Ice MiniBoss"]:
        check(ImgDebug._MovView._ENEMY_NAMES.has(enemy_name), "Movimentos deve incluir " + enemy_name)
    for path in ImgDebug._MovView._ENEMY_PATHS:
        if path.contains("stage_02"):
            check(load(path) != null, "caminho de inimigo stage02 deve carregar: " + path)
    check(ImgDebug._MovView._ENEMY_NAMES.size() == ImgDebug._MovView._ENEMY_PATHS.size(), "nomes e caminhos de inimigos devem ter o mesmo tamanho")
    check(ImgDebug._MovView._ENEMY_Y.size() == ImgDebug._MovView._ENEMY_PATHS.size(), "offsets Y devem acompanhar caminhos de inimigos")

func test_debug_movement_scene_includes_stage02_enemies() -> void:
    var scene := load("res://ui/debug_movement.tscn") as PackedScene
    check(scene != null, "debug_movement.tscn deve carregar")
    var panel = scene.instantiate()
    add_child(panel)
    for enemy_name in ["Ice Grunt", "Ice Flyer", "Ice Archer", "Frost Turret", "Cryo Bomber", "Glacier Shield", "Ice Wisp", "Ice MiniBoss"]:
        check(panel.get("_ENEMY_NAMES").has(enemy_name), "DebugMovement deve incluir " + enemy_name)
    for path in panel.get("_ENEMY_PATHS"):
        if path.contains("stage_02"):
            check(load(path) != null, "DebugMovement caminho stage02 deve carregar: " + path)
    check(panel.get("_ENEMY_NAMES").size() == panel.get("_ENEMY_PATHS").size(), "DebugMovement nomes e caminhos devem ter o mesmo tamanho")
    check(panel.get("_ENEMY_Y").size() == panel.get("_ENEMY_PATHS").size(), "DebugMovement offsets Y devem acompanhar caminhos")
    panel.queue_free()

# Modo "Piso+Plat": valida o tile de cada célula-chave do heightfield
# (cols=3 largura da plataforma, rows=2 elevação; lados=3, prof.=2 → grid 9x4).
func test_floor_platform_tiles() -> void:
    var pv = ImgDebug._PlatformView.new()
    pv.mode = "floor_platform"
    pv.cols = 3   # largura da plataforma
    pv.rows = 2   # elevação acima do piso

    var grid: Vector2i = pv._fp_grid()
    check(grid == Vector2i(9, 4), "grid deve ser 9x4, veio " + str(grid))

    # Topo da plataforma
    check(pv._fp_tile(3, 0) == Vector2i(1, 3), "canto sup-esq da plataforma")
    check(pv._fp_tile(4, 0) == Vector2i(3, 0), "topo reto da plataforma (TOP)")
    check(pv._fp_tile(5, 0) == Vector2i(0, 0), "canto sup-dir da plataforma")
    # Paredes da plataforma (eixos invertidos: esq=(1,0), dir=(3,2))
    check(pv._fp_tile(3, 1) == Vector2i(1, 0), "parede esquerda visual da plataforma")
    check(pv._fp_tile(5, 1) == Vector2i(3, 2), "parede direita visual da plataforma")
    # Junções côncavas (degrau encontra o piso)
    check(pv._fp_tile(3, 2) == Vector2i(1, 1), "junção esquerda côncava")
    check(pv._fp_tile(5, 2) == Vector2i(2, 0), "junção direita côncava")
    # Piso lateral
    check(pv._fp_tile(1, 2) == Vector2i(3, 0), "superfície do piso (TOP)")
    check(pv._fp_tile(0, 2) == Vector2i(1, 3), "canto sup-esq do piso esquerdo")
    # Miolo e base
    check(pv._fp_tile(4, 2) == Vector2i(2, 1), "miolo preenchido (FILL)")
    check(pv._fp_tile(4, 3) == Vector2i(1, 2), "base da plataforma (BOTTOM)")

    pv.free()

# Modo "Piso+Buraco": um lado vira abismo (vazio total); o penhasco da plataforma
# sai do marching-squares. mirror_hole alterna o lado. Grid igual ao floor_platform (9x4).
func test_floor_platform_hole_tiles() -> void:
    var pv = ImgDebug._PlatformView.new()
    pv.mode = "floor_platform_hole"
    pv.cols = 3   # largura da plataforma
    pv.rows = 2   # elevação acima do piso

    check(pv._fp_grid() == Vector2i(9, 4), "grid deve ser 9x4 (igual floor_platform)")

    # Buraco à direita (padrão: mirror_hole = false)
    pv.mirror_hole = false
    check(pv._fp_hole_dir() == 1, "hole_dir deve ser +1 (buraco à direita)")
    check(not pv._fp_solid(6, 2), "coluna 6 (lado direito) deve ser vazia")
    check(not pv._fp_solid(8, 0), "coluna 8 deve ser vazia")
    check(pv._fp_tile(5, 0) == Vector2i(0, 0), "topo do penhasco direito = (0,0)")
    check(pv._fp_tile(5, 1) == Vector2i(3, 2), "lateral do penhasco direito = (3,2)")
    check(pv._fp_solid(0, 2), "piso esquerdo deve continuar sólido")
    check(pv._fp_tile(1, 2) == Vector2i(3, 0), "superfície do piso esquerdo (TOP)")
    check(pv._fp_tile(0, 2) == Vector2i(1, 3), "canto sup-esq do piso esquerdo sobrevivente = (1,3)")

    # Buraco à esquerda (mirror_hole = true)
    pv.mirror_hole = true
    check(pv._fp_hole_dir() == -1, "hole_dir deve ser -1 (buraco à esquerda)")
    check(not pv._fp_solid(2, 2), "coluna 2 (lado esquerdo) deve ser vazia")
    check(not pv._fp_solid(0, 0), "coluna 0 deve ser vazia")
    check(pv._fp_tile(3, 0) == Vector2i(1, 3), "topo do penhasco esquerdo = (1,3)")
    check(pv._fp_tile(3, 1) == Vector2i(1, 0), "lateral do penhasco esquerdo = (1,0)")
    check(pv._fp_solid(8, 2), "piso direito deve continuar sólido")
    check(pv._fp_tile(7, 2) == Vector2i(3, 0), "superfície do piso direito (TOP)")
    check(pv._fp_tile(8, 2) == Vector2i(0, 0), "canto sup-dir do piso direito sobrevivente = (0,0)")

    # Modo clássico não afetado
    pv.mode = "floor_platform"
    check(pv._fp_hole_dir() == 0, "floor_platform clássico → hole_dir 0")
    check(pv._fp_solid(6, 2), "no modo clássico, lado direito volta a ser piso")

    pv.free()

# Modo "Parede+Plat": cols=0 é o piso do controle "−" — em vez de sumir o
# elemento (elem_last coincide com a coluna da face, interceptado antes de
# chegar no ramo da ponta), cols=0 cai pro nub mínimo de 1 coluna (só a ponta,
# topo+base, sem miolo) — igual ao Foothold de 1 tile já usado no jogo.
func test_wall_platform_cols0_keeps_tip_tiles() -> void:
    var pv = ImgDebug._PlatformView.new()
    pv.mode = "wall_platform"
    pv.rows = 2
    pv.cols = 0
    var elem_t: int = pv._FP_DEPTH
    var elem_b: int = pv._FP_DEPTH + pv.rows - 1
    var elem_last: int = 1 + 1   # eff_cols(0) == 1 → coluna externa do nub

    var grid: Vector2i = pv._wall_grid()
    check(grid.x > elem_last, "cols=0: canvas deve ter largura suficiente pro nub (elem_last=%d), veio %d" % [elem_last, grid.x])

    # Parede à esquerda (mirror_hole=false): ponta topo (0,0), ponta base (3,3)
    pv.mirror_hole = false
    check(pv._wall_tile_at(elem_last, elem_t) == Vector2i(0, 0), "cols=0, parede esq: ponta topo (0,0)")
    check(pv._wall_tile_at(elem_last, elem_b) == Vector2i(3, 3), "cols=0, parede esq: ponta base (3,3)")

    # Parede à direita (mirror_hole=true): ponta topo (1,3), ponta base (0,2)
    pv.mirror_hole = true
    check(pv._wall_tile_at(elem_last, elem_t) == Vector2i(1, 3), "cols=0, parede dir: ponta topo (1,3)")
    check(pv._wall_tile_at(elem_last, elem_b) == Vector2i(0, 2), "cols=0, parede dir: ponta base (0,2)")

    pv.free()

## A _HitboxView não tem mais `_select_entity_by_name()`: a entidade é escolhida
## pelo índice da OptionButton, cuja metadata aponta pro índice no catálogo.
func _select_entity(view: ImgDebug._HitboxView, entity_name: String) -> bool:
    var opt: OptionButton = view._entity_opt
    if opt == null:
        return check(false, "HitboxView deve ter _entity_opt")
    for i: int in opt.item_count:
        if opt.get_item_text(i) == entity_name:
            opt.select(i)
            view._select_index(int(opt.get_item_metadata(i)))
            return true
    return check(false, "HitboxView deve listar a entidade " + entity_name)

## Textos de uma OptionButton, para comparar listas inteiras de uma vez.
func _option_texts(opt: OptionButton) -> Array:
    var out: Array = []
    if opt == null:
        return out
    for i: int in opt.item_count:
        out.append(opt.get_item_text(i))
    return out

func _find_button(node: Node, text: String) -> Button:
    if node is Button and (node as Button).text == text:
        return node
    for child in node.get_children():
        var found := _find_button(child, text)
        if found != null:
            return found
    return null

func _has_collision_shape(node: Node) -> bool:
    if node is CollisionShape2D:
        return true
    for child in node.get_children():
        if _has_collision_shape(child):
            return true
    return false

func _max_collision_shape_bottom(node: Node) -> float:
    var bottom := -INF
    if node is CollisionShape2D:
        var cs := node as CollisionShape2D
        bottom = maxf(bottom, _collision_shape_bottom(cs))
    for child in node.get_children():
        bottom = maxf(bottom, _max_collision_shape_bottom(child))
    return bottom

func _collision_shape_bottom(cs: CollisionShape2D) -> float:
    if cs.shape is RectangleShape2D:
        return cs.global_position.y + (cs.shape as RectangleShape2D).size.y * 0.5
    if cs.shape is CircleShape2D:
        return cs.global_position.y + (cs.shape as CircleShape2D).radius
    if cs.shape is CapsuleShape2D:
        return cs.global_position.y + (cs.shape as CapsuleShape2D).height * 0.5
    return cs.global_position.y

func _all_processing_disabled(node: Node) -> bool:
    if node == null:
        return true
    if node.process_mode != Node.PROCESS_MODE_DISABLED:
        return false
    if node.is_processing() or node.is_physics_processing():
        return false
    for child in node.get_children():
        if not _all_processing_disabled(child):
            return false
    return true

## Um único check com a lista de infratores — recursão com um check por botão
## encheria a saída de centenas de PASS e esconderia o que importa.
func _assert_buttons_without_fallback_symbols(node: Node) -> void:
    var offenders: Array = []
    _collect_fallback_symbol_offenders(node, offenders)
    check(offenders.is_empty(),
            "nenhum botão usa símbolo sem fallback Web (infratores: %s)" % [offenders])

func _collect_fallback_symbol_offenders(node: Node, offenders: Array) -> void:
    const FORBIDDEN := ["✕", "↺", "◄", "►", "▶", "⏸", "←", "→", "↻"]
    if node is Button:
        var text: String = (node as Button).text
        for symbol: String in FORBIDDEN:
            if text.contains(symbol):
                offenders.append(text)
                break
    for child in node.get_children():
        _collect_fallback_symbol_offenders(child, offenders)

func _assert_projectile_preview_state(
    view: ImgDebug._HitboxView,
    entity_name: String,
    frame_index: int,
    expected_visible: bool,
    expected_variant: String,
    expected_parabolic: bool
) -> void:
    _select_entity(view, entity_name)
    view._select_frame(frame_index)
    var row := view.get("_projectile_row") as Control
    check(row != null and row.visible, entity_name + " deve mostrar linha Projetil")
    var info_value = view.get("_current_projectile_info")
    check(info_value is Dictionary, entity_name + " deve expor metadata de projetil")
    var info := info_value as Dictionary
    check(String(info.get("variant", "")) == expected_variant, entity_name + " deve usar variant " + expected_variant)
    check(bool(info.get("visible", false)) == expected_visible, entity_name + " visibilidade do projetil no frame incorreta")
    check(bool(info.get("parabolic", false)) == expected_parabolic, entity_name + " parabola incorreta")
    if entity_name == "Ice Archer" and expected_visible:
        var offset := info.get("offset", Vector2.ZERO) as Vector2
        check(offset.is_equal_approx(Vector2(52.0, -82.0)), entity_name + " deve subir 16px")
