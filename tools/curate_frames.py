#!/usr/bin/env python3
"""Cura frames baixados do PixelLab para o formato do loader: DST/f00.png, f01.png, ...

Equivalente Linux/Python do tools/kawagael_curate.ps1, mas genérico (não fixa nome de personagem).

Uso:
    python3 tools/curate_frames.py DST SRC [SRC2 ...] [--dry-run]

    # frames de uma animação simples
    python3 tools/curate_frames.py characters/ranged/ronan/anims/idle  assets/generated/ronan/_raw/idle/east

    # animação com continuação (ex.: run + run_b), concatenadas em sequência
    python3 tools/curate_frames.py characters/ranged/ronan/anims/run \
        assets/generated/ronan/_raw/run/east assets/generated/ronan/_raw/run_b/east

Cada SRC contém 0.png, 1.png, ... (ordem numérica). Idempotente: limpa os
PNG/.import antigos do DST antes de copiar. NÃO valida a qualidade do loop: rode
depois tools/check_anim_loop.py no DST.
"""
import argparse
import re
import shutil
import sys
from pathlib import Path


def natural_key(p: Path):
    return [int(t) if t.isdigit() else t for t in re.split(r"(\d+)", p.stem)]


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("dst")
    ap.add_argument("src", nargs="+")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    sources = []
    for s in args.src:
        sd = Path(s)
        if not sd.is_dir():
            print(f"ERRO: origem inexistente: {sd}")
            return 2
        files = sorted(sd.glob("*.png"), key=natural_key)
        if not files:
            print(f"ERRO: nenhum PNG em {sd}")
            return 2
        sources.append((sd, files))

    dst = Path(args.dst)
    total = sum(len(f) for _, f in sources)
    print(f"{dst}: {total} frames ({' + '.join(str(len(f)) for _, f in sources)})")
    if args.dry_run:
        return 0

    dst.mkdir(parents=True, exist_ok=True)
    for old in list(dst.glob("*.png")) + list(dst.glob("*.png.import")):
        old.unlink()

    idx = 0
    for _, files in sources:
        for f in files:
            shutil.copyfile(f, dst / f"f{idx:02d}.png")
            idx += 1
    print(f"OK: f00..f{idx - 1:02d}.png escritos em {dst}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
