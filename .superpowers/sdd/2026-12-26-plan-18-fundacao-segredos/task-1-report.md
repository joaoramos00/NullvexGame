# Task 1 report - janela na Z2_WallR

Status: DONE_WITH_CONCERNS (bot da fase 05 REGRIDE)

Changes: stage_05_scene.gd - Z2_WallR (y32..832, cy432, h800) + Z2_WallR_Upper (y-384..-96, cy-240, h288); comentario da alcova reescrito.
New: tests/test_stage_05_armor.gd/.tscn (le RectangleShape2D reais da cena instanciada).

## Tests
- Step 2 (antes da correcao): FAIL so na asserção 1, 4 pass.
- Step 4: 5 passed, 0 failed, ALL TESTS PASSED.
- test_shaft_dims: ALL TESTS PASSED.

## Probe --geom=05 (real output)
x 4448..4512  y -800..-384  SOLID Shaft_Wall_R
x 4448..4512  y -384..-96   SOLID Z2_WallR_Upper
x 4448..4512  y 32..832     SOLID Z2_WallR
x 4480..4800  y -800..-608  SOLID z2_Floor_4480
x 4512..4640  y 0..32       SOLID Z2_ArmorLedge
=> sonda concorda com o teste aritmetico: nada em x4448..4512 y-96..32; ledge presente.

## Bot (--stage=05 --bot=1 --noenemies=1) - CONTRADIZ: FALHOU
Com a correcao: BOT_START, shots 00,01,02_z2_base, depois `BOT_STUCK:died@5025,1672`. Sem BOT_DONE, 0 SCRIPT ERROR.
Baseline (correcao stashada, mesma maquina): BOT_DONE com todos os shots ate 07_boss, zero BOT_STUCK.
Logo a regressao e causada por esta mudanca.
Causa provavel (nao confirmada no motor): tests/bot/paths/stage_05.gd l.40 usa climb_to y-870 side=right exit_x=4600; ao passar pela janela (y-96..32) o bot, que empurra para +x, sai pela janela, cai da Z2_ArmorLedge (ledge sem nada abaixo ate o kill plane) e morre em x~5025 y1672. Um jogador real pode igualmente sair e morrer; a janela e um caminho de queda fatal, nao um beco com volta.
Decisao necessaria: ajustar o caminho do bot (exit_x so apos passar y-384) ou desenhar a janela de modo que o bot nao a atravesse. NAO alterei o bot (fora do escopo geometria).
Logs: /tmp/claude-1000/s/422577113975/scratchpad/bot.log e bot_base.log

---
# Addendum - alcova espelhada para a parede ESQUERDA

Diagnostico corrigido pelo coordenador: nao e exit_x; e o `_press_dir` de `side:"right"` segurando a direita contra a face da subida; com furo, o bot sai. Segredo nao pode ficar na face obrigatoria.

Mudancas: Z2_WallL dividida (Z2_WallL y32..576; Z2_WallL_Upper y-384..-96); Z2_WallR restaurada inteira (-384..832); Z2_ArmorLedge cx 3936 (x3872..4000, y0); armadura em (3936,-40); comentario atualizado; teste espelhado + controle de WallR inteira.

Resultados:
- test_stage_05_armor: 6 passed, 0 failed.
- test_shaft_dims: ALL TESTS PASSED.
- --geom=05: Z2_ArmorLedge x3872..4000 y0..32; Z2_WallL x4000..4064 y32..576; Z2_WallL_Upper x4000..4064 y-384..-96; Shaft_Wall_L y-800..-384; Z2_WallR x4448..4512 y-384..832 (inteira). Sonda concorda com o teste; nada solido em x4000..4064 y-96..32.
- Bot: BOT_DONE presente, zero BOT_STUCK, zero SCRIPT ERROR (shots 00..07_boss). Log: scratchpad/bot_mirror.log
Nao medi no motor que o player de fato alcanca a armadura (so geometria + bot, que nao entra na alcova).

---
# Addendum 2 - faixa andavel (Z2_ArmorFoot) 
Mudancas: Z2_ArmorFoot (x4064..4192, top y32, _fixed_plat 32px); Z2_ArmorLedge top 32 (x3872..4000); armadura em (3936,-8); _Z2_ARMOR_ALCOVE_Y=32.
Testes: test_stage_05_armor 8/8; test_shaft_dims ALL TESTS PASSED; --geom=05: Z2_ArmorLedge 3872..4000 y32..64, Z2_ArmorFoot 4064..4192 y32..64, Z2_WallL 4000..4064 y32..576, Z2_WallL_Upper y-384..-96, Z2_WallR 4448..4512 y-384..832.
Bot: BOT_DONE, zero BOT_STUCK, zero SCRIPT ERROR (shots 00..07_boss).

## Medicao no motor (script de medicao: scratchpad/measure_final.gd; harness corrigido: feet offset real = 82, o "settle" original media 100/200 por causa do updraft)
Saida verbatim:
MEASURE: player=Nyxal pos inicial=200,718
MEASURE offset: y em repouso sobre piso y800 = 700 (feet_off=100)
MEASURE A_sobe_pulando_e_esquerda: fim=4084,95  x[4084..4200]  y_min=62  no_chao=false  na_saliencia=false
TRACE 0 x=4124 y=-50 vx=-200 floor=false
TRACE 15 x=4074 y=-50 vx=-200 floor=false
TRACE 30 x=4024 y=-50 vx=-200 floor=false
TRACE 45 x=4014 y=-50 vx=0 floor=true
TRACE 60 x=4014 y=-50 vx=0 floor=true
TRACE 75 x=4014 y=-50 vx=0 floor=true
TRACE 90 x=4014 y=-50 vx=0 floor=true
TRACE 105 x=4014 y=-50 vx=0 floor=true
MEASURE A2_do_foothold_para_esquerda: fim=4014,-50  x[4014..4128]  y_min=-50  no_chao=true  na_saliencia=false
TRACE 0 x=4300 y=-100 vx=0 floor=true
TRACE 15 x=4300 y=-100 vx=0 floor=true
TRACE 30 x=4300 y=-100 vx=0 floor=true
TRACE 45 x=159 y=717 vx=-200 floor=true
TRACE 60 x=109 y=717 vx=-200 floor=true
TRACE 75 x=59 y=717 vx=-200 floor=true
TRACE 90 x=9 y=717 vx=-200 floor=true
TRACE 105 x=-40 y=731 vx=-200 floor=false
TRACE 120 x=-90 y=800 vx=-200 floor=false
TRACE 135 x=-140 y=931 vx=-200 floor=false
MEASURE A3_desce_no_foothold_pela_direita: fim=-186,1108  x[-186..4300]  y_min=-100  no_chao=false  na_saliencia=false
TRACE 0 x=4036 y=-50 vx=-200 floor=true
TRACE 15 x=3986 y=-50 vx=-200 floor=true
TRACE 30 x=3936 y=-50 vx=-200 floor=true
TRACE 45 x=3886 y=-50 vx=-200 floor=true
MEASURE A2b_da_borda_da_parede_esq: fim=3839,-41  x[3839..4040]  y_min=-50  no_chao=false  na_saliencia=false
TRACE 0 x=3932 y=-50 vx=-200 floor=true
TRACE 15 x=3882 y=-50 vx=-200 floor=true
TRACE 30 x=3832 y=-36 vx=-200 floor=false
TRACE 45 x=3782 y=32 vx=-200 floor=false
MEASURE A2c_da_ledge_esq: fim=3735,152  x[3735..3936]  y_min=-50  no_chao=false  na_saliencia=false
TRACE 0 x=3939 y=-50 vx=200 floor=true
TRACE 15 x=3989 y=-50 vx=200 floor=true
TRACE 30 x=4039 y=-50 vx=200 floor=false
TRACE 45 x=4089 y=-50 vx=200 floor=false
TRACE 60 x=4139 y=-50 vx=200 floor=false
TRACE 75 x=4189 y=-50 vx=200 floor=false
TRACE 90 x=4239 y=-46 vx=200 floor=false
TRACE 105 x=4289 y=-40 vx=200 floor=false
MEASURE B_volta_da_saliencia: fim=4336,-33  x[3936..4336]  y_min=-50  no_chao=false  na_saliencia=false
MEASURE B2_volta_pulando: fim=4396,-761  x[3936..4427]  y_min=-761  no_chao=false  na_saliencia=false
MEASURE C_parede_fechada_y400: fim=4084,103  x[4084..4200]  y_min=62  no_chao=false  na_saliencia=false

## Leitura honesta
- CASO A (sobe pulando segurando esquerda) FALHA o criterio: termina em x4084,y95, no_chao=false, na_saliencia=false. O controle negativo C termina IGUAL (4084..4139, y~64-103). Aqui a causa e nova: o Z2_ArmorFoot (y32..64, x4064..4192) vira TETO para quem sobe colado na parede esquerda: o jogador fica preso EMBAIXO do foothold. Segurar esquerda subindo nunca pousa na saliencia; para entrar tem de subir pela direita do foothold (x>4192, 256px livres) e descer sobre ele — nao medi esse trajeto de forma conclusiva (A3 comecou em estado inconsistente e morreu). Nao iterei, conforme a regra.
- A2 (foothold -> esquerda) parou em x4014 sem colisao lateral: artefato de estado residual do caso A (wall cling). A2b, limpo, partindo de x4040 (topo da WallL) andou ate x3839 cruzando a juncao ledge/parede sem parar e caiu da ponta esquerda da ledge (x3872), como esperado.
- CASO 3 (B, em pe na ledge segurando direita, 120 frames): x3936 -> 4336 vivo; cruza a janela, a parede e o foothold e sai no shaft flutuando no updraft. Nao morre. (B anterior de 240 frames morria; foi o jogador andando ate o fim do shaft/updraft, nao soft-lock.)
- Conclusao: a janela agora e atravessavel (ledge<->foothold) e a ledge e uma saida viva; MAS a entrada a partir de uma subida normal nao esta provada, e o foothold bloqueia a subida colada na parede esquerda (nao bloqueou o bot, que sobe pela direita).

---

## Medições do CONTROLADOR (feitas depois do relatório acima)

Offset de pés confirmado: 82 (posição = topo_da_superfície − 82).

### Entrada na alcova — PROVADA
- **F** (sobe no meio do poço, PARA de pular acima de y32, deriva esquerda):
  para de pular com pés em −39 → **pousa em x3996, pés=31, chao=true, na Z2_ArmorLedge**.
- **G** (controle, mesma manobra em altura sem prateleira): morre, respawn em x196.
  Portanto F não é falso positivo.
- O caso A do implementador ("colado na parede, martelando pulo") não pousa em lugar
  nenhum por construção — a saliência ser teto para quem escala a face interna é
  irrelevante para a entrada pretendida, que é por cima.

### Atalho pela face EXTERNA da parede esquerda — CONFIRMADO, e é defeito
- **H** (da saliência, segurando esquerda = PARA FORA da parede): pés_min −89, deriva
  para x3220 e não chega a lugar nenhum. Direção errada de teste.
- **J** (da saliência, segurando direita = PARA DENTRO, agarra a face externa):
  **pés_min = −921**. O jogador escala a face externa da Z2_WallL_Upper + Shaft_Wall_L
  e passa do topo (−800).
- **I** (no topo da parede esquerda, x4030, pés −800, dash-jump para a direita):
  **CRUZOU** — pousa em x4505, pés −800, que é o piso de pouso (x4480..4800).
- Conclusão: existe rota paralela saliência → face externa → topo → dash-jump → piso de
  pouso, que pula o trecho obrigatório y−384..−800 do Plano 17. Ela não existia antes
  porque a saliência era inalcançável; foi o conserto que a abriu.

---
# Fix round 1 (atalho + testes)

Mudancas: Z2_WallL_Upper -> grupo no_wall_grab. Testes reescritos: ledge e foot por cobertura total (_solid_covers) + topo y32 via get_node; assert vazio mantem _solid_overlaps (comentario ajustado: 'algum solido toca'); a antiga assertion 7 (nao falhava sozinha) trocada por topo do foot/ledge + vao livre 256px (x4192..4448, y-384..32) + armadura em (3936,-8) + grupo no_wall_grab; cabecalho corrigido para parede ESQUERDA; pino no motor.

## Pino no motor - ressalva importante
Meu primeiro pino (da saliencia, segurando direita, pulando, 400f, pes>-384) deu -921 MESMO COM no_wall_grab: nao era o atalho, era o player entrando pela janela e subindo o shaft pelo caminho legitimo. Pino inutil como estava. Refeito: parte do apice de um pulo (x3958, pes -85) rente a face externa, direita + pulos 600f, mede o minimo dos pes so com x<4040. Controle (grupo comentado): -867 => FAIL. Com a correcao: -190 => PASS (> -384). A partida e artificial (jogador ja no ar); a rota completa ledge->apice->face nao foi reproduzida do chao com o meu padrao de input (a partir do chao ele entra pela janela). Reportar ao coordenador: se o dele partia do chao, o input dele difere do meu.

## Saidas
$ godot4 --headless --path . res://tests/test_stage_05_armor.tscn
PASS: janela: nenhum solido em x4000..4064 y-96..32
PASS: saliencia: Z2_ArmorLedge cobre inteira x3872..4000 y32..64
PASS: saliencia: topo em y32
PASS: contiguidade: borda direita da saliencia = face externa da janela (x4000)
PASS: WallL_Upper: solida de y-384 a y-96
PASS: WallL: solida de y32 a y576
PASS: Z2_ArmorFoot: cobre inteiro x4064..4192 y32..64
PASS: Z2_ArmorFoot: topo em y32 (faixa andavel com WallL e saliencia)
PASS: vao livre: 256px (x4192..4448) ao lado do apoio, y-384..32, sem solido
PASS: WallR inteira: solida de y-384 a y832 (face da subida)
PASS: armadura de Bracos em (3936,-8), 40px acima da saliencia
PASS: WallL_Upper no grupo no_wall_grab
MEASURE atalho: pes minimos com x<4040 = -190
PASS: motor: fora do shaft (x<4040) os pes nunca passam de y-384 (min -190)
13 passed, 0 failed
ALL TESTS PASSED
$ godot4 --headless --path . res://tests/test_shaft_dims.tscn
ALL TESTS PASSED
$ godot4 --headless --path . res://tests/bot/stage_geom.tscn -- --geom=05 | grep Armor|Wall
x 3872..4000  y 32..64  SOLID Z2_ArmorLedge
x 4000..4064  y 32..576  SOLID Z2_WallL
x 4000..4064  y -384..-96  SOLID Z2_WallL_Upper
x 4064..4192  y 32..64  SOLID Z2_ArmorFoot
x 4448..4512  y -384..832  SOLID Z2_WallR
x 10240..10304  y -1280..-1024  SOLID Boss_WallL_Top
x 11648..11712  y -1312..-800  SOLID Boss_WallR
Bot (godot4 --headless --path . -- --stage=05 --bot=1 --noenemies=1):
BOT_START
BOT_SHOT:05:00_spawn
BOT_SHOT:05:01_z1_fim
BOT_SHOT:05:02_z2_base
BOT_SHOT:05:03_z2_topo
BOT_SHOT:05:04_z3_slide1
BOT_SHOT:05:05_z3_slide3
BOT_SHOT:05:06_z3_fim
BOT_SHOT:05:07_boss
BOT_DONE
SCRIPT ERROR count: 0
