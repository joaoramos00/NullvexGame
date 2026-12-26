# Plano 16 — onda única de correções do review de branch

Branch: `claude/verticalidade-portoes`. Nada mesclado, nada empurrado, master intocada.

## Commits

| SHA | Assunto |
|---|---|
| `8168b943` | `test(ability): portao e municao falham de verdade (padrao FAIL:/quit(1))` |
| `0b0f82ee` | `fix(shaft): espinhos ganham arte, teto sem saida grita, sinais mortos fora` |
| `a36a0adc` | `test(shaft): lado de entrada do respawn sai do sujeito, nao cravado` |
| `e0143d86` | `docs(shaft): sinais reais, multiplos de tile, spike_tex e stage_id inerte` |

---

## 1. CRÍTICO — dois testes reportavam PASS com o sujeito quebrado

**Causa.** `tests/test_ability_gate.gd` e `tests/test_ability_ammo.gd` afirmavam com `assert()` nu.
Em Godot, um `assert` que falha dentro de uma função de teste **não interrompe `_ready`**: o resto
daquele caso é pulado em silêncio, as chamadas seguintes continuam, e o `print("ALL TESTS PASSED")`
+ `quit(0)` no fim ainda executam. Dentro de uma corrotina (`await`) é pior: o primeiro caso que
falha mata a corrotina e os seguintes nem rodam.

**Correção.** Os dois arquivos passaram ao padrão já usado por `tests/test_shaft_dims.gd` e
`tests/test_shaft_camera.gd`: contador `var _fail := 0`, helper `_check(cond, msg)` que imprime
`PASS: <caso>` ou `FAIL: <caso>` e **segue adiante**, e no fim
`if _fail > 0: print("FAILED: %d"); get_tree().quit(1)`. Nenhum `assert()` sobrou. Toda função de
teste está coberta, inclusive as de dentro de `await` (`test_some_no_modo_bot`,
`test_projeteis_abrem`, `test_projetil_errado_nao_abre`), e os oito casos de projétil agora rodam
todos mesmo quando um falha.

**Prova (as mesmas duas mutações do review).**

| Mutação | Antes | Depois |
|---|---|---|
| `characters/ranged/player_fire_wave.gd:26` → `collision_layer = 0` | `ALL TESTS PASSED`, exit **0**, 7 casos pulados | exit **1**, `FAIL: projetil_ignarath_abre`, e os 7 casos restantes rodaram e passaram |
| `refill_all_ability_ammo()` destripado para `pass` | `ALL TESTS PASSED`, exit **0** | exit **1**, `FAIL: recarga_enche_todas: ignarath em 8 (veio 3)` + `FAILED: 1` |

Ambas as mutações foram revertidas e `git status` confirmou a árvore limpa delas **antes** do commit
(só os dois testes modificados apareciam).

**Regra de leitura da saída corrigida.** `.claude/skills/run-tests.md` dizia que "exit code 0 e
nenhuma linha `FAIL:`" é o critério único e confiável, e que um `SCRIPT ERROR: Assertion failed`
solto com exit 0 e PASS no fim "não é FAIL" — que é exatamente a assinatura deste defeito. Agora:

- o critério exit-0 vale **só** para teste que sai com código próprio ao falhar (padrão `_fail` /
  `FAIL:` / `quit(1)`);
- `Assertion failed` nunca é ruído a ignorar; só não é FAIL quando é um caminho negativo
  **declarado** do próprio teste (lista pré-existente mantida), e a linha citada tem de ser o assert
  do código sob teste reagindo a entrada inválida de propósito — não uma asserção do teste;
- em qualquer outro lugar é FAIL mesmo com exit 0, e o teste tem de ser convertido antes de o
  resultado valer.

`.claude/commands/run-tests.md` reescrito a partir do mesmo arquivo; `cmp` confirma byte a byte.

## 2. `spike_tex` era @export morto — o único hazard da peça não desenhava nada

`_add_spike_face` e `_add_spikes_under` montavam colisão + `Area2D` de `kill()`, e nada em `_draw()`
pintava espinho ou tira sob baffle. A fase 03 passa `spikes = []` e não tem `espinhos_embaixo?`,
então o piloto não expunha; qualquer das seis fases do rollout que setasse um dos dois embarcaria
**morte instantânea invisível** — a mesma classe de defeito dos crumbles sem tile já corrigida
neste arquivo.

Correção no molde de `_z4_spike_face`/`_z4_spikes_under` da fase 01: novo `_add_spike_sprite()` cria
um `Sprite2D` (`<nome>Vis` para espinho de face, `<nome>SpikesVis` para tira) com
`region_enabled` + `texture_repeat`, `region_rect` sempre de tamanho **positivo** e orientação por
`rotation` (`+PI/2` parede "L", `-PI/2` parede "R", `PI` para a tira) — Rect2 negativo duplica o
quad no web export. `setup()` dá `push_error` se há espinhos com `spike_tex` null.

O desenho em si não é testável headless, mas a existência da arte é: o gate de dimensões agora cobra
o `Sprite2D` com textura e comprimento certo para **cada** espinho e **cada** tira. Comentar a
criação do sprite produz 5 linhas `FAIL:` e exit 1.

**Múltiplos de tamanho documentados** (nenhum estava na skill, e os `_draw_*` escolhem células por
divisão inteira — fora do múltiplo a última fileira/coluna de arte some em silêncio, colisão fica):

| Campo | Múltiplo | Quem conta |
|---|---|---|
| `plat_depth` | 64 | `_draw_wall_plat` |
| `crumbles[].w` | 64 | `_draw_crumble_tiles` |
| `footholds[].h` | 32 | `_draw_foothold_tiles` (grade de meia-célula) |

Além de documentados em `.claude/skills/new-shaft.md`, viraram checagem
(`_check_tile_multiples`) com caso negativo próprio.

## 3. Dois sinais anunciados que o código nunca emitia

`camera_lock_requested` e `checkpoint_triggered` eram declarados em `shaft_section.gd:88/90` e nunca
emitidos — só `shaft_mode_requested` e `player_reached_top` são. **Nenhum caller** foi encontrado em
todo o repositório (grep em `.gd`/`.tscn`/`.md`): os usos existentes são todos do `CorridorSection`,
que os emite de verdade. Removidos do código, do bloco de API do `GAME_CONTEXT.md` e da linha do
`CLAUDE.md`, com a razão registrada no lugar (a câmera do shaft é **modo**, não lock; o checkpoint do
topo é decisão da fase, que escolhe o respawn do lado de entrada). Os documentos de plano e spec de
2026-12-25 ficam como estão: são registro histórico do que foi planejado.

## 4. `effective_ceiling_gap()` podia selar a subida em silêncio

Com `mouth_rect` vazio e `ceiling_gap == Vector2.ZERO` a função devolvia `(0,0)`, e `_build_ceiling`
tampava o shaft inteiro: uma fase que saísse de **lado** (não pela boca) ganhava uma subida sem
saída, sem um único erro. Novo `ceiling_gap_error() -> String` (`""` = ok) cobre os dois casos — sem
boca e sem vão explícito, e vão explícito mais estreito que `MIN_GAP_W` (96px, a boca da fase 01).
`setup()` dá `push_error`; `check()` do gate de dimensões devolve a violação `ceiling_gap:`.
`_test_sealed_ceiling_is_caught()` exercita os dois.

## 5. Teste que passava à toa para metade das fases possíveis

`_test_respawn_on_entry_side` cravava entrada pela esquerda (`respawn_x >= wall_x` ⇒ falha): uma fase
com shaft entrado pela **direita** passava violando a invariante que a checagem existe para
proteger. Agora cada sujeito traz `climb_x` (um X **dentro** da subida, hoje
`SHAFT_RECT.get_center().x`) e o lado de entrada sai dele; `_respawn_on_exit_side()` compara na
direção certa. A própria derivação é testada: espelhar a subida para o outro lado da parede tem de
acusar lado de saída, senão a checagem passaria à toa de novo.

O mesmo teste redigitava `+128.0` em vez de ler o offset real de
`stages/stage_03/stage_03_scene.gd:203`. Extraída a constante `CP_RESPAWN_DX := 128.0`, usada na cena
e lida pelo teste — mudar o deslocamento na cena agora é visto pelo gate.

## 6. Dois menores

- `tests/bot/paths/stage_04.gd:22` — comentário corrigido: o teto da alcova é piso normal em
  **3164–3400**, não 3100–3400.
- `stages/stage_03/stage_03.tscn` — `AmmoGate` e `AmmoShaft` setavam `stage_id = 3`, que
  `ABILITY_AMMO` ignora tanto em `_collect` (recarrega a habilidade selecionada, sem chave de fase)
  quanto em `_already_collected` (devolve `false` fixo: único tipo não permanente). Campo morto
  removido dos dois nós, e o `@export var stage_id` em `stages/collectible.gd` documentado para não
  ser recolocado.

## Fora de escopo (confirmado, nada feito)

Cadência vertical no gate de dimensões, os avisos de `ObjectDB` em `test_ability_ammo`, migração do
gate da fase 04 de `ice_gate.gd` para `AbilityGate`, mover `_CRUMBLE_SCRIPT` para fora de
`stages/stage_01/`, e `SegmentShape2D` em tetos. **Nenhum deles bloqueou nenhuma das correções
acima.**

---

## Verificação

**Suíte headless completa** — `for f in tests/test_*.tscn` com `timeout 300` cada:
**64/64 cenas com exit 0 e zero linhas `FAIL:`**.

**Bot da fase 03** (`godot4 --headless --path . -- --stage=03 --bot=1 --noenemies=1`, saída crua
redirecionada para arquivo, nunca por `tail`): **`BOT_DONE` presente, zero `BOT_STUCK`, zero
`SCRIPT ERROR`**, percurso inteiro incluindo a subida nova (`09_z3_plat1` → `10_z3_plat2` →
`11_z3_foot3` → `12_z3_topo` → `13_z3_calha`) e a sala do boss (`19_boss`). Duas corridas
independentes produziram saída **idêntica**.

**Nota sobre o exit code do bot:** ambas as corridas terminaram com exit 144, e isso **não é falha do
jogo**. `tests/bot/stage_bot.gd:_finish()` imprime `BOT_DONE` e **nunca chama `get_tree().quit()`**
— depois de cumprir o caminho o jogo segue rodando, e o processo só acaba quando o harness o mata.
O critério é o que a skill `new-shaft` já diz (`BOT_DONE`, zero `BOT_STUCK`/`SCRIPT ERROR`); o exit
code do bot não carrega informação. (Melhoria para um plano futuro, fora do escopo desta onda:
`_finish()` chamar `quit(0)` para que a corrida do bot também tenha exit code confiável.)

**Observação de ambiente:** a máquina tinha ~13 processos `godot4 --headless ... --bot=1` órfãos de
sessões anteriores ainda rodando e disputando CPU, alguns escrevendo no mesmo `bot03.log` — a
primeira corrida foi refeita em arquivo de nome exclusivo por causa disso. Os órfãos não foram
tocados (não foram iniciados aqui); o processo iniciado nesta sessão foi encerrado no fim. Uma
sessão concorrente também apagou o diretório deste relatório uma vez (apareceu um
`.superpowers/sdd/2026-12-25-plan-17-rollout-verticalidade/` no lugar) — o arquivo foi reescrito.

---

## Estado posterior (não feito aqui)

Esta onda não mesclou nem empurrou nada. **Depois** dela, e por outra sessão, a branch
`claude/verticalidade-portoes` foi mesclada em master pelo PR #135 (`94e7eda0`) e o checkout passou
para `claude/rollout-verticalidade` (Plano 17), onde seguem commits que incluem justamente os itens
declarados fora do escopo desta onda (cadência vertical no gate — `0f933642`, `30cd77c0`,
`54f6daba`, `dfbfcacd`; `crumbling_ledge` saindo da pasta da fase 01 — `9a4d068e`; alcova de portão
como peça única — `475d7a9a`, `1a8f91d8`). Os quatro commits desta onda (`8168b943`, `0b0f82ee`,
`a36a0adc`, `e0143d86`) continuam na história, confirmados com `git merge-base --is-ancestor`.
