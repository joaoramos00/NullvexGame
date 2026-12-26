# SDD ledger — plan: docs/superpowers/plans/2026-12-26-plan-18-fundacao-segredos.md
Spec: docs/superpowers/specs/2026-12-26-segredos-e-complexidade-design.md (lido)
Branch: claude/fundacao-segredos, base master 42ab5140

## Pre-flight scan

### Pares que compartilham arquivo ou interface
| Par | Produz / consome | Achado |
|-----|------------------|--------|
| T1 ↔ T2 | nenhum arquivo em comum | limpo |
| T1 ↔ T3 | nenhum arquivo em comum | limpo |
| T1 ↔ T4 | nenhum arquivo em comum | limpo |
| T2 ↔ T3 | duas classes de parede em `stages/`, arquivos distintos; grupos distintos ("ability_wall" vs "rubble_wall") | limpo |
| T2 ↔ T4 | AbilityWall lê `GameManager.boss_abilities_unlocked`; T4 mexe em munição, não nesse campo | limpo |
| T3 ↔ T4 | T3 preserva o grupo "rubble_wall" que `player_charged.gd:337` lê; T4 não toca esse arquivo | limpo |

### Consistência interna de cada tarefa
| Tarefa | Teste × código que ela mesma especifica | Achado |
|--------|------------------------------------------|--------|
| T1 | janela y−96..32; blocos topo 32/base 832 e topo −384/base −96; grade: 32 e −96 ambos ≡32 (mod 64) | consistente; números fecham |
| T2 | teste chama `try_destroy` 3× esperando false,false,true, mas o `AbilityGate` de referência destrói e devolve true no 1º acerto válido | **CONFLITO** — contrato ambíguo |
| T2, T3 | ambos afirmam `is_queued_for_deletion()` logo após `_ready` sob bot, mas a remoção é `call_deferred` | **DEFEITO** — asserção corre antes do deferred |
| T3 | teste chama `_on_hit` (privado) em vez de montar projétil real | aceito: montar projétil de verdade exigiria a cena inteira do player |
| T4 | caso "save antigo" exige um save SEM os campos novos; o plano não diz como fabricá-lo | **LACUNA** |

### Rulings
Ruling: `AbilityWall.try_destroy(source_id) -> bool` devolve true SÓ quando a parede abre de fato (acerto final); acerto válido que não chega a `hits_required` devolve false — com o default `hits_required = 1` o comportamento fica idêntico ao do `AbilityGate` — porque o teste do plano exige false,false,true e um bool que significasse "acerto aceito" tornaria as duas primeiras asserções impossíveis — se errado, custa renomear o retorno numa classe ainda sem consumidor.
Ruling: as asserções de remoção sob o bot (T2 e T3) esperam um frame (`await get_tree().process_frame`) antes de `is_queued_for_deletion()`, porque `call_deferred("queue_free")` ainda não rodou ao fim de `_ready` — sem isso o teste passaria verde por motivo errado em T2 e falharia em T3 — se errado, custa um await a mais num teste.
Ruling: o caso "save antigo" de T4 grava no caminho de save um dicionário que OMITE `ammo_cap_bonus` e `collected_ammo_caps` e então chama `load_game()`, em vez de depender de um save real antigo — porque o plano pede a garantia de default e não existe save legado no repositório — se errado, o teste cobre o default mas não um arquivo real de versão anterior.
Ruling: os números de linha do brief de T1 (`:427-432`, "l.443-447") deslocam assim que a parede vira dois blocos; o implementador localiza por conteúdo, não por linha — se errado, custa uma busca.

## Execução
Task 1: despachada (BASE 42ab5140), implementador sonnet, briefs 2-4 extraídos.
Task 1: implementador reportou DONE_WITH_CONCERNS (commit 072947c5) — janela aberta e provada pela sonda, mas o bot da fase 05 morre em 5025,1672.
  Causa que EU verifiquei (a do implementador estava errada): `exit_x` só age quando `y <= ty` (-870), então não é ele. É o `_press_dir(dir)` do `_do_climb_to`: side "right" segura a direita durante a subida inteira. Com a parede fechada era inócuo; com a janela o bot sai andando, cruza a Z2_ArmorLedge (x4512..4640) e cai além de x4640.
  Sonda --geom=05 pós-fix: janela confirmada (Z2_WallR_Upper y-384..-96, Z2_WallR y32..832, nada entre), Z2_ArmorLedge intacta, Z2_WallL x4000..4064 y-384..576, nada sólido a x<4000 em y0.
Ruling: a alcova da armadura ESPELHA para a parede esquerda (janela em Z2_WallL y-96..32; saliência x3872..4000 topo y0; armadura em (3936,-40)) — porque o spec proíbe segredo na rota obrigatória e a parede DIREITA é a face que a subida obrigatória escala, enquanto o bot (side "right") nunca toca a esquerda; corrigir o `climb_to` para tolerar buraco na face escalada seria cirurgia em infraestrutura de oito fases e esconderia a violação em vez de curá-la — se errado, custa espelhar de volta e aí sim mexer no caminho do bot.
Task 1 (rodada 2): implementador reportou DONE com o espelho (946b2351) — testes e bot verdes, mas ressalvou que a alcance era provada só por geometria.
  EU dirigi a Nyxal de verdade (script em measure_armor_reach.gd.txt, removido de tests/): a janela NÃO funciona.
  - A (sobe pulando + esquerda): termina x4084, y_min -545 — passa RETO pela janela, escalando a face interna.
  - C (controle, parede fechada): x4084 também. A janela é INDISTINGUÍVEL de parede sólida para quem sobe.
  - B (em pé na saliência, direita): morre e respawna em x200.
  Diagnóstico: num poço de 384px sem piso, buraco de 128px não é entrada — falta superfície pisável NA ALTURA da janela, dentro do poço, de onde dar o passo lateral. Isso vale igual no lado direito; o espelho não foi o erro, foi incompleto.
Ruling: acrescentar uma banda pisável contínua em y32 — saliência nova DENTRO do poço (x4064..4192, topo y32, projeta 128 no interior de 384, vão livre 256 >= 192) + topo da Z2_WallL já em y32 + Z2_ArmorLedge rebaixada de topo y0 para topo y32 — porque assim o jogador anda em linha reta do poço à armadura sob os 128px de vão da janela (corpo 80), e 32 é legal na grade (≡32 mod 64) enquanto y0 nunca foi — se errado, custa uma saliência a mais no poço e o bot acusa.
Task 1 (rodada 3, commit 59f02931): implementador reportou DONE_WITH_CONCERNS — caso A falhou (saliência virou teto para quem sobe colado na parede).
  EU medi a manobra que faltava: subir no meio do poço, PARAR de pular acima de y32 e derivar pra esquerda.
  - F: para de pular com pés em -39, deriva esquerda, POUSA em x3996 pés=31, chao=true, na Z2_ArmorLedge. ROTA EXISTE.
  - G (controle, mesma manobra em altura sem prateleira): morre e respawna em x196. O F não é falso positivo.
  - Saída já provada pelo implementador (caso 3): da saliência segurando direita atravessa janela+topo da parede+foothold e sobrevive em x4336.
Ruling: o caso A do implementador NÃO é defeito — "colado na parede martelando pulo" não pousa em lugar nenhum, por construção; a saliência ser teto para quem escala a face é irrelevante porque a entrada pretendida é por cima, derivando. Task 1 entregue — se errado, um jogador que só saiba escalar colado nunca acha a alcova, o que é aceitável para conteúdo opcional com pista visual (Plano 19/20).
Task 1: revisão 1 — spec ⚠️ não demonstrada, qualidade "changes needed". 1 Critical (entrada não provada), 2 Important (atalho pela face externa; foothold vira teto), achados de teste, 3 minors.
  Adjudicação do Critical: respondido por evidência que o revisor não podia ver (medições F/G do controlador, agora no task-1-report.md). Não entra no loop como defeito de código; entra como lacuna de REGISTRO, curada ao anexar as medições.
  Adjudicação do Important "foothold vira teto": já rulado antes — custo de desenho, não soft-lock (x>4192 é aberto). Não entra no loop.
Ruling: o atalho pela face externa é REAL e confirmado por medição (J: pés −921; I: dash-jump cruza 416px e pousa em x4505 pés −800) — a cura é pôr `Z2_WallL_Upper` no grupo `no_wall_grab`, porque é o único degrau de onde a face externa se alcança a partir da saliência (pulo de 117,6px desde pés 32 não chega a −384 sem ele) e o face interno desse segmento não é usado pela subida autorizada (que é a face DIREITA; o baffle Z2ShaftPlat1 fica em −608, dentro da Shaft_Wall_L) — se errado, 288px de face esquerda ficam lisos dentro do poço, que é perda pequena e o bot acusa.
Task 1: minor (deferred): shaft_h/shaft_cy ficaram sem uso em stage_05_scene.gd (~l.421) — warning UNUSED_VARIABLE.
Task 1: minor (deferred): CLAUDE.md "Planos Pendentes" item 2 ainda descreve a armadura da fase 05 como defeito não corrigido.
Task 1: fix round 1/5 — implementador reportou DONE_WITH_CONCERNS (commit 2fb1fdfb). Achados 1-6 endereçados; teste com controle negativo REAL (no_wall_grab comentado: pés -867 FAIL; com o fix: -190 PASS, limite -384).
  Correção do implementador a UMA evidência MINHA: meu caso J (da saliência, segurando direita) atravessa a JANELA e vira a subida legítima — os -921 podem não ser a face externa. Ele tem razão; retiro J como prova da entrada no atalho.
Ruling: estado honesto = a cadeia do atalho é "chegar ao lado da face externa acima de -96" + "escalá-la" + "cruzar o vão do topo". O elo 2 está provado (pin do implementador, com controle negativo) e o elo 3 também (meu caso I). O elo 1 não está provado em NENHUMA direção. O `no_wall_grab` fecha a cadeia independentemente do elo 1, o bot segue verde e o teste tem mutação que morde — então não gasto rodada num elo cuja resposta não muda o código. Fica como seguro, não como cura de defeito confirmado — se errado, pus liso um segmento que ninguém alcançava, custo nulo em jogo.
Task 1: re-revisão com escopo — 6/6 ADDRESSED; teste do atalho confirmado não-tautológico (controle: -867 FAIL sem o grupo, -190 PASS com, limite -384). Um risco novo levantado.
Ruling: o risco novo (o `no_wall_grab` alisa também a face INTERNA do Z2_WallL_Upper, e nada fixa que dá para escalar por ali) fica PARKED — a rota autorizada é a escada de chutes pela face DIREITA, que o bot fixa com BOT_DONE; medi que pulo puro no meio do poço só chega a pés -52 e morre, ou seja, a face esquerda interna nunca foi via de subida, antes ou depois — se errado, um estilo de escalada alternativo some numa fase cuja subida canônica segue provada.
Task 1: minor (deferred): comentário acima de `_run_engine` no teste com primeira frase truncada (cosmético).
Task 1: complete (commits 42ab5140..2fb1fdfb, review clean após 1 rodada; 3 minors + 1 parked no rol para a revisão final)
Task 2: implementador DONE (commit 54c4894e). 24 PASS / 0 FAIL. Mutação (`source_id != required_ability` -> false) produziu 4 linhas FAIL e voltou ao verde ao restaurar.
  Nota operacional que vale para a Task 3: `class_name` novo só é reconhecido após `godot4 --headless --path . --import`; esse import reescreve referencias/*.import, que devem ser revertidos com `git checkout -- referencias/` e nunca commitados.
Task 2: revisão 1 — spec ✅, qualidade aprovada, 1 Important + 2 Minor. Respondi o ⚠️ do revisor pelo histórico: o defeito antigo foi detector AUSENTE (`add_child` antes do HitDetector existir), não conexão dupla.
Task 2: fix round 1/5 (2 addressed; commit 54c4894e..5407a4b9) — e uma refutação CORRETA de uma instrução minha: `get_connections().size() == 1` NÃO morde, porque o Godot recusa a conexão duplicada e preserva a primeira (mutado: ERROR no log + ALL TESTS PASSED). O implementador trocou por um `OS.add_logger` que conta erros do motor, que morde de verdade (mutado: FAIL + FAILED: 1; restaurado: verde). Registrado porque a sugestão errada foi minha.
Task 2: fix round 2/5 (2 addressed; commits 5407a4b9..d0516cd6) — logger estreitado para "already connected" com mutação re-provada; comentário do get_connections corrigido para dizer que NÃO acusa. O implementador também achou e corrigiu um defeito próprio: os nomes dos parâmetros do logger estavam trocados (file/function).
Task 2: minor (deferred): último parâmetro de `_log_error` tipado como `Array` onde a assinatura nativa é `Array[ScriptBacktrace]`; compila, roda e o parâmetro não é usado.
Task 2: re-revisão round 2 — 2/2 ADDRESSED, nenhuma quebra bloqueante. Minor adicional (deferred): logger removido sem try/finally (inócuo em teste linear).
Task 2: complete (commits 2fb1fdfb..d0516cd6, review clean após 2 rodadas; 2 minors deferidos)
