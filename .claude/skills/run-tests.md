# Skill: run-tests

Use quando o usuário quiser rodar os testes do projeto.

## Comportamento

**Sem argumento** — roda todos os testes listados abaixo em sequência.
**Com argumento** (ex: `run-tests enemy_base`) — roda só `tests/test_<argumento>.tscn`.

## Comando Base

> `godot4` é o binário Linux deste repo (`~/.local/bin/godot4`); no Windows do autor use `D:/Godot_v4.6.2-stable_win64/Godot_v4.6.2-stable_win64.exe`.

```bash
godot4 --headless --path . res://tests/test_<nome>.tscn 2>&1
```

## Lista Completa de Testes

Descubra a lista com `ls tests/*.tscn` (hoje 66 cenas em `tests/*.tscn`; uma delas não começa com `test_`, então use `ls tests/*.tscn`) — não confie numa lista fixa:

```
test_ability_ammo
test_ability_gate
test_boss_ai
test_boss_base
test_boss_battle
test_boss_idle_sprite
test_bosses_polish_smoke
test_character_base
test_charged_abilities
test_checkpoint_door
test_collectible
test_cracked_wall_side
test_crumbling_ledge
test_debug_boot
test_enemy_base
test_enemy_flyer
test_fire_walk_wall_to_floor
test_game_manager
test_hitbox_data
test_hud
test_ignarath_attack_fx
test_ignarath_claw_wave
test_img_debug
test_intro_boss
test_lava_serpent_emerge
test_no_enemies
test_nyxal
test_nyxal_fsm
test_nyxal_items
test_nyxal_loader
test_pause_menu
test_rising_lava
test_rising_lava_accel
test_shaft_camera
test_shaft_dims
test_stage00_boss_aggro_death
test_stage00_floor_caps
test_stage00_floor_platform
test_stage01_fire_enemies
test_stage01_hazards
test_stage02_enemies
test_stage02_hazards
test_stage03_arc_enemies
test_stage04_grav_enemies
test_stage_02
test_stage_09
test_stage_10
test_stage_11
test_stage_bot
test_stage_complete
test_stage_controller
test_stage_manager
test_touch_controls
test_voltrix_smoke
test_wall_jump
test_weakness_chain
test_z3_geom
test_z4_boss
test_z4_foothold
test_z4_secret
test_z4_shaft
test_z4_shaft_dims
test_zael
test_zone_debug
```

## Interpretação da Saída

O projeto tem **duas convenções de sucesso**; não procure só por `ALL TESTS PASSED`:

1. **`ALL TESTS PASSED`** — 26 das 64 cenas (ex.: `test_ability_gate`, `test_shaft_dims`, `test_zael`).
2. **Linha de resumo própria** — as outras 38; ex.: `test_game_manager` termina em
   `=== All GameManager tests passed ===`; `test_wall_jump`/`test_stage_bot`/`test_stage_02`
   imprimem `N passed, 0 failed`; `test_boss_battle` imprime `ALL BATTLE TESTS PASSED`; vários
   (`test_crumbling_ledge`, `test_z4_*`, `test_touch_controls`...) só imprimem `PASS: <nome>`.
   `test_stage_09/10/11` não imprimem sumário algum.

Critério **exit code 0 e nenhuma linha `FAIL:`** só vale para teste que SAI com código próprio ao
falhar (padrão `_fail` + `print("FAIL: ...")` + `get_tree().quit(1)` de `tests/test_shaft_dims.gd` e
`tests/test_shaft_camera.gd`). Teste que afirma com `assert()` não tem esse critério — ver abaixo.

- Exit code ≠ 0 ou linha `FAIL:` → FAIL
- `SCRIPT ERROR: Assertion failed` **nunca** é ruído a ignorar. Um `assert()` que falha dentro de uma
  função de teste NÃO interrompe `_ready`: o resto daquele caso é pulado em silêncio, os casos
  seguintes podem nem rodar, e o marcador final ainda sai com exit 0. "Exit 0 + PASS no fim + um
  Assertion failed" é justamente a assinatura de um teste quebrado (aconteceu em
  `test_ability_gate` e `test_ability_ammo`, desde convertidos para o padrão `FAIL:`).
  - **A antiga isenção para `test_enemy_base`, `test_hud`, `test_img_debug`, `test_pause_menu`,
    `test_stage_bot`, `test_stage_controller` e `test_zael` era FALSA** e foi removida. Esta skill
    dizia que o Assertion failed desses sete era "caminho negativo declarado de propósito". Não era:
    os sete estavam medindo um jogo que mudou debaixo deles (HP do grunt, fade assíncrono da morte,
    HUD redesenhada, menu de pausa com botão permanente, `_HitboxView` reescrita, contagem de
    quadros do Zael) e a isenção escrita aqui foi justamente o que deixou isso apodrecer sem
    ninguém olhar. Os sete foram convertidos para `TestHarness`.
  - Assertion failed em qualquer outro lugar → tratar como FAIL mesmo com exit 0, e converter o
    teste para `TestHarness` (abaixo) antes de confiar no resultado.

## `TestHarness` — o padrão novo

`tests/test_harness.gd` (`class_name TestHarness`) é a base das cenas de teste convertidas.
Um teste que herda dela **sai com código 1 se qualquer check falhou**, então nela o veredito é o
CÓDIGO DE SAÍDA e nada mais:

```bash
godot4 --headless --path . res://tests/test_hud.tscn; echo $?
```

- `check(cond, msg)` conta em vez de abortar, e devolve a condição (`if check(x != null, "..."):`
  para só então tocar em `x`, já que um check que falha NÃO interrompe a função).
- `check_eq(got, want, msg)` mostra o valor obtido na falha — é o que torna "FAIL: hp certo"
  investigável.
- `finish("<Suite>")` imprime `=== <Suite>: N passed, M failed ===`, mais uma linha
  `TEST FAILURE em <Suite>` quando há falha, e sai com o código certo.

Já herdam de `TestHarness`: `test_enemy_base`, `test_hud`, `test_img_debug`, `test_pause_menu`,
`test_stage_bot`, `test_stage_controller`, `test_zael`. Ao mexer em qualquer outra cena de teste,
converta-a também em vez de acrescentar mais um `assert` + `print("ALL TESTS PASSED")`.

## Formato de Reporte

Após rodar todos (ou o selecionado), reportar:

```
Resultados dos Testes:
✅ test_game_manager
✅ test_stage_manager
❌ test_zael — assert falhou: linha 23
...
Total: X/Y passando
```

## Procedimento

1. Para cada teste (ou o informado), rodar o comando acima
2. Capturar saída completa
3. Verificar exit code 0, ausência de `FAIL:` e o marcador de sucesso do teste (ver convenções acima)
4. Reportar tabela de resultados
5. Se algum falhou: mostrar a saída relevante do teste com falha
