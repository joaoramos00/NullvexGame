# Task 3 report — BrittleWall

Moved stages/stage_08/rubble_wall.gd (+.uid) -> stages/brittle_wall.gd via git mv; added `class_name BrittleWall` and a header note. No behaviour change.

## grep "rubble_wall" references (before) and action
- characters/ranged/player_charged.gd:337 — group lookup "rubble_wall": untouched (group kept).
- stages/stage_08/rubble_wall.gd:27 add_to_group("rubble_wall"): kept verbatim.
- stages/stage_08/stage_08_scene.gd:13 preload path: changed to res://stages/brittle_wall.gd (the only code reference).
- stage_08_scene.gd:7,363,370,487,489 comments: renamed to brittle_wall.gd; 370 comment corrected (class_name now exists; function still typed StaticBody2D, unchanged).
- stages/final_stage_base.gd:86, tests/test_shaft_dims.gd:234 comments: renamed.
- tests/test_charged_abilities.gd:126 group lookup: untouched.
No .tscn referenced the script.

## Tests
- tests/test_brittle_wall: 14 PASS, 0 FAIL (3-hit, breaks_rubble, group, hits_required=1, bot removal with control wall, wall_destroyed emitted exactly once).
- Bot assertion: after bot_enabled, wall is freed (not is_instance_valid) after a frame, with a non-bot control wall surviving same frames; avoids the `invalid or queued` shape.
- Helper tests/_brittle_hit.gd: Area2D double with breaks_rubble=true.
- Stage 08 bot: BOT_DONE=1, BOT_STUCK=0, SCRIPT ERROR=0.
- referencias/ changes from --import reverted, not committed.
