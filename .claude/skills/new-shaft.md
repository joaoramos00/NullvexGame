# Skill: new-shaft

Use quando o usuário pedir uma subida vertical obrigatória (wall-jump) numa fase, ou um portão
de habilidade (`AbilityGate`) que guarda um prêmio. Pilotos: **fase 03** (shaft + portão de
Terragor), **fase 04** (só o portão, de Voltrix, mesma alcova). O desenho e as decisões estão em
`docs/superpowers/specs/2026-12-25-x-verticalidade-e-portoes-design.md` (commitado).

Dois blocos independentes — o shaft fica no caminho principal, o portão guarda um prêmio em OUTRO
ponto da fase. Nunca acople os dois, e nunca deixe o portão trancar saída, checkpoint ou arena.

---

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
shaft.crumbles   = SHAFT_CRUMBLES     # [nome, cx, top_y, w]
shaft.shaft_mode_requested.connect(_on_shaft_mode)   # -> _cam_ctrl.set_shaft_mode()
shaft.player_reached_top.connect(_on_shaft_topped)   # grava respawn do lado de ENTRADA
add_child(shaft)
shaft.setup(_player)
```

Guarde os números em constantes `SHAFT_*` no topo da cena (a fase 03 tem o bloco comentado): o
teste de dimensões lê essas mesmas constantes em vez de redigitá-las.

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

### Gate de dimensões (`tests/test_shaft_dims.gd`)

Acrescente a fase à lista de `_subjects()` (uma função `_stage_NN_shaft()` que lê as constantes
`SHAFT_*` da cena) e à de `_respawn_subjects()` (`[nome, respawn_x, wall_x]`). Ele checa vão
livre ≥ 192, grade, `wall_x` batendo com a face, e que **todo respawn cai do lado de entrada** da
parede obrigatória (senão morrer no topo renasce onde não há como voltar a morrer/avançar).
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
(que abre com qualquer tiro e ainda é usado pela fase 02; migração fica para o Plano 17).

Regra: toda fase tem pelo menos um portão com a fraqueza do boss da fase; extras podem exigir
qualquer habilidade. O prêmio é o opcional da fase MOVIDO para trás do portão (sub-tank onde
existe, 1UP onde não) — nunca armadura nem tiro. Piloto: `_secret_alcove` em
`stage_03_scene.gd` (idêntico na 04), 1UP atrás de Terragor.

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
topo do poço por folga). Faça essa conta para cada alcova nova. O caminho do bot da 03/04 pula o
entalhe (`jump_to`, `jump_x 3080`) porque o portão some sob o bot.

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
