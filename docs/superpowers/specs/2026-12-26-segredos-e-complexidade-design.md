# Segredos e complexidade das fases — desenho

**Data:** 2026-12-26
**Estado:** proposto, aguardando aprovação

## Intenção e porquê

As fases do NullvexGame são travessias honestas mas rasas: entra, atravessa, luta com o
boss. Os Planos 16 e 17 deram a elas verticalidade obrigatória e um portão de habilidade
cada, resolvendo duas sensações que faltavam — escalar, e ver algo que ainda não dá para
alcançar. O que continua faltando é **descoberta**: a fase não guarda nada que o jogador
não saiba que está lá.

O dono pediu, nas palavras dele: deixar todas as fases "o mais complexo possível", com
"itens escondidos, caminhos ocultos", "paredes escondidas, parede que tem que quebrar com
algum poder, ou precisar de alguma armadura para pular mais alto", "algo beeeem megamanx".
E deu o teto na mesma frase: "não ser impossível, não ser um Hollow Knight ou algo do
gênero".

## Goals

- Toda fase de 01 a 08 esconde conteúdo que o jogador precisa **achar**, não só alcançar.
- Dois registros de segredo por fase, porque o dono pediu os dois ("pode ser em ambas"):
  um achável na **primeira passagem** por quem presta atenção, e um que exige **voltar**
  com um poder obtido em outra fase.
- Vocabulário do Mega Man X: parede que parece sólida, parede que só cede a um poder
  específico, altura que só o super pulo alcança.
- Achar tem de **valer**: o prêmio escondido é prêmio, não desvio decorativo.

## Non-goals

- Mapa, bússola, marcação de secret no HUD, contador de exploração.
- Interligação entre fases no molde metroidvania: cada fase segue fechada em si.
- Fases 00, 09, 10 e 11 — introdução e corredores de boss.
- **Arte.** O dono faz as sprites. Tudo aqui usa tilesets e placeholders existentes; onde
  arte nova for necessária, o plano aponta em vez de improvisar.

## Anti-goals (o que faria isto falhar mesmo "funcionando")

- **Caça ao pixel.** Segredo sem pista visual é segredo que se acha por acidente ou por
  guia. É o que separa "complexo" de "chato".
- **Repetir o portão de habilidade com outro nome.** As fases 03-08 já têm uma alcova de
  rocha dizendo "volte com a habilidade certa". Oito alcovas iguais deixam a fase mais
  longa sem ficar mais rica.
- **Sete escadas iguais, de novo.** O Plano 17 entregou quatro subidas distintas em sete, e
  a revisão final chamou o anti-goal de "metade satisfeito". Repetir o mesmo segredo oito
  vezes é o mesmo erro numa camada nova.
- **Quebrar o que foi verificado.** Os caminhos de bot das oito fases e os gates de
  dimensão e de alcova custaram caro. Segredo que trave o bot é regressão, não conteúdo.

## Restrições

### O que o toolkit já faz — e o que ele NÃO faz

Conferido no código, com caminho e linha:

| Peça | Onde | O que faz |
|------|------|-----------|
| Projétil carregado | `characters/ranged/player_charged.gd:37` | layer 8 (`player_attack`), que quebra `cracked_wall` e `rubble_wall` |
| Ondas de Terragor | `player_charged.gd:321` | `breaks_rubble = true` — derruba entulho de uma vez |
| Bloco de gelo (Cryovex) | `player_charged.gd:92-112` | `StaticBody2D` 128×64, `lifetime` 4s, layer 1 — degrau temporário real |
| Super pulo (Galerix) | `characters/ranged/zael.gd:450` | `velocity.y = TORNADO_LAUNCH_V` (−760) |
| Armadura de Pernas | `zael.gd:272-275` | anda no ar 0,6s — ~120px horizontais, **zero de altura** |
| Capacete | `zael.gd:511-514` | seta-radar para o nó mais próximo do grupo `"collectible"` |
| `SecretCover` | `stages/secret_cover.gd` | rocha desenhada SOBRE o interior do segredo |
| `AbilityGate` | `stages/ability_gate.gd:54-61` | **checa `source_id` do projétil** + habilidade desbloqueada |
| `RubbleWall` | `stages/stage_08/rubble_wall.gd` | N acertos de qualquer golpe; some sob o bot (l.35) |

**Correção de uma afirmação errada da primeira versão deste desenho.** Ela dizia que
nenhuma mecânica nova era necessária. É falso. `CrackedWall` mora em
`stages/stage_01/cracked_wall.gd` (não em `stages/`) e seu `can_break_from` (l.27-30) checa
**só** `GameManager.boss_abilities_unlocked.has("galerix")` — nunca lê o `source_id` do
projétil. Ou seja: uma vez o Galerix desbloqueado, qualquer acerto de layer 8 a abre,
inclusive um tiro comum, e ela só pode ser do Galerix. **"Parede que só cede a tal poder"
não existe como peça.** Quem checa `source_id` é o `AbilityGate`, que é portão, não parede.

### Métricas do jogador (medidas; o gate de dimensões as codifica)

- Pulo normal: sobe **117,6px**, alcance horizontal **196px**. Chute de parede: **127px**.
- **Super pulo (Galerix): ~295px.** Derivado de `TORNADO_LAUNCH_V` −760 contra
  `JUMP_VELOCITY` −480: a altura escala com o quadrado da velocidade, 117,6 × (760/480)².
- Armadura de Pernas: ~120px horizontais, **nenhum ganho de altura**.
- Bloco de gelo: degrau de 64px, por 4 segundos.
- Corpo **40×80**. Grade: topos ≡ 32 (mod 64); vão livre ≥ 192.

### Limites de verificação que moldam o desenho

- **O bot não ataca.** Só simula mover, pular e dash — por isso `rubble_wall.gd` se remove
  sob `DebugBoot.bot_enabled`. **Vinculante: nenhum segredo fica no caminho obrigatório**,
  porque o bot não abre nenhum. Todo segredo é opcional por construção, que é o que
  segredo deve ser. **Toda classe de parede nova se remove sob o bot, pelo mesmo motivo.**
- **O gate de dimensões não modela peça que some**: entulho, parede e bloco de gelo são
  invisíveis para ele.
- **O bot nunca coleta colectável** — nenhuma menção em `stage_bot.gd` nem nos caminhos.
  Por isso mover o coração de uma fase para trás de um segredo não ameaça caminho de bot.
- Na fase 08 este projeto já embarcou — e pegou na revisão — um entulho que comia o chute
  de parede: pés entre 328 e 384 subiam de 1 a 79px em vez de 131. Nem o bot nem o gate
  viam. **Regra: o que some sob o bot não pode sustentar nem bloquear travessia.**

## Abordagens consideradas

**A — Terceira camada sobre o esqueleto atual.** Caminho oculto com pista visual por fase,
usando as peças existentes; um prêmio migra para lá. Risco baixo.

**B — Moeda nova de recompensa.** Colectável novo e escondido, para que achar seja ganho e
não realocação. Mexe em `GameManager`, save e HUD.

**C — Rota bifurcada.** Forquilha real por fase. O mais ambicioso em desenho de nível e o
que mais ameaça os caminhos de bot verificados.

**Escolhido: A como espinha dorsal + a versão mínima de B.** C só onde a geometria da fase
já pedir, nunca como regra — aplicá-la às oito refaria oito caminhos de bot, custo alto num
projeto cujo desenvolvimento principal já fechou.

## Decisões do dono

1. **Os segredos de altura ficam no super pulo do Galerix**, não numa armadura. Eu havia
   oferecido dar ganho de altura à armadura de Pernas, que soa mais perto do pedido
   original, com a ressalva de que o gate de dimensões e as sete subidas verticais foram
   todos validados contra um pulo de 117,6px e precisariam de revalidação inteira. O dono
   escolheu o super pulo. **Nenhuma métrica do personagem muda neste trabalho.**
2. **A armadura de Braços é pré-requisito assumido da camada profunda.** Toda habilidade
   carregada exige Braços (`zael.gd:380`, custo 3 de munição), e Braços está na fase 05.
   Na prática: quem não fizer a 05 não abre segredo do registro 2. O dono aceitou isso em
   vez de espalhar chaves que dispensassem a armadura.
3. Os dois registros convivem — descoberta na primeira passagem **e** volta com poder.

## O desenho

### Duas peças novas (chamada minha — o desenho antigo as negava)

- **`stages/ability_wall.gd`** — parede com `required_ability`, no molde do `AbilityGate`:
  checa `source_id` do projétil **e** a habilidade desbloqueada. É o que torna possível
  "parede que só cede a tal poder". Some sob o bot.
- **`stages/brittle_wall.gd`** — promoção do `stages/stage_08/rubble_wall.gd` para peça
  compartilhada: N acertos de qualquer golpe, sem exigir habilidade. É o registro 1. Some
  sob o bot. Promover em vez de criar do zero porque a peça já existe e já é testada em
  fase embarcada; o `CrackedWall` da fase 01 fica como está, legado.

### Registro 1 — achável na primeira passagem

Pista visível, abre com tiro comum ou com um pulo que o jogador já dá. **Guarda o coração
da fase**, hoje à vista na rota principal.

### Registro 2 — exige voltar

Chaveado num poder de **outro** boss. Guarda o prêmio novo.

### O prêmio novo: `AMMO_CAP`

Um por fase, oito no jogo; cada um sobe em 1 a munição máxima de **todas** as habilidades
de boss. *Chamada minha.* As alternativas eram fragmento de coração (aritmética feia com
oito fases) e um segundo 1UP por fase (prêmio fraco). Casa com o tema: quem explora atira
mais.

**O encanamento é maior do que a primeira versão deste desenho dizia** ("um inteiro e um
campo de save" estava errado). Toca, de fato:

- `ABILITY_MAX_AMMO` é um `const` Dictionary lido em `unlock_ability`, `get_ability_ammo`,
  `refill_ability_ammo` e em `ui/pause_draw_panel.gd:282` (razão da barra) — **todos** têm
  de passar a ler máximo + bônus.
- Campo no `GameManager`, mais `reset`, `save_game` e `load_game` com default para saves
  antigos.
- **Lista por fase**, no molde de `collected_life_ups` — um inteiro simples deixaria o item
  recoletável a cada entrada, virando fazenda infinita.
- `Collectible`: valor 8 no enum, entrada em `COLORS`, `_collect`, `_already_collected`.
- `tests/test_ability_ammo.gd` fixa 8 e 15 no código e precisa acompanhar, mais um teste
  de ida e volta do save.

Estimativa honesta: 1 a 2 dias, não uma tarde.

### A pista visual é parte do segredo

Todo segredo tem pista legível antes de abrir: tile que destoa, rachadura, fresta por onde
se vê o interior, ou o `SecretCover` deixando uma quina exposta. Sem pista, é caça ao
pixel — anti-goal declarado.

O **Capacete** já é a rede de segurança: a seta-radar aponta para o colectável mais
próximo, segredos incluídos. É isso que sustenta o teto pedido.

### A grade por fase

Duas regras vinculantes, e **"vizinha na cadeia" quer dizer tanto a antecessora quanto a
sucessora** do boss da fase na cadeia de fraquezas (chamada minha — a cadeia é cíclica e o
termo era ambíguo):

1. A chave do registro 2 **nunca** é o poder do boss da própria fase.
2. Nenhuma fase repete o *tipo* de segredo de uma vizinha na cadeia, em nenhum registro.

Tipos do registro 1: parede frágil · piso falso · fresta no teto · alcova coberta.
Tipos do registro 2: altura (super pulo) · degrau de gelo · entulho à distância · parede de
habilidade.

| Fase | Boss | Registro 1 | Registro 2 | Chave do R2 |
|------|------|-----------|------------|-------------|
| 01 | Ignarath | fresta no teto | altura | Galerix |
| 02 | Cryovex | piso falso | entulho à distância | Terragor |
| 03 | Voltrix | parede frágil | degrau de gelo | Cryovex |
| 04 | Gravitus | alcova coberta | parede de habilidade | Umbraex |
| 05 | Galerix | piso falso | degrau de gelo | Cryovex |
| 06 | Umbraex | fresta no teto | parede de habilidade | Voltrix |
| 07 | Luxar | parede frágil | altura | Galerix |
| 08 | Terragor | alcova coberta | parede de habilidade | Gravitus |

Conferida contra as duas regras: nenhuma chave coincide com o boss da própria fase, e
nenhum par de vizinhas na cadeia repete tipo em nenhum dos registros. A distribuição ficou
em 2-2-2-2 nos dois registros. O construtor pode trocar atribuições **desde que as duas
regras continuem válidas** — a tabela é um ponto de partida verificado, não dogma.

**Orçamento de munição (chamada minha):** cada segredo do registro 2 tem um
`Collectible.Type.ABILITY_AMMO` acessível sem abrir o próprio segredo. A habilidade
carregada custa 3, Terragor tem 8 no máximo (duas usadas), e o bloco de gelo dura 4s —
sem munição por perto, errar a tentativa manda o jogador refazer a fase.

### Conserto que entra primeiro: a armadura de Braços da fase 05

A fase 05 tem, em conteúdo embarcado, uma armadura de Braços **incoletável**. A
`Z2_ArmorLedge` (x4512..4640, y0..32) é a única forma sólida da sua coluna, e a `Z2_WallR`
é sólida de y832 a y−384 sem abertura. Medido na engine: uma queda da borda do piso de
pouso chega ~560px curta, e um jogador posto nela sobe só até y−609 — a face de baixo do
`z2_Floor_4480` — e precisa morrer para sair. O comentário do código dizia que a alcova era
"acessível saindo um pouco do fluxo principal do updraft": ela foi desenhada e nunca
conectada.

Entra primeiro porque Braços destrava todas as habilidades carregadas, que são a chave do
registro 2 inteiro, e o dono acabou de aceitá-la como pré-requisito. Depender dela antes de
consertá-la seria embarcar um jogo sem camada profunda nenhuma.

**A correção:** janela de 2 tiles na `Z2_WallR` na altura da saliência — a parede de baixo
passa a terminar em y32, a de cima a começar em y−96, pela largura inteira da parede
(x4448..4512; *chamada minha*, o desenho anterior não dizia a extensão horizontal). A
câmara de empuxo é de baixa gravidade (força 700 contra gravidade 980,
`stages/stage_04/lift_zone.gd`), então o jogador flutua até a altura em vez de ser
arremessado além dela. A volta é de graça: saindo para a esquerda ele cai dentro do shaft,
onde o empuxo retoma. A subida obrigatória (−384 a −800) fica acima da janela — nenhum
atalho novo nasce.

### Como cada segredo se prova (chamada minha — o desenho anterior não dizia)

"Medição direcionada" não era método. O que vale:

- **A sonda de geometria** (`godot4 --headless --path . res://tests/bot/stage_geom.tscn --
  --geom=NN`) enxerga as peças que somem sob o bot. É ela que prova que o interior do
  segredo existe, tem o vão livre e não é selado.
- **Escapabilidade** do interior de todo segredo, no molde de `tests/test_secret_alcove.gd`
  (corpo 80px, pulo 117,6px), lida da tabela da própria fase. Nenhum segredo pode virar
  soft-lock — a fase 02 já embarcou dois.
- **Alcance da chave**, por fase e por segredo: que o super pulo de 295px chega ao lábio,
  que o degrau de gelo de 64px fecha o vão, que a onda de Terragor alcança o entulho pelo
  chão. Medido no motor, como o entulho da fase 08 foi.
- **O bot** prova só uma coisa, e é a que importa para regressão: que a rota principal
  segue atravessável apesar dos segredos. `BOT_DONE`, zero `BOT_STUCK`, zero
  `SCRIPT ERROR`, serial e com a máquina ociosa.

## Tamanho e ordem

Isto é um projeto, não um ajuste. Quebrado em três planos, cada um entregando algo que
funciona sozinho:

1. **Fundação** — conserto da fase 05, `ability_wall.gd`, `brittle_wall.gd`, encanamento do
   `AMMO_CAP` com testes. Nada de conteúdo de fase ainda.
2. **Registro 1** nas oito fases — pista, geometria, coração migrado.
3. **Registro 2** nas oito fases — chave, geometria, `AMMO_CAP`, munição por perto.

## O que fica para quem constrói

- Onde exatamente cada segredo fica dentro de cada fase, respeitando grade, regra das lajes
  e vão livre ≥ 192. A tabela diz o tipo e a chave, não a coordenada.
- O desenho de cada pista visual com os tilesets existentes.
- Onde arte nova for necessária, apontar para o dono.
