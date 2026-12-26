# Skill: new-shaft

Use quando o usuário pedir uma subida vertical obrigatória (wall-jump) numa fase, ou um portão
de habilidade (`AbilityGate`) que guarda um prêmio. Pilotos: **fase 03** (shaft + portão de
Terragor), **fase 04** (só o portão, de Voltrix, mesma alcova). O rollout do Plano 17
(fases 02, 04, 05, 06, 07, 08) está na seção "Caráter de cada fase" no fim deste arquivo. O desenho e as decisões estão em
`docs/superpowers/specs/2026-12-25-x-verticalidade-e-portoes-design.md` (commitado).

Dois blocos independentes — o shaft fica no caminho principal, o portão guarda um prêmio em OUTRO
ponto da fase. Nunca acople os dois, e nunca deixe o portão trancar saída, checkpoint ou arena.

---

> Comandos usam `godot4` (Linux deste repo); no Windows do autor, troque por `D:/Godot_v4.6.2-stable_win64/Godot_v4.6.2-stable_win64.exe`.

## Parte A — `ShaftSection` (`stages/shaft_section.gd`)

Peça `Node2D` no molde do `CorridorSection`: geometria por `@export`, colisão em `_build_collision()`,
desenho próprio. As tabelas têm o mesmo formato das `_Z4_*` da fase 01.

### Instanciar (modelo vivo: `_build_zone3_shaft` em `stages/stage_03/stage_03_scene.gd`)

```gdscript
var shaft := ShaftSection.new()
shaft.tileset = _cached_override_tex(_zone_tile_path("z3"))
shaft.outside_fill = 0.0          # 0 = sobe em céu aberto; 320 (default) = cavado em rocha
shaft.shaft_rect = SHAFT_RECT     # corpo; faces x = position.x / end.x
shaft.mouth_rect = SHAFT_MOUTH    # boca de saída no topo
shaft.plat_depth = SHAFT_PLAT_DEPTH
shaft.wall_plats = SHAFT_WALL_PLATS   # [nome, "L"/"R", top_y, espinhos_embaixo?]
shaft.footholds  = SHAFT_FOOTHOLDS    # [nome, wall_x, cy, "L"/"R", h]
shaft.spikes     = []                 # só se a fase tiver instant-kill (a 03 não tem)
shaft.spike_tex  = preload("res://stages/stage_01/spikes.png")   # OBRIGATÓRIO se houver espinhos
shaft.crumbles   = SHAFT_CRUMBLES     # [nome, cx, top_y, w]
shaft.shaft_mode_requested.connect(_on_shaft_mode)   # -> _cam_ctrl.set_shaft_mode()
shaft.player_reached_top.connect(_on_shaft_topped)   # grava respawn do lado de ENTRADA
add_child(shaft)
shaft.setup(_player)
```

Guarde os números em constantes `SHAFT_*` no topo da cena (a fase 03 tem o bloco comentado): o
teste de dimensões lê essas mesmas constantes em vez de redigitá-las.

### Semântica das tabelas (cada linha, na ordem dos campos)

Convenção geral: `top_y`/`cy` são Y de mundo (Y cresce para BAIXO; subir = Y menor). `wall_x` é a
FACE da parede (`shaft_rect.position.x` para "L", `shaft_rect.end.x` para "R"), nunca o centro.

| Tabela | Linha | Significado |
|---|---|---|
| `wall_plats` | `[nome, side, top_y, espinhos_embaixo?]` | `top_y` = Y da SUPERFÍCIE de cima (pouso). Espessura fixa 64 (desce de `top_y` a `top_y+64`). Largura = `plat_depth`, colada à parede `side` ("L" = parede esquerda, projeta para a direita). |
| `footholds` | `[nome, wall_x, cy, side, h]` | `cy` = Y do CENTRO do bloco; `h` = altura; topo = `cy − h/2`. Projeta 64 (1 tile) para dentro a partir de `wall_x`. Ex. da 03: `["Z3ShaftFoot1", 10688, 192, "L", 64]` => topo 160. |
| `spikes` | `[nome, wall_x, cy, side, h]` | igual ao foothold, mas bloco no_wall_grab + kill. |
| `crumbles` | `[nome, cx, top_y, w]` | `cx` = X do CENTRO; `top_y` = superfície; espessura 32; largura `w`. Fica no meio do vão. |

Atenção ao misturar: baffle e crumble dão o TOPO; foothold e espinho dão o CENTRO. Para checar a
grade (topo ≡ 32 mod 64) de um foothold, converta: `cy − h/2`.

### Escolher o layout de baffles para uma largura nova (procedimento)

Exemplo vivo: a fase 03 (interior 512, cadência 320). Pegue os números reais em `stage_03_scene.gd`.

1. **Largura do interior** `I = shaft_rect.size.x`. Na 03: 512 (face 10688..11200). Mede-se a
   face interna, não a parede.
2. **Profundidade do baffle** `D = plat_depth = I − 192`. O vão livre do lado oposto tem de ser >= 192
   (alcance de pulo parado). Na 03: 512 − 192 = 320.
3. **Cadência vertical** (distância entre topos de baffles consecutivos, que alternam L/R): escolha
   um múltiplo de 64 <= ~320..480. Cada pulo de parede sobe ~127, e o dash-kick atravessa ~190px
   ganhando ~80, então com cadência 320 sobram dois ou três apoios entre baffles (saliências,
   crumble). A 03 usa 320; a fase 01 usa ~448. Escolha uma DIFERENTE das já usadas (anti-objetivo
   "sete escadas iguais").
4. **Topos**: comece pelo de baixo, num valor ≡ 32 (mod 64) e acima do piso de entrada; some a
   cadência. 03: 352, 32, −288 (lados L, R, L).
5. **Regra das lajes** entre baffles consecutivos: distância entre o topo de um e a base do próximo
   (`cadência − 64`) >= 80 + 64 = 144 para passar por baixo. 320 − 64 = 256: ok.
6. **Saliências** (footholds): na 03, cada baffle é seguido de uma saliência NA MESMA parede, com o
   topo 192 acima do dele (Plat1 L topo 352 -> Foot1 L topo 160; Plat2 R 32 -> Foot2 R −160), e
   uma terceira 128 acima do último baffle (Plat3 L −288 -> Foot3 R −416, parede oposta, última
   antes da boca). Topo ≡ 32 (mod 64), `h` 64 => `cy` = topo + 32. Cada passo entre apoios <= 118
   (pulo) ou por wall-grab (<= 160 a partir do apoio de partida). Cuidado com a sombra: saliência ~48px
   acima da cabeça de quem está num baffle colado à parede (ver armadilha da sombra no bot).
7. **Crumbles** só como atalho, nunca a única rota; vão de montaria: crumble sobre baffle 128 (>=
   80+32 e > 118 => não montável, é agarre de ar).
8. **Boca e topo**: a boca estreita (96) alinhada ao lado que faz a travessia passar POR CIMA da
   parede obrigatória; tampa em U (`Z3_ShaftCapWallL`) no outro lado.
9. Preencha as constantes `SHAFT_*`, acrescente a fase ao `test_shaft_dims` e rode: ele reprova vão
   < 192, topo fora da grade e `wall_x` errado antes de você gastar uma rodada de bot. Só o bot
   prova a calibragem fina.

### O que a peça NÃO faz (a fase monta)

- Piso de entrada / acesso, e a **parede obrigatória** (a que o player escala do piso): a fase a
  monta com `_solid_block` (na 03: `Z3_ShaftWall`, `Z3_ShaftChuteR`, `Z3_ShaftCapWallL`).
- Teto: a fase abre o vão na própria `_CEILxx_SEGS`. Na 03, `SHAFT_CEIL_GAP_L/R` alimentam a
  tabela (constantes escalares porque a tabela é `const`). Não confundir com
  `ShaftSection.ceiling_gap`, que fica no default (a boca) — atribuir o vão da fase ali apagaria a tampa.
- Pressão de tempo (lava) e o ligar da câmera (a peça só emite `shaft_mode_requested`).

### Regra da grade

Todo topo ≡ 32 (mod 64) (baffle, saliência, crumble). As células de junção caem exatas na grade da
parede. O gate de dimensões falha se um topo sair da grade.

### Regra das lajes (laje de espessura E pairando H acima do piso/apoio)

- passar por baixo exige `H ≥ 80 + E`; subir nela exige `H ≤ 118`;
- E=32: faixas mal se tocam; **E=64: nunca se tocam** — entre 118 e 144 a laje não é passagem nem
  plataforma, é parede. Já custou defeito nas fases 10 e 11.
- Vão livre no lado oposto do baffle = `interior − plat_depth` ≥ **192** (alcance de pulo).
  Passo de wall-grab ≤ 160 (`WALL_GRAB_MAX_RISE`, conta a partir do apoio de partida).

### Múltiplos de tamanho que o DESENHO exige (não só a grade)

Os `_draw_*` escolhem as células por divisão inteira do tamanho. Tamanho fora do múltiplo some
com a última fileira/coluna de arte — a colisão fica, a rocha não: "plataforma que acaba no nada".

| Campo | Múltiplo | Quem conta |
|---|---|---|
| `plat_depth` | **64** | `_draw_wall_plat` (`cols = plat_depth / 64`) |
| `crumbles[].w` | **64** | `_draw_crumble_tiles` (`cols = round(w / 64)`) |
| `footholds[].h` | **32** | `_draw_foothold_tiles` (grade de meia-célula, `rows = round(h / 32)`) |

`tests/test_shaft_dims.gd` (`_check_tile_multiples`) reprova os três.

### Espinhos: arte junto da colisão, sempre

`spikes` e `espinhos_embaixo?` montam `Area2D` de kill instantâneo. Sem `spike_tex` o kill fica
**invisível** — `setup()` dá `push_error` e o gate de dimensões cobra o `Sprite2D` `<nome>Vis`
(espinho de face) e `<nome>SpikesVis` (tira sob baffle). Se a fase não tem instant-kill, passe
`spikes = []` e não ligue `espinhos_embaixo?`.

### O teto tem de ter saída

`mouth_rect` vazio **e** `ceiling_gap == Vector2.ZERO` ⇒ `_build_ceiling` tampa o shaft inteiro:
subida sem saída. Uma fase que saia de LADO (não pela boca) precisa de `ceiling_gap` explícito.
`ceiling_gap_error()` devolve o texto do problema (`""` = ok); `setup()` grita e o gate reprova.

### Gate de dimensões (`tests/test_shaft_dims.gd`)

Acrescente a fase à lista de `_subjects()` (uma função `_stage_NN_shaft()` que lê as constantes
`SHAFT_*` da cena) e à de `_respawn_subjects()`
(`[nome, respawn_x, wall_x, climb_x]` — `climb_x` é um X DENTRO da subida, e é dele que o teste
deriva o lado de entrada; nunca assuma entrada pela esquerda). Ele checa vão livre ≥ 192, grade,
múltiplos de tile, vão de teto, `wall_x` batendo com a face, e que **todo respawn cai do lado de
entrada** da parede obrigatória (senão morrer no topo renasce onde não há como voltar a morrer/avançar).
`save_checkpoint(SHAFT_RESPAWN, 1)` em `player_reached_top` (com guarda `checkpoint_index <= 1`).

```bash
godot4 --headless --path . res://tests/test_shaft_dims.tscn
```

### Medir ANTES de escrever o caminho do bot

```bash
godot4 --headless --path . res://tests/bot/stage_geom.tscn -- --geom=03 --x=10400,11600
```

Imprime `x a..b  y c..d  SOLID|AREA  nome` ponta a ponta. Escolha o vão da zona (ver o piloto: o
único trecho de 1200px corridos, sem colectável nem poço), confira a parede contínua sem fresta e
os tamanhos reais antes de gastar uma rodada de bot.

### Caminho de bot (`tests/bot/paths/stage_NN.gd`)

Shaft que o bot pula é shaft que ninguém verificou: a peça não ganha bypass. Modelo comentado:
`tests/bot/paths/stage_03.gd` (blocos `wall_cross` / `climb_to`). Regras que custaram rodadas:

1. **Coordenadas: face vs centro.** Todo x de geometria (`--geom`) é FACE; todo x de log do bot e
   todo `x` dentro de um segmento é CENTRO do player. A diferença é ~20px (cápsula de raio 20).
   O arquivo da 03 tem a tabela dos pares.
2. **A armadilha da sombra.** Baffle que vai até a parede, com uma saliência ~48px acima da cabeça de
   quem está em pé nele: um `climb_to` comum anda até colar na parede e bate a cabeça no
   overhang a cada pulo — estola para sempre (medido: y−97). Cura: lançar do chão FORA da sombra
   e agarrar a FACE da saliência — na 03, `walk_to 11090 no_hop` + `climb_to … leap`. Confira
   isso para cada baffle encostado na parede com saliência logo acima.
3. **`exit_x` no último `climb_to` é obrigatório e é a parte mais fácil de copiar errado.** Ao
   cruzar o topo da parede o player está mais alto que ela e ainda indo à direita; sem `exit_x`
   passa batido, cai, e só fechou na 03 por coincidência (a `Z3_ShaftChuteR` tem topo na mesma
   altura): fechava em 11500, na peça vizinha. Com `exit_x: 11232` (centro do topo da parede
   obrigatória) fecha em 11231, EM CIMA da parede que atravessa. Numa fase sem calha à direita
   nem a coincidência existe: o segmento estola. Aponte `exit_x` para o centro do topo da parede
   obrigatória daquela fase.
4. **`patience` = segundos PARADO, não orçamento do segmento.** `tests/bot/stage_bot.gd`
   (`_check_stuck`) zera o cronômetro a cada progresso. Subir `patience` nunca conserta passo
   impossível — só esconde o estol e o transforma em intermitente. Se um passo estola, a
   geometria ou o segmento está errado; meça de novo.
5. O dash-kick não cruza o interior inteiro: cada travessia anda ~190px e ganha ~80px, montando a
   BORDA do baffle oposto a 192px da parede — por isso 192 é a medida que fecha a subida.
6. O teto de wall-grab (160px) conta a partir do y em pé do apoio de partida.
7. `tests/test_stage_bot.gd` não carrega fase alguma: fica verde com caminho quebrado. Só o run real vale:

```bash
godot4 --headless --path . -- --stage=03 --bot=1 --noenemies=1   # espere BOT_DONE, zero BOT_STUCK / SCRIPT ERROR
```

### Defeitos de arte e saída (não confiar só no headless)

- `outside_fill` decide se o shaft está dentro da montanha (320) ou em cima dela (0). Decida por fase.
- Crumble e tampa de teto agora desenham dentro da peça; headless não valida arte — olhe em jogo.
- **Limitação conhecida (pré-existente nas 7 fases, NÃO corrigida no Plano 16):** a colisão do teto é
  `SegmentShape2D` (uma linha), logo é pisável POR CIMA. Chegar ao topo do shaft pode deixar o
  player em pé dentro de rocha desenhada (ex.: dash-jump deliberado por cima da `Z3_ShaftChuteR`
  pousa na linha y416). Paredes não resolvem (todo topo sólido é pisável). A cura real é colisão
  retangular no teto das sete fases. Se você vir isso, não foi você que causou. O shaft da 03
  fecha o caso comum com `Z3_ShaftCapWallL` (torre espelhando a `Mouth_Wall_L` => tampa em U).

---

## Parte B — `AbilityGate` (`stages/ability_gate.gd`)

`StaticBody2D`, `@export var required_ability: String`, sinal `gate_destroyed`. Abre SÓ com o
projétil daquela habilidade (`source_id` do projétil == `required_ability`) e com a habilidade
desbloqueada. `try_destroy(source_id)` é público. Generaliza `stages/stage_02/ice_gate.gd`
(que abre com qualquer tiro e segue nas fases 02 e 04 — a geometria da alcova é compartilhada,
o script do portão não).

Regra: toda fase tem pelo menos um portão com a fraqueza do boss da fase; extras podem exigir
qualquer habilidade. O prêmio é o opcional da fase MOVIDO para trás do portão (sub-tank onde
existe, 1UP onde não) — nunca armadura nem tiro. Piloto: `_secret_alcove` em
`stage_03_scene.gd` (1UP atrás de Terragor).

**A alcova é UMA peça: `SecretAlcove` (`stages/secret_alcove.gd`).** Era copiada à mão em três
fases (02, 03, 04) com duas assinaturas; a cópia foi o que espalhou o soft-lock. Hoje a geometria
inteira (chão, laje, selo, portão, cobertura) sai de `SecretAlcove.build()` e cada fase só declara
a sua tabela:

```gdscript
const SECRET_ALCOVES := [
	{"zone": "z1", "x_in": 3100.0, "x_end": 3400.0, "gate": "Z1_TerragorGate",
	 "required": "terragor", "entry_top": FLOOR_Y + 64.0, "gate_script": null},
]
...
_floor_seg("Z1", 2900.0, 3100.0, SECRET_ALCOVES[0]["entry_top"])   # catch do poço = entrada
var a: Dictionary = SECRET_ALCOVES[0]
SecretAlcove.build(self, a["zone"], a["x_in"], a["x_end"], a["gate"], a["required"], a["gate_script"])
```

`gate_script = null` ⇒ `AbilityGate` (use isto em fase nova). As fases 02 e 04 passam
`preload("res://stages/stage_02/ice_gate.gd")` de propósito: a geometria é compartilhada, o portão
legado delas (abre com qualquer tiro, desde que a habilidade esteja desbloqueada) **não** mudou.

**O gate: `tests/test_secret_alcove.gd`.** Ele anda sobre as tabelas `SECRET_ALCOVES` de todas as
fases, então uma fase nova entra na verificação só por declarar a sua — e nenhum número é
redigitado no teste. Mede, a cada 32px: folga de 80px de pé em todo ponto interior, continuidade do
chão, coluna de saída livre com o pulo de 117.6px passando o topo do poço de entrada, grade ≡32
(mod 64) e que o portão ainda seja incontornável. O teste também confere o MODELO contra o que
`build()` constrói de verdade.

**O que o gate NÃO cobre** (saiba antes de confiar nele):

1. **Ele chama `SecretAlcove.build()` direto, não o `_build_zoneN` da fase.** Uma fase que abandone
   a peça e volte a cravar a geometria na mão passa no teste — o gate prova que a PEÇA está certa e
   que a tabela da fase está certa, não que a fase use as duas. Ao migrar/criar uma alcova, confira
   à mão que o `_build_zoneN` chama `SecretAlcove.build` com a linha da tabela.
2. **Geometria certa não é portão funcionando.** O portão da fase 04 já ficou indestrutível com a
   geometria perfeita: `ice_gate.gd` só liga `area_entered` se o `HitDetector` existir no `_ready`,
   e `add_child` dispara `_ready` na hora — montar o detector depois deixava o sinal sem ninguém
   escutando, sem erro nenhum e sem o bot ver (o portão some sob `DebugBoot.bot_enabled`). Hoje
   `build()` monta o detector e LIGA antes de pôr o nó na árvore, e
   `_test_built_gate_is_destructible` dispara um projétil de mentira no detector para provar que
   abre. **Nenhuma corrida de bot prova isso** — é só esse teste.
3. Vão interno, espinhos e tudo que esteja DENTRO da alcova além do piso/laje/selo/portão não entra
   no modelo: a peça não os constrói.

### Padrão da alcova (valores medidos; tops 800/864/928)

Poço de entrada `top 864` (64 abaixo do piso), portão `y 864..928` rente ao poço com a coluna acima
dele ABERTA, teto fino `y 800..832` começando em `x_in+64`, chão da alcova `top 928`, selo
direito `800..992`. Vão interior 832..928 = 96 ≥ 80 (corpo).

### O soft-lock da alcova, e por que nenhum teste o pegou

A 1ª versão exigia que a cápsula de 80px coubesse numa faixa de 32px na porta: o jogador entrava e
não saía (fases 03 e 04). Foi corrigido movendo a laje do teto para deixar a coluna do portão aberta.
**O ponto cego:** `ability_gate.gd` faz `queue_free()` sob `DebugBoot.bot_enabled`, então o bot nunca
entra numa alcova e **nenhuma execução automatizada acha defeito lá dentro**. Só conferência de
geometria acha (`stage_geom` + a aritmética de saída: queda para a coluna, pulo de 117.6 passa o
topo do poço por folga) — hoje feita por `tests/test_secret_alcove.gd`, não na mão. A terceira
cópia (fase 02) seguia com o defeito até esse teste existir. O caminho do bot de cada fase precisa
PULAR a coluna aberta do portão (`jump_to` com `jump_x` 20px antes da borda), porque o portão some
sob o bot e o `walk_to` cai no entalhe e trava.

### Munição: o pickup NÃO é a rede de segurança

`Collectible.Type.ABILITY_AMMO` (7) recarrega só `GameManager.selected_boss_ability` (se
desbloqueada) — quem está com outra habilidade selecionada gasta o pickup na errada. O que
garante que o portão é abrível é a recarga ao ENTRAR na fase (`GameManager.refill_all_ability_ammo()`
em `stages/stage_scene.gd`, `_ready`). O pickup é conveniência (instâncias `AmmoGate` e `AmmoShaft`
em `stages/stage_03/stage_03.tscn`: um antes do portão, um antes do shaft).
Sem armadura de braços, um toque em Z ainda dispara a habilidade fraca: o portão é abrível por
quem chegou sem nada.

### Testes

```bash
godot4 --headless --path . res://tests/test_ability_gate.tscn
godot4 --headless --path . res://tests/test_ability_ammo.tscn
godot4 --headless --path . res://tests/test_shaft_dims.tscn
```

---

## Caráter de cada fase (Plano 17) — leia antes de desenhar a próxima, para não repetir layout

Fonte de cada número: as constantes `SHAFT_*` / `SECRET_ALCOVES` de `stages/stage_NN/stage_NN_scene.gd`.
Todas as seis são entradas PELA ESQUERDA (respawn x < `SHAFT_WALL_X`). O portão exige a habilidade que é
a FRAQUEZA do boss da fase.

| Fase | Boss | Portão exige | Envelope | Caráter |
|------|------|--------------|----------|---------|
| 02 | Cryovex | Ignarath (`Z2_IgnarathGate`, `ice_gate` legado; o 2º portão da fase, `Z4_LuxarGate`, também é legado) | interior 576, `plat_depth` 384, 4 baffles, cadência 256 | Sem NENHUMA saliência, de propósito (o sujeito do gate declara `expects_footholds: false`, com a razão no comentário: vão 192 + saliência de 64 na parede oposta derruba o `MIN_CLEAR_H`). Descanso = 3 crumbles de 64. `spikes = []`. |
| 04 | Gravitus | Luxar (`Z4_LuxarGate`, `AbilityGate`; o `Z1_VoltrixGate` é legado) | interior 576, `plat_depth` 384, 4 baffles, 2 crumbles, sem saliência | **ESPINHOS** sob 2 dos 4 baffles (Plat2 e Plat3; o 1º e o 4º ficam limpos), mais um esmagador na Z2. Cadência 320 sob baffle espinhado: com 256 o bot morreu pulando sobre a Plat2. É a fase cuja arte de espinho dá para VER renderizada. `spike_tex` obrigatório. |
| 05 | Galerix | Gravitus (`Z1_GravitusGate`) | interior 384, `plat_depth` 192, **1 baffle**, sem saliência, sem crumble | O caso especial: NÃO há shaft novo. A coluna de empuxo existente foi encurtada (`Z2_Updraft` agora acaba em y−384, `SHAFT_BOTTOM`); os 416px finais (−384 a −800) sobem por wall jump na face direita livre, e sai-se por cima da parede R. O sujeito declara `rests_are_baffles`. Quem segura a subida é só o bot (`tests/bot/paths/stage_05.gd`): o gate de dimensões não prova uma escada de chutes. |
| 06 | Umbraex | **Voltrix** (`Z3_VoltrixGate`) — o portão é a habilidade que é a fraqueza do Umbraex, não a do boss da fase | interior 512, `plat_depth` 320, 3 baffles, 3 saliências (64), 2 crumbles | Plataformas que FASEIAM (`SHAFT_PHASE_PLATS`, 2): só atalho/identidade, nunca rota — `phase_platform.gd` fica sólida sob o bot e o gate as modela como permanentes. Posição conferida à mão (uma 3ª na câmara de entrada quebrou a escada de agarres). |
| 07 | Luxar | **Umbraex** (`Z3_UmbraexGate`) | interior 512, `plat_depth` 320, 2 baffles (cadência 384, a mais alta), 2 saliências de h128, 1 crumble | Poucas e LONGAS: precisão de agarre. É a única em que a subida vem ANTES do CP1 (parede x1984, corredor CP1 só em 3136), então `_on_shaft_topped` grava o índice 1 pela primeira vez. |
| 08 | Terragor | Cryovex (`Z3_CryovexGate`) | interior 576, `plat_depth` 384, 3 baffles, 3 saliências (96/96/64), 2 crumbles | O ÚNICO entulho quebrável DENTRO de uma subida do jogo (`Z3_ClimbRubble`, parede esquerda, y−224..−160). Ver a regra do bot abaixo: ele some sob o bot, e a escolha do lugar foi medida. |

## Fatos caros do Plano 17 (cada um custou tempo)

1. **O bot não ataca.** `tests/bot/stage_bot.gd` simula só `move_left/move_right/jump/dash`. Por isso `stages/stage_08/rubble_wall.gd` faz `queue_free` sob `DebugBoot.bot_enabled`. **REGRA: tudo que some sob o bot NÃO pode segurar uma subida** — nem o bot nem `tests/test_shaft_dims.gd` o enxergam. Só a sonda `--geom` (que NÃO é o bot) vê essas peças, então meça-as com ela.
2. **Atirar agarrado à parede dispara PARA FORA da face agarrada**: `_fire` usa `_wall_normal` (`characters/ranged/zael.gd`, ~L775). Medido: entulho na face agarrada leva 0 acertos em 4 tiros; na parede OPOSTA quebra em 3. O tiro nasce ~58px acima dos pés.
3. **A armadura de Pernas quebra o `wall_cross` do BOT — e isso NÃO é bypass do jogador.** `characters/base/character_base.gd:178-180` zera `velocity.y` só enquanto o timer de andar no ar corre, e `zael.gd:272-275` concede isso 1x por salto; o bot aperta pulo todo frame e gasta a concessão. Um humano ganha ~0.6s de pairo sem ganhar altura. Escreva "o `wall_cross` do bot quebra", nunca "o jogador pula a subida".
4. **Bot só vale ocioso e em série; o veredito é a presença de `BOT_DONE` com zero `BOT_STUCK` e zero `SCRIPT ERROR`, nunca o exit code.** Antes: `pgrep -c godot4` (sai 1 com zero processos; não é erro).
5. **O stdout headless do Godot é bufferizado em blocos.** `tail` no log no meio da corrida lê páginas velhas e parece travamento; duas pessoas mataram corridas quase terminadas. Espere o fim e julgue o log completo.
6. **Formas de comando que funcionam** (as antigas, com `.exe` do Windows, `tests/bot/stage_bot.tscn` e `node run_stage_bot.mjs`, não funcionam aqui): bot = `godot4 --headless --path . -- --stage=NN --bot=1 --noenemies=1` (o `--` é obrigatório, sem cena); sonda = `godot4 --headless --path . res://tests/bot/stage_geom.tscn -- --geom=NN` (flag diferente: `--stage=` é interceptada pelo DebugBoot); teste = `godot4 --headless --path . res://tests/test_X.tscn`.
7. **Lacuna conhecida do `test_secret_alcove.gd`** (~L319): ele chama `SecretAlcove.build` direto, não o `_build_zoneN` da fase; uma fase futura poderia declarar `SECRET_ALCOVES` e montar a geometria à mão sem o teste notar. Teórico hoje (os 9 pontos de chamada foram verificados); a partir da fase 09 é preocupação real.
8. **Invariante do respawn tem sujeito sintético.** `_respawn_subjects()` em `tests/test_shaft_dims.gd` inclui `_synthetic_mirrored_subject()` (espelho em x=0 dos números da fase 03: entrada pela DIREITA), porque nenhuma fase entregue entra por esse lado. É fixture, não fase; leva um controle negativo (respawn do lado de saída tem de ser acusado). Cegar o ramo `respawn_x < wall_x` de `_respawn_on_exit_side` o põe vermelho.

## Conferência visual via build web

Headless não valida arte. Exporte e abra no navegador (modelos em `~/.local/share/godot/export_templates/4.6.2.stable/`):

```bash
godot4 --headless --path . --export-release "Web" "export/web/index.html"
cd export/web && python3 -m http.server 8731 --bind 127.0.0.1
# abra: http://127.0.0.1:8731/index.html?stage=NN&zone=N&bot=1
```

`export/` está no `.gitignore`: nada que esteja lá é commitado.
