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

