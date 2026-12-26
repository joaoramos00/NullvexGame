# Rollout de verticalidade e portões (fases 02, 04-08) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Levar a subida obrigatória (`ShaftSection`) e o portão de habilidade (`AbilityGate`) às seis fases que faltam, com um shaft de caráter distinto em cada, sem repetir os defeitos que o piloto expôs.

**Architecture:** As duas peças já existem e estão verificadas na fase 03. O risco deste plano não é construí-las de novo — é **replicar defeito seis vezes**. Por isso as três primeiras tarefas endurecem o terreno compartilhado (alcova única e verificada, gate de dimensões com cadência vertical, script de crumble fora da fase 01) antes que qualquer fase nova o consuma. Só então vêm as seis fases, uma por tarefa, cada uma medida com a sonda de geometria antes de escrever coordenada.

**Tech Stack:** Godot 4.6.2, GDScript. Testes headless (`tests/test_*.tscn`), sonda de geometria (`tests/bot/stage_geom.tscn`), bot de travessia (`--stage=NN --bot=1`), build web local para conferência visual.

**Spec:** `docs/superpowers/specs/2026-12-25-x-verticalidade-e-portoes-design.md`

## Global Constraints

- **Regra do portão:** toda fase tem ao menos um portão chaveado na fraqueza do seu boss. Portões extras podem exigir qualquer outra habilidade.
- **Cadeia (fase ← habilidade, vinda da fase):** 02←Ignarath(01) *(já cumprida)* · 04←Luxar(07) · 05←Gravitus(04) · 06←Voltrix(03) · 07←Umbraex(06) · 08←Cryovex(02).
- **Portões existentes ficam como estão.** `Z2_IgnarathGate` e `Z4_LuxarGate` (02), `Z1_VoltrixGate` (04), `Z3_Gate` de luz (07) não são tocados nem migrados para `AbilityGate`.
- **Grade:** todo topo ≡ 32 (mod 64).
- **Regra das lajes:** laje de espessura E pendurada H px acima de um piso é atravessável por baixo sse `H ≥ 80 + E`; escalável sse `H ≤ 118`.
- **Múltiplos obrigatórios do `ShaftSection`:** `plat_depth % 64 == 0`, crumble `w % 64 == 0`, foothold `h % 32 == 0`.
- **Vão livre do shaft ≥ 192 px.**
- **Grupo `no_wall_grab` NUNCA numa parede de escalada** — bloqueia o player mas mata wall grab e wall jump, sem erro nenhum.
- **`spike_tex` é obrigatório quando há espinho.**
- **Portão nunca tranca saída, checkpoint ou arena de boss** — só o opcional da fase.
- **Nada de `git add` em massa.** Cada caminho nomeado.

## Review Focus

1. **Shaft entrado pela direita** — o respawn tem de ficar do lado de ENTRADA da parede. `_test_respawn_on_entry_side` passou a derivar o lado do sujeito, mas nenhuma fase real entrou pela direita ainda; a primeira que entrar é a primeira prova. *(Teste na tarefa da fase que entrar pela direita.)*
2. **Soft-lock de alcova** — o defeito que prendeu o jogador nas fases 03 e 04 nasceu de geometria copiada à mão. Cinco alcovas novas são cinco chances de repetir. *(Teste na Tarefa 1: escapabilidade de todo ponto interior, para toda alcova de todas as fases.)*
3. **Caminho de bot velho atravessa a parede nova** — foi o que deixou a fase 03 intransponível no meio do branch anterior, sem nenhum teste ficar vermelho. *(Teste em cada tarefa de fase: corrida de bot real, não aritmética.)*
4. **Arte de espinho nunca foi vista renderizada** — o piloto passa `spikes = []`. A primeira fase que usar espinho é a primeira a olhar. *(Conferência visual na Tarefa 5, fase 04.)*
5. **Cadência vertical impossível** — o gate de dimensões confere folga horizontal e grade, não se o próximo apoio está ao alcance de um wall jump. Um shaft com degrau alto demais passa em todos os testes e é intransponível. *(Teste na Tarefa 2.)*

---

## Estrutura de arquivos

| Arquivo | Responsabilidade | Tarefa |
|---|---|---|
| `stages/secret_alcove.gd` *(criar)* | Alcova de portão única e verificada, consumida por todas as fases | 1 |
| `tests/test_secret_alcove.gd/.tscn` *(criar)* | Escapabilidade de toda alcova de todas as fases | 1 |
| `tests/test_shaft_dims.gd` | + cadência vertical; − vazamento de ObjectDB | 2 |
| `stages/crumbling_ledge.gd` *(mover de `stages/stage_01/`)* | Saliência que desmorona, fora da pasta de uma fase | 3 |
| `stages/stage_NN/stage_NN_scene.gd` | Shaft + portão de cada fase | 4-9 |
| `tests/bot/paths/stage_NN.gd` | Segmento de subida no caminho do bot | 4-9 |
| `CLAUDE.md`, `GAME_CONTEXT.md`, `.claude/skills/new-shaft.md` | Estado e aprendizados | 9 |

## Caráter de cada shaft (decisão deste plano, não do implementador)

O spec tem anti-objetivo explícito: **"sete escadas iguais"**. Seis implementadores independentes, cada um vendo só a sua fase, convergem para o padrão. Por isso o caráter é fixado aqui, puxando o perigo que cada fase já tem:

| Fase | Boss | Caráter da subida | Perigo próprio que entra |
|---|---|---|---|
| 02 | Cryovex | Baffles largos e **crumbles** que caem sob o peso | gelo — apoio que não espera |
| 04 | Gravitus | **Espinhos** sob os baffles + um esmagador numa plataforma de pouso | esmagador (Z2) |
| 06 | Umbraex | Subida dentro da zona escura, apoios só visíveis no **piscar** | escuridão / piscantes |
| 07 | Luxar | Saliências longas e poucas, **vão alto** — subida de precisão | zona escura |
| 08 | Terragor | **Parede de entulho** a quebrar no meio da subida | entulho / `rubble_wall` |
| 05 | Galerix | *Caso especial — ver Tarefa 9* | updraft / vento |

**Fase 05 é diferente das outras cinco** e vai por último: ela **já sobe** (zona 2 é a base de um shaft de updraft, zona 3 nasce em `y = -882`). Acrescentar um segundo poço de wall jump ao lado do que já existe é a leitura preguiçosa. A decisão deste plano é na Tarefa 9.

---

### Task 1: Alcova de portão única e verificada

A alcova está **duplicada em três fases** hoje (`stage_02_scene.gd:483`, `stage_03_scene.gd:433`, `stage_04_scene.gd:360`), com duas assinaturas diferentes — a da 02 não tem `required`. O soft-lock que prendeu o jogador nas fases 03 e 04 nasceu dessa cópia à mão. Esta tarefa existe para que as cinco alcovas novas não possam repetir.

**Files:**
- Create: `stages/secret_alcove.gd`, `tests/test_secret_alcove.gd`, `tests/test_secret_alcove.tscn`
- Modify: `stages/stage_02/stage_02_scene.gd:483`, `stages/stage_03/stage_03_scene.gd:433`, `stages/stage_04/stage_04_scene.gd:360`

**Interfaces:**
- Produces: `SecretAlcove.build(stage: Node2D, zone: String, x_in: float, x_end: float, gate_name: String, required: String) -> void` — monta piso, laje de teto, selo e portão com a geometria já verificada da fase 03, e devolve o portão no grupo `"ability_gate"`.
- A geometria verificada (relativa a `x_in`, piso em `+28`, laje `800..832`, portão `864..928`, selo nos últimos 64 px) sai da fase 03 pós-correção — leia `stage_03_scene.gd:433` antes de escrever.

- [ ] **Step 1: Escrever o teste de escapabilidade, que falha**

Em `tests/test_secret_alcove.gd`, no padrão `_fail`/`FAIL:`/`quit(1)` de `tests/test_shaft_dims.gd`. Para cada alcova de cada fase que tiver uma, e para cada ponto interior amostrado a cada 32 px:

```gdscript
# de pé em qualquer x interior, com o corpo de 80px, existe salto que sai
func _test_escapavel_de_todo_ponto_interior(alcova: Rect2, pit_top: float) -> void:
    # alcance de pulo medido: 117.6px de altura. Dos pés em `piso`, a cabeça chega a piso-117.6
    # PASS sse para todo x interior o topo do pulo limpa `pit_top` E a folga sob a laje >= 80
```
Asserções exatas: altura de pulo `117.6`, corpo `80`, folga mínima sob laje `80`, todo topo `≡ 32 (mod 64)`.

- [ ] **Step 2: Rodar e ver falhar**

Run: `godot4 --headless --path . res://tests/test_secret_alcove.tscn`
Expected: FAIL — `SecretAlcove` não existe.

- [ ] **Step 3: Criar `stages/secret_alcove.gd` com `class_name SecretAlcove`**

Geometria copiada da fase 03 pós-correção, uma só vez. O portão é `AbilityGate.new()` com `required_ability = required`.

- [ ] **Step 4: Migrar as fases 02, 03 e 04 para o helper**

A fase 02 passa `required` de verdade: `"ignarath"` no `Z2_IgnarathGate`, `"luxar"` no `Z4_LuxarGate`. **Isto não muda o comportamento** — ambos já são chaveados nessas habilidades via `stages/stage_02/ice_gate.gd`; é a mesma regra num só lugar. Se a migração da 02 mudar comportamento observável, **pare e relate** em vez de adaptar o teste.

- [ ] **Step 5: Rodar o teste e a suíte**

Run: `godot4 --headless --path . res://tests/test_secret_alcove.tscn` → PASS
Run: suíte completa → 64+ cenas, exit 0, zero `FAIL:`

- [ ] **Step 6: Bot nas fases 02, 03 e 04**

Run: `godot4 --headless --path . -- --stage=NN --bot=1 --noenemies=1` para NN em 02, 03, 04, saída crua redirecionada a arquivo (nunca por `tail`, que devolve log vazio se a corrida for morta), com folga bem acima de 300 s.
Expected: `BOT_DONE`, zero `BOT_STUCK`.

- [ ] **Step 7: Commit**

```bash
git add stages/secret_alcove.gd stages/secret_alcove.gd.uid tests/test_secret_alcove.gd tests/test_secret_alcove.gd.uid tests/test_secret_alcove.tscn stages/stage_02/stage_02_scene.gd stages/stage_03/stage_03_scene.gd stages/stage_04/stage_04_scene.gd
git commit -m "refactor(stages): alcova de portao vira peca unica e verificada"
```

---

### Task 2: Cadência vertical no gate de dimensões

Parkado no Plano 16 com ruling. Hoje `tests/test_shaft_dims.gd` confere folga horizontal, grade e múltiplos — **não** se o próximo apoio está ao alcance. Um shaft com degrau alto demais passa verde e é intransponível, e seis fases novas vão nascer dele.

**Files:**
- Modify: `tests/test_shaft_dims.gd`

**Interfaces:**
- Consumes: a lista de sujeitos `[[cena, nome_do_nó]]` que o arquivo já percorre.

- [ ] **Step 1: Escrever a asserção de cadência, que falha num fixture de degrau alto**

Métricas medidas, use-as literais: wall jump sobe **127 px**; pulo simples sobe **117.6 px**.

**A regra NÃO é "degrau <= 127".** Medi os apoios do shaft da fase 03 e eles têm degraus de até **160 px** — e aquele shaft é comprovadamente transponível (o bot o sobe inteiro, `BOT_DONE`). Ele funciona porque a face da parede entre os apoios é **continuamente agarrável**: os apoios são descanso, não o único caminho. Um limite simples reprovaria um sujeito bom.

A regra correta, entre apoios consecutivos ordenados por y: **ou** o degrau é `<= 127`, **ou** existe face de parede agarrável contínua ligando os dois (sem `no_wall_grab`, sem interrupção). Falha só quando as duas faltam — degrau alto **e** nenhuma parede para subir, que é o shaft de verdade intransponível.

Fixture sintético: um caso com degrau `192` **e face interrompida**, que DEVE falhar; e um com degrau `192` **e face contínua**, que DEVE passar.

- [ ] **Step 2: Rodar e ver falhar** — `godot4 --headless --path . res://tests/test_shaft_dims.tscn`, FAIL no caso de face interrompida.

- [ ] **Step 3: Implementar a checagem** e corrigir o vazamento de ObjectDB do `test_ability_ammo` (liberar os nós criados no fim de cada caso).

- [ ] **Step 4: Rodar** — o fixture de 192 falha, os sujeitos reais (fase 01 e fase 03) passam. Se um sujeito real falhar, **é achado de verdade: pare e relate**, não afrouxe o limite.

- [ ] **Step 5: Commit**

```bash
git add tests/test_shaft_dims.gd tests/test_ability_ammo.gd
git commit -m "test(shaft): gate confere cadencia vertical e nao vaza ObjectDB"
```

---

### Task 3: Tirar o crumble da pasta da fase 01

`stages/shaft_section.gd:22` faz `preload("res://stages/stage_01/crumbling_ledge.gd")` — uma peça compartilhada morando dentro de uma fase. Parkado no Plano 16 porque mover arquivo no Godot quebra cena em silêncio via `.uid`. Vai agora, sozinho, antes de seis consumidores novos.

**Files:**
- Move: `stages/stage_01/crumbling_ledge.gd` → `stages/crumbling_ledge.gd` (com o `.uid`)
- Modify: `stages/shaft_section.gd:22`, e todo `.tscn`/`.gd` que referencie o caminho velho

- [ ] **Step 1: Achar todas as referências**

Run: `grep -rn "stage_01/crumbling_ledge" --include=*.gd --include=*.tscn .` e `grep -rn "$(cat stages/stage_01/crumbling_ledge.gd.uid)" --include=*.tscn .`
Anote a lista **antes** de mover: o `.uid` é referenciado por cena, e mover por fora do editor é jeito conhecido de quebrar em silêncio.

- [ ] **Step 2: Mover com `git mv`** (arquivo e `.uid` juntos) e atualizar cada referência da lista.

- [ ] **Step 3: Suíte completa + bot nas fases 01 e 03** (as duas que usam crumble hoje). Expected: 64+ exit 0, `BOT_DONE` nas duas.

- [ ] **Step 4: Commit** — nomeie cada caminho; nada de `git add` em massa.

---

### Tasks 4 a 8: as cinco fases do molde (02, 04, 06, 07, 08)

**Estas cinco tarefas compartilham o mesmo procedimento.** Ele está escrito uma vez aqui; cada tarefa abaixo traz só o que é dela. Execute-as **em série**, nunca em paralelo — duas fases ao mesmo tempo quebram os intervalos de revisão.

#### Procedimento comum a cada fase

- [ ] **Passo A: Medir antes de escrever**

Run: `godot4 --headless --path . res://tests/bot/stage_geom.tscn -- --geom=NN`
(a flag é `--geom=`, **não** `--stage=`, que o `DebugBoot` intercepta e carrega a fase). Anote os retângulos de colisão reais da janela em x onde o shaft vai entrar, e o segmento de teto (`_CEILxx_SEGS`) que precisa abrir. **Nenhuma coordenada deste plano é estimada — toda sai desta sonda.** Estimar em vez de medir foi a causa-raiz dos sete defeitos de layout de uma sessão anterior.

- [ ] **Passo B: Escrever as tabelas `SHAFT_*`** no formato das `_Z4_*` da fase 01, respeitando grade, regra das lajes, vão ≥ 192 e os múltiplos obrigatórios.

- [ ] **Passo C: Acrescentar a fase à lista de sujeitos de `tests/test_shaft_dims.gd`** e rodá-lo. Expected: PASS, cadência vertical inclusa.

- [ ] **Passo D: Montar o shaft, a parede obrigatória, a abertura de teto e a descida**, mais a alcova via `SecretAlcove.build` da Tarefa 1 (quando a fase ganhar portão).

- [ ] **Passo D-bis: Um pickup de munição na rota principal**

`Collectible.Type.ABILITY_AMMO` (7), **um por fase**, na rota principal, **depois do shaft e antes da alcova**. Decisão deste plano: um só, e na rota, não escondido — a recarga garantida é a da entrada na fase (`stage_scene.gd` chama `GameManager.refill_all_ability_ammo()`), então o pickup é conveniência para quem gastou a munição no caminho, não rede de segurança. Escondê-lo atrás do próprio portão seria circular. Ele reaparece a cada entrada e recarrega só `selected_boss_ability`.

- [ ] **Passo E: Atualizar `tests/bot/paths/stage_NN.gd`**

O caminho **já existe** e o seu `walk_to` horizontal **atravessa onde a parede nova vai**. Atualize-o; não o crie do zero. Lembre que sob `DebugBoot.bot_enabled` o `AbilityGate` se libera sozinho (o bot nunca entra em alcova) e perigos ficam congelados.

- [ ] **Passo F: Corrida de bot real**

Run: `godot4 --headless --path . -- --stage=NN --bot=1 --noenemies=1`, saída crua em arquivo, folga bem acima de 300 s. Expected: `BOT_DONE`, zero `BOT_STUCK`, zero `SCRIPT ERROR`. **Aritmética não substitui a corrida** — foi assim que a fase 03 ficou intransponível sem nenhum teste vermelho.

- [ ] **Passo G: Suíte completa** — exit 0, zero `FAIL:`.

- [ ] **Passo H: Commit**, caminhos nomeados.

---

### Task 4: Fase 02 (Cryovex)

**A única das seis que já cumpre a regra do portão** (`Z2_IgnarathGate`). Ganha **só o shaft**, nenhum portão novo.

- Zona e janela: medir na sonda; zona 2 ou 3 (spawns em `5700` e `13300`).
- Caráter: **baffles largos e crumbles** que cedem sob o peso — o apoio que não espera, que é o tema do gelo.
- `spikes = []`. Sem instant-kill nesta fase.
- Siga o procedimento comum, passos A-H.

### Task 5: Fase 04 (Gravitus) — primeira fase com espinho

Portão novo de **Luxar** (`required_ability = "luxar"`), somando-se ao `Z1_VoltrixGate` que fica como está. A fase passa a ter dois portões, o que o spec prevê.

- Caráter: **espinhos sob os baffles** + um esmagador da Z2 numa plataforma de pouso.
- **`spike_tex` é obrigatório.** Esta é a primeira fase do jogo a usar o desenho de espinho do `ShaftSection`, que até hoje **nunca foi visto renderizado** — o piloto passava `spikes = []`.
- [ ] **Passo I (só desta tarefa): conferência visual do espinho**

```bash
cd /mnt/dados/NullvexGame && godot4 --headless --path . --export-release "Web" export/web/index.html
cd export/web && python3 -m http.server 8731 --bind 127.0.0.1
```
Abra `http://127.0.0.1:8731/index.html?stage=04&zone=N&bot=1&noenemies=1` (o `DebugBoot` lê query string no web) e **olhe o espinho**. Confirme que ele aparece, está na face certa e cobre o comprimento da colisão. Um espinho sem arte é morte invisível. Pare o servidor e reverta os `.import` que o export sujar (`git checkout -- referencias/`); `export/web/` é gitignored e nunca é commitado.

### Task 6: Fase 06 (Umbraex)

Portão novo de **Voltrix**. Caráter: subida **dentro da zona escura**, apoios visíveis só no piscar. Verifique que a mecânica de escuridão não deixa a subida impossível de ler — se deixar, o shaft nasce na borda da zona, não no meio.

Siga o procedimento comum, passos A-H.

### Task 7: Fase 07 (Luxar)

Portão novo de **Umbraex**. Caráter: **saliências longas e poucas, vão alto** — precisão. O `Z3_Gate` de luz não é tocado. Candidata natural a ser a primeira **entrada pela direita** (Review Focus 1); se for, o respawn tem de ficar do lado de entrada e o `_test_respawn_on_entry_side` passa a ter um sujeito real.

Siga o procedimento comum, passos A-H.

### Task 8: Fase 08 (Terragor)

Portão novo de **Cryovex**. Caráter: **parede de entulho a quebrar no meio da subida** (`rubble_wall`, 3 acertos). Confirme que quebrar entulho pendurado numa parede é possível com o player em wall grab — se não for, o entulho vai numa plataforma de pouso.

Siga o procedimento comum, passos A-H.

---

### Task 9: Fase 05 (Galerix) — o caso especial

A fase 05 **já sobe**: a zona 2 é a base de um shaft de updraft e a zona 3 nasce em `y = -882`. Pôr um segundo poço de wall jump ao lado é a leitura preguiçosa, e cai direto no anti-objetivo "sete escadas iguais".

**Decisão deste plano:** a fase 05 **não ganha um shaft novo**. Ela ganha o **portão de Gravitus** (a regra do portão é o mínimo obrigatório, e ela hoje não tem nenhum), e a subida de updraft que já existe ganha **um trecho obrigatório de wall jump no topo**, onde o updraft morre — o jogador sobe de vento e termina de braço. Isso cumpre o objetivo de verticalidade sem duplicar mecânica e usa o perigo próprio da fase.

- [ ] **Passo A: Medir** o topo do shaft de updraft na sonda (`--geom=05`), incluindo onde a câmara de empuxo deixa de empurrar.
- [ ] **Passo B: Confirmar que o trecho é mesmo obrigatório** — que não há rota que pule o wall jump. Se houver, **relate**: a alternativa é mover o portão para trás do trecho, não selar a rota de boss.
- [ ] **Passo C: Portão de Gravitus** via `SecretAlcove.build`.
- [ ] Passos D-bis, E, F, G, H do procedimento comum (pickup de munição, caminho de bot, corrida de bot, suíte, commit). **O Passo D não se aplica**: esta fase não monta shaft novo.

---

### Task 10: Documentação e estado

**Files:** `CLAUDE.md`, `GAME_CONTEXT.md`, `.claude/skills/new-shaft.md`

- [ ] Tabela de fases: coluna de portão por fase, com a habilidade exigida e de onde ela vem.
- [ ] `CLAUDE.md`: Plano 17 completo; o pendente passa a ser o teto `SegmentShape2D`.
- [ ] `new-shaft.md`: o caráter de cada fase, para que a próxima pessoa não repita; e a receita de conferência visual via build web (templates em `~/.local/share/godot/export_templates/4.6.2.stable/`, `?stage=NN&zone=N` no web).
- [ ] Toda afirmação nova é conferida contra o código antes de escrita.
- [ ] Commit com caminhos nomeados.

---

## Fora de escopo

- **Teto `SegmentShape2D` andável por cima** — pré-existente nas sete fases, o conserto é colisão retangular em todas. Peça de trabalho própria.
- **Migrar `ice_gate` / `Z1_VoltrixGate` / `Z3_Gate` para `AbilityGate`** — o spec decidiu que portão pronto fica como está.
- **Arte definitiva do pickup de munição** (PixelLab). Segue com placeholder.
