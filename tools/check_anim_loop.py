#!/usr/bin/env python3
"""Valida o fechamento de loop de uma animação de frames individuais (fNN.png).

Uso:
    python3 tools/check_anim_loop.py characters/ranged/kawagael/anims/run
    python3 tools/check_anim_loop.py <dir> --region legs --min-ratio 0.35

Para cada transição (incluindo a última -> f00) conta quantos pixels mudam.
Um frame duplicado ("hold") aparece como transição com muito menos mudança que
a mediana das demais. Foi assim que se achou o f11 ~= f00 do run do Kawagael,
que fazia o personagem deslizar sem mexer as pernas no fim de cada volta.

--region legs  mede só a metade de baixo do quadro (onde a perna se move);
--region full  mede o quadro inteiro.
Exit code 1 se alguma transição estiver abaixo de min-ratio * mediana.
Requer Pillow (python3-pil).
"""
import argparse
import statistics
import sys
from pathlib import Path

from PIL import Image, ImageChops


def changed_pixels(a: Image.Image, b: Image.Image, region: str, thr: int) -> int:
    if region == "legs":
        y0 = int(a.height * 0.55)
        a = a.crop((0, y0, a.width, a.height))
        b = b.crop((0, y0, b.width, b.height))
    diff = ImageChops.difference(a, b).convert("L")
    hist = diff.histogram()
    return sum(hist[thr:])


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("frames_dir")
    ap.add_argument("--region", choices=["legs", "full"], default="legs")
    ap.add_argument("--min-ratio", type=float, default=0.35,
                    help="transição < ratio*mediana é marcada como hold (padrão 0.35)")
    ap.add_argument("--threshold", type=int, default=20, help="diferença de canal que conta como pixel mudado")
    args = ap.parse_args()

    files = sorted(Path(args.frames_dir).glob("f[0-9][0-9].png"))
    if len(files) < 3:
        print(f"ERRO: {len(files)} frames em {args.frames_dir} (mínimo 3)")
        return 2
    imgs = [Image.open(f).convert("RGBA") for f in files]
    n = len(imgs)

    counts = [changed_pixels(imgs[i], imgs[(i + 1) % n], args.region, args.threshold) for i in range(n)]
    med = statistics.median(counts)
    limit = args.min_ratio * med

    bad = []
    print(f"{args.frames_dir}: {n} frames, região={args.region}, mediana={med:.0f}px, limite={limit:.0f}px")
    for i, c in enumerate(counts):
        name = f"f{i:02d} -> f{(i + 1) % n:02d}" + (" (fechamento)" if i == n - 1 else "")
        flag = c < limit
        if flag:
            bad.append(name)
        print(f"  {name}: {c:6d}px{'   <-- HOLD (quase duplicado)' if flag else ''}")

    if bad:
        print(f"\nFALHOU: {len(bad)} transição(ões) com pouco movimento. Remova o frame duplicado ou regenere.")
        return 1
    print("\nOK: nenhuma transição travada.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
