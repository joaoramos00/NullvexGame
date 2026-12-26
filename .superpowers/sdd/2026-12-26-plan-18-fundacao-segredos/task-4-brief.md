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
