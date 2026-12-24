# StageBot — autopilot de verificação de fase

`tests/bot/stage_bot.gd` é um `Node` injetado na cena da fase quando
`DebugBoot.bot_enabled` (`--bot=1`). Ele dirige o player por `Input.action_press/release`
seguindo o caminho declarativo de `tests/bot/paths/stage_<NN>.gd` e imprime
`BOT_START`, `BOT_SHOT:<fase>:<label>`, `BOT_STUCK:<segmento>@x,y`, `BOT_STUCK:died@x,y`
e `BOT_DONE`. O que ele prova é **travessia de layout**, não combate.

```bash
godot4 --headless --path . -- --stage=03 --bot=1 --noenemies=1          # fase inteira
godot4 --headless --path . -- --stage=03 --bot=1 --noenemies=1 --zone=2 # começa na zona 2
```

`--zone=N` pareia o spawn da cena (`_zone_spawn(N)`) com o marcador
`{"t":"zone","n":N}` do caminho — é assim que se calibra um trecho sem refazer a fase
toda. Fases verificadas ponta a ponta: **00 a 11** (o jogo inteiro).

## Segmentos

| segmento | o que faz | opções |
|---|---|---|
| `walk_to` | anda até o x | `land` (só completa pousado), `no_hop` (não pula ao esbarrar) |
| `dash_to` | avança com dash | `leap` + `jump_x` (dash-jump na beirada), `min_x` |
| `jump_to` | pula rumo a uma plataforma | `jump_x` (lança 1x nesse x), `max_y`, `min_x` |
| `climb_to` | sobe uma parede por wall-jump | `side`, `leap`, `dash`, `dash_launch`, `plain_above`, `exit_x` |
| `wall_cross` | sobe uma face e chuta pra outra | `to`, `kick_on`, `regrab_y`, `climb_plain`, `face_y`, `at_y`, `land_y` |
| `board` | embarca numa plataforma móvel | `plat`, `from_x`, `ride`, `min_dx`, `max_dx`, `toward` |
| `rides` | marcador: mantém vivas as mecânicas de montar (ver abaixo) | — |
| `drop` · `wait` · `screenshot` · `zone` | descer, esperar, print de marco, marcador de zona | |

Todo segmento aceita `patience` (segundos até declarar `BOT_STUCK`). As opções de
`climb_to`/`wall_cross` e o porquê de cada uma estão em `docs/stage_01/shaft_z4.md`.

## Mecânicas que o player MONTA

Por padrão as cenas **congelam** o que se move durante o run do bot — valida o layout,
não o timing. Mas o que o player **monta pra atravessar** não pode ficar parado: numa
fase cujo abismo só se cruza com aquilo, congelar torna a fase intransponível (na 03 o
vão de 1000px vira um salto de 440px; na 04 os vãos da Z2 têm 560px, contra os ~450px de
alcance de um dash-jump). Por isso o bot liga `DebugBoot.bot_rides` sozinho quando o
caminho tem segmento `board` ou o marcador `{"t": "rides"}`, e aí ficam vivas:

| mecânica | arquivo | papel |
|---|---|---|
| plataforma móvel | `stages/stage_01/moving_platform.gd` | montar (fase 03) |
| câmara de empuxo | `stages/stage_04/lift_zone.gd` | flutuar sobre o vão e subir a torre (fase 04) |

**Perigo continua parado**: esmagador, poço de gravidade, trilho elétrico, raio. O bot
verifica travessia, não timing de dano — e perigo parado mantém o run determinístico.
Dentro de uma câmara de empuxo (força 700 contra gravidade 980) a queda fica em 280
px/s²: o mesmo pulo sobe 411px e fica 3,4s no ar, cobrindo ~686px na horizontal.

Com elas andando, embarcar é uma **janela de lançamento**, e ela se calcula:

- o pulo simples cobre **~196px em 0,98s** (`velocity.x` é reescrito pra `direction *
  SPEED` todo frame, então o impulso da plataforma NÃO soma; o dash-jump cobre ~450px);
- a plataforma anda `speed × 0,98` durante o voo (88px a 90 px/s, 69px a 70 px/s);
- pro pouso cair em cima, o centro dela no POUSO tem que estar a ±60px do player (span
  de 160px, com margem);
- daí sai a faixa de `dx` no lançamento — e com ela **indo embora** muitas vezes não
  existe faixa nenhuma, porque o extremo próximo do trilho já fica longe demais. Por
  isso as três embarcadas da fase 03 exigem `toward`.

Erros que isso evita, todos medidos na fase 03:

| sintoma | causa |
|---|---|
| `BOT_STUCK:board` parado na beirada | `max_dx` menor que o extremo próximo do trilho (errou por 2px) |
| `died` caindo no vão depois de pular | lançou com a plataforma longe (`dx` 221) ou fugindo |
| `died` na beirada da plataforma em que já estava | faltou `ride`: o bot corria atrás do `wait_x`, que acompanha o ALVO |
| passa isolado e morre vindo do início | janela achada por acaso — as plataformas estão em outra fase |

O desembarque pra terra firme usa `dash_to` + `leap` + `min_x` (espera PARADO a
plataforma levar o player até o x, porque andar rumo ao alvo o derrubaria pela beirada).

## Três armadilhas que custaram caro

**O alvo do `climb_to` precisa de folga.** Ele fecha com `y <= alvo`, e em pé num topo de
480 o player fica em `398.0001`. Com `"y": 398.0` o segmento NUNCA fecha: o bot segue
pressionando a direção da parede, desce do outro lado e vai andando até morrer longe
dali (medido na torre da fase 04: `died@8270,1860`). Use o `y` em pé **mais ~20px**.

**Subir não é chegar.** Dentro de uma câmara de empuxo o player sobe agarrado na parede
(o empuxo vence o wall slide) e limpa o topo — mas o controle aéreo continua empurrando
e ele passa por cima do alvo inteiro, pousando do outro lado. `exit_x` no centro do alvo
resolve: acima do alvo o bot anda rumo a esse x em vez de seguir colado na parede.

**O dash tira o player do chão.** O dash desliga a gravidade; dentro do empuxo isso basta
pra `is_on_floor()` virar false. O `leap` do `dash_to` ficava aninhado nessa condição,
então o dash-jump não saía e o player cruzava o vão só com o dash — caindo (medido:
`vx=720`, `jumped=false`, `died@6205,1851`). Hoje o `leap` dispara por velocidade +
`jump_x`, sem exigir chão, igual ao `jump_x` do `jump_to`; o coyote time cobre.

## Spawns de debug por zona

Cada cena implementa `_zone_spawn(N)`. Além das zonas reais, vale criar spawn de debug
num ponto difícil — corta a iteração de minutos pra segundos:

| fase | zona | onde |
|---|---|---|
| 01 | 11 · 12 | base do shaft da Z4 · topo da Z4Foot5 |
| 04 | 6 | pé da torre do SubTank (Z2) |
| 05 | 1-5 | Z1 · base do shaft · topo/Z3 · Z4 · arena |
| 06 · 07 · 08 | 1-5 | uma por zona + arena |
| 09 | 1-8 | uma por sala do gauntlet |
| 10 · 11 | 1-3 / 1-2 | uma por zona |

> `?zone=N` só pula o caminho se o arquivo de path tiver o marcador
> `{"t": "zone", "n": N}` correspondente. Sem ele a cena spawna o player na zona N mas o
> bot começa do primeiro segmento — e vai andar de volta pro começo da fase.

## A regra das lajes

Vale pra toda laje sólida pendurada sobre uma passagem, e decidiu seis trechos nesta
bateria. Com o player de 80px e o pulo de 117,6px, uma laje de espessura E a H px acima
do piso:

| | condição | com E=32 (fases 01-08) | com E=64 (finais 09-11) |
|---|---|---|---|
| passa por baixo andando | H ≥ 80 + E | H ≥ 112 | H ≥ 144 |
| sobe em cima pulando | H ≤ 118 | H ≤ 118 | H ≤ 118 |

As duas faixas **nunca se tocam** com E=64 e quase não se tocam com E=32: entre 118 e
144 a laje não é nem passagem nem plataforma, é **parede**. Foi o que travou a Z1 da
fase 10 (lajes a 128px) e o que transformou os abismos da Z2 da 10 e da Z1 da 11 em
armadilha fechada — laje a 160px *sobre a boca* do poço: andar não dá (é vão), pular
bate na face de baixo depois de 16px, dash chega ~15px curto da borda oposta, e quem cai
não sai porque a própria laje tampa a saída do wall jump. Todas foram para 96px
(degrau) ou para fora do corredor de pulo.

E a laje de prêmio da fase 05, sobre plataforma deslizante, mostrou o caso pior: lá o
player nem escolhe, a plataforma o CARREGA pra debaixo da laje e ele é espremido pra
fora. Laje baixa sobre piso é obstáculo; sobre mecânica que carrega, é armadilha.

## Meça primeiro, depois escreva o caminho

As fases 06, 07 e 08 passaram **de primeira**, sem uma única calibração, porque o
caminho foi escrito a partir da saída da sonda em vez de da leitura do `_build_zoneN`.
As 03, 04 e 05 custaram de 4 a 12 execuções cada por terem sido escritas ao contrário.
A sonda roda em segundos; cada execução de fase custa minutos.

Duas ressalvas ao ler a sonda:

- ela roda **sem** `--bot=1`, então tudo que é condicionado ao bot aparece no estado de
  jogo normal: o `Z3_Gate` da fase 07 sai `SOLID` (no bot ele nasce aberto) e a
  `Z3_RubbleWall` da fase 08 aparece (no bot ela se apaga em `_ready`). Confira os
  guards do script da fase antes de concluir que algo bloqueia.
- vão é **ponta a ponta**, não de centro a centro: `x a..b` da primeira peça até `x a..b`
  da seguinte. A maioria dos enganos de calibração veio de comparar centros.

## Sonda de geometria

```bash
godot4 --headless --path . res://tests/bot/stage_geom.tscn -- --geom=05 --x=5500,6900
```

Despeja os retângulos de colisão reais da fase, ordenados por x
(`x a..b  y c..d  SOLID|AREA  nome`). É o que responde as perguntas que matam um
caminho de bot e que ler o `_build_zoneN` não responde: **tem piso aqui?** a parede
tapa a porta? qual o **vão real** entre duas plataformas (ponta a ponta, não de centro
a centro)? a laje passa na altura da cabeça? Use antes de calibrar, não depois de
morrer três vezes. Na fase 05 ela achou um shaft sem piso, uma porta selada e uma
saliência dentro do corredor de pulo.

## Alturas do player (todas medidas, não deduzidas)

Cápsula de raio 20 e altura 80, nó deslocado (0,42): o corpo ocupa `y+2 .. y+82`. Em pé
num piso de topo T, `global_position.y = T - 82` e a **cabeça fica em T-80**.

| | |
|---|---|
| pulo simples | 196px de alcance, 118px de altura, 0,98s de voo |
| dash-jump | 460 px/s → ~450px de alcance (mesma altura) |
| wall jump | sobe 127px (sem jump cut) |
| dentro de câmara de empuxo (700 vs 980) | queda líquida 280 px/s²: wall jump sobe ~446px |

Daí sai a regra que condenou a saliência do 1UP da fase 05: **uma laje sólida só deixa
passar um pulo se a face de baixo dela estiver acima de `topo_do_piso - 198`** (118 de
subida + 80 de corpo). Com 80px de corpo, 118px de pulo e uma laje de 32px sobram 6px
entre "caber embaixo em pé" e "alcançar o topo dela" — ou seja, laje baixa em cima de
plataforma é sempre armadilha.
