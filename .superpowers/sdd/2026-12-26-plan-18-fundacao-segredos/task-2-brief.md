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

