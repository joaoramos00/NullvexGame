# Nullvex

Jogo de plataforma e ação 2D inspirado em Mega Man X4, feito em Godot 4.6.2. IP original.

**▶ Jogue no navegador: https://joaoramos00.github.io/NullvexGame/**

![Godot](https://img.shields.io/badge/Godot-4.6.2-478cbf) ![Versão](https://img.shields.io/badge/vers%C3%A3o-1.0.0-e6394f)

---

## O jogo

Você é **Nyxal**, uma combatente de longo alcance. São **12 fases** e **8 bosses elementais**
ligados por uma cadeia lógica de fraquezas: derrotar um te dá a habilidade que expõe o próximo.

```
Gravitus → Galerix → Ignarath → Cryovex → Terragor → Voltrix → Umbraex → Luxar → Gravitus
```

A fase 00 é a introdução obrigatória. As fases 01–08 abrem no Stage Select e podem ser
encaradas em qualquer ordem — a ordem que você escolher muda a dificuldade, porque cada
boss derrotado arma você contra outro. Vencidas as oito, liberam-se as fases finais: um
gauntlet contra os 8 bosses em sequência e as duas formas do **Nullvex**.

### Progressão

- **5 tipos de tiro** — Single, Spread, Rapid, Laser e Cannon, trocáveis no Stage Select
- **4 peças de armadura** — Capacete (radar de itens), Torso (−50% de dano), Braços (+1 nível
  de carga) e Pernas (andar no ar). Conjunto completo libera a **Nova Buster**, que atravessa
  todos os inimigos
- **Habilidades de boss**, em versão normal e carregada (segurar Z até a carga máxima)
- **Corações** e **Sub-Tanks** escondidos pelas fases aumentam e recuperam HP

## Controles

| Ação | Tecla |
|---|---|
| Mover | ← → |
| Pular | Espaço |
| Dash | X |
| Atirar / Habilidade | Z |
| Trocar habilidade | A / D |
| Pausar | Esc |

Há também controles de toque, ativados automaticamente em dispositivos com tela sensível.

## Rodando localmente

Requer [Godot 4.6.2](https://godotengine.org/download). Abra a pasta do projeto no editor,
ou rode direto:

```bash
godot4 --path .
```

### Testes

A suíte roda headless, sem abrir janela:

```bash
for t in tests/test_*.tscn; do godot4 --headless --path . "res://${t}"; done
```

Cada teste é um `extends Node` com uma `.tscn` associada — **não** use `extends SceneTree`,
que não carrega os autoloads do projeto.

### Build web

O export web é gerado e publicado pelo CI a cada push na `master`
([deploy.yml](.github/workflows/deploy.yml)) — **não commite `export/web/`**, que já causou
estouro de cota de Git LFS uma vez. A tela de carregamento vem de
[web/shell.html](web/shell.html), um shell customizado no lugar do splash padrão do Godot.

## Documentação

- [CLAUDE.md](CLAUDE.md) — visão geral, arquitetura e convenções
- [GAME_CONTEXT.md](GAME_CONTEXT.md) — collision layers, APIs dos autoloads, padrões de código
- [STATUS.md](STATUS.md) — estado do projeto e pendências
- `docs/superpowers/specs/` e `docs/superpowers/plans/` — specs de design e planos de implementação

## Créditos

Desenvolvido por João Ramos. Sprites e tilesets gerados com [PixelLab](https://pixellab.ai).
