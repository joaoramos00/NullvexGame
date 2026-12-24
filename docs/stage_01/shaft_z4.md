# Stage 01 — Zona 4: o shaft vertical (medições)

Tudo aqui foi **medido em runtime** (sonda que instancia `stage_01.tscn`, espera dois
frames e imprime o rect global de cada `StaticBody2D`/`AnimatableBody2D`/`Area2D`), não
deduzido do script. Deduzir do `stage_01_scene.gd` deu errado três vezes — os offsets de
desenho e os `_z4_*` helpers não batem com a leitura ingênua dos arrays.

## Geometria (x 17300–17960, de baixo pra cima)

| y (topo..base) | x | nó | o que é |
|---|---|---|---|
| 2424..5824 | 17424..17872 | `Z4ShaftLava` | AREA — lava (parada sob o bot) |
| 2272..2400 | 17000..17872 | `Z4ShaftEntry` | piso de entrada do shaft |
| 2092..2208 | 17424..17872 | `Z4ChaseTrigger` | AREA |
| 2032..2160 | 16904..17508 | `Z4SecretFloor` | piso da sala secreta (entra no shaft até 17508) |
| 1952..2016 | 17808..17872 | `Z4Foot1` | saliência D (projeta 64) |
| 1900..2064 | 17360..17424 | `Z4Crack1` | parede E quebrável |
| 1817..1849 | 17520..17648 | `Z4WallPlat1SpikesHurt` | AREA — espinho sob a plat1 |
| 1760..1824 | 17424..17680 | `Z4WallPlat1` | **plat E** (projeta 256) |
| 1369..1401 | 17648..17776 | `Z4WallPlat2SpikesHurt` | AREA — espinho sob a plat2 |
| 1312..1376 | 17616..17872 | `Z4WallPlat2` | **plat D** |
| 1120..1184 | 17839..17879 | `Z4SpikeR2Hurt` | AREA — espinho na face D |
| 1056..1120 | 17808..17872 | `Z4Foot3` | saliência D (logo ACIMA do espinho R2) |
| 800..864 | 17424..17680 | `Z4WallPlat3` | **plat E** |
| 608..672 | 17412..17452 | `Z4SpikeL3Hurt` | AREA — espinho na face E |
| 544..608 | 17424..17488 | `Z4Foot4` | saliência E (logo ACIMA do espinho L3) |
| 409..441 | 17648..17776 | `Z4WallPlat4SpikesHurt` | AREA — espinho sob a plat4 |
| 352..416 | 17616..17872 | `Z4WallPlat4` | **plat D** |
| 160..224 | 17839..17879 | `Z4SpikeR3Hurt` | AREA — espinho na face D |
| 96..160 | 17808..17872 | `Z4Foot5` | saliência D (logo ACIMA do espinho R3) |
| 76..108 | 17528..17656 | `Z4Crumble1` | saliência que desmorona (sólida sob o bot) |
| -160..-96 | 17424..17680 | `Z4WallPlat5` | **plat E** |
| -352..-288 | 17808..17872 | `Z4Foot2` | saliência D |
| -420..-388 | 17584..17712 | `Z4Crumble2` | saliência que desmorona (sólida sob o bot) |
| -480..-280 | 17412..17452 | `Z4SpikeL4Hurt` | AREA — espinho ALTO (200px) na face E |
| -636..-476 | 17839..17879 | `Z4SpikeR4Hurt` | AREA — espinho (160px) na face D |
| -668..-636 | 17520..17872 | `Z4TopCap` | **teto** — fecha o shaft; a saída é só a boca |
| -1026..-636 | 17520..17584 | `Z4MouthWR` | parede D da boca (canal de 96px: x17424..17520) |
| -1074..-946 | 17360..17424 / 17520..17968 | `Z4PreL` / `Z4PreR` | piso do topo (topo -1074) |
| -1266..-1202 | 16800..17968 | `Z4TopCeil` | teto do topo |

Paredes do shaft: `Z4ShaftWR` x17872..17936 (y-636..2208) e `Z4SecretWR` x17360..17424
(y-1042..1900). **Interior = x17424..17872 (448px).**

Os espinhos **não têm gate de bot** (matam no debug). A lava (`rising_lava.gd`) e os
crumbles (`crumbling_ledge.gd`) têm: sob o bot a lava fica parada embaixo e os crumbles
ficam sólidos.

## Como se sobe

As plats projetam 256px pra dentro: **não dá pra passar por uma subindo colado na parede
dela** — nenhum chute de wall-jump limpa 256px, e a tira de espinhos pendurada na base
pune a tentativa. Cada plat/saliência se monta **pelo topo, vindo da parede oposta**, de
um agarre ACIMA dela. As saliências de 64px (`Z4Foot*`) existem como ponto de reagarre
logo acima de cada espinho de face.

## Números do movimento (p/ calibrar)

Caixa do player: `global_position.y + 2 .. +82`, meia-largura 20.
**Em pé num topo T ⇒ `y = T - 82`.** Colado na parede: centro x 17444 (E) ou 17852 (D).

Wall-jump COM dash (`WALL_JUMP_H_DASH` 460 px/s, `WALL_JUMP_V` -500, g 980), que é o
único que atravessa o vão:

| percurso | distância | tempo | Δy |
|---|---|---|---|
| parede → parede oposta | 408px | 0.887s | **−58** |
| parede → beirada interna da plat oposta (x17700 / 17596) | 152px | 0.330s | **−112** |

Ou seja: chutando de um agarre em `g`, o player chega na parede oposta com a caixa em
`g−56 .. g+24`. Pra **pousar em cima** de um alvo de topo T é preciso `g + 24 ≤ T`; se a
caixa cair dentro da faixa [T, T+64] ele agarra a FACE do alvo e escorrega (e se houver
espinho logo abaixo, morre). Mirar ALTO é seguro quando o espinho está ABAIXO do alvo
(o player desce colado na parede e a saliência segura a queda); é fatal quando o espinho
está acima (faces E acima da plat5 e D acima da Foot2).

`at_y` **não é uma altura livre**: o chute sai no primeiro AGARRE igual ou acima do
limiar, e os agarres sobem numa escada de ~131px (`WALL_JUMP_V` 500²/1960 = 127.5)
cuja origem depende de onde a subida começou. Medidos na face E saindo da plat1:
**1567 · 1435 · 1304 · 1173**. Ao mexer num `at_y`, escolha um AGARRE, não uma altura.

## Calibragem

```bash
godot4 --headless --path . -- --stage=01 --bot=1 --noenemies=1 --zone=11
```

`--zone=11` spawna na base do shaft (17500, 2120). Outras zonas úteis: `7` = meio do
shaft (17520, 1100), `5` = arena do boss. O bot imprime `BOT_SHOT:01:<label>` a cada
marco e `BOT_STUCK:<label>@x,y` (ou `BOT_STUCK:died@x,y`) onde parar.

## A regra que custou três runs: a plat da PRÓPRIA parede é um teto

Subindo uma face, o player fica DEBAixo da plat presa àquela mesma parede (elas projetam
256px). O chute de travessia sobe 127px antes de começar a cair — então **se o agarre de
lançamento estiver a menos de ~127px da base dessa plat, o player bate a cabeça nela**,
perde toda a velocidade vertical e atravessa o vão caindo em queda livre, chegando muito
mais baixo do que a conta ingênua prevê.

Medido na face esquerda sob a `Z4WallPlat3` (base 864), indo pra `Z4Foot3`:

| agarre | o que acontece | onde morre |
|---|---|---|
| 961 | bate na base da plat3 em x17485, cai livre | `died@17822,1132` |
| 903 | idem (bate antes ainda) | `died@17822,1132` — **a mesma morte** |
| 1092 | não bate, mas chega na FACE da Foot3 (1056-1120) | agarra a face, escorrega, espinho |

Ou seja: pra montar a `Z4Foot3` vindo da face esquerda o agarre de lançamento tem que
estar na **faixa (989, 1063]** — acima de 989 pra não bater na plat3, abaixo de 1063 pra
chegar na beirada da saliência (x17808, Δy −89) com os pés acima do topo 1056. São 74px
de janela contra uma escada de agarres de 131px: **a fase da escada importa**.

A fase é definida pelo **x de lançamento** na plat de baixo: ~3px de altura de agarre por
px de lançamento. Daí os `walk_to` do shaft terem x "estranhos" — e lembre que `walk_to`
completa com |dx| < `TOL` (24), então andando pra esquerda o player para em ~`x + 24`.

## Primitivas do bot criadas pra esse shaft

Todas em `tests/bot/stage_bot.gd`; cada uma existe por causa de uma morte medida.

| opção | segmento | o que faz / por que existe |
|---|---|---|
| `kick_on: N` | `wall_cross` | chuta no N-ésimo agarre. Critério preferido: a escada é determinística, enquanto `at_y` é peneira grosseira (1200 e 1300 caíam no mesmo agarre de 1173). |
| `regrab_y: Y` | `wall_cross` | agarre FORA da escada: depois do chute anterior o bot SOLTA o direcional, o player cai reto a ~120px da parede e só volta a encostar ao passar de `Y`. Sem isso a janela da plat3 (81px) era inalcançável. Altura do agarre ≈ `Y + 0.26·√(1960·(Y − apex)) + 59` (bateu na medição: apex 604, Y 660 → agarre 805). |
| `climb_plain: true` | `wall_cross` | os chutes da SUBIDA saem sem dash (60px de afastamento em vez de 120px); só o da travessia leva dash. Com dash, a subida da face acima da Foot4 batia na base da `Z4Crumble1` e a escada travava em 138. |
| `face_y: Y` | `wall_cross` | termina o cross AGARRADO na face do alvo, não em cima. A `Z4Foot4` não tem como ser montada por cima (ver abaixo). |
| `dash_launch: true` | `climb_to` | o pulo que sai DO CHÃO é dash-jump (460 px/s em vez de 200). Da `Z4Crumble2` o pulo simples chega na parede dentro da banda do `Z4SpikeL4` e morre. |
| `plain_above: Y` | `climb_to` | acima de `Y` os chutes saem sem dash. Sobe com dash (limpa a projeção de 64px das saliências) e monta o topo da última sem dash. |
| `exit_x: X` | `climb_to` | chegando acima do alvo, anda rumo a `X` em vez de seguir colado na parede — é a saída da chaminé da boca. |

Mais duas mudanças de comportamento, sem opção:

- **`climb_to` para de chutar quando já está acima do alvo** e só segura contra a parede
  (o wall slide desce 60px/s e a saliência segura a queda). Antes ele chutava de
  qualquer agarre e passava batido: agarrado em −441 com o topo da `Z4Foot2` 7px abaixo
  dos pés, o chute seguinte subia direto pra banda do `Z4SpikeR4` (morte em −566).
- **`climb_to` pula do chão também quando o player já está encostado na parede** (antes
  precisava de `leap`), que é o caso de quem começa o segmento em pé numa saliência.

Receita pra calibrar um `wall_cross` novo:

1. `const DBG_GRABS := true` em `tests/bot/stage_bot.gd` (imprime `DBG_GRAB #n x,y`,
   `DBG_CROSS #n x,y` e, no `climb_to`, `DBG_CLIMB grab/off x,y`).
2. Põe `kick_on` alto de propósito (99) + `at_y: -9999`: a subida estola sob a plat de
   cima e o `patience` encerra sozinho, imprimindo a escada inteira. **Cuidado**: só em
   face sem espinho acima E sem tira pendurada — sob a plat4 o estol morre na tira
   (409-441).
3. Escolhe o índice pela geometria (tabela no topo) e volta `DBG_GRABS := false`.

## A rota que o bot faz (validada ponta a ponta)

`--zone=11` = base do shaft · `--zone=12` = topo da `Z4Foot5` (calibrar a reta final).

| # | trecho | como | agarres medidos |
|---|---|---|---|
| 1 | entrada (2272) → **plat1** (E 1760) | `wall_cross kick_on 5 to left` | 2159 · 2116 · 1992 · 1861 · **1627** |
| 2 | plat1 → **plat2** (D 1312) | `wall_cross kick_on 3 to right` | 1669 · 1435 · **1304** |
| 3 | plat2 → **Foot3** (D 1056) | lança de ~17684 (walk_to 17660) + `kick_on 3 to right` | 1276 · 1144 · **1013** |
| 4 | Foot3 → **plat3** (E 800) | `kick_on 3 regrab_y 660 to left` | 965 · 731 · **805** (o 3º é fora da escada) |
| 5 | plat3 → **face da Foot4** (E 544) | `kick_on 2 to left face_y 560` | 703 · **572** |
| 6 | face da Foot4 → **topo da Foot4** | `climb_to y 462` (sem dash) | — |
| 7 | Foot4 → **Foot5** (D 96) | `kick_on 4 climb_plain to right` | 453 · 171 · 84 (face da Crumble1) · **40** |
| 8 | Foot5 → **Foot2** (D −352) | `walk_to 17860` + `climb_to dash plain_above −300` | 5 · −228 · −353 (face) → pousa em −434 |
| 9 | Foot2 → **Crumble2** (−420) | `jump_to x17648 jump_x 17820` | — |
| 10 | Crumble2 → **topo** (−1074) | `climb_to dash dash_launch exit_x 17700` | −623 · −682 · −748 · −807 · −873 · −932 · −998 · −1057 · −1123 → teto −1203 → pousa |

A **plat4 e a plat5 ficam de fora** de propósito: o bot verifica travessia, não visita
toda plataforma. Da plat4 não dá nem pra pular colado na parede (o `Z4SpikeR3`, 160-224,
pega o apex do pulo parado) e da plat5 a face esquerda acima é a banda de 200px do
`Z4SpikeL4` — as duas são descanso/rota alternativa, não degrau obrigatório.

### Por que montar o TOPO da Foot4 (passo 6) não é perfumaria

Pousar em cima da `Z4Foot5` (64px) exige chegar na parede direita com os pés acima do
topo 96, o que pede um agarre de lançamento em **(29, 72]** — acima de 29 pra não bater
na base da plat5 e abaixo de 72 pra não raspar. A fase da escada decide se existe degrau
nessa faixa, e ela depende de **onde a subida começa**:

| subida começa em | escada | serve? |
|---|---|---|
| face da Foot4 (472) | 472 · 380 · 248 · 117 | não — com 117 o player pousa raspando a beirada ESQUERDA da Foot5 (x~17781) e escorrega pra plat4 no segmento seguinte (medido 2x) |
| topo da Foot4 (462) | 453 · 171 · 84 · **40** | sim |

Desviar pela plat4 (256px, x de lançamento livre) parecia a saída, mas **não é**: pra
pousar nela vindo da parede esquerda o arco tem que botar os pés em 352 ANTES de encostar
na parede; errando isso o player chega na parede entre 96 e ~240 — dentro da banda do
`Z4SpikeR3` (160-224) — e morre (medido: `died@17822,172`). Duas chegadas anteriores
nessa faixa sobreviveram por acaso; não dá pra contar com isso.

### Os dois trechos que quase não fecham

- **plat2 → Foot3** (passo 3): janela de lançamento (989, 1063] — 74px contra escada de
  131px. A escada natural (1092 · 961) passava 29px abaixo e 28px acima; só mexendo no x
  de lançamento na plat2 ela cai dentro.
- **plat3 → Foot4** (passo 5): **não existe** agarre que pouse em cima da Foot4. Pousar
  exige lançar de ≤562 e todo arco saindo de ≤566 passa no apex dentro da tira de
  espinhos da plat4 (409-441). As duas faixas não se cruzam — daí o `face_y`.
