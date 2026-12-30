# Prompt para o Codex — tilesets mais detalhados do NullvexGame

> Cole o bloco abaixo inteiro. Ele é autocontido: não depende do CLAUDE.md nem desta conversa.
> Os números foram medidos nos 36 PNGs existentes, não estimados.

---

## Tarefa

Você vai redesenhar os tilesets de terreno do **NullvexGame** (jogo de plataforma 2D em
Godot 4.6.2, HD pixel art, 1920×1080) com **mais detalhe visual**, mantendo intacto o contrato
geométrico que o código de desenho assume. Arte nova, mesma gramática.

Os arquivos ficam em `stages/stage_NN/Stage_NNT_zN.png` — 36 ao todo, um por zona de fase.

**Primeiro leia** `stages/stage_scene.gd`, em especial `_draw_platform_tiles()` (linha ~287),
`_tile_at()` (~371), `_gap_fill_tile()` (~366) e `_draw_room_tiles()` (~315). O contrato abaixo
descreve o que essas funções exigem; se o código divergir do que está escrito aqui, **o código
manda** — avise na entrega em vez de "corrigir" o código.

---

## O formato

Cada tileset é um PNG **128×128 RGBA** = grade **4×4 de células de 32×32 px**.

No mundo cada célula é desenhada a **64 px** — upscale **2× inteiro, Nearest**:

```gdscript
const _TS     := 64   # tamanho no mundo (game units)
const _SRC_TS := 32   # tamanho do tile no PNG
```

Portanto: **desenhe a 32px pensando que cada pixel vira um quadrado 2×2 na tela.** Nada de
detalhe de 1px que vai virar uma barra de 2px indesejada, e nada de gradiente suave — é pixel
art de paleta fechada (os tilesets atuais têm entre 34 e 63 cores opacas).

Coordenadas usadas em todo este documento: **`(col, lin)`**, origem no canto superior esquerdo,
ambas de 0 a 3. A região de origem de uma célula é `Rect2(col*32, lin*32, 32, 32)`.

---

## O papel de cada célula

A grade **não é um atlas livre**. Cada posição tem função fixa, escolhida em tempo de desenho
por `_tile_at(col, cols, row, rows)` conforme a célula seja borda, quina ou miolo da peça.

### Montagem "plataforma" — bloco visto por fora (`_draw_platform_tiles`)

| Célula | Papel |
|---|---|
| **(3,0)** | **TOPO** — a superfície em que o jogador pisa. A célula mais importante do arquivo. |
| **(2,1)** | **MIOLO** — interior do bloco, repetido à vontade |
| **(1,2)** | **BASE** — a face inferior do bloco |
| **(1,3)** | quina superior **esquerda** |
| **(0,0)** | quina superior **direita** |
| **(0,2)** | quina inferior **esquerda** |
| **(3,3)** | quina inferior **direita** |
| **(1,0)** | lateral **esquerda** |
| **(3,2)** | lateral **direita** |

### Montagem "sala" — vista por dentro (`_draw_room_tiles`)

Usa as quinas e laterais **invertidas**, e escolhe a peça pelo sufixo do nome do nó
(`_Floor`, `_Ceil`, `_Wall_L`/`LWall`, `_Wall_R`/`RWall`):

| Célula | Papel |
|---|---|
| **(1,1)** | parede esquerda, topo |
| **(2,2)** | parede esquerda, base |
| **(2,0)** | parede direita, topo |
| **(3,1)** | parede direita, base |
| **(1,2)**, **(0,2)**, **(3,3)** | face e quinas de **teto** (reaproveitadas da montagem de plataforma) |
| **(3,0)** | piso da sala (reaproveitada) |

### Não usadas

**(0,1)** e **(2,3)** não são referenciadas por nenhuma função de desenho. Pode desenhá-las
(ajuda a folha a parecer coerente), mas nada do jogo vai mostrá-las.

**(0,3)** é a célula **vazia** — ver invariantes.

---

## Invariantes — isto NÃO pode mudar

Medidos nos 36 arquivos atuais. Quebrar qualquer um destes quebra o jogo:

1. **Tamanho exato 128×128, RGBA.** Nem 129, nem 256.
2. **Alfa binário: só 0 ou 255.** Os 36 arquivos não têm um único pixel semitransparente.
   Nada de antialiasing nas bordas, nada de sombra suave na silhueta. O import do Godot usa
   `fix_alpha_border=true` e `mipmaps=false`; alfa parcial aparece como franja suja no jogo.
3. **(0,3) totalmente transparente** — 0 pixels opacos, nos 36 arquivos. É a célula que o código
   usa como "nada aqui".
4. **(3,0), a superfície: a massa opaca começa em `y = 16` dentro da célula** (metade inferior).
   Isto é o mais crítico do arquivo inteiro e merece explicação:

   `_draw_platform_tiles` desenha com `dy = rect.position.y + row*64 - 32`, ou seja, **32 px de
   mundo acima** do retângulo de colisão. Como 32 px de mundo = 16 px de origem, a massa que
   começa em `y=16` cai **exatamente** na borda superior da colisão. Se você subir ou descer
   esse início, o personagem passa a flutuar acima do chão ou a afundar nele, em todas as fases
   de uma vez.

   (Tolerância observada: 35 dos 36 começam em `y=16`; só `Stage_01T_z1.png` começa em 15.
   Use **16**.)
5. **(1,2), a base: a massa opaca vive na faixa `y = 0..12`** (topo da célula), pelo mesmo
   motivo espelhado.
6. **Metade esquerda e metade direita de (3,0), (1,2) e (2,1) precisam casar entre si.**
   Quando uma peça tem mais de uma coluna, `_gap_fill_tile` desenha **meio tile** (16 px de
   origem) nas pontas para tapar a costura entre blocos vizinhos. Se as duas metades dessas três
   células não forem intercambiáveis, aparece uma emenda visível.
7. **Ladrilhamento horizontal de (3,0), (2,1) e (1,2):** a coluna `x=31` tem de encostar na
   coluna `x=0` da mesma célula sem degrau. São repetidas lado a lado indefinidamente.

### O que explicitamente PODE variar

- **A silhueta.** As 36 máscaras de alfa atuais são todas diferentes entre si (divergem até
  18,3% dos pixels). Cada fase tem o seu recorte; só os papéis e os invariantes acima se repetem.
- **A opacidade do miolo (2,1).** 33 dos 36 são 100% opacos, mas `Stage_02T_z3` tem só 34% — o
  interior é vazado de propósito. Mantenha o que cada fase já faz hoje, a menos que o vazado
  deixe de fazer sentido com a arte nova.
- **A paleta**, desde que coerente com o tema da fase (ver abaixo).

---

## O que "mais detalhado" deve significar

Hoje a arte é chapada: blocos com uma aresta clara no topo e pouco mais. Queremos mais leitura
sem perder legibilidade a 2× de distância. Em ordem de prioridade:

1. **Hierarquia de luz** — fonte de luz implícita vindo de cima. A superfície (3,0) é a mais
   clara; as laterais, meio-tom; a base (1,2), a mais escura.
2. **Textura interna no miolo (2,1)** que aguente repetição: ruído, rachadura, rebite, veio de
   rocha. Precisa ficar bom ladrilhado 10×10 — **nada que crie padrão óbvio ou listra**.
3. **Quinas que leiam como volume**, não como recorte.
4. **Detalhe de borda na superfície** (musgo, gelo, crosta, cabo, solda) conforme o tema.

### Tema por fase

| Fase | Boss | Tema |
|---|---|---|
| 00 | — | intro / instalação neutra |
| 01 | Ignarath | fogo, vulcânico |
| 02 | Cryovex | gelo |
| 03 | Voltrix | raio / elétrico |
| 04 | Gravitus | gravidade |
| 05 | Galerix | vento |
| 06 | Umbraex | sombra |
| 07 | Luxar | luz |
| 08 | Terragor | terra / rocha |
| 10, 11 | Nullvex | final, corrompido |

Os sufixos `_z1`..`_z4` são zonas **da mesma fase**: devem parecer parentes, variando progressão
(ex.: superfície → profundidade), não quatro temas distintos.

---

## Entrega

1. **As imagens**, substituindo os PNGs em `stages/stage_NN/`, mesmo nome. Não mexa nos
   `.import` ao lado.
2. **Um script validador** em `tools/validate_tilesets.py` que cheque os invariantes 1 a 7 em
   todos os 36 arquivos e **saia com código 1** se qualquer um falhar, imprimindo arquivo,
   célula e o que deu errado. Este projeto julga teste por código de saída, não por texto
   impresso — um validador que imprime "OK" e sai com 0 mesmo falhando não serve.
3. **Uma folha de contato** por tileset novo: a grade 4×4 ampliada com as coordenadas rotuladas,
   e ao lado uma plataforma de exemplo 5×4 montada pela regra real do `_tile_at`. É assim que
   dá para ver se as quinas e a costura fecham.
4. **Um relatório** dizendo: o que mudou por fase, quais invariantes você verificou e com que
   números, e qualquer ponto em que a arte nova teve de ceder ao contrato.

---

## Fora do escopo — não faça

- **Não altere `stages/stage_scene.gd`** nem nenhum `stage_NN_scene.gd`. Se a arte nova não
  couber na regra de desenho, a arte cede — e você relata o atrito em vez de mudar o código.
- **Não mexa em colisão, física, hitbox ou layout de fase.** Nenhum retângulo de colisão muda.
- Não mude tamanho de arquivo, nome de arquivo nem estrutura de pastas.
- Não acrescente células novas nem mude o significado de nenhuma.
- Não toque nos sprites de personagem, inimigo ou boss, nem em `stages/spikes.png`,
  `stages/door_pixellab.png`, nos `*_glass.png` ou nos efeitos de `stage_01/`.
- Não introduza alfa parcial, mipmap nem filtro linear.

## Como se verificar antes de entregar

```bash
python3 tools/validate_tilesets.py; echo $?     # tem de sair 0
godot4 --headless --path . res://tests/test_img_debug.tscn; echo $?
```

E abra o painel imgdebug, aba **Plataformas**, para ver as peças montadas de verdade:
modos `platform`, `room`, `floor_platform` e `floor_platform_hole`.
