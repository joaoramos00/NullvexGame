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
toda. Fases verificadas ponta a ponta: **00, 01, 02, 03**.

## Segmentos

| segmento | o que faz | opções |
|---|---|---|
| `walk_to` | anda até o x | `land` (só completa pousado), `no_hop` (não pula ao esbarrar) |
| `dash_to` | avança com dash | `leap` + `jump_x` (dash-jump na beirada), `min_x` |
| `jump_to` | pula rumo a uma plataforma | `jump_x` (lança 1x nesse x), `max_y`, `min_x` |
| `climb_to` | sobe uma parede por wall-jump | `side`, `leap`, `dash`, `dash_launch`, `plain_above`, `exit_x` |
| `wall_cross` | sobe uma face e chuta pra outra | `to`, `kick_on`, `regrab_y`, `climb_plain`, `face_y`, `at_y`, `land_y` |
| `board` | embarca numa plataforma móvel | `plat`, `from_x`, `ride`, `min_dx`, `max_dx`, `toward` |
| `drop` · `wait` · `screenshot` · `zone` | descer, esperar, print de marco, marcador de zona | |

Todo segmento aceita `patience` (segundos até declarar `BOT_STUCK`). As opções de
`climb_to`/`wall_cross` e o porquê de cada uma estão em `docs/stage_01/shaft_z4.md`.

## Plataformas móveis

`moving_platform.gd` **congela** as plataformas durante o run do bot — o padrão valida o
layout, não o timing. Numa fase cujo abismo só se cruza montado isso a torna
intransponível (na 03 o vão de 1000px vira um salto de 440px, e o alcance de um
dash-jump subindo 48px é 398px). Por isso o bot liga `DebugBoot.bot_movplats` sozinho
quando o caminho da fase tem algum segmento `board`; aí elas andam.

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
