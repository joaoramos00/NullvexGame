# Verticalidade e portões de habilidade nas fases 02-08

**Data:** 2026-12-25
**Estado:** desenho — aguardando aprovação

---

## Intenção e porquê

As sete fases elementais (02 a 08) não parecem Mega Man X. O dono do projeto
nomeou duas ausências concretas: a sensação de **escalar** e a de **não
conseguir pegar uma coisa e precisar voltar depois**. Este desenho cobre
exatamente essas duas e mais nada.

As duas ausências foram medidas, não supostas:

- **Escalar.** As sete fases são uma fita plana em `FLOOR_Y` 800, com três
  zonas lado a lado. Só a fase 01 tem shaft. O wall grab e o wall jump da
  Nyxal estão implementados e as fases 02-08 nunca pedem nenhum dos dois.
  Travessia por fase: 2 a 10 manobras (pulo/dash/escalada), contra 39 da
  fase 01. A fase 07 não tem um vão sequer — piso contínuo do spawn à arena.
- **Voltar depois.** O laço existe e funciona, mas de forma esparsa e
  inconsistente. Hoje há **quatro** portões no jogo inteiro: a
  `cracked_wall` da fase 01 (exige Galerix), e três usando o `ice_gate`
  como script genérico — `Z2_IgnarathGate` e `Z4_LuxarGate` na fase 02, e
  `Z1_VoltrixGate` na fase 04 (alcova secreta, `stage_04_scene.gd:409`).
  As fases 03, 05, 06, 07 e 08 não têm nenhum: tudo é alcançável na
  primeira visita. Na fase 02 os três colectáveis estão em `y=700` — todos
  sobre a linha de caminhada. Ou seja: **metade do `AbilityGate` proposto
  aqui já existe** (o `ice_gate` já é usado como peça genérica por outra
  fase); falta generalizar, dar regra e aplicar.

O mecanismo central, portanto, já está construído. O trabalho é generalizá-lo
e aplicá-lo.

---

## Objetivos

1. Cada fase de 02 a 08 ganha **uma seção vertical no caminho principal**,
   que exige wall grab e wall jump para ser vencida. No caminho, não como
   desvio: é o que garante que escalar vire parte de jogar a fase.
2. Cada fase de 02 a 08 ganha **um portão de habilidade em outro ponto da
   fase**, que esconde um prêmio e só abre com a habilidade de outro boss,
   criando motivo real para revisitar. Separado do shaft de propósito —
   ver Decisões do dono do projeto, item 1.
3. As duas coisas viram **peças reutilizáveis** com `@export`, no molde do
   `CorridorSection`, para que fase futura as ganhe de graça.
4. As doze fases continuam atravessáveis ponta a ponta pelo StageBot.

## Não-objetivos

- **Miniboss no meio da fase.** Falta sprite em seis das sete (só a 02 tem
  `enemy_ice_miniboss`). É obra de PixelLab, não de layout — fase própria.
- **Veículo, ride armor ou trecho de perseguição.** Assinatura do X4,
  sistema novo inteiro.
- **Reestruturar a topologia das zonas.** As três zonas seguem lado a lado;
  a seção vertical entra *dentro* de uma zona existente.
- **Mexer em inimigos.** Cada fase já tem 9-10 tipos próprios; o problema
  medido é de travessia, não de combate.
- **Fases 00, 01 e 09-11.** Fora do escopo.
- **Gimmick que redesenha a fase** (gelo, nevasca, trilho, feixe de luz
  passarem a ser o caminho em vez de perigo ao lado). É a terceira ausência
  da lista do X e fica para um desenho seguinte.

## Anti-objetivos

Qualquer um destes torna o trabalho um fracasso mesmo que funcione:

- **Trancar o caminho do boss.** Portão esconde prêmio. Nunca saída, nunca
  checkpoint, nunca a arena.
- **Deixar o jogador sem como progredir.** As fases 01-08 abrem em qualquer
  ordem, e a Nyxal pode chegar sem nenhuma armadura.
- **Quebrar a verificação do bot.** Hoje as doze fases fecham com
  `BOT_DONE`. Qualquer seção nova nasce com caminho de bot junto.
- **Sete shafts iguais.** Se as seções verticais saírem como a mesma
  escada repetida sete vezes, o trabalho não cumpriu o objetivo.

---

## Restrições (medidas nesta sessão)

Números do `character_base.gd`, todos verificados em execução:

| Grandeza | Valor |
|---|---|
| Pulo parado | 196px de alcance, 117,6px de altura, 0,98s |
| Dash-pulo | ~450px de alcance, mesma altura |
| Wall jump | sobe 127px |
| Corpo do player | ocupa `y+2 … y+82`; em pé sobre piso de topo T → `global_position.y = T−82`, cabeça em T−80 |
| Plano de morte | `KILL_Y` 1500 |

**A regra das lajes.** Para uma laje de espessura E pairando H px acima do
piso: passar por baixo exige `H ≥ 80 + E`; subir nela exige `H ≤ 118`. Com
E=32 as faixas mal se tocam; **com E=64 nunca se tocam** — entre 118 e 144
a laje não é nem passagem nem plataforma, é parede. Esta regra já custou um
defeito em cada uma das fases 10 e 11.

**Grade.** Todo topo ≡ 32 (mod 64), como no shaft da fase 01: as células de
junção caem exatas na grade da parede.

**Arte.** Cada uma das sete fases já tem `Stage_0XT_z4.png`, hoje usado só
na sala do boss. A seção vertical reusa o tileset da zona em que nasce —
nenhuma arte nova é necessária.

**Habilidade sem armadura.** Verificado em `zael.gd:_handle_special`: sem a
armadura de braços, um toque em Z ainda dispara `_use_special_ability()`,
ou seja, a versão fraca da habilidade do boss. Portão que exige habilidade é
portanto abrível por um jogador sem nenhuma armadura — não há impasse.

---

## Abordagens consideradas

**A — Enxerto cirúrgico.** Abrir o shaft e o portão na mão em cada fase,
copiando as peças das fases 01 e 02. Sete edições isoladas, risco baixo.
Descartada: copiar na mão sete vezes sai desigual, e o shaft da fase 01
provou que a calibragem mora nos detalhes (cada ±32px exige revalidação).

**B — Peças reutilizáveis, fase piloto, depois as outras seis.** ← escolhida
Construir `ShaftSection` e `AbilityGate` no molde do `CorridorSection`,
aplicar só na fase 03, revisar, e então rodar nas seis restantes com a forma
aprovada. Custo adiantado maior; as seis saem baratas e com a mesma
qualidade. É como o projeto já funciona (seção reutilizável + uma skill por
elemento).

**C — Reestruturar o layout das zonas.** Fazer uma das três zonas de cada
fase *ser* vertical. O mais fiel ao X e o mais caro: mexe em corredor,
câmera, checkpoint e desenho de tileset por fase — exatamente o que já se
mostrou frágil.

**Escolhida: B**, pelo dono do projeto.

---

## O que será construído

### 1. `ShaftSection` (`stages/shaft_section.gd`)

`Node2D` com `class_name`, no molde do `CorridorSection`: geometria por
`@export`, colisão montada em `_build_collision()`, desenho próprio em
`_draw()`, e sinais para a fase conectar.

A gramática vem do shaft da fase 01, que já é um nível vertical projetado e
testado. Vira `@export`:

| Export | O que é |
|---|---|
| `shaft_rect` | corpo do shaft (interior = largura entre as faces) |
| `mouth_rect` | boca de saída no topo |
| `wall_plats` | pisos de `plat_depth`×32 presos alternadamente às paredes — o zigue-zague que faz subir em S, deixando vão de 192px (= alcance de pulo) no lado oposto |
| `footholds` | saliências agarráveis de respiro |
| `spikes` | faixas instant-kill nas faces, que negam a parede errada |
| `crumbles` | pousos transitórios (desmoronam após o pouso) |
| `tileset` | textura da zona |

Sinais, no mesmo espírito do `CorridorSection`:
`camera_lock_requested`, `checkpoint_triggered`, `player_reached_top`.

A pressão de tempo da fase 01 (lava subindo) **não** entra na peça: é
temática do fogo. Fase que quiser pressão própria liga a sua.

### 2. `AbilityGate` (`stages/ability_gate.gd`)

Generalização do `ice_gate`. `StaticBody2D` com `HitDetector` (Area2D),
`@export var required_ability: String`, sinal `gate_destroyed`, e o mesmo
`queue_free()` sob `DebugBoot.bot_enabled` que o `ice_gate` já faz — é o que
mantém a verificação de travessia do bot funcionando.

Diferença em relação ao `ice_gate`: o portão exige **ter a habilidade
desbloqueada e ser atingido pelo projétil daquela habilidade**, não um tiro
qualquer (ver Decisões).

### 3. A regra do portão

**Toda fase tem pelo menos um portão exigindo a habilidade à qual o boss
daquela fase é fraco. Portões extras podem exigir qualquer outra
habilidade.** A corrente de fraquezas já existe no jogo, e os dois portões já
construídos já a seguem: a `cracked_wall` da fase 01 (Ignarath) exige
Galerix, e o `ice_gate` da fase 02 (Cryovex) exige Ignarath. A regra não
inventa nada — ela generaliza o que já está lá.

| Fase | Boss | Habilidade exigida | Vem da fase | Estado hoje |
|---|---|---|---|---|
| 01 | Ignarath | Galerix | 05 | *(já existe)* |
| 02 | Cryovex | Ignarath | 01 | *(já existe, mais um 2º portão de Luxar — ver questão em aberto)* |
| 03 | Voltrix | Terragor | 08 | — |
| 04 | Gravitus | Luxar | 07 | *(já tem portão de Voltrix — ver questão em aberto)* |
| 05 | Galerix | Gravitus | 04 | — |
| 06 | Umbraex | Voltrix | 03 | — |
| 07 | Luxar | Umbraex | 06 | — |
| 08 | Terragor | Cryovex | 02 | — |

A corrente fecha num ciclo único de oito. Como portão nunca tranca caminho
de boss, **não existe impasse por construção**: qualquer que seja a fase que
o jogador vença primeiro, ela abre o portão da fase anterior no ciclo, e
vencer as oito abre as oito. O efeito é o laço de revisita do X, e de
quebra o jogador aprende a corrente de fraquezas por outro caminho.

### 4. Munição de habilidade

Duas mudanças fora de layout, em `GameManager`:

- `refill_ability_ammo` passa a ser chamado **ao entrar em fase**, para toda
  habilidade desbloqueada.
- **Tipo novo de colectável** que recarrega munição, somado ao enum de
  `Collectible.Type`, com sprite placeholder até a arte via PixelLab.

Sem isso o portão é inabrível em definitivo para quem gastou a munição, o
que viola o anti-objetivo "deixar o jogador sem como progredir". Ver
Decisões do dono do projeto, item 3.

### 5. Fase piloto

**Fase 03 (Voltrix).** Escolhida por ser a mais magra do molde — 570 linhas,
86 formas, 8 manobras — e por não depender de mecânica de montaria (as fases
03, 04 e 05 giram em torno de trilho, câmara de empuxo e plataforma
deslizante; a 03 é a de gimmick mais simples). Se a forma funciona nela,
funciona nas outras seis.

---

## Decisões minhas (marcadas como minhas, não aprovadas)

1. **O portão exige o projétil certo, não um tiro qualquer.** O `ice_gate`
   atual abre com qualquer tiro desde que a habilidade esteja desbloqueada.
   Isso é mais frouxo que o X, onde é preciso *trocar de arma e usar*. O
   encanamento parcial existe (`PlayerCharged.hit` já passa `source_id`, e
   há um script de projétil por habilidade). Como o pedido foi justamente
   "falta coisa do X", vou de exigir o projétil daquela habilidade. Se o
   reconhecimento do projétil sair caro na implementação, caio para a
   semântica atual e aviso.
2. **A pressão de tempo não entra no `ShaftSection`.** Lava subindo é
   temática do fogo; a peça fica neutra.
3. **Teste de dimensões por shaft**, no molde do `test_z4_shaft_dims` que já
   protege o shaft da fase 01. Sem isso, um ±32px futuro quebra a subida em
   silêncio.
4. **O prêmio atrás do portão é o melhor opcional da fase**: o sub-tank onde
   existe (02, 04, 06, 08), o 1UP onde não existe (03, 05, 07). Nunca a peça
   de armadura nem o tipo de tiro — esses são progressão, e trancá-los atrás
   de outra fase aperta demais um jogador que chegou sem armadura.

5. **O bot escala; a peça não ganha bypass.** Portão pode sumir sob
   `DebugBoot.bot_enabled` porque não é travessia; shaft não pode. Shaft que
   o bot pula é shaft que ninguém verificou — e os sete defeitos de layout
   achados nesta sessão estavam exatamente nos lugares nunca percorridos
   (fases 05, 09, 10 e 11). A subida da fase 01 custou ~20 segmentos
   calibrados na mão, mas aquilo foi antes da sonda de geometria: depois
   dela, as fases 06, 07 e 08 passaram de primeira. O custo hoje é outro.
6. **A subida é para cima, atravessando o teto.** Imposto pelo pedido — a
   ausência nomeada foi "a sensação de escalar". O teto de colisão das sete
   fases (`_CEILxx_SEGS`) também é a fonte do desenho por marching-squares,
   então o `ShaftSection` expõe o vão (`ceiling_gap`) que a fase abre na
   própria tabela: a peça desenha o shaft, a fase segue desenhando o teto
   dela. Descer está descartado: esbarra no `KILL_Y` 1500 e nas faces de
   vidro `no_wall_grab` que já ocupam os abismos.
7. **Espinho obedece ao contrato de perigo da própria fase.** Na fase 03 os
   perigos doem e não matam; na 02 já existe espinho de gelo instant-kill.
   Onde a fase não mata, o elemento letal do shaft é a queda, não o espinho.
   Isso preserva a identidade de cada fase e evita que a seção nova mude a
   dificuldade percebida por baixo do pano.
8. **A peça é dona do modo-shaft da câmera.** Cria ela mesma a Area2D de
   entrada/saída e emite `shaft_mode_requested`, em vez de cada fase ligar
   `CameraController.set_shaft_mode()` na mão como a fase 01 faz.
9. **O prêmio é o colectável que já existe, movido para trás do portão** —
   não um novo. Acrescentar infla os totais de opcionais e mexe em
   `GameManager.collected_life_ups` e na contagem do save; mover não mexe em
   nada disso. O efeito colateral é deliberado: aquele opcional deixa de ser
   pegável na primeira visita, que é o ponto.

---

## Decisões do dono do projeto

Levantadas pela revisão do desenho e respondidas em 2026-12-25.

### 1. Shaft e portão são coisas separadas

A seção vertical entra no **caminho principal** de cada fase — sobe e desce
do outro lado — e o portão de habilidade guarda o prêmio em **outro ponto**
da fase.

Esta é a decisão mais estrutural do desenho, e ela existe porque as duas
ausências eram independentes: acoplar as duas faz uma anular a outra. Se o
portão selasse a boca do shaft, ninguém escalaria na primeira visita e a
escalada viraria conteúdo de revisita; se o shaft fosse o desvio do prêmio,
quem não quisesse o prêmio nunca escalaria e seis das sete fases
continuariam planas na prática.

Consequência assumida: o fluxo horizontal de cada fase precisa ser
recortado para a subida entrar — checkpoint, teto, corredor e caminho de
bot de cada uma das sete.

### 2. Os portões que já existem ficam como estão; a regra é um mínimo

**Toda fase passa a ter pelo menos um portão chaveado na fraqueza do seu
boss. Portões extras podem exigir qualquer outra habilidade.**

Portanto o `Z4_LuxarGate` da fase 02 e o `Z1_VoltrixGate` da fase 04 ficam
onde estão e como estão; a fase 04 ganha um segundo portão, de Luxar, e
passa a ter dois. Nada de conteúdo pronto é desfeito, e fase com vários
segredos é fiel ao Mega Man X. O preço aceito é que a corrente de fraquezas
fica menos legível como lição.

### 3. Munição: recarga ao entrar na fase **e** pickup nas fases

As duas coisas, não uma:

- **Recarga ao entrar na fase** — toda munição de habilidade volta cheia a
  cada entrada. Resolve o impasse do portão e o problema maior que ele
  revelou: hoje habilidade é recurso de uso único, sem nenhuma forma de
  recuperar. Mexe em `GameManager`, não em layout.
- **Pickup de munição** — colectável novo que recarrega habilidade,
  espalhado pelas fases. É o que o X faz de verdade.

O pickup traz uma dependência de arte (sprite novo, via PixelLab) que o
resto do trabalho não tem. Para não travar o layout, ele entra com
placeholder e a arte vem depois — mesma ordem que o projeto já usou em
outras peças.

---

## O que fica para quem implementa

- **O recorte do fluxo horizontal de cada fase** para a subida obrigatória
  entrar: onde o teto abre, onde o checkpoint passa a ficar, e como a
  descida do outro lado reencontra a linha da zona. É o item mais pesado do
  trabalho e sai da decisão 1.
- Coordenadas de cada seção vertical: em que zona de cada fase ela nasce,
  altura, e onde o prêmio trancado fica. O desenho fixa a gramática e as
  regras de grade e de laje; a medição por fase sai da sonda de geometria
  (`tests/bot/stage_geom.tscn`), **antes** de escrever o caminho do bot.
- Como cada shaft difere dos outros seis (anti-objetivo "sete escadas
  iguais"): combinação de baffle, saliência, espinho e crumble, e qual
  perigo da própria fase entra no shaft.
- Atualização do caminho de bot de cada fase (`tests/bot/paths/stage_NN.gd`)
  com o segmento `climb_to` da seção nova.
- Quantos pickups de munição por fase e onde, e o balanceamento disso.
- Skill `new-shaft` no molde de `new-corridor` e `new-foothold`, mais a
  entrada das peças novas no `CLAUDE.md` e no `GAME_CONTEXT.md`.
