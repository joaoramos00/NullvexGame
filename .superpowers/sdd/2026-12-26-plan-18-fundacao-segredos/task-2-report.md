# Task 2 report — AbilityWall
Files: stages/ability_wall.gd, tests/test_ability_wall.gd/.tscn. Mirrors AbilityGate (is_connected guard kept, group "ability_wall", bot queue_free). try_destroy returns true only on the hit reaching hits_required; wrong/locked hits do not count.
Tests: 24 PASS, zero FAIL. Bot assertions await a frame; added controls (not queued right after _ready; wall persists when bot off). Extra: wrong hits do not accumulate, signal emitted once, real projectile (player_ice_arrow) opens a wall whose detector was pre-connected before entering the tree.
Mutation (`source_id != required_ability` -> `false`): FAIL: poder errado nao abre / FAIL: poder errado: a parede segue de pe / FAIL: tiro comum nao abre / FAIL: 2 certos de 2 abrem / FAILED: 4.
Restored: ALL TESTS PASSED, zero FAIL.
Note: a fresh class_name needed `godot4 --headless --import` to register; it modified referencias/*.import, which I reverted. .gd.uid files for new scripts not committed (project leaves them untracked).

## Fix round 1
Only tests/test_ability_wall.gd changed; guard in ability_wall.gd restored byte-identical.
- Added: detector collision_layer == 0, collision_mask == 8, connection count == 1, a no-detector-at-add_child projectile test, and an error catcher.
- FINDING: the suggested `get_connections().size() == 1` does NOT bite. Mutated run (guard deleted) output: `ERROR: Signal 'area_entered' is already connected to given callable 'StaticBody2D(AbilityWall)::_on_hit' in that object.` then `ALL TESTS PASSED` (count stays 1, as the first connection survives). Kept as a cheap pin but it is not the guard's test.
- What does bite: an OS.add_logger Logger subclass counting engine errors during add_child of the pre-wired wall. Mutated output: `ERROR: Signal 'area_entered' is already connected ...` / `FAIL: montar com detector pre-ligado nao gera erro de conexao duplicada (guarda is_connected)` / `FAILED: 1`. Restored: `ALL TESTS PASSED`, zero FAIL.
- Coverage: double connection = the error-catcher assertion; detector absent at add_child = the new no-prior-detector projectile test (wall must open from a real projectile).

## Fix round 2
Only tests/test_ability_wall.gd changed.
- _ErrCatcher now counts only errors whose code/rationale contains "already connected" (also corrected the parameter names to the native order: function, file, line, code, rationale, editor_notify, error_type, backtraces).
- The get_connections().size()==1 assertion is kept, with a comment saying plainly it cannot detect the missing guard (Godot refuses the duplicate and keeps one connection); the logger is what does. Stale old comment line removed.
- Re-proved, guard deleted: `ERROR: Signal 'area_entered' is already connected to given callable 'StaticBody2D(AbilityWall)::_on_hit' in that object.` / `FAIL: montar com detector pre-ligado nao gera erro de conexao duplicada (guarda is_connected)` / `FAILED: 1`. Guard restored (production file byte-identical): `ALL TESTS PASSED`.
- Deferred note: the untyped `Array` for the last param compiles and runs; I did not verify it against Array[ScriptBacktrace] beyond that, and it is unused.
