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

