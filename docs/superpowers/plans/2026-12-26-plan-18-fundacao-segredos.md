# Plano 18 — Fundação dos segredos

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Entregar as peças de que os segredos dependem — a armadura de Braços da fase 05 coletável, as duas classes de parede e o colectável `AMMO_CAP` — sem ainda colocar segredo nenhum nas fases.

**Architecture:** Quatro entregas independentes. O conserto da fase 05 é geometria local (dividir uma parede em duas). `ability_wall.gd` nasce no molde do `AbilityGate`, que já é a única peça do projeto que lê `source_id`. `brittle_wall.gd` é a promoção do `rubble_wall.gd` da fase 08 a peça compartilhada. O `AMMO_CAP` concentra o cálculo do teto num único `get_ability_max_ammo()`, em vez de espalhar `máximo + bônus` pelos cinco lugares que hoje leem a constante direto.

**Tech Stack:** Godot 4.6.2, GDScript. Testes headless `extends Node` + `.tscn` associada.

**Spec:** `docs/superpowers/specs/2026-12-26-segredos-e-complexidade-design.md`

## Global Constraints

- Godot executável: `godot4`. Teste: `godot4 --headless --path . res://tests/test_X.tscn`.
- Bot: `godot4 --headless --path . -- --stage=NN --bot=1 --noenemies=1` (o `--` é obrigatório, não há argumento de cena). **Veredito = presença de `BOT_DONE` com zero `BOT_STUCK` e zero `SCRIPT ERROR` no log, nunca o exit code.** Serial e com a máquina ociosa (`pgrep -c godot4` antes).
- Sonda de geometria: `godot4 --headless --path . res://tests/bot/stage_geom.tscn -- --geom=NN` (flag diferente; `--stage=` é interceptada pelo DebugBoot). É a única que enxerga peça que some sob o bot.
- Grade: topos ≡ 32 (mod 64); vão livre ≥ 192; corpo do jogador 40×80; pulo 117,6px.
- **Toda classe de parede nova se remove sob `DebugBoot.bot_enabled`** (`call_deferred("queue_free")` em `_ready`), porque o bot não ataca.
- Testes usam `extends Node` + `.tscn`. NÃO usar `extends SceneTree` — não carrega autoloads.
- Sete cenas já imprimem `SCRIPT ERROR` por defeito pré-existente (enemy_base, hud, img_debug, pause_menu, stage_bot, stage_controller, zael). Nenhuma tarefa aqui as toca; ao julgar um log, confira que o erro não vem delas.
- Nenhuma métrica do personagem muda neste plano (decisão do dono: altura fica no super pulo).

## Review Focus

- **Save antigo sem o campo novo** — `load_game` tem de dar bônus 0 e lista vazia, não crashar nem zerar munição. Teste na Tarefa 4.
- **`AMMO_CAP` recoletável** — sem lista por fase o item vira fazenda infinita a cada entrada. Teste na Tarefa 4.
- **Munição acima do teto** — `refill` com bônus tem de encher até máximo+bônus, e `use` nunca deixar negativo. Teste na Tarefa 4.
- **`AbilityWall` aberta pelo poder errado** — se ela aceitar qualquer projétil de layer 8, vira `CrackedWall` de novo e o registro 2 inteiro perde sentido. Teste de controle negativo na Tarefa 2.
- **Parede nova viva sob o bot** — travaria a fase 100% das vezes. Teste nas Tarefas 2 e 3.

---

### Task 1: Janela na `Z2_WallR` — armadura de Braços alcançável

**Files:**
- Modify: `stages/stage_05/stage_05_scene.gd:427-432`
- Test: `tests/test_stage_05_armor.gd` + `tests/test_stage_05_armor.tscn`

**Interfaces:**
- Consumes: nada.
- Produces: nada que outra tarefa leia.

Hoje `Z2_WallR` é um `_solid_block` só, de `wallr_top = SHAFT_BOTTOM` (−384) a `wallr_bottom = _Z2_SHAFT_BOTTOM + 32` (832). A `Z2_ArmorLedge` fica em x4512..4640, topo y0, do lado de fora, sem nada abaixo até o kill plane. Divida a parede em duas, abrindo a janela de 128px (2 tiles) em y−96..32, na largura inteira da parede (x4448..4512):

- bloco de baixo `Z2_WallR`: topo 32, base 832 → `h = 800`, `cy = 432`
- bloco de cima `Z2_WallR_Upper`: topo −384, base −96 → `h = 288`, `cy = -240`

- [ ] **Step 1: Escreva o teste que falha**

`tests/test_stage_05_armor.gd`, no estilo dos testes existentes (`_check(cond, msg)`, contagem de pass/fail, `FAIL:` no stdout). Instancia a cena da fase 05 e afirma, lendo as formas de colisão reais:

```gdscript
# 1. a janela está aberta: nenhum sólido ocupa x4448..4512 em y-96..32
_check(not _solid_overlaps(Rect2(4448.0, -96.0, 64.0, 128.0)),
    "janela: nenhum solido em x4448..4512 y-96..32")
# 2. a saliência da armadura continua existindo, topo em y0
_check(_solid_overlaps(Rect2(4512.0, 0.0, 128.0, 32.0)),
    "saliencia: Z2_ArmorLedge presente em x4512..4640 y0..32")
# 3. janela e saliência são contíguas (a face interna da janela é x4512,
#    a borda esquerda da saliência também) — sem vão para cair
_check(_gap_between_window_and_ledge() == 0.0,
    "contiguidade: vao zero entre janela e saliencia")
# 4. controle negativo: a parede segue sólida ACIMA da janela,
#    senão a subida obrigatória -384..-800 ganharia atalho
_check(_solid_overlaps(Rect2(4448.0, -384.0, 64.0, 288.0)),
    "parede de cima: solida de y-384 a y-96")
# 5. controle negativo: a parede segue sólida ABAIXO da janela
_check(_solid_overlaps(Rect2(4448.0, 32.0, 64.0, 800.0)),
    "parede de baixo: solida de y32 a y832")
```

- [ ] **Step 2: Rode e confirme que falha**

Run: `godot4 --headless --path . res://tests/test_stage_05_armor.tscn`
Expected: FAIL na asserção 1 (a parede atual cobre y−384..832 inteiro).

- [ ] **Step 3: Divida a parede em `stages/stage_05/stage_05_scene.gd`**

Substitua a chamada única de `_solid_block("z2", "Z2_WallR", ...)` pelos dois blocos acima. Reescreva o comentário vizinho (l.443-447), que hoje descreve o defeito como não corrigido, para descrever a janela.

- [ ] **Step 4: Rode e confirme que passa**

Run: `godot4 --headless --path . res://tests/test_stage_05_armor.tscn`
Expected: PASS, zero `FAIL:`.

- [ ] **Step 5: Confirme que a subida obrigatória não regrediu**

Run: `godot4 --headless --path . res://tests/test_shaft_dims.tscn`
Expected: `ALL TESTS PASSED`.

- [ ] **Step 6: Meça no motor que a armadura é alcançável de verdade**

A aritmética do teste prova que a janela existe; ela não prova que o jogador passa por ela. Rode a sonda e confirme na saída que não há sólido em x4448..4512 entre y−96 e y32, e que `Z2_ArmorLedge` segue em x4512..4640 y0..32:

Run: `godot4 --headless --path . res://tests/bot/stage_geom.tscn -- --geom=05`

- [ ] **Step 7: Rode o bot da fase 05**

`pgrep -c godot4` primeiro (sai com 1 quando o resultado é 0; não é erro). Então:
Run: `timeout -s KILL 900 godot4 --headless --path . -- --stage=05 --bot=1 --noenemies=1`
Expected: `BOT_DONE` presente, zero `BOT_STUCK`, zero `SCRIPT ERROR` fora das sete cenas pré-existentes. Não dê `tail` no meio da corrida: o stdout headless é bufferizado em blocos e parece travamento.

- [ ] **Step 8: Commit**

```bash
git add stages/stage_05/stage_05_scene.gd tests/test_stage_05_armor.gd tests/test_stage_05_armor.tscn
git commit -m "fix(stage_05): janela na Z2_WallR torna a armadura de Bracos alcancavel"
```

---

### Task 2: `AbilityWall` — parede que só cede a um poder

**Files:**
- Create: `stages/ability_wall.gd`
- Test: `tests/test_ability_wall.gd` + `tests/test_ability_wall.tscn`

**Interfaces:**
- Consumes: nada.
- Produces: `class_name AbilityWall extends StaticBody2D`, com `@export var required_ability: String`, `@export var hits_required: int = 1`, `@export var size: Vector2`, `signal wall_destroyed`, e `func try_destroy(source_id: String) -> bool`. Os planos do registro 2 instanciam esta classe.

É o `AbilityGate` (`stages/ability_gate.gd`) aplicado a parede em vez de portão: mesma detecção (`HitDetector` Area2D na máscara 8, lendo `source_id` do projétil), mesma dupla checagem (`source_id == required_ability` **e** `GameManager.boss_abilities_unlocked.has(required_ability)`), mesmo `_ensure_shapes` para quem monta em código, mesmo `call_deferred("queue_free")` sob `DebugBoot.bot_enabled`. A diferença: `hits_required`, e grupo `"ability_wall"` em vez de `"ability_gate"`.

- [ ] **Step 1: Escreva o teste que falha**

`tests/test_ability_wall.gd`, com um Area2D dublê carregando `source_id`:

```gdscript
# poder certo + habilidade desbloqueada -> abre
_check(wall.try_destroy("cryovex") == true, "poder certo abre")
# CONTROLE NEGATIVO: poder errado NÃO abre (senão vira CrackedWall de novo)
_check(wall2.try_destroy("galerix") == false, "poder errado nao abre")
# habilidade não desbloqueada -> não abre, mesmo com o source_id certo
_check(wall3.try_destroy("cryovex") == false, "habilidade trancada nao abre")
# hits_required = 3 -> dois acertos certos não bastam
_check(wall4.try_destroy("cryovex") == false, "1 de 3 nao abre")
_check(wall4.try_destroy("cryovex") == false, "2 de 3 nao abre")
_check(wall4.try_destroy("cryovex") == true,  "3 de 3 abre")
# sob o bot, a parede se remove
_check(wall5.is_queued_for_deletion(), "some sob DebugBoot.bot_enabled")
```

- [ ] **Step 2: Rode e confirme que falha**

Run: `godot4 --headless --path . res://tests/test_ability_wall.tscn`
Expected: FAIL — a classe não existe.

- [ ] **Step 3: Implemente `stages/ability_wall.gd`**

Siga `stages/ability_gate.gd` como referência completa. Leia-o inteiro antes de escrever: a guarda `if not detector.area_entered.is_connected(_on_hit)` existe porque quem monta em código pode ligar o detector antes de o nó entrar na árvore, e omiti-la já produziu um portão indestrutível neste projeto.

- [ ] **Step 4: Rode e confirme que passa**

Run: `godot4 --headless --path . res://tests/test_ability_wall.tscn`
Expected: PASS, zero `FAIL:`.

- [ ] **Step 5: Prove que o controle negativo morde**

Troque, só para medir, a checagem `source_id != required_ability` por `false`, rode o teste e confirme que ele acusa; depois restaure.
Expected na mutação: `FAIL:` em "poder errado nao abre". Depois de restaurar: zero `FAIL:`.

- [ ] **Step 6: Commit**

```bash
git add stages/ability_wall.gd tests/test_ability_wall.gd tests/test_ability_wall.tscn
git commit -m "feat(stages): AbilityWall — parede que so cede ao projetil de um poder"
```

---

### Task 3: `BrittleWall` — promoção do entulho a peça compartilhada

**Files:**
- Create: `stages/brittle_wall.gd` (movido de `stages/stage_08/rubble_wall.gd`)
- Delete: `stages/stage_08/rubble_wall.gd` + `.uid`
- Modify: o(s) ponto(s) da fase 08 que carregam o script antigo
- Test: `tests/test_brittle_wall.gd` + `tests/test_brittle_wall.tscn`

**Interfaces:**
- Consumes: nada.
- Produces: `class_name BrittleWall extends StaticBody2D`, com `@export var hits_required: int = 3`, `signal wall_destroyed`, grupo `"rubble_wall"` **mantido** (as ondas de Terragor procuram esse grupo em `player_charged.gd:337` — renomeá-lo quebraria a habilidade).

Mova o arquivo com `git mv` para preservar histórico, acrescente `class_name BrittleWall` e atualize quem o carrega. **Não mude comportamento nesta tarefa:** a fase 08 depende dela no caminho obrigatório, e a parede comeu o chute de parede do bot uma vez neste projeto. O comentário de cabeçalho explica por que a peça quebra com qualquer golpe (a fase 08 pode ser a primeira jogada); mantenha esse texto e acrescente que a peça agora é compartilhada.

- [ ] **Step 1: Escreva o teste que falha**

`tests/test_brittle_wall.gd`, com dois helpers de dublê — `_plain_hit()` devolve um
`Area2D` sem `breaks_rubble`, `_terragor_hit()` um com `breaks_rubble = true`:

```gdscript
# N acertos de qualquer golpe (sem source_id) abrem — hits_required = 3
wall._on_hit(_plain_hit())
_check(not wall.is_queued_for_deletion(), "1 de 3 nao abre")
wall._on_hit(_plain_hit())
_check(not wall.is_queued_for_deletion(), "2 de 3 nao abre")
wall._on_hit(_plain_hit())
_check(wall.is_queued_for_deletion(), "3 de 3 abre")
# 1 acerto com breaks_rubble = true -> abre de uma vez (ondas de Terragor)
wall2._on_hit(_terragor_hit())
_check(wall2.is_queued_for_deletion(), "breaks_rubble abre de uma vez")
# grupo "rubble_wall" preservado: é o que player_charged.gd:337 procura
_check(wall3.is_in_group("rubble_wall"), "grupo rubble_wall preservado")
# sob o bot, some
_check(wall4.is_queued_for_deletion(), "some sob DebugBoot.bot_enabled")
```

- [ ] **Step 2: Rode e confirme que falha**

Run: `godot4 --headless --path . res://tests/test_brittle_wall.tscn`
Expected: FAIL — `BrittleWall` não existe.

- [ ] **Step 3: Mova o script e dê-lhe `class_name`**

```bash
git mv stages/stage_08/rubble_wall.gd stages/brittle_wall.gd
```
Acrescente `class_name BrittleWall` na primeira linha de código e atualize cada `preload`/`load` do caminho antigo. Procure todos: `grep -rn "rubble_wall.gd" --include=*.gd --include=*.tscn .`

- [ ] **Step 4: Rode e confirme que passa**

Run: `godot4 --headless --path . res://tests/test_brittle_wall.tscn`
Expected: PASS, zero `FAIL:`.

- [ ] **Step 5: Confirme que a fase 08 não regrediu**

`pgrep -c godot4` primeiro. Então:
Run: `timeout -s KILL 900 godot4 --headless --path . -- --stage=08 --bot=1 --noenemies=1`
Expected: `BOT_DONE`, zero `BOT_STUCK`, zero `SCRIPT ERROR` novo.

- [ ] **Step 6: Commit**

```bash
git add -A stages/brittle_wall.gd stages/stage_08 tests/test_brittle_wall.gd tests/test_brittle_wall.tscn
git commit -m "refactor(stages): promove rubble_wall a BrittleWall compartilhada"
```

---

### Task 4: `AMMO_CAP` — colectável que sobe o teto de munição

**Files:**
- Modify: `autoloads/game_manager.gd` (constante, campos, `reset`, `save_game`, `load_game`, as três funções de munição)
- Modify: `stages/collectible.gd` (enum, `COLORS`, `_collect`, `_already_collected`)
- Modify: `ui/pause_draw_panel.gd:282`
- Test: `tests/test_ammo_cap.gd` + `tests/test_ammo_cap.tscn`

**Interfaces:**
- Consumes: nada.
- Produces:
  - `GameManager.get_ability_max_ammo(ability_id: String) -> int` — teto efetivo: `ABILITY_MAX_AMMO.get(id, 10) + ammo_cap_bonus`
  - `GameManager.ammo_cap_bonus: int`
  - `GameManager.collected_ammo_caps: Array[int]` — stage_ids cujo `AMMO_CAP` já foi pego
  - `GameManager.collect_ammo_cap(stage_id: int) -> void`
  - `Collectible.Type.AMMO_CAP = 8`

  Os planos do registro 2 instanciam `Collectible` com esse tipo.

**O ponto da tarefa é a concentração.** Hoje `ABILITY_MAX_AMMO` é lida direto em quatro lugares de `game_manager.gd` (`unlock_ability`, `get_ability_ammo`, `refill_ability_ammo` e o default de `use_ability_ammo` via `get_ability_ammo`) e em `ui/pause_draw_panel.gd:282`. Todos passam a chamar `get_ability_max_ammo()`. Somar o bônus em cada sítio é a forma errada: cinco lugares para esquecer um.

`collect_ammo_cap` segue exatamente o molde de `collect_life_up` (`game_manager.gd:88-92`): sai cedo se a lista já tem o `stage_id`, senão acrescenta e aplica o efeito. `_already_collected` em `collectible.gd` ganha o ramo correspondente — é o que impede a fazenda infinita.

- [ ] **Step 1: Escreva o teste que falha**

`tests/test_ammo_cap.gd`:

```gdscript
# teto sem bônus = a constante
_check(GameManager.get_ability_max_ammo("ignarath") == 8, "teto base ignarath 8")
_check(GameManager.get_ability_max_ammo("cryovex") == 15, "teto base cryovex 15")
# um AMMO_CAP sobe o teto de TODAS em 1
GameManager.collect_ammo_cap(3)
_check(GameManager.get_ability_max_ammo("ignarath") == 9, "ignarath 9 com 1 cap")
_check(GameManager.get_ability_max_ammo("cryovex") == 16, "cryovex 16 com 1 cap")
# mesma fase duas vezes não conta
GameManager.collect_ammo_cap(3)
_check(GameManager.get_ability_max_ammo("ignarath") == 9, "mesma fase nao conta duas vezes")
# refill enche até máximo+bônus
GameManager.unlock_ability("ignarath")
GameManager.refill_ability_ammo("ignarath")
_check(GameManager.get_ability_ammo("ignarath") == 9, "refill enche ate 9")
# use nunca deixa a munição negativa: gastar 9 esvazia, o 10º gasto é recusado
_check(GameManager.use_ability_ammo("ignarath", 9) == true, "gasta os 9")
_check(GameManager.get_ability_ammo("ignarath") == 0, "zerou em 0")
_check(GameManager.use_ability_ammo("ignarath", 1) == false, "gasto com 0 recusado")
_check(GameManager.get_ability_ammo("ignarath") == 0, "segue 0, nunca negativo")
# save/load preserva bônus e lista
GameManager.save_game(); GameManager.reset(); GameManager.load_game()
_check(GameManager.ammo_cap_bonus == 1, "save/load preserva o bonus")
_check(GameManager.collected_ammo_caps.has(3), "save/load preserva a lista")
# SAVE ANTIGO sem os campos novos: bônus 0, lista vazia, sem crash
_check(GameManager.ammo_cap_bonus == 0, "save antigo da bonus 0")
_check(GameManager.collected_ammo_caps.is_empty(), "save antigo da lista vazia")
```

- [ ] **Step 2: Rode e confirme que falha**

Run: `godot4 --headless --path . res://tests/test_ammo_cap.tscn`
Expected: FAIL — `get_ability_max_ammo` não existe.

- [ ] **Step 3: Implemente no `autoloads/game_manager.gd`**

Campos novos junto dos irmãos (`collected_life_ups` está em l.22), limpos em `reset`, gravados em `save_game` e lidos em `load_game` com default (`data.get("ammo_cap_bonus", 0)`, `_to_int_array(data.get("collected_ammo_caps", []))`). Troque as quatro leituras diretas da constante por `get_ability_max_ammo()`.

- [ ] **Step 4: Implemente no `stages/collectible.gd`**

`Type.AMMO_CAP = 8` no enum, entrada em `COLORS` (escolha uma cor distinta das seis atuais — `ARMOR_ZAEL` já é GOLD e `ABILITY_AMMO` já é ORANGE), e os ramos em `_collect` e `_already_collected`. O comentário em `collectible.gd:17` diz que `ABILITY_AMMO` é o único tipo sem chave por fase; `AMMO_CAP` **tem** chave, então esse comentário continua correto — não o altere.

- [ ] **Step 5: Atualize `ui/pause_draw_panel.gd:282`**

Troque `int(GameManager.ABILITY_MAX_AMMO.get(bid, 10))` por `GameManager.get_ability_max_ammo(bid)`, para a barra não encher com o jogador em munição acima do teto antigo.

- [ ] **Step 6: Rode e confirme que passa**

Run: `godot4 --headless --path . res://tests/test_ammo_cap.tscn`
Expected: PASS, zero `FAIL:`.

- [ ] **Step 7: Confirme que a munição existente não regrediu**

Run: `godot4 --headless --path . res://tests/test_ability_ammo.tscn`
Expected: `ALL TESTS PASSED`. Esse teste fixa 8 e 15 no código; com bônus 0 eles continuam válidos. Se ele falhar, o bônus está vazando para onde não deve.

- [ ] **Step 8: Prove que a lista por fase morde**

Troque, só para medir, a guarda de `collect_ammo_cap` para nunca sair cedo, rode e confirme que o teste acusa; depois restaure.
Expected na mutação: `FAIL:` em "mesma fase nao conta duas vezes".

- [ ] **Step 9: Commit**

```bash
git add autoloads/game_manager.gd stages/collectible.gd ui/pause_draw_panel.gd tests/test_ammo_cap.gd tests/test_ammo_cap.tscn
git commit -m "feat(collectible): AMMO_CAP sobe o teto de municao de todas as habilidades"
```

---

## Fecho

- [ ] Rode a suíte inteira e confirme que nada regrediu (66 testes passavam em `55f83f95`, mais os quatro arquivos novos deste plano).
- [ ] Confirme `git status` limpo salvo os `.uid` pré-existentes já não rastreados, e reverta a sujeira de `referencias/*.import` que corridas headless produzem (`git checkout -- referencias/`).
