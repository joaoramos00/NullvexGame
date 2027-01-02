# Prompt para o Codex — vidro das 9 fases e lava da fase 01 na resolução V06

Irmão de `docs/prompt_codex_tilesets.md`, que cobriu os tilesets de terreno.
Restam 10 arquivos ainda na resolução antiga.

## Tarefa

Redesenhar 10 PNGs que hoje são **128×128** para **256×256**, na mesma grade
4×4, mantendo célula por célula o papel que cada uma já tem. São os últimos
arquivos do jogo fora da resolução V06: todos os tilesets de terreno já estão
em 256×256, e o código os desenha 1:1.

| Arquivo | Papel |
|---------|-------|
| `stages/stage_00/stage_00_glass.png` … `stages/stage_08/stage_08_glass.png` (9 arquivos) | vidro dos corredores de transição |
| `stages/stage_01/Stage_01_lava_v2.png` | toda a lava da fase 01 |

## O formato

- **256×256**, grade **4×4** de células de **64×64**. Célula `(c, r)` ocupa o
  retângulo `(c*64, r*64, 64, 64)`.
- Índices e posições **não mudam**: a célula que hoje faz um papel continua no
  mesmo lugar, agora com o dobro de pixels em cada lado.
- **Não amplie a arte antiga em 2×.** O ponto do trabalho é desenhar com o
  detalhe que 64px permitem. Uma ampliação 2× seria idêntica ao que já existe.
- PNG com canal alfa. Pixel art, sem suavização nas bordas: alfa 0 ou 255,
  nada de meio-tom de antisserrilhado.

## As células que o jogo realmente lê

O jogo **não lê as 16 células** destes arquivos. Lê estas, e só estas:

### Vidro — 3 células

| Célula | Papel | Onde aparece |
|--------|-------|--------------|
| `(1, 0)` | **face esquerda** da coluna de vidro | `_draw_glass`, `lat_src` |
| `(2, 1)` | **miolo**, repetido em grade | `_draw_glass`, `fill_src` |
| `(3, 2)` | **face direita** — espelho horizontal de `(1,0)` em 8 das 9 fases; ver invariante 2 | `_draw_glass`, `right_lat_src` / `cap_src` |

O miolo é repetido em `glass_fill_cols` colunas por `glass_col_rows` linhas
(até 33 linhas), e cada face é repetida verticalmente na mesma altura.

### Lava — 2 células

| Célula | Papel | Onde aparece |
|--------|-------|--------------|
| `(3, 0)` | **superfície** — só a linha de cima da poça | `_draw_lava_tiles`, `row == 0` |
| `(2, 1)` | **miolo** — todas as linhas abaixo | `_draw_lava_tiles`, `row > 0` |

As outras 13 células de cada arquivo não são lidas por nenhum caminho de
desenho hoje. Desenhe-as coerentes com a folha mesmo assim — custa pouco e
evita surpresa se um modo novo do painel passar a mostrá-las — mas é nas
células acima que a exatidão importa.

## Invariantes — isto NÃO pode mudar

Medidos nos arquivos atuais, e é assim que o jogo os monta.

1. **Miolo do vidro `(2,1)`: 100% opaco.** Não é translúcido, apesar do nome.
   Hoje é alfa 255 em todos os 1024 pixels, nas 9 fases. Mantenha opaco de
   ponta a ponta — um miolo com furo deixa o fundo da fase aparecer no meio
   do corredor.

2. **Faces do vidro: faixa colada numa borda, resto transparente.** A face
   `(1,0)` é uma faixa na borda DIREITA da célula; a `(3,2)`, na ESQUERDA. O
   resto é alfa 0. A largura e o espelhamento foram medidos arquivo por
   arquivo, e **não são iguais nas nove fases**:

   | Fase | `(1,0)` hoje (de 32) | Em 64px | `(3,2)` |
   |------|----------------------|---------|---------|
   | 01–05, 07, 08 | x18..31 — faixa de 14 | x36..63 — faixa de 28 | espelho horizontal **exato** |
   | 06 | x18..31 — faixa de 14 | x36..63 — faixa de 28 | espelho com 9 pixels fora (0,9%) — **faça exato** |
   | 00 | x16..31 — faixa de **16** | x32..63 — faixa de **32** | desenho próprio, faixa de 15 (x0..14) — **não é espelho, e não deve virar um** |

   A fase 00 é a intro e tem vidro de desenho próprio: preserve a silhueta
   dela como está. Nas outras oito, a face direita é o espelho horizontal
   exato da esquerda — o jogo conta com isso para fechar o lado direito do
   corredor, e os 9 pixels da fase 06 são descuido, não intenção.

3. **Tudo que se repete tem de emendar consigo mesmo.** O miolo do vidro
   emenda na horizontal E na vertical (é uma grade); as faces emendam na
   vertical (são uma coluna de até 33 células); a lava emenda na horizontal.
   Costura visível vira listra ao longo do corredor inteiro.

4. **A superfície da lava `(3,0)` NÃO tem o degrau de 24px do terreno.** Essa
   regra é dos tilesets de terreno, onde a massa sólida começa em y=24 para
   o pé da Nyxal cair no topo da colisão com 8px de piso atrás. A lava é
   outra coisa: hoje tem uma crista irregular de 3 linhas no topo (3, 13 e 29
   pixels não-transparentes nas linhas 0, 1 e 2) e é cheia da linha 3 para
   baixo. Em 64px: **crista nas linhas 0..5, cheia de 6 em diante**, largura
   inteira.

5. **Cada fase tem a sua cor.** Os 9 arquivos de vidro são todos diferentes
   entre si hoje (9 hashes distintos). Mantenha a identidade cromática de
   cada fase — não entregue nove cópias de um vidro só.

6. **Nada de coluna, linha ou folga extra.** 256×256, 4×4, e pronto.

### O que PODE variar

- O desenho dentro de cada célula: textura, brilho, trincas, reflexo, veios
  de calor. É justamente o que se quer ganhar com 64px.
- A paleta, desde que a fase continue reconhecível.
- As 13 células não lidas.

## Entrega

Os 10 arquivos nos mesmos caminhos, sobrescrevendo os atuais. Nada mais:
nenhum `.import`, nenhum arquivo novo, nenhuma mudança de código.

**Atenção ao caso das letras:** `Stage_01_lava_v2.png` tem `S` maiúsculo e
`stage_NN_glass.png` tem tudo minúsculo. O PCK do export web é sensível a
isso — um arquivo renomeado some no navegador e em nenhum outro lugar.

## Fora do escopo — não faça

- Não mexa nos tilesets de terreno (`Stage_NNT_*.png`): já estão em V06.
- Não mexa no pacote de encaixes (`terrain_links`): o vidro não participa
  dele, e a lava usa as variantes que já existem.
- Não mude código, cena, colisão ou `@export` de corredor.
- Não mude a arte original da V06.

## Como se verificar antes de entregar

```python
from PIL import Image, ImageChops

def check(path, trio):
    im = Image.open(path).convert('RGBA')
    assert im.size == (256, 256), (path, im.size)
    CS = 64
    def cell(c, r): return im.crop((c*CS, r*CS, (c+1)*CS, (r+1)*CS))
    for (c, r) in trio:
        t = cell(c, r)
        assert any(p[3] for p in t.getdata()), f"{path} ({c},{r}) vazia"
        assert all(p[3] in (0, 255) for p in t.getdata()), f"{path} ({c},{r}) tem alfa meio-termo"

# fase 00 tem vidro proprio: faixa de 32 colunas e SEM espelho.
FAIXA = {"00": 32}          # demais: 28
ESPELHO = {"00": False}     # demais: True

for n in ["00","01","02","03","04","05","06","07","08"]:
    p = f"stages/stage_{n}/stage_{n}_glass.png"
    check(p, [(1,0), (2,1), (3,2)])
    im = Image.open(p).convert('RGBA')
    miolo = im.crop((2*64, 1*64, 3*64, 2*64))
    assert all(px[3] == 255 for px in miolo.getdata()), f"{p} miolo (2,1) nao e 100% opaco"
    esq = im.crop((1*64, 0, 2*64, 64))
    dir_ = im.crop((3*64, 2*64, 4*64, 3*64))
    if ESPELHO.get(n, True):
        assert ImageChops.difference(esq.transpose(Image.FLIP_LEFT_RIGHT), dir_).getbbox() is None, \
            f"{p} (3,2) nao e o espelho exato de (1,0)"
    vazio = 64 - FAIXA.get(n, 28)
    for x in range(vazio):
        assert all(esq.getpixel((x, y))[3] == 0 for y in range(64)), \
            f"{p} (1,0) coluna {x} devia ser vazia (faixa de {FAIXA.get(n,28)})"

check("stages/stage_01/Stage_01_lava_v2.png", [(3,0), (2,1)])
lava = Image.open("stages/stage_01/Stage_01_lava_v2.png").convert('RGBA')
sup = lava.crop((3*64, 0, 4*64, 64))
for y in range(6, 64):
    assert all(sup.getpixel((x, y))[3] == 255 for x in range(64)), f"lava (3,0) linha {y} devia ser cheia"
print("ok")
```

Depois, no projeto, o gate que já existe:

```bash
godot4 --headless --path . res://tests/test_tile_atlas.tscn
```
