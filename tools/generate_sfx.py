"""
Gera SFX para NullvexGame via ElevenLabs Sound Effects API.
Salva MP3 em assets/audio/sfx/.
"""

import os
import sys
import requests

def _load_key() -> str:
    # Tenta env primeiro, depois lê direto do .env
    k = os.environ.get("ELEVENLABS_API_KEY", "")
    if k:
        return k.strip()
    env_path = os.path.join(os.path.dirname(__file__), "..", ".env")
    if os.path.exists(env_path):
        for line in open(env_path).readlines():
            if line.startswith("ELEVENLABS_API_KEY="):
                return line.split("=", 1)[1].strip()
    return ""

API_KEY = _load_key()
if not API_KEY:
    print("ERROR: ELEVENLABS_API_KEY não encontrada")
    sys.exit(1)

URL = "https://api.elevenlabs.io/v1/sound-generation"
HEADERS = {"xi-api-key": API_KEY, "Content-Type": "application/json"}
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")

SOUNDS = [
    ("sfx_jump",         "retro 8-bit jump sound, short rising tone, classic SNES platformer", 0.6),
    ("sfx_shoot",        "retro laser blaster shot, short snappy 16-bit style, futuristic gun fire", 0.5),
    ("sfx_attack",       "sword slash whoosh, sharp swipe, retro action game, quick", 0.5),
    ("sfx_player_damage","player hit hurt sound, short impact thud, retro SNES game", 0.5),
    ("sfx_player_death", "player death dramatic sound, retro 16-bit game over, descending tones", 1.5),
    ("sfx_enemy_death",  "small enemy explosion pop, retro 8-bit burst, short", 0.5),
    ("sfx_boss_damage",  "heavy boss hit impact, deep thud, retro action boss fight", 0.5),
    ("sfx_boss_death",   "boss defeat large explosion, dramatic retro game, long rumble", 2.0),
    ("sfx_collectible",  "item pickup sparkle chime, bright pleasant retro game sound", 0.6),
    # Disparos do Zael por nível de carga
    ("sfx_shot_l1",      "retro laser blaster small shot, very short snappy 16-bit pew, light", 0.5),
    ("sfx_shot_l2",      "retro charged laser shot medium power, 16-bit energy blast, fuller punchy", 0.5),
    ("sfx_shot_l3",      "retro fully charged plasma cannon mega blast, powerful deep 16-bit, big boom", 0.7),
    # Ataques do Ignarath
    ("sfx_ignarath_fire","dragon fire breath roar, whooshing flames blast, retro 16-bit boss attack", 1.0),
    ("sfx_ignarath_clawwave","fire wave whoosh sweeping across ground, flame burst, retro 16-bit", 0.5),
    # Movimento do player
    ("sfx_dash",         "quick dash whoosh, short sharp air swipe, retro 16-bit action game", 0.5),
    ("sfx_wall_jump",    "wall kick jump, short springy thud, retro 16-bit platformer", 0.5),
    ("sfx_charge_ready", "energy charge ready ping, bright rising chime, retro 16-bit", 0.5),
    # Bosses / inimigos
    ("sfx_boss_aggro",   "monster boss roar, menacing deep growl, retro 16-bit boss intro", 1.2),
    ("sfx_boss_shoot",   "boss energy projectile fire, deep powerful retro 16-bit shot", 0.5),
    ("sfx_enemy_shoot",  "small enemy projectile shot, retro 8-bit blip fire, short", 0.5),
    # Fluxo / UI
    ("sfx_checkpoint",   "checkpoint reached, pleasant short confirm jingle, retro 16-bit", 0.8),
    ("sfx_stage_complete","stage clear victory fanfare, triumphant retro 16-bit jingle", 2.5),
    ("sfx_game_over",    "game over sad descending jingle, retro 16-bit", 2.0),
    # Impacto do tiro
    ("sfx_enemy_hit",    "projectile hit impact on enemy, short punchy thunk, retro 16-bit", 0.5),
    ("sfx_shot_wall",    "laser shot ricochet off wall, short metallic ping deflect, retro 16-bit", 0.5),
    # Habilidades de boss do Zael (desbloqueadas ao derrotar cada boss)
    ("sfx_ability_ignarath", "retro 16-bit fire wave burst along the ground, whoosh with crackling flame, short punchy", 0.6),
    ("sfx_ability_cryovex",  "retro 16-bit frost arrow shot, sharp icy whoosh with crystalline chime, short", 0.5),
    ("sfx_ability_voltrix",  "retro 16-bit electric bolt shot, zapping crackle lightning snap, short punchy", 0.5),
    ("sfx_ability_gravitus", "retro 16-bit gravity missile launch, deep heavy warping thum, short", 0.5),
    ("sfx_ability_galerix",  "retro 16-bit wind gust blast, whooshing air burst, light airy, short", 0.5),
    ("sfx_ability_umbraex",  "retro 16-bit shadow kunai throw, sharp dark whoosh with faint metallic ring, short snappy", 0.5),
    ("sfx_ability_luxar",    "retro 16-bit solar energy orb launch, bright shimmering charged blast, short", 0.5),
    ("sfx_ability_terragor", "retro 16-bit stone shard throw, sharp rocky crack with debris, short punchy", 0.5),
    # Troca de habilidade ativa (A/D ou menu de pausa)
    ("sfx_ability_switch",  "retro 16-bit UI ability swap blip, quick toggle chime, very short", 0.5),
    # UI / menus
    ("sfx_menu_move",    "retro 16-bit menu cursor move blip, tiny click tick, very short", 0.5),
    ("sfx_menu_confirm", "retro 16-bit menu confirm select chime, bright short positive beep", 0.5),
    ("sfx_menu_cancel",  "retro 16-bit menu cancel back blip, short descending low beep", 0.5),
    ("sfx_pause_open",   "retro 16-bit pause menu open sound, quick freeze whoosh, short", 0.5),
    ("sfx_pause_close",  "retro 16-bit pause menu close sound, quick unfreeze whoosh, short", 0.5),
    # Ataques da Zara por arma (sword reusa sfx_attack) — golpe 1 do combo
    ("sfx_attack_dual_blades", "retro 16-bit twin blade double slash, quick double swipe whoosh, sharp", 0.5),
    ("sfx_attack_glaive",      "retro 16-bit polearm spinning slash, wide sweeping whoosh, sharp metallic", 0.5),
    ("sfx_attack_claws",       "retro 16-bit claw swipe scratch, fast sharp slashing whoosh", 0.5),
    ("sfx_attack_war_axe",     "retro 16-bit heavy axe chop, deep powerful whoosh thud, weighty", 0.5),
    # Golpe 2 do combo, por arma — um pouco mais pesado/rápido que o golpe 1
    ("sfx_attack_sword_2",       "retro 16-bit sword second slash, cross-cut whoosh, slightly heavier than first swing", 0.5),
    ("sfx_attack_dual_blades_2", "retro 16-bit twin blade second rapid double slash, faster sharper whoosh", 0.5),
    ("sfx_attack_glaive_2",      "retro 16-bit polearm second spinning slash, wide heavy sweep", 0.5),
    ("sfx_attack_claws_2",       "retro 16-bit claw second rake swipe, fast sharp slashing whoosh", 0.5),
    ("sfx_attack_war_axe_2",     "retro 16-bit heavy axe second overhead chop, deep powerful whoosh thud", 0.5),
    # Golpe 3 / finisher do combo, por arma — o mais pesado e dramático dos três
    ("sfx_attack_sword_3",       "retro 16-bit sword finisher overhead slash impact, powerful heavy final hit", 0.6),
    ("sfx_attack_dual_blades_3", "retro 16-bit twin blade finisher flurry into one powerful final cut, dramatic", 0.6),
    ("sfx_attack_glaive_3",      "retro 16-bit polearm finisher full spin heavy slam impact, powerful", 0.6),
    ("sfx_attack_claws_3",       "retro 16-bit claw finisher triple tear slash, powerful final rip", 0.6),
    ("sfx_attack_war_axe_3",     "retro 16-bit axe finisher massive ground slam chop impact, heaviest hit", 0.7),
    # Transição de fase do Nullvex (humanoide fase 2, forma verdadeira fase 2/3)
    ("sfx_boss_phase_shift", "retro 16-bit dramatic boss phase shift stinger, powerful rising tension sting, ominous final boss", 1.0),
    # Porta de checkpoint (sala de boss)
    ("sfx_door_open",  "retro 16-bit mechanical door sliding open, metallic whoosh with clunk, sci-fi platformer", 0.6),
    ("sfx_door_close", "retro 16-bit mechanical door sliding shut, metallic whoosh with solid clunk, sci-fi platformer", 0.6),
]

def generate(name: str, prompt: str, duration: float) -> bool:
    out_path = os.path.join(OUT_DIR, f"{name}.mp3")
    if os.path.exists(out_path):
        print(f"  SKIP  {name} (já existe)")
        return True

    print(f"  GEN   {name} ...", end=" ", flush=True)
    payload = {
        "text": prompt,
        "duration_seconds": duration,
        "prompt_influence": 0.4,
    }
    r = requests.post(URL, headers=HEADERS, json=payload, timeout=30)
    if r.status_code != 200:
        print(f"ERRO {r.status_code}: {r.text[:120]}")
        return False

    with open(out_path, "wb") as f:
        f.write(r.content)
    kb = len(r.content) // 1024
    print(f"OK ({kb} KB)")
    return True

if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    ok = 0
    for name, prompt, dur in SOUNDS:
        if generate(name, prompt, dur):
            ok += 1
    print(f"\n{ok}/{len(SOUNDS)} SFX gerados em assets/audio/sfx/")
