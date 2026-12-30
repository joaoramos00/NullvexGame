# Varredura visual da V06 — fases 00 a 11

Registro da revisão visual pedida na integração da V06. Método, achados, e o
que ainda falta de arte.

## Método

`tests/_sweep.gd` percorre as 12 fases **num único processo** (12 bootadas
separadas do Godot levariam cerca de uma hora) e salva um PNG por ponto de
interesse, com câmera própria em zoom 1:1. Os pontos são:

- **juntas** — as posições onde o mapa de contatos encontrou terrenos
  diferentes se encostando (até 3 por fase; a 09 tem 21);
- **amostras** — 3 pontos uniformes ao longo da extensão do terreno, para ver
  piso, parede, teto e plataforma no caso comum.

Resultado: **65 capturas**, todas as 12 fases, em ~4 minutos.

`tests/_sweepf.gd` é a variante que lê os pontos de um CSV, para capturar a
MESMA lista em duas versões do projeto. Sem ela cada versão escolheria pontos
próprios e a comparação não significaria nada.

## A geometria não se mexeu

A pergunta que importava: a V06 deslocou alguma coisa? Um erro de meia célula
seria invisível numa captura isolada e óbvio num A/B.

Capturei os mesmos pontos numa árvore de trabalho em `ed579663` (o commit
anterior à V06) e comparei a **silhueta** do terreno — o backdrop das fases é
branco liso e o terreno nunca é branco puro, então "é branco puro" separa fundo
de terreno sem depender da arte.

19 pontos comparáveis, fases 00 a 03:

| divergência | pontos |
|---|---|
| 0,000% | 5 (fase 00 inteira, 2 pontos da 01) |
| 0,46% – 1,43% | 13 |
| 7,10% | 1 (`s02_12932`) |

Nenhuma é deslocamento. As de até 1,43% são **tratamento de borda**: a arte
antiga tinha franja pontilhada no topo dos tiles, a V06 tem borda limpa. A de
7,10% é o oposto de um defeito — o tileset de gelo da Z4 da fase 02 era quase
branco puro e **sumia no fundo branco**; a V06 tem estrutura visível. Plataformas,
pisos, postes de porta e vidro ficam nas mesmas posições nas duas versões.

## Achados

### 1. Buracos sob o piso — PRÉ-EXISTENTE, não é da V06

Em vários trechos o terreno desenha só a linha de superfície e o corpo abaixo
fica vazio (o backdrop branco aparece), deixando o jogador andando sobre uma
crosta flutuante. Visto na fase 08 (x≈2336) e na fase 05 (x≈1952).

Medido contra `ed579663`: **o mesmo buraco, no mesmo lugar**. A causa é a regra
de linhas dos desenhistas — `rows = max(phys_rows, 7)` só vale quando
`phys_rows >= 2`, então peça de piso com 1 linha (64px de altura) desenha a
superfície e mais nada. Peça de trabalho própria, fora da V06.

### 2. Vidro dos corredores destoa da rocha nova

Os 9 `stage_NN_glass.png` continuam em 128×128 (célula de 32), enquanto todo o
terreno ao redor passou a 256×256 (célula de 64). Lado a lado, o vidro lê como
chapado e sem detalhe — muito visível no corredor da fase 07, onde o painel
ocupa boa parte da tela. Funciona (o `TileAtlas` lida com as duas resoluções),
mas não combina.

### 3. Lava da fase 01 ainda é legada

`Stage_01_lava_v2.png` segue em 128×128 cercada de rocha V06.

## Peças gráficas que faltam

Levantamento do que ainda não é V06 e passa pelos desenhistas de tile:

| prioridade | arquivos | hoje | precisa |
|---|---|---|---|
| alta | `stage_00..08_glass.png` (9) | 128×128 | 256×256, mesma grade 4×4 |
| alta | `stage_01/Stage_01_lava_v2.png` | 128×128 | 256×256, mesma grade 4×4 |
| baixa | `spikes.png`, `stage_01/lava_fill.png`, `lava_top.png` | 32×32 | props, não são atlas 4×4 |
| nenhuma | `door_pixellab.png` | 64×256 | porta, não é atlas de tile |

As variantes de encaixe (`terrain_links/`) cobrem os 36 tilesets de terreno e
**não** cobrem vidro nem lava. Enquanto esses dois forem legados, contato entre
eles e a rocha fica na textura base — que é o comportamento correto hoje, não um
defeito, mas some assim que eles virarem V06.

## Fora do escopo, mas visível em toda captura

O backdrop branco (`_bg_rect`, marcado no código como temporário) domina as
fases. Não é da V06 e não foi tocado aqui, mas é o que mais chama atenção nas
imagens.
