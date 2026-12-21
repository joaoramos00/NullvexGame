#!/usr/bin/env python3
"""Baixa os frames das animações de um character PixelLab para <out>/<estado>/<direção>/N.png.

Uso:
    export PIXELLAB_API_KEY=$(grep PIXELLAB_API_KEY .env | cut -d= -f2)
    python3 tools/fetch_char_anims.py <character_id> <out_dir> [--prefix r6_] [--direction east]

- O nome do estado vem do `display_name` da animação (o `--prefix` é removido: `r6_run` -> `run`).
- Idempotente: pula animações já baixadas com a mesma quantidade de frames.
- Rode de novo quando jobs pendentes terminarem; só baixa o que falta.
- Saída compatível com tools/curate_frames.py (SRC = <out>/<estado>/east).
"""
import argparse
import json
import os
import sys
import urllib.request
from pathlib import Path

API = "https://api.pixellab.ai/v2/characters/"


def get(url, key=None):
    # A CDN (Backblaze) devolve 403 para o User-Agent padrão "Python-urllib".
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    if key and url.startswith(API):
        req.add_header("Authorization", f"Bearer {key}")
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("character_id")
    ap.add_argument("out_dir")
    ap.add_argument("--prefix", default="", help="prefixo do display_name a remover (ex.: r6_)")
    ap.add_argument("--direction", default="east")
    args = ap.parse_args()

    key = os.environ.get("PIXELLAB_API_KEY")
    if not key:
        print("ERRO: defina PIXELLAB_API_KEY (ver .env)")
        return 2

    data = json.loads(get(API + args.character_id, key))
    data = data.get("data", data)
    out = Path(args.out_dir)
    done = skipped = 0
    for anim in data.get("animations", []):
        name = (anim.get("display_name") or anim.get("animation_type") or "anim").strip()
        if args.prefix and name.startswith(args.prefix):
            name = name[len(args.prefix):]
        for d in anim.get("directions", []):
            if d.get("direction") != args.direction:
                continue
            frames = d.get("frames") or []
            dst = out / name / args.direction
            if dst.is_dir() and len(list(dst.glob("*.png"))) == len(frames) and frames:
                skipped += 1
                continue
            dst.mkdir(parents=True, exist_ok=True)
            for i, url in enumerate(frames):
                (dst / f"{i}.png").write_bytes(get(url))
            print(f"  {name}: {len(frames)} frames")
            done += 1
    print(f"baixadas: {done} | ja existiam: {skipped}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
