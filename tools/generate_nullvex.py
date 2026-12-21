#!/usr/bin/env python3
"""Gera os sprites dos dois Nullvex via PixelLab (REST) e monta as tiras.

Uso:
  python3 tools/generate_nullvex.py submit   # cria personagens + enfileira anims (salva IDs)
  python3 tools/generate_nullvex.py fetch    # espera, baixa frames e compõe <boss>_<anim>_east.png

IDs ficam em characters/bosses/<boss>/.pixellab_ids (reexecutar é idempotente).
"""
import io
import json
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

from PIL import Image

BASE = "https://api.pixellab.ai/v2"
ROOT = Path(__file__).resolve().parent.parent

BOSSES = {
    "nullvex": {
        "description": (
            "Nullvex, final villain overlord, tall humanoid android sorcerer, sleek black and violet "
            "armor with glowing void energy cracks, long tattered dark cape, glowing magenta visor, "
            "small floating black null orbs near the hands, menacing regal posture, "
            "Mega Man X style pixel art, side view"
        ),
        "anims": {
            "idle":  ("standing menacing idle, cape flowing, void energy pulsing, looping", 8),
            "walk":  ("slow menacing walk forward, cape flowing, looping", 8),
            "cast":  ("raises one hand and fires a void energy blast forward, spell casting attack", 8),
            "dash":  ("quick teleport dash forward, body stretching into dark energy", 6),
            "hurt":  ("recoils backward from a hit, staggering", 6),
            "death": ("collapses, armor cracking, dissolving into void particles", 8),
        },
    },
    "nullvex_true": {
        "description": (
            "Nullvex true form, colossal void demon entity, hulking dark armored body with an exposed "
            "glowing purple core in the chest, jagged crown of black crystal horns, writhing void "
            "tendrils on the back, cosmic purple and black palette, terrifying final boss, "
            "Mega Man X style pixel art, side view"
        ),
        "anims": {
            "idle":   ("hovering menacing idle, tendrils writhing, core pulsing, looping", 8),
            "walk":   ("heavy stomping advance forward, tendrils swaying, looping", 8),
            "cast":   ("core flares and fires a spread of void bolts forward, attack", 8),
            "slam":   ("rears up and slams both fists into the ground, shockwave attack", 8),
            "hurt":   ("recoils from a hit, core flickering", 6),
            "death":  ("core explodes, body shattering into void fragments", 8),
        },
    },
}
DIRECTION = "east"


def key() -> str:
    for line in (ROOT / ".env").read_text(encoding="utf-8").splitlines():
        if line.startswith("PIXELLAB_API_KEY="):
            return line.split("=", 1)[1].strip()
    raise SystemExit("PIXELLAB_API_KEY ausente no .env")


def call(method: str, path: str, body: dict | None = None) -> dict:
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method, headers={
        "Authorization": f"Bearer {key()}", "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read())


def fetch(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": "nullvex-gen/1.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


def ids_path(boss: str) -> Path:
    d = ROOT / "characters/bosses" / boss
    d.mkdir(parents=True, exist_ok=True)
    return d / ".pixellab_ids"


def load_ids(boss: str) -> dict:
    p = ids_path(boss)
    return json.loads(p.read_text()) if p.exists() else {}


def save_ids(boss: str, ids: dict) -> None:
    ids_path(boss).write_text(json.dumps(ids, indent=2))


def wait_character(cid: str) -> dict:
    for _ in range(60):
        try:
            data = call("GET", f"/characters/{cid}")
            if data.get("rotation_urls") or data.get("status") == "completed":
                return data
        except urllib.error.HTTPError as e:
            if e.code not in (404, 423, 425):
                raise
        time.sleep(15)
    raise SystemExit(f"timeout esperando personagem {cid}")


def submit() -> None:
    for boss, spec in BOSSES.items():
        ids = load_ids(boss)
        if "character_id" not in ids:
            r = call("POST", "/create-character-with-4-directions", {
                "description": spec["description"],
                "image_size": {"width": 128, "height": 128},
                "view": "side",
                "proportions": {"type": "preset", "name": "heroic"},
                "outline": "single color outline",
                "shading": "basic shading",
                "detail": "high detail",
            })
            ids["character_id"] = r["character_id"]
            save_ids(boss, ids)
            print(f"{boss}: personagem {ids['character_id']}")
        wait_character(ids["character_id"])
        for anim, (desc, n) in spec["anims"].items():
            if f"job_{anim}" in ids:
                continue
            r = call("POST", "/animate-character", {
                "character_id": ids["character_id"],
                "action_description": desc,
                "directions": [DIRECTION],
                "frame_count": n,
                "mode": "v3",
            })
            ids[f"job_{anim}"] = r["background_job_ids"][0]
            save_ids(boss, ids)
            print(f"{boss}: anim {anim} enfileirada")


def _frames_from_job(job_id: str) -> list[Image.Image] | None:
    data = call("GET", f"/background-jobs/{job_id}")
    status = data.get("status")
    if status in ("failed", "error"):
        raise SystemExit(f"job {job_id} falhou: {data}")
    if status != "completed":
        return None
    frames = []
    images = (data.get("last_response") or data.get("result") or {}).get("images") or []
    for im in images:
        if "base64" in im:
            import base64
            raw = base64.b64decode(im["base64"])
            if raw[:8] == b"\x89PNG\r\n\x1a\n":
                frames.append(Image.open(io.BytesIO(raw)).convert("RGBA"))
            else:   # RGBA cru (mesmo formato tratado em pixellab_download.py)
                w = im["width"]
                frames.append(Image.frombytes("RGBA", (w, len(raw) // (w * 4)), raw))
        elif "url" in im:
            frames.append(Image.open(io.BytesIO(fetch(im["url"]))).convert("RGBA"))
    return frames


def _frames_from_character(cid: str, anim_desc: str) -> list[Image.Image] | None:
    data = call("GET", f"/characters/{cid}")
    for a in data.get("animations", []):
        if (a.get("action_description") or a.get("name") or "") != anim_desc:
            continue
        for d in a.get("directions", []):
            if d.get("direction") == DIRECTION and d.get("frames"):
                return [Image.open(io.BytesIO(fetch(u))).convert("RGBA") for u in d["frames"]]
    return None


def compose(frames: list[Image.Image], out: Path) -> None:
    w = max(f.width for f in frames)
    h = max(f.height for f in frames)
    sheet = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (i * w + (w - f.width) // 2, h - f.height))
    sheet.save(out)


def fetch_all() -> None:
    pending = True
    tries = 0
    while pending and tries < 80:
        pending = False
        tries += 1
        for boss, spec in BOSSES.items():
            ids = load_ids(boss)
            d = ROOT / "characters/bosses" / boss
            rot = d / f"{boss}_{DIRECTION}.png"
            if not rot.exists():
                import zipfile
                req = urllib.request.Request(f"{BASE}/characters/{ids['character_id']}/zip",
                        headers={"Authorization": f"Bearer {key()}"})
                with urllib.request.urlopen(req, timeout=120) as r:
                    z = zipfile.ZipFile(io.BytesIO(r.read()))
                for m in z.namelist():
                    if m.endswith(".png") and "rotations/" in m:
                        (d / f"{boss}_{Path(m).stem}.png").write_bytes(z.read(m))
                print(f"{boss}: rotações salvas")
            for anim, (desc, n) in spec["anims"].items():
                out = d / f"{boss}_{anim}_{DIRECTION}.png"
                if out.exists():
                    continue
                frames = None
                try:
                    frames = _frames_from_job(ids[f"job_{anim}"])
                except urllib.error.HTTPError:
                    frames = None
                if not frames:
                    frames = _frames_from_character(ids["character_id"], desc)
                if not frames:
                    pending = True
                    continue
                compose(frames, out)
                (d / f"{boss}_{anim}_frames.txt").write_text(str(len(frames)))
                print(f"{boss}: {anim} ({len(frames)} frames) → {out.name}")
        if pending:
            time.sleep(20)
    if pending:
        raise SystemExit("ainda há animações pendentes; rode 'fetch' de novo mais tarde")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "submit":
        submit()
    elif cmd == "fetch":
        fetch_all()
    else:
        raise SystemExit(__doc__)
