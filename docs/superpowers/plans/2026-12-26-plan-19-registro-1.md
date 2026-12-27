# Registro 1 — segredos acháveis na primeira passagem

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Cada fase de 01 a 08 esconde o seu coração atrás de um segredo achável na primeira passagem, com pista visual, sem classe nova e sem tocar na rota obrigatória.

**Architecture:** Cada fase declara uma const `SECRETS` no próprio script de cena e CONSTRÓI a geometria dessa const — mesma convenção de `SECRET_ALCOVES`. Um gate compartilhado (`tests/test_secret_escape.gd`) anda sobre as tabelas das oito fases e prova escapabilidade sem redigitar nenhum número. A fase 03 é o piloto: entrega a convenção, o gate e o primeiro segredo juntos.

**Tech Stack:** Godot 4.6.2, GDScript. Peças existentes: `BrittleWall` (`stages/brittle_wall.gd`), `CrumblingLedge` (`stages/crumbling_ledge.gd`), `SecretCover` (`stages/secret_cover.gd`). Nenhuma classe nova.

**Spec:** `docs/superpowers/specs/2026-12-26-segredos-e-complexidade-design.md`

## Global Constraints

- **Nenhum segredo na rota obrigatória.** `BrittleWall` e coberturas somem sob `DebugBoot.bot_enabled`; o bot não ataca. O que some sob o bot não pode sustentar nem bloquear travessia (defeito já embarcado e pego na fase 08).
- `CrumblingLedge` é a EXCEÇÃO: fica **sólida** sob o bot (`crumbling_ledge.gd:31-32`), então o bot atravessa por cima. Ela desmorona `crumble_delay` 0,5s após `touched()` e **volta** em `respawn_delay` 1,2s.
- **Toda peça de segredo tem pista visual** antes de abrir: tile que destoa, rachadura, fresta por onde se vê o interior, ou `SecretCover` deixando quina exposta. Segredo sem pista é caça ao pixel — anti-goal declarado.
- Grade: topos de colisão ≡ 32 (mod 64); vão livre ≥ 192px; larguras múltiplas de 64.
- Métricas do jogador, medidas e imutáveis neste plano: corpo 40×80; pulo sobe **117,6px** e alcança **196px** na horizontal; chute de parede **127px**; pés a `topo − 82`.
- **Nenhuma métrica do personagem muda.**
- Os corações das fases **01-04 moram na `.tscn`** (nó `Heart` em `stages/stage_NN/stage_NN.tscn`); os das fases **05-08 no script** (`Collectible.Type.HEART`). Migrar o da 01-04 é editar `.tscn`.
- Tipos do registro 1 por fase, da grade aprovada (trocar só se as duas regras da grade seguirem válidas): 01 fresta no teto · 02 piso falso · 03 parede frágil · 04 alcova coberta · 05 piso falso · 06 fresta no teto · 07 parede frágil · 08 alcova coberta.
- Testes: `extends Node` + `.tscn` associada. NUNCA `extends SceneTree`.
- Veredito do bot = presença de `BOT_DONE` com zero `BOT_STUCK` e zero `SCRIPT ERROR`. Nunca o exit code. Serial, máquina ociosa.
- Sete cenas já imprimem `SCRIPT ERROR` por defeito pré-existente (enemy_base, hud, img_debug, pause_menu, stage_bot, stage_controller, zael).
- `--import` reescreve `referencias/` — reverter com `git checkout -- referencias/`, nunca commitar.
- Asserção que não pode falhar é defeito, não cobertura.

## Review Focus

- **Fresta no teto sobre teto `SegmentShape2D` (fases 01 e 06).** O teto das sete fases é pisável por cima (defeito pré-existente, item 1 de CLAUDE.md). Uma fresta no teto pode deixar o jogador em pé DENTRO da rocha desenhada ao lado dela. Teste na tarefa da fase 01 e da 06: um corpo posto na borda da fresta não repousa sobre o segmento do teto.
- **Interior sem saída é soft-lock.** A fase 02 já embarcou dois. Coberto pelo gate da Tarefa 1 para todo segredo de toda fase.
- **`CrumblingLedge` como viagem só de ida (fases 02 e 05).** Ela volta em 1,2s, mas se o interior abaixo não tiver saída dentro de um pulo de 117,6px, o piso falso é um poço. Coberto pelo gate, mais um teste de altura do teto do interior na tarefa de cada fase.
- **Coração alcançável pela rota principal.** Se a rota antiga ainda chega ao coração, o segredo é decorativo. Teste por fase, formulado por ROTA e não por "abrir" (fresta e alcova coberta não têm o que derrubar): o coração está dentro do interior e não há caminho até ele sem entrar nele. Mais: o coração segue no grupo `"collectible"`, senão a seta-radar do Capacete — a rede de segurança que sustenta o teto pedido — para de achá-lo.
- **Peça que some sob o bot sustentando travessia.** É o defeito exato da fase 08. Teste por fase: a sonda `--geom` vê a peça, e o bot atravessa com a peça ausente.

---

## File Structure

- Criar: `tests/test_secret_escape.gd` + `.tscn` — gate compartilhado de escapabilidade, no molde de `tests/test_secret_alcove.gd`.
- Modificar: `stages/stage_NN/stage_NN_scene.gd` (NN = 01..08) — const `SECRETS` e a construção a partir dela.
- Modificar: `stages/stage_NN/stage_NN.tscn` (NN = 01..04) — posição do nó `Heart`.
- Criar: `tests/test_stage_NN_secret.gd` + `.tscn` por fase — geometria, pista e inalcançabilidade do coração.

---

### Task 1: Piloto fase 03 (parede frágil) + convenção `SECRETS` + gate compartilhado

**Files:**
- Create: `tests/test_secret_escape.gd`, `tests/test_secret_escape.tscn`
- Create: `tests/test_stage_03_secret.gd`, `tests/test_stage_03_secret.tscn`
- Modify: `stages/stage_03/stage_03_scene.gd`, `stages/stage_03/stage_03.tscn` (o nó `Heart` mora lá)

**Interfaces:**
- Produces: a const `SECRETS` por fase, uma entrada por segredo, com as chaves
  `{"zone": String, "kind": String, "x_in": float, "x_end": float, "interior_top": float, "interior_bottom": float, "piece": String, "clue": String}`.
  `kind` ∈ `"brittle"|"false_floor"|"ceiling_crack"|"covered_alcove"`. `piece` é o nome do nó da peça. `clue` descreve a pista em uma linha, para a revisão conferir que existe.
- Produces: `tests/test_secret_escape.gd` lê `SECRETS` de cada script de cena na sua lista de sujeitos. Uma fase entra no gate só por existir na lista.

- [ ] **Step 1: Write the failing test — gate de escapabilidade**

Em `tests/test_secret_escape.gd`, no molde de `tests/test_secret_alcove.gd` (lista de sujeitos por `preload`, modelo físico em consts, amostragem de 32px):

```gdscript
const JUMP_RISE := 117.6
const BODY_H := 80.0
const SAMPLE_STEP := 32.0
func test_todo_ponto_interior_escapa() -> void:
    # para cada fase na lista, para cada entrada de SECRETS, para cada ponto
    # amostrado entre interior_top e interior_bottom: existe saída alcançável
    # com um pulo de JUMP_RISE para um corpo de BODY_H.
func test_vao_livre_minimo() -> void:
    # interior_bottom - interior_top >= 192.0
func test_topos_na_grade() -> void:
    # fmod(interior_top - 32.0, 64.0) == 0.0 e idem interior_bottom
func test_toda_entrada_declara_pista() -> void:
    # clue nao vazia (pista visual e vinculante pelo spec)
```

- [ ] **Step 2: Run it to verify it fails**

Run: `godot4 --headless --path . res://tests/test_secret_escape.tscn`
Expected: FAIL — `stage_03_scene.gd` ainda não tem `SECRETS`.

- [ ] **Step 3: Declare `SECRETS` em `stage_03_scene.gd` e construa dela**

Uma entrada, `kind` `"brittle"`. A parede frágil é um `BrittleWall` (`stages/brittle_wall.gd`, `hits_required`) numa parede da fase que já tenha face desenhada; o interior fica atrás dela, fora da rota obrigatória. Escolha a posição; as regras vinculantes são a grade, o vão ≥ 192 e não tocar a rota do bot. Construa a geometria da const, como `stage_03_scene.gd:448-452` faz com `SECRET_ALCOVES`.

- [ ] **Step 4: Dê pista visual à parede**

Rachadura ou tile que destoa na face da parede frágil, com os tilesets existentes. Se arte nova for necessária, NÃO improvise: registre no relatório o que falta e para onde aponta.

- [ ] **Step 5: Migre o coração da fase 03 para o interior**

O coração está no nó `Heart` de `stages/stage_03/stage_03.tscn`. Reposicione-o dentro do interior do segredo.

- [ ] **Step 6: Write the failing test — geometria e inalcançabilidade (fase 03)**

Em `tests/test_stage_03_secret.gd`:

```gdscript
func test_parede_fragil_existe_e_cobre_a_entrada() -> void:
func test_interior_vazio() -> void:
func test_coracao_dentro_do_interior() -> void:
func test_coracao_fora_da_rota_principal() -> void:
    # o coracao esta DENTRO do interior do segredo e nao ha caminho ate ele a
    # partir da rota principal sem entrar no interior — senao o segredo e
    # decorativo. Formulado por ROTA, nao por "abrir": fresta no teto e alcova
    # coberta nao tem nada a derrubar, so a achar.
func test_coracao_no_grupo_collectible() -> void:
    # a seta-radar do Capacete (zael.gd:511-514) procura o grupo "collectible" e
    # e a rede de seguranca que sustenta o teto pedido pelo dono ("nao ser
    # impossivel"). Um coracao reposicionado fora do grupo mata essa rede em
    # silencio.
func test_parede_some_sob_o_bot() -> void:
    # await get_tree().process_frame antes de is_queued_for_deletion()
func test_parede_nao_sustenta_nem_bloqueia_travessia() -> void:
    # com a parede ausente a rota principal segue livre (defeito da fase 08)
```

- [ ] **Step 7: Run both tests to verify they pass**

Run: `godot4 --headless --path . res://tests/test_secret_escape.tscn`
Run: `godot4 --headless --path . res://tests/test_stage_03_secret.tscn`
Expected: ALL TESTS PASSED nos dois.

- [ ] **Step 8: Prove que o gate morde**

Mexa `interior_top` da entrada de `SECRETS` para um valor fora da grade e rode o gate. Expected: FAIL. Restaure e confirme verde. Registre as duas saídas verbatim no relatório.

- [ ] **Step 9: Sonda de geometria e bot**

Run: `godot4 --headless --path . res://tests/bot/stage_geom.tscn -- --geom=03`
Run: `pgrep -c godot4` e então `godot4 --headless --path . -- --stage=03 --bot=1 --noenemies=1`
Expected: a sonda mostra a parede e o interior; o bot imprime `BOT_DONE`, zero `BOT_STUCK`, zero `SCRIPT ERROR`.

- [ ] **Step 10: Commit**

```bash
git add stages/stage_03/stage_03_scene.gd stages/stage_03/stage_03.tscn tests/test_secret_escape.gd tests/test_secret_escape.tscn tests/test_stage_03_secret.gd tests/test_stage_03_secret.tscn
git commit -m "feat(stage_03): registro 1 — parede fragil guarda o coracao, + gate de escapabilidade"
```

---

### Task 2: Fase 07 — parede frágil

**Files:**
- Create: `tests/test_stage_07_secret.gd`, `tests/test_stage_07_secret.tscn`
- Modify: `stages/stage_07/stage_07_scene.gd`, `tests/test_secret_escape.gd` (acrescentar a fase à lista de sujeitos)

**Interfaces:**
- Consumes: a convenção `SECRETS` e o gate da Tarefa 1.

- [ ] **Step 1: Acrescente `stage_07_scene.gd` à lista de sujeitos do gate e rode-o**

Expected: FAIL — a fase ainda não tem `SECRETS`.

- [ ] **Step 2: Declare `SECRETS` (`kind` `"brittle"`), construa dela, dê pista visual**

Mesmo molde da Tarefa 1. A fase 07 tem o seu próprio caráter — não copie a posição da 03.

- [ ] **Step 3: Migre o coração (está no script, `Collectible.Type.HEART` em `stage_07_scene.gd:622`)**

- [ ] **Step 4: Write and run the per-stage test**

As mesmas seis funções da Tarefa 1, Step 6, com os valores da fase 07.

- [ ] **Step 5: Gate, sonda e bot**

Run: `godot4 --headless --path . res://tests/test_secret_escape.tscn`
Run: `godot4 --headless --path . res://tests/test_stage_07_secret.tscn`
Run: `godot4 --headless --path . res://tests/bot/stage_geom.tscn -- --geom=07`
Run: `godot4 --headless --path . -- --stage=07 --bot=1 --noenemies=1`
Expected: suítes verdes; `BOT_DONE`, zero `BOT_STUCK`, zero `SCRIPT ERROR`.

- [ ] **Step 6: Commit**

```bash
git add stages/stage_07/stage_07_scene.gd tests/test_secret_escape.gd tests/test_stage_07_secret.gd tests/test_stage_07_secret.tscn
git commit -m "feat(stage_07): registro 1 — parede fragil guarda o coracao"
```

---

### Task 3: Fase 02 — piso falso

**Files:**
- Create: `tests/test_stage_02_secret.gd`, `tests/test_stage_02_secret.tscn`
- Modify: `stages/stage_02/stage_02_scene.gd`, `stages/stage_02/stage_02.tscn`, `tests/test_secret_escape.gd`

**Interfaces:**
- Consumes: convenção `SECRETS` e gate da Tarefa 1. `stage_02_scene.gd:24` já tem `const _CRUMBLE := preload("res://stages/crumbling_ledge.gd")`.

- [ ] **Step 1: Acrescente a fase ao gate e rode-o. Expected: FAIL.**

- [ ] **Step 2: Declare `SECRETS` (`kind` `"false_floor"`) e construa dela**

A peça é um `CrumblingLedge` com `LandDetector` no topo chamando `touched()` — molde de `stage_01_scene.gd:1311-1315` e `stage_08_scene.gd:333`. Lembre: ela fica SÓLIDA sob o bot, então o bot passa por cima; e volta em 1,2s, então o jogador sai.

- [ ] **Step 3: Pista visual — tile que destoa no piso falso**

- [ ] **Step 4: Migre o coração (nó `Heart` em `stages/stage_02/stage_02.tscn:160`)**

- [ ] **Step 5: Write and run the per-stage test**

As seis funções da Tarefa 1, Step 6, adaptadas: no lugar de "some sob o bot", `test_piso_falso_fica_solido_sob_o_bot()` — a convenção inversa, e asserção que falharia se alguém copiasse a convenção de parede.

Mais, por Review Focus:

```gdscript
func test_interior_tem_saida_dentro_de_um_pulo() -> void:
    # o teto do interior esta a <= 117.6px do chao do interior, senao o piso
    # falso e um poco apesar do respawn de 1.2s
```

- [ ] **Step 6: Gate, sonda e bot (fase 02). Expected: verdes e `BOT_DONE`.**

- [ ] **Step 7: Commit**

```bash
git add stages/stage_02/stage_02_scene.gd stages/stage_02/stage_02.tscn tests/test_secret_escape.gd tests/test_stage_02_secret.gd tests/test_stage_02_secret.tscn
git commit -m "feat(stage_02): registro 1 — piso falso guarda o coracao"
```

---

### Task 4: Fase 05 — piso falso

**Files:**
- Create: `tests/test_stage_05_secret.gd`, `tests/test_stage_05_secret.tscn`
- Modify: `stages/stage_05/stage_05_scene.gd`, `tests/test_secret_escape.gd`

**Interfaces:**
- Consumes: convenção `SECRETS`, gate da Tarefa 1, e o molde de piso falso da Tarefa 3.

**Atenção desta fase:** o Plano 18 consertou aqui a armadura de Braços com geometria medida três vezes (`Z2_WallL_Upper` em `no_wall_grab`, saliência e pé em y32, janela x4000..4064 y−96..32) e o atalho do super pulo fecha por apenas 41px. **Não ponha o segredo na coluna x3872..4192 nem mexa em nada dessa alcova.** `tests/test_stage_05_armor.tscn` e `tests/test_shaft_dims.tscn` têm de seguir verdes.

- [ ] **Step 1: Acrescente a fase ao gate e rode-o. Expected: FAIL.**
- [ ] **Step 2: Declare `SECRETS` (`kind` `"false_floor"`), construa dela, dê pista visual**
- [ ] **Step 3: Migre o coração (script, `stage_05_scene.gd:552`)**
- [ ] **Step 4: Write and run the per-stage test — as mesmas da Tarefa 3, Step 5**
- [ ] **Step 5: Rode também `tests/test_stage_05_armor.tscn` e `tests/test_shaft_dims.tscn`. Expected: ALL TESTS PASSED nos dois.**
- [ ] **Step 6: Gate, sonda e bot (fase 05). Expected: verdes e `BOT_DONE`.**
- [ ] **Step 7: Commit**

```bash
git add stages/stage_05/stage_05_scene.gd tests/test_secret_escape.gd tests/test_stage_05_secret.gd tests/test_stage_05_secret.tscn
git commit -m "feat(stage_05): registro 1 — piso falso guarda o coracao"
```

---

### Task 5: Fase 01 — fresta no teto

**Files:**
- Create: `tests/test_stage_01_secret.gd`, `tests/test_stage_01_secret.tscn`
- Modify: `stages/stage_01/stage_01_scene.gd`, `stages/stage_01/stage_01.tscn`, `tests/test_secret_escape.gd`

**Interfaces:**
- Consumes: convenção `SECRETS` e gate da Tarefa 1.

- [ ] **Step 1: Acrescente a fase ao gate e rode-o. Expected: FAIL.**

- [ ] **Step 2: Declare `SECRETS` (`kind` `"ceiling_crack"`) e construa dela**

A fresta é geometria pura: uma abertura nos segmentos de teto por onde o jogador sobe para um interior acima. **A fase 01 é a exceção de nomenclatura:** a const chama-se `_CEIL_SEGS` (`stage_01_scene.gd:548`), não `_CEIL01_SEGS`, e a fase tem DOIS sistemas de teto — `_draw_stage01_ceilings()` e `_build_zone_ceilings()`/`_draw_zone_ceilings()` (l.264-265). Confira em qual deles a fresta cai antes de abrir vão. Nenhuma peça some sob o bot, então a fresta é permanente — por isso ela NÃO pode ficar sobre a rota obrigatória de modo a mudar a travessia. O coração da fase 01 e o seu 1UP já vivem numa sala secreta; o interior novo é outro, e os shapes `ShapeHeartFloor`/`ShapeHeartWall`/`ShapeHeartCol` de `stage_01.tscn:101-107` dizem onde a sala atual está.

- [ ] **Step 3: Pista visual — a fresta tem de se ver de baixo**

- [ ] **Step 4: Migre o coração (nó com `collectible_type = 2` em `stages/stage_01/stage_01.tscn:519`)**

- [ ] **Step 5: Write and run the per-stage test**

As funções da Tarefa 1, Step 6, menos as duas do bot (nada some aqui), mais a do Review Focus:

```gdscript
func test_borda_da_fresta_nao_e_piso() -> void:
    # um corpo posto na borda da fresta nao repousa sobre o segmento do teto —
    # o teto SegmentShape2D e pisavel por cima (defeito pre-existente) e uma
    # fresta transforma isso em "em pe dentro da rocha desenhada"
```

Se o teste mostrar que a borda É piso, NÃO conserte o defeito do teto (peça de trabalho própria, item 1 de CLAUDE.md): reposicione a fresta e registre a medição no relatório.

- [ ] **Step 6: Sonda e bot (fase 01). Expected: `BOT_DONE`, zero `BOT_STUCK`, zero `SCRIPT ERROR`.**

- [ ] **Step 7: Commit**

```bash
git add stages/stage_01/stage_01_scene.gd stages/stage_01/stage_01.tscn tests/test_secret_escape.gd tests/test_stage_01_secret.gd tests/test_stage_01_secret.tscn
git commit -m "feat(stage_01): registro 1 — fresta no teto guarda o coracao"
```

---

### Task 6: Fase 06 — fresta no teto

**Files:**
- Create: `tests/test_stage_06_secret.gd`, `tests/test_stage_06_secret.tscn`
- Modify: `stages/stage_06/stage_06_scene.gd`, `tests/test_secret_escape.gd`

**Interfaces:**
- Consumes: convenção `SECRETS`, gate da Tarefa 1, molde de fresta da Tarefa 5.

- [ ] **Step 1: Acrescente a fase ao gate e rode-o. Expected: FAIL.**
- [ ] **Step 2: Declare `SECRETS` (`kind` `"ceiling_crack"`), construa dela, dê pista visual. Caráter próprio — não copie a posição da fase 01.**
- [ ] **Step 3: Migre o coração (script, `stage_06_scene.gd:575`)**
- [ ] **Step 4: Write and run the per-stage test — as mesmas da Tarefa 5, Step 5, incluindo `test_borda_da_fresta_nao_e_piso()`**
- [ ] **Step 5: Gate, sonda e bot (fase 06). Expected: verdes e `BOT_DONE`.**
- [ ] **Step 6: Commit**

```bash
git add stages/stage_06/stage_06_scene.gd tests/test_secret_escape.gd tests/test_stage_06_secret.gd tests/test_stage_06_secret.tscn
git commit -m "feat(stage_06): registro 1 — fresta no teto guarda o coracao"
```

---

### Task 7: Fase 04 — alcova coberta

**Files:**
- Create: `tests/test_stage_04_secret.gd`, `tests/test_stage_04_secret.tscn`
- Modify: `stages/stage_04/stage_04_scene.gd`, `stages/stage_04/stage_04.tscn`, `tests/test_secret_escape.gd`

**Interfaces:**
- Consumes: convenção `SECRETS` e gate da Tarefa 1. Usa `stages/secret_cover.gd` (rocha desenhada SOBRE o interior), NÃO `SecretAlcove.build` — aquela monta portão, e este segredo não tem portão.

- [ ] **Step 1: Acrescente a fase ao gate e rode-o. Expected: FAIL.**

- [ ] **Step 2: Declare `SECRETS` (`kind` `"covered_alcove"`) e construa dela**

A alcova é aberta — o que a esconde é a cobertura desenhada. Sem portão e sem parede, nada some sob o bot, então a abertura é permanente e não pode mudar a travessia.

- [ ] **Step 3: Pista visual — a cobertura deixa uma quina exposta**

A regra do spec: cobertura que esconde por inteiro é caça ao pixel.

- [ ] **Step 4: Migre o coração (nó `Heart` em `stages/stage_04/stage_04.tscn:20`)**

- [ ] **Step 5: Write and run the per-stage test**

As funções da Tarefa 1, Step 6, menos as duas do bot, mais:

```gdscript
func test_cobertura_deixa_quina_exposta() -> void:
    # a cobertura nao cobre o interior por inteiro — pista visual e vinculante
```

- [ ] **Step 6: Gate, sonda e bot (fase 04). Expected: verdes e `BOT_DONE`.**

- [ ] **Step 7: Commit**

```bash
git add stages/stage_04/stage_04_scene.gd stages/stage_04/stage_04.tscn tests/test_secret_escape.gd tests/test_stage_04_secret.gd tests/test_stage_04_secret.tscn
git commit -m "feat(stage_04): registro 1 — alcova coberta guarda o coracao"
```

---

### Task 8: Fase 08 — alcova coberta

**Files:**
- Create: `tests/test_stage_08_secret.gd`, `tests/test_stage_08_secret.tscn`
- Modify: `stages/stage_08/stage_08_scene.gd`, `tests/test_secret_escape.gd`

**Interfaces:**
- Consumes: convenção `SECRETS`, gate da Tarefa 1, molde de alcova coberta da Tarefa 7.

**Atenção desta fase:** a fase 08 já embarcou — e pegou na revisão — um entulho que comia o chute de parede (pés entre 328 e 384 subiam de 1 a 79px em vez de 131). Nem o bot nem o gate de dimensões viam. O `BrittleWall` desta fase está na rota OBRIGATÓRIA; não mexa nele.

- [ ] **Step 1: Acrescente a fase ao gate e rode-o. Expected: FAIL.**
- [ ] **Step 2: Declare `SECRETS` (`kind` `"covered_alcove"`), construa dela, dê pista visual com quina exposta. Caráter próprio — não copie a 04.**
- [ ] **Step 3: Migre o coração (script, `stage_08_scene.gd:543`)**
- [ ] **Step 4: Write and run the per-stage test — as mesmas da Tarefa 7, Step 5**
- [ ] **Step 5: Rode também `tests/test_brittle_wall.tscn`. Expected: ALL TESTS PASSED.**
- [ ] **Step 6: Gate, sonda e bot (fase 08). Expected: verdes e `BOT_DONE`.**
- [ ] **Step 7: Commit**

```bash
git add stages/stage_08/stage_08_scene.gd tests/test_secret_escape.gd tests/test_stage_08_secret.gd tests/test_stage_08_secret.tscn
git commit -m "feat(stage_08): registro 1 — alcova coberta guarda o coracao"
```

---

## Fecho

Ao fim das oito tarefas, atualizar `CLAUDE.md`: a tabela de colectáveis por fase passa a dizer onde o coração está, e a seção Arquitetura ganha uma linha sobre a convenção `SECRETS` e o gate `tests/test_secret_escape.gd`. Isso entra na onda de correção da revisão final, não numa tarefa própria.
