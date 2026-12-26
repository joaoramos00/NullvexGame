# Verticalidade e Portões — Plano 16: peças, munição e fase piloto

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Construir o `ShaftSection` e o `AbilityGate` como peças reutilizáveis, resolver a munição que nunca recarrega, e aplicar as duas na fase 03 como piloto.

**Architecture:** Duas peças `Node2D`/`StaticBody2D` autocontidas no molde do `CorridorSection` já existente (geometria por `@export`, colisão montada em `_build_collision()`, desenho próprio em `_draw()`, comunicação por sinal). A fase instancia e conecta; a peça não conhece a fase. A munição é mudança de `GameManager` mais um tipo novo de colectável. A fase 03 é o único consumidor neste plano — as outras seis vêm no Plano 17, depois da revisão do piloto.

**Tech Stack:** Godot 4.6.2, GDScript. Sem dependência nova.

**Spec:** `docs/superpowers/specs/2026-12-25-x-verticalidade-e-portoes-design.md`

## Global Constraints

- Godot 4.6.2, GDScript, resolução 1920×1080.
- Grade: **todo topo ≡ 32 (mod 64)** — as células de junção caem exatas na grade da parede.
- Métricas do player (`characters/base/character_base.gd`, medidas em execução): pulo parado **196px de alcance, 117,6px de altura**; dash-pulo **~450px de alcance**; wall jump **sobe 127px**.
- Corpo do player: ocupa `y+2 … y+82`; em pé sobre piso de topo T → `global_position.y = T−82`, cabeça em **T−80**.
- **Regra das lajes:** laje de espessura E a H px do piso — passar por baixo exige `H ≥ 80 + E`; subir nela exige `H ≤ 118`. Com E=64 as faixas nunca se tocam.
- `FLOOR_Y` 800 e `KILL_Y` 1500 nas fases 02-08.
- Autoloads comunicam **exclusivamente por sinal**; sem chamada direta entre sistemas.
- Teste = `extends Node` + `.tscn` irmã com o script anexado. **Nunca `extends SceneTree`** — esse modo não carrega os autoloads.
- Comando de teste neste ambiente: `godot4 --headless --path . res://tests/test_<nome>.tscn`
- **Portão some sob `DebugBoot.bot_enabled`; shaft NÃO** (decisão 5 do desenho).

## Review Focus

Modos de falha que o desenho implica e que nenhuma task exercitaria sozinha. Cada linha ganhou teste na task dona do código.

1. **Morrer no alto do shaft obrigatório devolve o player do lado errado da parede** → preso sem como avançar nem morrer de novo. Checkpoint tem de ficar do lado de entrada. (Task 5)
2. **Pickup de munição recolhido com a munição já cheia** → não pode estourar `ABILITY_MAX_AMMO` nem sumir à toa. (Task 2)
3. **Pickup de munição sem nenhuma habilidade desbloqueada** → não pode criar chave fantasma em `boss_ability_ammo`. (Task 2)
4. **Projétil de habilidade com `collision_layer = 0`** (caso do `player_fire_wave`) não é visto por `area_entered` do portão → portão inabrível justamente com a habilidade certa. (Task 1)
5. **Tiro perfurante (Nova Buster, `pierce = -1`) atravessando o portão** → `queue_free()` chamado duas vezes no mesmo frame. (Task 1)

---

## Estrutura de arquivos

| Arquivo | Responsabilidade |
|---|---|
| `stages/ability_gate.gd` | **CRIAR** — portão genérico; exige habilidade desbloqueada **e** projétil daquela habilidade |
| `stages/shaft_section.gd` | **CRIAR** — seção vertical reutilizável: colisão, desenho, câmera, sinais |
| `stages/collectible.gd` | **MODIFICAR** — tipo `ABILITY_AMMO` no enum, mais os ramos de `_collect`/`_already_collected` |
| `autoloads/game_manager.gd` | **MODIFICAR** — `refill_all_ability_ammo()` |
| `stages/stage_scene.gd` | **MODIFICAR** — chamar a recarga ao entrar em fase |
| `stages/stage_03/stage_03_scene.gd` | **MODIFICAR** — instanciar shaft e portão, abrir o vão no teto, remanejar checkpoint |
| `stages/stage_03/stage_03.tscn` | **MODIFICAR** — mover o `LifeUp` para trás do portão |
| `tests/test_ability_gate.gd/.tscn` | **CRIAR** |
| `tests/test_ability_ammo.gd/.tscn` | **CRIAR** |
| `tests/test_shaft_dims.gd/.tscn` | **CRIAR** — gate de dimensões reutilizável, no molde do `test_z4_shaft_dims` |
| `tests/bot/paths/stage_03.gd` | **MODIFICAR** — segmentos da subida |
| `.claude/skills/new-shaft.md` | **CRIAR** |
| `CLAUDE.md`, `GAME_CONTEXT.md`, `.claude/skills/run-tests.md` | **MODIFICAR** — registrar peças e testes novos |

---

## Task 1: `AbilityGate` — portão genérico

**Files:**
- Create: `stages/ability_gate.gd`
- Test: `tests/test_ability_gate.gd`, `tests/test_ability_gate.tscn`

**Interfaces:**
- Consumes: `GameManager.boss_abilities_unlocked`, `DebugBoot.bot_enabled`.
- Produces: `class_name AbilityGate extends StaticBody2D`, com
  `@export var required_ability: String`, `signal gate_destroyed`,
  `func try_destroy(source_id: String) -> bool` (devolve `true` se destruiu).

Generaliza `stages/stage_02/ice_gate.gd`, que já é usado como peça genérica pela fase 04 (`stage_04_scene.gd:14`). Diferença: o `ice_gate` abre com **qualquer** tiro desde que a habilidade esteja desbloqueada; o `AbilityGate` exige que o projétil seja o daquela habilidade. Todo projétil de habilidade já traz `var source_id: String` com o id do boss (`characters/ranged/player_fire_wave.gd:17` e irmãos), então basta lê-lo.

O `ice_gate` **não** é removido neste plano: as fases 02 e 04 seguem usando. O Plano 17 decide a migração.

- [ ] **Step 1: Escrever o teste que falha**

```gdscript
func test_abre_com_a_habilidade_certa() -> void:
	GameManager.reset()
	GameManager.unlock_ability("terragor")
	var g := _spawn_gate("terragor")
	assert(g.try_destroy("terragor") == true)
	assert(g.is_queued_for_deletion())
	print("PASS: abre_com_a_habilidade_certa")

func test_nao_abre_com_habilidade_errada() -> void:
	GameManager.reset()
	GameManager.unlock_ability("terragor")
	GameManager.unlock_ability("cryovex")
	var g := _spawn_gate("terragor")
	assert(g.try_destroy("cryovex") == false)
	assert(not g.is_queued_for_deletion())
	print("PASS: nao_abre_com_habilidade_errada")

func test_nao_abre_com_tiro_comum() -> void:
	GameManager.reset()
	GameManager.unlock_ability("terragor")
	var g := _spawn_gate("terragor")
	assert(g.try_destroy("") == false)
	print("PASS: nao_abre_com_tiro_comum")

func test_nao_abre_sem_desbloqueio() -> void:
	GameManager.reset()
	var g := _spawn_gate("terragor")
	assert(g.try_destroy("terragor") == false)
	print("PASS: nao_abre_sem_desbloqueio")

func test_tiro_perfurante_nao_destroi_duas_vezes() -> void:   # Review Focus 5
	GameManager.reset()
	GameManager.unlock_ability("terragor")
	var g := _spawn_gate("terragor")
	var emitidos := [0]
	g.gate_destroyed.connect(func() -> void: emitidos[0] += 1)
	g.try_destroy("terragor")
	g.try_destroy("terragor")
	assert(emitidos[0] == 1)
	print("PASS: tiro_perfurante_nao_destroi_duas_vezes")

func test_some_no_modo_bot() -> void:
	DebugBoot.bot_enabled = true
	var g := _spawn_gate("terragor")
	await get_tree().process_frame
	assert(g.is_queued_for_deletion())
	DebugBoot.bot_enabled = false
	print("PASS: some_no_modo_bot")
```

Os 8 ids vêm de `GameManager.ABILITY_ORDER.slice(1)`; o teste de habilidade certa roda em laço sobre os oito.

- [ ] **Step 2: Rodar e verificar que falha**

Run: `godot4 --headless --path . res://tests/test_ability_gate.tscn`
Expected: FAIL — `ability_gate.gd` não existe.

- [ ] **Step 3: Implementar `stages/ability_gate.gd`**

`try_destroy(source_id)` devolve `false` se já estiver destruindo (guarda do Review Focus 5), se `source_id != required_ability`, ou se `GameManager.boss_abilities_unlocked` não tiver a habilidade. No `_ready()`: `add_to_group("ability_gate")`, e `queue_free()` adiado sob `DebugBoot.bot_enabled`.

O `HitDetector` filho (Area2D) conecta `area_entered` lendo `area.get("source_id")`. **Review Focus 4:** projétil com `collision_layer = 0` (ex.: `player_fire_wave`) não dispara `area_entered` do portão — ele é quem monitora. Então o `HitDetector` também recebe `collision_layer` na camada que os projéteis de habilidade varrem, e o portão expõe `try_destroy` público para o projétil chamar. Verificar qual caminho cada um dos 8 usa antes de fechar a task.

- [ ] **Step 4: Rodar e verificar que passa**

Run: `godot4 --headless --path . res://tests/test_ability_gate.tscn`
Expected: `ALL TESTS PASSED`

- [ ] **Step 5: Teste de integração dos 8 projéteis**

Instanciar cada projétil de habilidade de `characters/ranged/player_*.gd`, colocá-lo sobre um portão daquela habilidade e verificar que o portão abre. É o que fecha o Review Focus 4 de verdade — o teste unitário chama `try_destroy` direto e não prova a detecção.

Run: `godot4 --headless --path . res://tests/test_ability_gate.tscn`
Expected: `ALL TESTS PASSED`, com uma linha `PASS: projetil_<id>_abre` para cada um dos 8.

- [ ] **Step 6: Commit**

```bash
git add stages/ability_gate.gd tests/test_ability_gate.gd tests/test_ability_gate.tscn
git commit -m "feat(stages): AbilityGate generico exigindo o projetil da habilidade"
```

---

## Task 2: Munição — recarga ao entrar na fase e pickup

**Files:**
- Modify: `autoloads/game_manager.gd`, `stages/stage_scene.gd`, `stages/collectible.gd`
- Test: `tests/test_ability_ammo.gd`, `tests/test_ability_ammo.tscn`

**Interfaces:**
- Produces: `GameManager.refill_all_ability_ammo() -> void`;
  `Collectible.Type.ABILITY_AMMO = 7`.

`Type` tem buracos (0,1,2,4,6 — 3 e 5 são slots aposentados da Zara). O valor novo é **7**, nunca usado, para que save e `.tscn` antigos não colidam.

O pickup de munição é o único colectável **não permanente**: `_already_collected()` devolve `false` sempre, para reaparecer a cada entrada na fase.

- [ ] **Step 1: Escrever o teste que falha**

```gdscript
func test_recarga_enche_todas_as_desbloqueadas() -> void:
	GameManager.reset()
	GameManager.unlock_ability("ignarath")
	GameManager.unlock_ability("terragor")
	GameManager.use_ability_ammo("ignarath", 5)
	GameManager.refill_all_ability_ammo()
	assert(GameManager.get_ability_ammo("ignarath") == 8)
	assert(GameManager.get_ability_ammo("terragor") == 8)
	print("PASS: recarga_enche_todas_as_desbloqueadas")

func test_recarga_nao_cria_chave_de_habilidade_nao_desbloqueada() -> void:
	GameManager.reset()
	GameManager.unlock_ability("ignarath")
	GameManager.refill_all_ability_ammo()
	assert(not GameManager.boss_ability_ammo.has("luxar"))
	print("PASS: recarga_nao_cria_chave_fantasma")

func test_pickup_recarrega_a_selecionada() -> void:
	GameManager.reset()
	GameManager.unlock_ability("cryovex")
	GameManager.selected_boss_ability = "cryovex"
	GameManager.use_ability_ammo("cryovex", 10)
	var c := _spawn(Collectible.Type.ABILITY_AMMO)
	c._on_body_entered(_spawn_player())
	assert(GameManager.get_ability_ammo("cryovex") == 15)
	print("PASS: pickup_recarrega_a_selecionada")

func test_pickup_com_municao_cheia_nao_estoura() -> void:   # Review Focus 2
	GameManager.reset()
	GameManager.unlock_ability("cryovex")
	GameManager.selected_boss_ability = "cryovex"
	var c := _spawn(Collectible.Type.ABILITY_AMMO)
	c._on_body_entered(_spawn_player())
	assert(GameManager.get_ability_ammo("cryovex") == 15)
	print("PASS: pickup_com_municao_cheia_nao_estoura")

func test_pickup_sem_habilidade_nao_cria_chave() -> void:   # Review Focus 3
	GameManager.reset()
	var antes := GameManager.boss_ability_ammo.size()
	var c := _spawn(Collectible.Type.ABILITY_AMMO)
	c._on_body_entered(_spawn_player())
	assert(GameManager.boss_ability_ammo.size() == antes)
	print("PASS: pickup_sem_habilidade_nao_cria_chave")

func test_pickup_reaparece() -> void:
	GameManager.reset()
	GameManager.unlock_ability("cryovex")
	var c := _spawn(Collectible.Type.ABILITY_AMMO)
	assert(not c.is_queued_for_deletion())
	print("PASS: pickup_reaparece")
```

- [ ] **Step 2: Rodar e verificar que falha**

Run: `godot4 --headless --path . res://tests/test_ability_ammo.tscn`
Expected: FAIL — `ABILITY_AMMO` não existe no enum.

- [ ] **Step 3: Implementar**

Em `game_manager.gd`, `refill_all_ability_ammo()` percorre `boss_abilities_unlocked` chamando o `refill_ability_ammo` que já existe (linha 157) — só as desbloqueadas, nunca criando chave nova. Em `collectible.gd`: `ABILITY_AMMO = 7` no enum, cor própria em `COLORS`, ramo em `_collect` recarregando `GameManager.selected_boss_ability` (e não fazendo nada se for `""` ou não desbloqueada), e `_already_collected` devolvendo `false` para este tipo. Em `stage_scene.gd`, chamar `GameManager.refill_all_ability_ammo()` na entrada da fase, junto do ponto onde a fase já prepara o estado do player.

Sprite: placeholder (cor do `COLORS`, como os outros tipos já fazem) — a arte via PixelLab vem depois e não bloqueia.

- [ ] **Step 4: Rodar e verificar que passa**

Run: `godot4 --headless --path . res://tests/test_ability_ammo.tscn`
Expected: `ALL TESTS PASSED`

- [ ] **Step 5: Rodar a suíte inteira** (o enum é compartilhado)

Run: cada `tests/test_*.tscn` da lista de `.claude/skills/run-tests.md`
Expected: nenhum novo FAIL; `test_collectible` continua passando.

- [ ] **Step 6: Commit**

```bash
git add autoloads/game_manager.gd stages/collectible.gd stages/stage_scene.gd tests/test_ability_ammo.gd tests/test_ability_ammo.tscn
git commit -m "feat(abilities): recarga de municao ao entrar na fase e pickup de municao"
```

---

## Task 3: `ShaftSection` — geometria e colisão

**Files:**
- Create: `stages/shaft_section.gd`
- Test: `tests/test_shaft_dims.gd`, `tests/test_shaft_dims.tscn`

**Interfaces:**
- Consumes: `CharacterBase` (via `setup`), grupo `"no_wall_grab"`.
- Produces: `class_name ShaftSection extends Node2D` com os `@export`:
  `shaft_rect: Rect2`, `mouth_rect: Rect2`, `plat_depth: float = 256.0`,
  `wall_plats: Array` (`[nome, side, top_y, espinhos_embaixo]`),
  `footholds: Array` (`[nome, wall_x, cy, side, h]`),
  `spikes: Array` (`[nome, wall_x, cy, side, h]`),
  `crumbles: Array` (`[nome, cx, top_y, w]`), `crumble_delay: float = 0.35`,
  `tileset: Texture2D`, `ceiling_gap: Vector2` (x inicial e final do vão que a fase abre no próprio teto);
  `func setup(player: CharacterBase) -> void`;
  sinais `camera_lock_requested(center: Vector2, zoom: float)`,
  `shaft_mode_requested(active: bool)`,
  `checkpoint_triggered(respawn: Vector2, index: int)`,
  `player_reached_top`.

As tabelas são as mesmas do shaft da fase 01 (`stage_01_scene.gd:139-209`), promovidas a `@export`. A lava fica de fora de propósito (decisão 2 do desenho): é temática do fogo.

- [ ] **Step 1: Escrever o gate de dimensões, falhando**

No molde de `tests/test_z4_shaft_dims.gd`, que já valida o shaft da fase 01. Diferença: recebe **qualquer** `ShaftSection` em vez de ler as constantes da fase 01, para o Plano 17 reusar nas outras seis.

```gdscript
const MIN_CLEAR_H := 192.0   # vão livre onde há projeção (= alcance de pulo no grid)
const MIN_PASS_W  := 96.0    # largura de passagem (player 40 + folga)

func check(shaft: ShaftSection) -> Array[String]   # devolve as violações; vazio = ok
```

Asserções sobre um `ShaftSection` montado com as tabelas da fase 01:
`check()` devolve vazio; com um baffle movido 64px para fechar o vão, devolve exatamente uma violação de `MIN_CLEAR_H`; com todo topo que não seja ≡32 (mod 64), devolve violação de grade.

- [ ] **Step 2: Rodar e verificar que falha**

Run: `godot4 --headless --path . res://tests/test_shaft_dims.tscn`
Expected: FAIL — `shaft_section.gd` não existe.

- [ ] **Step 3: Implementar a colisão de `stages/shaft_section.gd`**

`_build_collision()` monta: corpo e boca de `shaft_rect`/`mouth_rect`, paredes laterais, baffles de `plat_depth`×64 presos alternadamente, saliências, espinhos (Area2D letal) e crumbles. As paredes laterais **não** entram em `"no_wall_grab"` — são justamente o que se agarra; o contrário disso mata a peça. Saliência projeta 1 tile para dentro, como `_z4_foothold` da fase 01.

- [ ] **Step 4: Rodar e verificar que passa**

Run: `godot4 --headless --path . res://tests/test_shaft_dims.tscn`
Expected: `ALL TESTS PASSED`

- [ ] **Step 5: Commit**

```bash
git add stages/shaft_section.gd tests/test_shaft_dims.gd tests/test_shaft_dims.tscn
git commit -m "feat(stages): ShaftSection - geometria, colisao e gate de dimensoes"
```

---

## Task 4: `ShaftSection` — desenho, câmera e teto

**Files:**
- Modify: `stages/shaft_section.gd`

**Interfaces:**
- Consumes: `stages/camera_controller.gd::set_shaft_mode(active: bool)` (linha 107).
- Produces: os sinais `shaft_mode_requested` e `player_reached_top` ligados de verdade; nada de novo na assinatura.

- [ ] **Step 1: Desenho**

`_draw()` no molde do `CorridorSection` (`_draw_platform`, `_draw_room`, `_tile_at` por marching-squares), usando `tileset`. A peça desenha **só o shaft**; o teto da fase continua desenhado pela fase, que apenas abre o vão de `ceiling_gap` na própria tabela `_CEILxx_SEGS`.

- [ ] **Step 2: Câmera e topo**

Area2D de entrada/saída com contador, emitindo `shaft_mode_requested(true/false)` — hoje a fase 01 liga `set_shaft_mode` na mão (`stage_01_scene.gd:253`), e a peça passa a ser dona disso (decisão 8 do desenho). Area2D no topo emite `player_reached_top`.

- [ ] **Step 3: Verificar que o gate de dimensões segue passando**

Run: `godot4 --headless --path . res://tests/test_shaft_dims.tscn`
Expected: `ALL TESTS PASSED`

- [ ] **Step 4: Commit**

```bash
git add stages/shaft_section.gd
git commit -m "feat(stages): ShaftSection - desenho, modo-shaft de camera e sinal de topo"
```

---

## Task 5: Fase 03 — medir e abrir a subida obrigatória

**Files:**
- Modify: `stages/stage_03/stage_03_scene.gd`

A fase 03 tem `FLOOR_Y` 800, quatro zonas e corredores em `_CP1_ENTRY_X` 9600 / `_CP1_EXIT_X` 10400, `_CP2` 15200/16000, `_CP3` 19200/20000. O teto vive em `_CEIL03_SEGS` (`stage_03_scene.gd:463`), por zona, no formato `[x_ini, x_fim, y]` com `_CEIL03_TOP` 128.

- [ ] **Step 1: Medir antes de escrever**

Run: `godot4 --headless --path . res://tests/bot/stage_geom.tscn -- --geom=03`
Registrar no commit o trecho da zona escolhida. **Ler os vãos ponta a ponta** (`x a..b` de uma peça ao `x a..b` da seguinte), nunca de centro a centro.

- [ ] **Step 2: Escolher o vão da subida**

Dentro da zona 3 (10400–15200), onde há folga e nenhum colectável. O arranjo é parede sólida do piso ao teto barrando o corredor, vão aberto no teto acima dela, subida pelo shaft e descida do outro lado. Restrições que a escolha tem de satisfazer: interior ≥ 448px, vão de baffle 192px, todo topo ≡32 (mod 64), e a regra das lajes para qualquer saliência sobre a linha de caminhada.

- [ ] **Step 3: Checkpoint do lado certo** — Review Focus 1

O respawn tem de cair **do lado de entrada** da parede obrigatória. Morrer no alto do shaft e renascer do lado de saída deixaria o player sem como avançar nem como morrer de novo. Verificar com o bot matando o player no topo (`--stage=03 --bot=1` com o caminho cortado) e conferindo a posição de respawn.

- [ ] **Step 4: Instanciar o `ShaftSection` e abrir o teto**

Preencher as tabelas com uma combinação que **não** seja a da fase 01 (anti-objetivo "sete escadas iguais") e, por decisão 7 do desenho, **sem espinho instant-kill** — na fase 03 os perigos doem e não matam, então o elemento letal da subida é a queda. Diferenciação da 03 vem de baffle, saliência e crumble, mais o trilho elétrico que a fase já tem.

- [ ] **Step 5: Verificar o gate de dimensões na fase 03**

Run: `godot4 --headless --path . res://tests/test_shaft_dims.tscn`
Expected: `ALL TESTS PASSED` — incluindo o shaft da fase 03.

- [ ] **Step 6: Commit**

```bash
git add stages/stage_03/stage_03_scene.gd
git commit -m "feat(stage03): subida obrigatoria na zona 3 com ShaftSection"
```

---

## Task 6: Fase 03 — portão e prêmio

**Files:**
- Modify: `stages/stage_03/stage_03_scene.gd`, `stages/stage_03/stage_03.tscn`

O boss da fase 03 é Voltrix, fraco à habilidade de **Terragor** — logo `required_ability = "terragor"`. O prêmio é o **1UP** (a fase 03 não tem sub-tank), hoje em `(16450, 620)` na zona 4 do `.tscn`; ele é **movido** para trás do portão, não duplicado.

- [ ] **Step 1: Instanciar o `AbilityGate`** em ponto da fase longe do shaft (decisão 1 do desenho: as duas coisas são separadas), numa alcova no molde do `_secret_alcove` que a fase 04 já usa (`stage_04_scene.gd:409`).

- [ ] **Step 2: Mover o `LifeUp`** para dentro da alcova, no `.tscn`.

- [ ] **Step 3: Colocar pickups de munição na fase 03**

O tipo é criado na Task 2, mas sem nenhum colocado em fase ele nunca roda em
jogo. A fase 03 é o piloto também disso: dois pickups, um antes do shaft e um
na zona do portão, para o jogador que chegou sem munição da Terragor ter como
abrir sem sair e voltar. Quantos e onde nas outras seis é assunto do Plano 17.

- [ ] **Step 4: Verificar que o portão não tranca caminho de boss** — anti-objetivo

Rodar o bot da fase 03 e conferir `BOT_DONE`: o portão some sob `DebugBoot.bot_enabled`, então o bot não prova o portão — ele prova que **o caminho principal segue inteiro** com o portão fora.

Run: `godot4 --headless --path . -- --stage=03 --bot=1 --noenemies=1`
Expected: `BOT_DONE`

- [ ] **Step 5: Commit**

```bash
git add stages/stage_03/stage_03_scene.gd stages/stage_03/stage_03.tscn
git commit -m "feat(stage03): portao de Terragor guardando o 1UP e pickups de municao"
```

---

## Task 7: Caminho de bot da fase 03 e verificação ponta a ponta

**Files:**
- Modify: `tests/bot/paths/stage_03.gd`

O bot **escala** (decisão 5 do desenho): nada de bypass. Vocabulário disponível em `tests/bot/stage_bot.gd` — `climb_to` (`side`, `leap`, `dash`, `dash_launch`, `plain_above`, `exit_x`), `wall_cross`, `jump_to`, `dash_to`, `drop`, `wait`, `screenshot`, `zone`, `rides`, `patience` por segmento. Referência de subida calibrada: `tests/bot/paths/stage_01.gd:102-228`.

- [ ] **Step 1: Escrever os segmentos da subida** com os `y` medidos na Task 5, não estimados. `climb_to` exprime **altitude**, não travessia: precisa de `exit_x` para fechar, senão o player passa por cima e cai do outro lado.

- [ ] **Step 2: Rodar a fase inteira**

Run: `godot4 --headless --path . -- --stage=03 --bot=1 --noenemies=1`
Expected: `BOT_DONE`, zero `BOT_STUCK`, zero `SCRIPT ERROR`

- [ ] **Step 3: Rodar as doze fases** — nenhuma regressão

Run: `--stage=NN --bot=1 --noenemies=1` para NN de 00 a 11
Expected: `BOT_DONE` nas doze

- [ ] **Step 4: Rodar a suíte inteira**

Expected: nenhum novo FAIL

- [ ] **Step 5: Commit**

```bash
git add tests/bot/paths/stage_03.gd
git commit -m "test(bot): fase 03 escala a subida nova ponta a ponta"
```

---

## Task 8: Documentação

**Files:**
- Create: `.claude/skills/new-shaft.md`
- Modify: `CLAUDE.md`, `GAME_CONTEXT.md`, `.claude/skills/run-tests.md`

- [ ] **Step 1: Skill `new-shaft`** no molde de `.claude/skills/new-corridor.md` e `new-foothold.md`: como instanciar o `ShaftSection`, a regra da grade, a regra das lajes, o gate de dimensões, e o passo de medir com a sonda antes de escrever o caminho do bot.

- [ ] **Step 2: `CLAUDE.md`** — `ShaftSection` e `AbilityGate` na seção Arquitetura, `new-shaft` na tabela de skills, e o tipo `ABILITY_AMMO` na seção de colectáveis.

- [ ] **Step 3: `GAME_CONTEXT.md`** — APIs das duas peças e a recarga de munição.

- [ ] **Step 4: `run-tests.md`** — acrescentar `test_ability_gate`, `test_ability_ammo` e `test_shaft_dims` à lista, que hoje está desatualizada (não lista nem o `test_z4_shaft_dims` que já existe).

- [ ] **Step 5: Commit**

```bash
git add .claude/skills/new-shaft.md .claude/skills/run-tests.md CLAUDE.md GAME_CONTEXT.md
git commit -m "docs: ShaftSection, AbilityGate, municao e skill new-shaft"
```

---

## Fora deste plano

O rollout nas fases 02, 04, 05, 06, 07 e 08 é o **Plano 17**, escrito depois que o piloto da fase 03 for julgado — é a ordem que o próprio desenho pede, para a forma ser corrigida antes de repetir seis vezes. O Plano 17 também decide se o `ice_gate` migra para o `AbilityGate`.
