# NullvexGame — CLAUDE.md

## Visão Geral

Jogo de plataforma e ação 2D inspirado em Mega Man X4. IP original. Personagem jogável: Nyxal (ranged; `extends Zael` — Zael fica como backup). 12 fases, 8 bosses elementais com cadeia de fraquezas lógica, e vilão final Nullvex.

**Engine:** Godot 4.6.2 (GDScript)
**Resolução:** 1920×1080 nativo
**Estilo Visual:** HD Pixel Art
**Godot executável:** `godot4` (Linux, em `~/.local/bin/godot4`). No Windows do autor: `D:/Godot_v4.6.2-stable_win64/Godot_v4.6.2-stable_win64.exe`. Os comandos abaixo usam `godot4`.

## APIs Externas

| Serviço | Variável | Arquivo |
|---------|----------|---------|
| PixelLab (geração de sprites/tilesets) | `PIXELLAB_API_KEY` | `.env` (não commitado) |

Carregar a chave antes de chamar a API:
```bash
# PowerShell
$env:PIXELLAB_API_KEY = (Get-Content .env | Select-String "PIXELLAB_API_KEY").ToString().Split("=")[1]

# Bash
export PIXELLAB_API_KEY=$(grep PIXELLAB_API_KEY .env | cut -d= -f2)
```

Endpoint tileset sidescroller: `POST https://api.pixellab.ai/v2/tilesets-sidescroller`  
Endpoint imagem genérica (Pixflux): `POST https://api.pixellab.ai/v1/generate-image-pixflux`

---

## Como Rodar Testes

```bash
# A partir da raiz do projeto (NullvexGame)
godot4 --headless --path . res://tests/test_game_manager.tscn
godot4 --headless --path . res://tests/test_stage_manager.tscn
godot4 --headless --path . res://tests/test_character_base.tscn
godot4 --headless --path . res://tests/test_X.tscn          # qualquer cena de teste
```

### Bot de fase e sonda de geometria (formas que FUNCIONAM)

```bash
# Bot (percorre a fase): o `--` é obrigatório e NÃO há argumento de cena.
godot4 --headless --path . -- --stage=NN --bot=1 --noenemies=1
# Sonda de geometria: flag DIFERENTE (`--stage=` é interceptada pelo DebugBoot).
godot4 --headless --path . res://tests/bot/stage_geom.tscn -- --geom=NN
```

- `tests/bot/stage_bot.tscn` NÃO existe (`tests/bot/` só tem `stage_geom.tscn`), e a rota Playwright `node run_stage_bot.mjs NN` falha por falta de `tests/bot/node_modules`. Não use nenhuma das duas.
- **Veredito do bot = presença de `BOT_DONE` com zero `BOT_STUCK` e zero `SCRIPT ERROR` no log — nunca o exit code.**
- Rode o bot só com a máquina ociosa e UM por vez. Antes: `pgrep -c godot4` (sai com 1 quando o resultado é 0; isso não é erro).
- O stdout headless do Godot é bufferizado em blocos: dar `tail` no log no meio da corrida mostra páginas velhas e parece travamento. Espere o fim e julgue o log completo.
- O bot só simula `move_left/move_right/jump/dash` — NÃO ataca. Tudo que some sob `DebugBoot.bot_enabled` (`rubble_wall`, `ice_gate`, `AbilityGate`, `phase_platform` sólida) o bot e `tests/test_shaft_dims.gd` não enxergam; a sonda `--geom` enxerga.

**Importante:** Testes usam `extends Node` + `.tscn` associada. NÃO usar `extends SceneTree` — esse modo não carrega autoloads do projeto.

### `TestHarness` — por que o veredito é o código de saída

Em GDScript um `assert` que falha aborta SÓ a função atual: a execução volta pro chamador e segue.
Teste escrito como `_ready(): test_a(); test_b(); print("ALL TESTS PASSED")` portanto **imprime
"ALL TESTS PASSED" com asserts falhando, e sai com código 0**. Sete suítes apodreceram assim —
o jogo mudou (HP do grunt base virou 2, a morte do player ganhou fade assíncrono, a HUD foi
redesenhada, o menu de pausa ganhou botão permanente, a `_HitboxView` foi reescrita, a contagem de
quadros do Zael mudou) e ninguém viu, porque a saída continuava dizendo que estava tudo bem. A
skill `run-tests` chegou a registrar esses sete como "caminho negativo declarado de propósito",
isentando-os — era falso, e foi o que selou o silêncio.

`tests/test_harness.gd` (`class_name TestHarness`) conserta isso: `check(cond, msg)` /
`check_eq(got, want, msg)` contam em vez de abortar, e `finish("<Suite>")` sai com **código 1** se
algo falhou. Um teste que herda dela se julga por `echo $?`, não pelo que imprimiu. Já convertidos:
`test_enemy_base`, `test_hud`, `test_img_debug`, `test_pause_menu`, `test_stage_bot`,
`test_stage_controller`, `test_zael`. Ao mexer numa cena de teste antiga, converta em vez de
acrescentar mais um `assert`.

---

## Estado Atual

### Planos Completos

| Plano | Conteúdo |
|-------|----------|
| Plan 01 ✅ | Fundação — project.godot, autoloads, CharacterBase, test_level |
| Plan 02 ✅ | Zael — 5 tipos de tiro (Single/Spread/Rapid/Laser/Cannon), sistema de carga |
| Plan 03 ✅ | Zara (melee) — removida; Nyxal é a única personagem jogável |
| Plan 04 ✅ | Sistema de combate — Hitbox/Hurtbox, EnemyBase, inimigos base |
| Plan 05 ✅ | Sistema de fases — StageController, Checkpoint, vidas, respawn |
| Plan 06 ✅ | Colectáveis — corações, sub-tanks, armaduras, armas/tiros |
| Plan 07 ✅ | Bosses — BossBase + 8 bosses elementais com fraquezas |
| Plan 08 ✅ | UI/Menus — HUD, PauseMenu, GameOver, StageSelect, TitleScreen |
| Plan 09 ✅ | Save/Load final + fluxo completo de jogo |
| Plan 10 ✅ | Boss AI — fase, attack timer, BossProjectile, gravity_scale, 8 scripts únicos |
| Plan 11 ✅ | Stage Scenes — stage_scene.gd + 8 cenas (stages 01-08) com plataformas e colectáveis |
| Plan 12 ✅ | Fases Finais — Stage 00 (intro+GoalZone), Stage 09 (gauntlet 8 bosses+walls), Stages 10-11 (Nullvex + NullvexTrue 3 fases), stage_complete routing |
| Plan 13 ✅ | Inimigos nas fases — EnemyBase (grunt) + EnemyFlyer em stages 01-08 (4 grunts + 1 flyer por fase) |
| Plan 14 ✅ | Polimento — contact damage (ContactZone Area2D), hit flash (branco 0.1s), death_effect.tscn (círculo expansivo), flicker de invencibilidade do player |
| Plan 15 ✅ | Audio — AudioLibrary autoload (null streams), play_bgm nas 3 cenas base, play_sfx em jump/shoot/attack/damage/death/collectible |
| Plan 16 ✅ | Verticalidade e portões (piloto fase 03) — `ShaftSection`, `AbilityGate`, munição de habilidade; fase 04 só ganhou a alcova do portão |
| Plan 17 ✅ | Rollout de shaft + portão nas fases 02, 04, 05, 06, 07 e 08 — cada uma com caráter próprio (ver skill `new-shaft`); a fase 05 não ganhou um SEGUNDO poço: a coluna de empuxo existente foi encurtada e os 416px do topo viraram um `ShaftSection` de verdade (`Z2Shaft`, interior 384, `plat_depth` 192, sujeito do `test_shaft_dims`) |

### Planos Pendentes

Nenhum plano numerado em aberto. Desenvolvimento principal concluído. Itens conhecidos, pré-existentes e FORA do Plano 17:

1. **Teto de colisão `SegmentShape2D` é andável por cima** (`_CEILxx_SEGS`, nas 7 fases com shaft/teto): pode deixar o player em pé dentro de rocha desenhada. A cura é colisão retangular em todos os tetos; peça de trabalho própria.
2. **Fase 05 — armadura de Braços: CORRIGIDA no Plano 18** (antes inalcançável). A alcova agora abre pela parede ESQUERDA do shaft: janela de 128px (x4000..4064, y−96..32) com `Z2_ArmorLedge` (x3872..4000, topo y32) por fora e `Z2_ArmorFoot` (x4064..4192, topo y32) por dentro; `Z2_WallL_Upper` (no grupo `no_wall_grab`, desenhada em modo `fill`) impede o atalho. Gate: `tests/test_stage_05_armor.gd`.

---

## Arquitetura

- **Autoloads** comunicam exclusivamente via sinais — sem chamadas diretas entre sistemas
- **GameManager** — estado persistente (lives, max_hp, unlocks, armaduras, save/load); `active_character` nasce como `"nyxal"` (o `"zael"` só é aceito como backup)
- **StageManager** — fase atual, checkpoints, posição de spawn
- **AudioManager** — BGM fade, pool SFX; `play_bgm(null)` and `play_sfx(null)` are safe no-ops
- **AudioLibrary** — all audio stream slots (`@export var bgm_*/sfx_*`); assign real files in editor
- **Nyxal — arte modular por camadas** (`characters/ranged/nyxal/`): `nyxal_sheet.gd` (`NyxalSheet`) é a grade e a tabela de anims; `nyxal_rig.gd` (`NyxalRig`) mantém as 4 camadas em sincronia. 8 folhas em `sheets/` (1408×1920, uma `base` e uma `armadura` por peça) que, compostas, reproduzem PIXEL A PIXEL as 16 folhas prontas do pacote — por isso só 4 ficam residentes em vez de 16. Grade 11×17 de células 128×120, linhas CENTRALIZADAS: `rect = [(11-n)*64 + c*128, linha*120, 128, 120]` reproduz os 114 `rect` do `sheets/mapa_referencia.json` (gate: `tests/test_nyxal_sheet.gd`, que também trava os 106 quadros originais nas coordenadas de antes). A **linha 17 é a morte** ("Desligamento", quadros 107-114, x a partir de 192, y 1920): 8 quadros próprios em 0,60s sem loop, que substituíram o remendo provisório de `hurt`+`kneel`; `hurt` e `kneel` seguem nos seus próprios usos, então **nada de JSON nem DirAccess em runtime** (ambos quebram no PCK). Ordem de desenho = ordem na árvore: Pernas (que é o `$AnimatedSprite2D` da cena e o ÚNICO relógio), Torso, Capacete, Braços; as 3 de cima ficam em `pause()` e copiam `animation/frame/frame_progress/flip_h/speed_scale` no `_process` da Nyxal, que roda com `process_priority = 100` para cair DEPOIS do avanço do relógio. `GameManager.armor_changed` (novo sinal, emitido em `set_zael_armor`, `reset()` e `load_game()`) é o que atualiza a aparência ao coletar peça; entrada de fase/respawn/jogo novo já instanciam a Nyxal de novo. Escala **1.0** (inteira) e nó em `y=82 − (110−60)·escala = 32`: o pé (linha `y=110` da célula) cai no fundo da cápsula de colisão. Gates: `tests/test_nyxal_sheet.gd`, `tests/test_nyxal_rig.gd`. Visualizador: `godot4 --path . res://tests/nyxal_viewer.tscn`.
- **CharacterBase** — HP in-game (inicia com `GameManager.max_hp`), morre emitindo `died`
- **StageController** conecta `CharacterBase.died` ao `GameManager.lose_life()` via property setter (suporta spawn dinâmico)
- **stage_scene.gd** — script base compartilhado pelas 8 cenas de fase; spawna Nyxal (ou Zael, backup) conforme `GameManager.active_character`; desenha terreno automaticamente via `_draw()`
- **final_stage_base.gd** (`stages/final_stage_base.gd`) — base das fases 09-11 no molde dos stages 02-08: `_floor_seg`/`_fixed_plat`, `_make_corridor` (896px, checkpoint, sem cura), `_spawn_zone`, `_build_boss_room` (porta aberta + `<Boss>_RoomTrigger`, `auto_aggro=false`), teto via `_ceil_segs`. Stage 09 = 8 salas + 7 corredores com `entry_manual` (abrem ao derrotar o boss anterior).
- **CorridorSection** (`stages/corridor_section.gd`) — Node2D reutilizável para corredores de transição entre zonas; troque `tileset` e `glass_tex` por @export; emite sinais `camera_lock_requested`, `checkpoint_triggered`, `player_healed`, `player_traversed` para a stage conectar
- **Grupo `"no_wall_grab"`** — qualquer `StaticBody2D` nesse grupo se torna parede lisa: bloqueia o player (colisão normal), mas desativa wall grab, wall jump e cap de queda (gravidade plena). O `character_base.gd` detecta via `get_slide_collision()` a cada frame. Para ativar: `body.add_to_group("no_wall_grab")`. O `CorridorSection` já aplica isso ao vidro lateral automaticamente.
- **Painel imgdebug — aba "Plataformas"** (`ui/img_debug.gd`, classe `_PlatformView`): visualizadores de layout via marching-squares (`_fp_tile`). Modos: `platform`, `room` (sala vista por dentro), `floor_platform` (piso + plataforma elevada + piso), e **`floor_platform_hole`** = botão **"Piso+Buraco"** (piso + plataforma elevada + **abismo** de um lado). O botão **"Espelhar"** alterna `mirror_hole` (false = buraco à direita, true = à esquerda). O penhasco sai automático do `_fp_tile` ao vazar as colunas do lado do buraco em `_fp_solid` (helper `_fp_hole_dir()` → +1/-1/0). Para pedir: "modo Piso+Buraco" / "layout piso+plataforma+buraco".
  - **Recorte por textura, nunca por constante** — todo recorte de atlas no painel passa por `ImgDebug.atlas_cell(tex, col, row)`, que lê o lado da célula da PRÓPRIA textura (64 na V06, 32 no vidro legado). As views tinham uma `const _SRC := 32.0` cada, o que na V06 recortava um quarto do tile; e `_FillTileView`/`_GlassCornerView`/`_FillCeilWorld` desenham terreno E vidro na mesma função, então trocar a constante por 64 não resolvia — tinha de ser por textura. A `_TILESETS` ainda traz `"tile_size": 32`, que virou mentira: quem precisa do número usa `TileAtlas.cell_size()`. A única exceção legítima é `_SPIKE_PX := 32.0` (`spikes.png` é 32×32 de verdade, não é atlas 4×4), e `_BossBattleWorld` usa `TileAtlas.WORLD_HALF` para deslocar a tile de canto — meia célula DE MUNDO, que nunca vira 64.
  - **Modo "União" + botão "Encaixe: ON/OFF"** — o A/B dos encaixes V06: a view aplica a variante `R` na última coluna do tileset A e `L` na primeira do B (exatamente onde o jogo as aplica), via `TerrainLinks.variant()`. Com os dois tilesets IGUAIS não há junta e o botão não muda nada — é o comportamento certo, não um defeito. Escolha "Tileset" e "Tileset B" diferentes para ver.
  - **Botão "Linhas: ON/OFF"** (`show_guides`) — oculta as linhas de debug (costura vermelha, cantos, offsets de colisão, guia de teto) para julgar a arte sem nada por cima.
- **Saliência agarrável (foothold)** — parede curta agarrável (sem `no_wall_grab`) que projeta 1 tile pra dentro do shaft; mecânica = wall-grab padrão. Helper `_z4_foothold` (stage 01) + modo "Saliência" na aba "Plataformas" do imgdebug. Ver skill `new-foothold`.
- **ShaftSection** (`stages/shaft_section.gd`) — Node2D reutilizável: subida vertical OBRIGATÓRIA por wall-jump (zigue-zague de baffles + saliências, espinhos e crumbles opcionais). Tabelas `@export` no formato das `_Z4_*` da fase 01; emite `shaft_mode_requested` e `player_reached_top` — e SÓ esses dois (ao contrário do `CorridorSection`, não há `camera_lock_requested` nem `checkpoint_triggered`: a fase grava o respawn do lado de ENTRADA da parede no `player_reached_top`). A fase monta a parede obrigatória, o teto (`_CEILxx_SEGS`) e a descida; `outside_fill` = 0 se o shaft sobe em céu aberto. Regras: topos ≡ 32 (mod 64), vão livre ≥ 192, regra das lajes, `plat_depth`/`crumbles.w` múltiplos de 64 e `footholds.h` múltiplo de 32. `spike_tex` é obrigatório quando há espinhos (kill sem arte = morte invisível) e `ceiling_gap`/`mouth_rect` não podem ambos faltar (o teto selaria a subida) — `setup()` grita nos dois casos. Gate: `tests/test_shaft_dims.gd`. Piloto: fase 03 (`SHAFT_*` em `stage_03_scene.gd`). Skill `new-shaft`.
- **AbilityGate** (`stages/ability_gate.gd`) — StaticBody2D com `required_ability`; só abre com o projétil daquela habilidade de boss (`source_id`) e habilidade desbloqueada; some sob `DebugBoot.bot_enabled` (o bot nunca entra numa alcova: defeito de geometria lá dentro só se acha medindo). Esconde o opcional da fase, nunca saída/checkpoint/arena. Geometria da alcova: `SecretAlcove` (abaixo).
- **SecretAlcove** (`stages/secret_alcove.gd`) — a alcova de portão como PEÇA ÚNICA: `SecretAlcove.build(stage, zone, x_in, x_end, gate_name, required, gate_script)` monta chão (topo 928), laje fina (800..832, começando em `x_in+64` — a coluna do portão fica ABERTA, é por ela que o jogador sai), selo (800..992), portão (864..928) e cobertura de rocha. Cada fase declara a sua tabela `SECRET_ALCOVES` e constrói dela; `gate_script = null` ⇒ `AbilityGate`, e as fases 02/04 passam o `ice_gate` legado (geometria compartilhada, comportamento do portão inalterado). Gate: `tests/test_secret_alcove.gd` — escapabilidade de todo ponto interior (corpo 80px, pulo 117.6px), lido das próprias tabelas das fases. Antes disso eram três cópias à mão com duas assinaturas, e a da fase 02 ainda tinha o soft-lock de 32px.
- **BrittleWall** (`stages/brittle_wall.gd`) — parede de entulho quebrável por QUALQUER ataque do jogador (`hits_required`), promovida da antiga `rubble_wall` da fase 08; mantém o grupo `"rubble_wall"` (as ondas de Terragor a procuram). Serve ao caminho obrigatório e a segredos achados por acaso.
- **SecretChamber** (`stages/secret_chamber.gd`) — a câmara do Coração (registro 1, Plano 19) como PEÇA ÚNICA: cada fase declara `SECRETS` (+ `SECRET_CONTEXT`, o terreno e o teto de colisão ao redor, que o gate monta) e constrói dela com `SecretChamber.build(stage, entrada)`; **`SecretChamber.geometry(e)` é a ÚNICA fonte de todo retângulo** (sólidos, peça de entrada, saída, fresta, cobertura) — nunca derive um retângulo uma segunda vez, nem na fase nem no teste. O Coração é construído no interior (`_place_secret_heart`, 56px acima do piso, `collectible.tscn` no grupo `"collectible"`: a seta-radar do Capacete é a rede de segurança do "não pode ser impossível"). Quatro `kind`: **`brittle`** (sala fechada com `BrittleWall` na entrada: fases 03 e 07), **`false_floor`** (poço sob uma laje `CrumblingLedge` que cede e se reabre por baixo, saída por wall kick: 02 e 05), **`ceiling_crack`** (câmara suspensa no teto com fresta de 128 no piso-laje, entra-se por uma lasca de fora: 01 e 06 — o vão lasca→laje é FORÇADO a 160 (ou 96): o gate exige cabeça >= 32px dentro da fresta, vão <= 165.6, e a grade de 64 só admite 96/160; 192 é inalcançável por construção) e **`covered_alcove`** (boca permanente, só a cobertura a esconde: 04 e 08). Toda câmara tem cobertura de rocha (`SecretCover`) com UMA fresta de olhar de 64x64 (a pista declarada em `clue`, obrigatória) e a face/piso em `face_zone`, de tile diferente da rocha.
- **SecretCover** (`stages/secret_cover.gd`) — `Node2D` que só DESENHA a rocha sobre o interior (`z_index` = `SecretChamber.COVER_Z`, 2D não tem oclusão); some quando a parede cai (`wall_destroyed`) ou o player entra (sensor `<Peça>_Reveal`). **Não tem colisão, e isso é a premissa**: cobertura desenhada sobre espaço aberto não é "arte que mente sobre colisão" — se ganhasse corpo, prenderia quem entra. O gate verifica.
- **FalseFloorUnderside** (`stages/false_floor_underside.gd`) — faixa sob a laje do `false_floor` que a reabre por baixo para quem ficou preso com ela recomposta (sem ela o poço é soft-lock).
- **Gate de segredos** (`tests/test_secret_escape.gd`) — instancia o script de CADA fase (`SECRETS` + `SECRET_CONTEXT` + `_build_secrets`) e mede o CONSTRUÍDO, não a tabela: escapabilidade de todo ponto interior (corpo 80px, pulo 117.6), piso contínuo, headroom, grade (topos ≡32 mod 64, vão >= 192 — exceto a fresta, ver acima), peça de entrada quebrável (`BrittleWall` com `HitDetector`, ouvinte de `wall_destroyed`), `CrumblingLedge` + detectores, sensor `reveal` na máscara do player e cobrindo o interior, cobertura sem colisão/`z_index`/cobrindo tudo menos a fresta, e a varredura dos `SegmentShape2D` do teto (que `built_solids` não vê) contra o interior e a saída — de TODO kind. Fase nova: declare `SECRETS`/`SECRET_CONTEXT` (o teto de colisão entra no contexto) e acrescente o script em `_STAGE_SCRIPTS`. Cada checagem tem negativo que muta o nó construído. Testes por fase: `tests/test_stage_NN_secret.gd` (drives com o player real; um pulo por contato com o chão).
- **AbilityWall** (`stages/ability_wall.gd`) — parede destrutível que só cede ao projétil de UMA habilidade de boss (`required_ability`, `hits_required`); irmã do `AbilityGate` com a mesma detecção; some sob `DebugBoot.bot_enabled`. Gate: `tests/test_ability_wall.gd`.
- **Munição de habilidade** — `GameManager.refill_all_ability_ammo()` na entrada de cada fase (`stage_scene.gd`) é o que garante que o portão abre; `Collectible.Type.ABILITY_AMMO` (7, reaparece a cada entrada) recarrega só `selected_boss_ability`, então é conveniência, não rede de segurança. `Collectible.Type.AMMO_CAP` (permanente, 1x) sobe o teto de munição de todas as habilidades (`tests/test_ammo_cap.gd`).
- **A arte de terreno tem de fechar a própria caixa de colisão** (`rows = phys_rows + 1`) — a arte sai em `topo − 32` (a meia célula que põe o pé do jogador no topo da colisão, com os 8px de piso visíveis atrás), então `phys_rows` linhas de 64 terminam em `topo + altura − 32`: **sempre 32px acima do fundo da caixa**. Era mais gritante na peça de UMA célula (64px), que o guarda `phys_rows >= 2` deixava com uma linha só — meia laje de arte para uma caixa inteira, colisão invisível sob a plataforma — mas a falta valia para toda peça cujo `rows` não passava de `phys_rows` (pisos de lava, paredes de poço). A continuação certa é deixar o `_tile_at` trabalhar com o `rows` maior: as células `(0,2)`/`(3,3)` são as bases que CASAM com as pontas arredondadas `(1,3)`/`(0,0)`; continuar com o miolo `(2,1)` ou a sub-face `(1,2)` vaza a largura inteira da célula, pondo rocha para fora da laje. `_piece_cells` espelha a mesma conta — se divergir, o mapa de juntas marca célula que ninguém desenha. Gate: `tests/test_thin_piece_art.gd`, que mede a banda desenhada contra a caixa lendo as peças da própria fase (vale para peça nova, não só para as 94 achadas), com negativo que refaz a conta antiga.
- **Teto de colisão = `SegmentShape2D`** (`_CEILxx_SEGS`) — pisável por cima; pode deixar o player em pé dentro de rocha desenhada no topo de um shaft. Limitação conhecida nas 7 fases, fora do Plano 16 (a cura é colisão retangular no teto).

---

## Design dos Personagens

### Nyxal (Ranged — herda o Zael)
- 5 tipos de tiro; troca no Stage Select (ENTER no canto SHOTS)
- Single (padrão, 3 cargas), Spread (bidirecional), Rapid (8 direções c/ armadura), Laser (perfura 1), Cannon (alto dano, curto alcance, carregável)
- Com armadura de braço: +1 nível de carga para Single/Spread/Laser/Cannon; Rapid → 8 direções

### Armaduras (4 peças)
- Capacete (radar de itens), Torso (−50% dano), Braços (+carga), Pernas (andar no ar)
- Armadura completa: Nova Buster (tiro atravessa todos)

---

## Estrutura de Fases

```
Fase 00 — Intro (obrigatória)
Fases 01-08 — Stage Select (qualquer ordem)
Fases 09-11 — Estágios Finais (desbloqueados após completar as 8)
```

- 2 checkpoints por fase (meio + antes do boss)
- Sistema de vidas: 3 iniciais, game over recarrega início da fase

### Colectáveis por Fase (01-08)
Só a Nyxal é jogável (usa o savedata do Zael: `zael_armor`, `zael_shot_types`). Os antigos slots de itens da Zara (removida) viraram **1UP** (`Collectible.Type.LIFE_UP`, 1x por fase via `GameManager.collected_life_ups`).

| Fase | Boss | Armadura | Tiro | 1UP | Coração | Sub-Tank | Portão: habilidade exigida (boss de origem) |
|------|------|----------|------|-----|---------|---------|---------------------------------------------|
| 01 | Ignarath | Capacete | — | ✓ (sala secreta) | ✓ (fresta no teto da Z1, `Z1_CeilingCrack`; o antigo `HeartZ3` ficava SOB a maré de lava da Z3 e era INALCANÇÁVEL) | — | Galerix (`CrackedWall` legado) |
| 02 | Cryovex | — | Spread | ✓ | ✓ (piso falso `Z1_ThinIce` no degrau da Z1, x4416..4544; `false_floor`) | ✓ | Ignarath (`Z2_IgnarathGate`, `ice_gate` legado); 2º portão legado: Luxar (`Z4_LuxarGate`) |
| 03 | Voltrix | Torso | — | ✓ | ✓ (parede frágil `Z1_SecretWall`, interior x−384..0; `brittle`; posição derivada de `geometry()`) | — | Terragor (`Z1_TerragorGate`, `AbilityGate`) |
| 04 | Gravitus | — | Rapid | ✓ | ✓ (alcova coberta `Z2_ChuteNook` na parede direita da calha, x9344..9472; `covered_alcove`) | ✓ | Luxar (`Z4_LuxarGate`, `AbilityGate`); 1º portão legado: Voltrix (`Z1_VoltrixGate`) |
| 05 | Galerix | Braços | — | ✓ | ✓ (piso falso `Z1_CloudPatch`, x2112..2240; `false_floor`) | — | Gravitus (`Z1_GravitusGate`) |
| 06 | Umbraex | — | Laser | ✓ | ✓ (fresta no teto `Z3_CeilingCrack`, sobre a saliência do Laser e do sub-tank, x8960..9280; `ceiling_crack`) | ✓ | Voltrix (`Z3_VoltrixGate`) |
| 07 | Luxar | Pernas | — | ✓ | ✓ (câmara suspensa `Z2_SecretWall`, x5568..5888, alcançada por wall kick; `brittle`) | — | Umbraex (`Z3_UmbraexGate`) |
| 08 | Terragor | — | Cannon | ✓ | ✓ (alcova coberta `Z3_SummitNook` no cume da subida, x8512..8640; `covered_alcove`) | ✓ | Cryovex (`Z3_CryovexGate`) |

Regra do Coração (Plano 19): cada fase esconde o seu Coração num segredo achável na primeira passada (`SECRETS` da fase, peça `SecretChamber`; ver Arquitetura) — nunca na rota obrigatória, nunca impossível.

Regra do portão: exige a habilidade que é a FRAQUEZA do boss da fase (a cadeia da tabela de Bosses). Fonte: a tabela `SECRET_ALCOVES` de cada `stage_NN_scene.gd`.

**Munição (`Collectible.Type.ABILITY_AMMO`):** colectável não permanente (reaparece a cada entrada) que recarrega só a habilidade selecionada; a recarga garantida é a da entrada na fase. Portões de habilidade (`AbilityGate`) guardam o 1UP/sub-tank da fase — ver `new-shaft`.

Efeitos (em `characters/ranged/zael.gd`): Capacete = seta-radar pro colectável mais próximo (grupo `"collectible"`); Torso = −50% dano; Braços = +1 nível de carga (Rapid: 8 direções com ↑/↓); Pernas = 2º pulo no ar → anda no ar 0.6s; armadura completa = Nova Buster (`pierce = -1`). Tiros: `Zael.SHOT_SPECS`; troca no Stage Select (ENTER no canto SHOTS).

**Habilidades de boss carregadas** (`characters/ranged/player_charged.gd`, `Zael._use_charged_ability`): exigem Braços; segurar Z até a carga máxima (1.2s) e soltar; custa 3 de munição (toque = versão normal, custa 1). Ignarath = investida de chamas invulnerável · Cryovex = bloco de gelo (plataforma 4s) · Voltrix = raio em todo inimigo visível · Gravitus = buraco negro (puxa inimigos, anula projéteis) · Galerix = tornado + super pulo · Umbraex = leque de 8 kunais · Luxar = escudo de 3 orbes (6s, anula projéteis) · Terragor = ondas de pedra pelo chão (derrubam entulho de uma vez).

---

## Bosses

| # | Boss | Tema | Fraqueza |
|---|------|------|---------|
| 1 | Ignarath | Fogo | Habilidade de Galerix |
| 2 | Cryovex | Gelo | Habilidade de Ignarath |
| 3 | Voltrix | Raio | Habilidade de Terragor |
| 4 | Gravitus | Gravidade | Habilidade de Luxar |
| 5 | Galerix | Vento | Habilidade de Gravitus |
| 6 | Umbraex | Sombra | Habilidade de Voltrix |
| 7 | Luxar | Luz | Habilidade de Umbraex |
| 8 | Terragor | Terra | Habilidade de Cryovex |

Cadeia: `Gravitus→Galerix→Ignarath→Cryovex→Terragor→Voltrix→Umbraex→Luxar→Gravitus`

### Fases Finais
- **Fase 09:** Gauntlet — todos os 8 bosses em sequência, sem regenerar HP
- **Fase 10:** Nullvex — Forma Humanoide (vulnerável a habilidades específicas em momentos pontuais)
- **Fase 11:** Nullvex — Forma Verdadeira (2 sub-fases, ataques intensificam no último terço)

---

## Save/Load

- **Auto-save:** ao completar fase (derrotar boss) ou sair pelo menu de pausa
- **1 save** — fases completas, corações, sub-tanks, 1UPs, vidas, HP máximo, armaduras, tiros e habilidades de boss (campos `zael_*`, usados pela Nyxal)

---

## Documentação Completa

- **Design spec:** `docs/superpowers/specs/2026-05-19-megaman-inspired-game-design.md`
- **Plano 01:** `docs/superpowers/plans/2026-05-19-plan-01-foundation.md`
- **Design verticalidade e portões:** `docs/superpowers/specs/2026-12-25-x-verticalidade-e-portoes-design.md`
- **Template corredor:** `docs/corredor_template.md`
- **Corredor Stage 00 (Corr1):** `docs/stage_00/corredor.md`

---

## Contexto Completo do Jogo

Ver `GAME_CONTEXT.md` na raiz — contém collision layers, tabela de bosses, APIs de autoloads, padrões de código e convenções.

---

## Skills Disponíveis

Skills locais em `.claude/skills/`. Invocar dizendo "use a skill X" ou `/X`.

| Skill | Quando Usar |
|-------|-------------|
| `new-enemy` | Criar novo tipo de inimigo (ground/flyer/jumper/shooter) |
| `new-boss` | Criar novo boss elemental com AI e fraqueza |
| `new-stage` | Criar nova fase (simple ou complex com zonas) |
| `new-corridor` | Adicionar corredor de transição a um stage complexo usando `CorridorSection` |
| `new-boss-room` | Criar/corrigir a sala/arena de um boss ou miniboss (destino de um corredor) — regra de múltiplos de 64px, padrão selado (stage_00) vs porta aberta+trigger (stage_01) |
| `new-foothold` | Criar saliência agarrável (foothold) num shaft — parede curta que projeta 1 tile, com modo "Saliência" no imgdebug |
| `new-wall-element` | Elemento preso à parede de shaft: plataforma, obstáculo ou espinhos (na face da parede / sob a plataforma) — grupo "Parede" no imgdebug |
| `new-shaft` | Subida vertical obrigatória (`ShaftSection`) e/ou portão de habilidade (`AbilityGate`) numa fase: grade, regra das lajes, gate de dimensões, sonda de geometria, caminho de bot (armadilha da sombra, `exit_x`, `patience`), soft-lock da alcova |
| `new-imgdebug-tile-mode` | Criar novo modo de referência visual composto na aba Plataformas do imgdebug (ex: piso+parede, teto+parede+piso) — marching-squares via `_fp_tile_for`/extensão, `mirror_hole`, wiring de UI |
| `floor-tile-draw-offset` | Regra do offset `-32px` e FILL vs BOTTOM tile ao escrever um `_draw_*` manual de piso/teto fora de `_draw_platform_tiles` — evita bug "personagem flutua acima do piso" |
| `run-tests` | Rodar testes headless do Godot, reportar PASS/FAIL |
| `web-export` | Exportar build web e publicar no GitHub Pages |
| `pixellab` | Gerar sprites de inimigos/bosses e tilesets via PixelLab API |
| `pixellab-effect` | Gerar efeito visual de poder/habilidade via `create_1_direction_object` — escolhe entre candidatos antes de animar |

---

## Entrada: `Input` vs `InputEvent`

`is_action_just_pressed` existe em **`Input`** (o singleton), NÃO em `InputEvent`.
`event.is_action_just_pressed("pause")` erra em todo evento — inclusive movimento de
mouse, que enchia o log — e o erro **aborta a função ali mesmo**. Era o que havia nos
três handlers de pausa (`stage_scene.gd`, `stage_00_scene.gd`, `ui/pause_menu.gd`):
ESC não pausava, e no `pause_menu.gd` o aborto ainda matava a alternativa do ENTER logo
abaixo, deixando só o botão ⏸ da tela. Num handler guiado por evento o certo é
**`event.is_action_pressed("acao")`**, que já ignora repetição de tecla.

Sobreviveu com os testes verdes porque `tests/test_pause_menu.gd` só chamava
`toggle_pause()` direto, sem passar pela entrada. Agora a suíte entrega o evento pela
mesma porta do jogo (`menu._input(ev)`) e cobre ESC, ENTER e movimento de mouse; os dois
handlers de fase, que são inalcançáveis no jogo (o menu trata o ESC e marca o evento
como tratado), têm checagem de texto nos dois arquivos exatos — sem varrer diretório,
que não sobrevive ao PCK.

**Regra:** teste de entrada entrega o evento pelo handler, nunca chama o método de
negócio direto; senão a porta fica sem gate.

---

## Input Map

| Ação | Teclado |
|------|---------|
| move_left | ← |
| move_right | → |
| jump | Espaço |
| dash | X |
| attack | Z |
| special | (sem tecla — removida, ver docs/superpowers/specs/2026-07-01-z-contextual-ability-design.md) |
| ability_prev | A |
| ability_next | D |
| pause | Escape |
