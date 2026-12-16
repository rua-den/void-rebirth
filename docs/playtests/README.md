# Development playtest log

F5 from the Godot editor now runs with `--log-file docs/playtests/latest.log`.
The command-line path is relative to the project. The engine writes normal
stdout, warnings, errors and `[PERF]`/`[PERF_WORK]` summaries to that one file.
No log rotation is requested for this editor-only launch argument.

After the run, quit normally, then commit/push just `docs/playtests/latest.log`.
Each new F5 run replaces the previous local log; Git history retains previously
committed runs. Do not commit player save data, editor caches or exported game
files. Existing historical QA logs remain in their review directories.
Ordinary exported and command-line launches without the editor arguments keep
the existing user://logs/godot.log behavior.

## W1 Wand shots (editor F5)

After a normal F5 run, you can share the log without recording video. In PowerShell:

```powershell
Select-String -Path docs/playtests/latest.log -SimpleMatch '[PLAYTEST][PROJECTILE]'
```

Match a shot by `generation`, `attempt`, and `flight_sequence`. Ticks are simulation ticks (60 per simulated second), not wall time or FPS. `launch` is admission of a real flight; `release_distance` is the game-unit distance to the target at launch. Guided Wand rows provide `target_position_at_release`, `estimated_straight_arrival_tick` (a reference estimate, not where or when the guided shot must hit), and the hard `scheduled_expiry_tick`. `impact` reports the authoritative applied damage and the selected target's game-space center at contact; it is not the edge of the drawn bolt. `miss` and `expired` give actual resolution reasons. `clear` lists pending IDs abandoned when the run ends, not collision results. An action that fizzles before a flight is admitted has no projectile row. If the app is force-killed, the file can end before unresolved shots are logged.

Example excerpts from an isolated live swap test (not an owner's save):

```text
[PLAYTEST][PROJECTILE] {"event":"launch","generation":1,"attempt":1,"flight_sequence":2,"logical_tick":43,"target_id":2,"release_distance":300.0,"estimated_straight_arrival_tick":103,"scheduled_expiry_tick":104,"guidance":"track_locked_target","origin_family":"wand","equipped_family":"wand"}
[PLAYTEST][PROJECTILE] {"event":"impact","generation":1,"attempt":1,"flight_sequence":2,"logical_tick":102,"target_id":2,"applied_damage":40,"origin_family":"wand","equipped_family":"sword"}
```

The new projectile trace is available in editor runs only. Exports do not enable it.

## Performance comparison

Default live gameplay caches the original static arena art at 1 pixel per
logical world unit. For a controlled direct-render A/B, run the same source and
isolated save via CLI, with a separate log path:

```powershell
& .tools\godot\Godot_v4.7.2-stable_win64_console.exe --path . --log-file docs/playtests/latest.log -- --no-static-cache
```

Omit the final `-- --no-static-cache` for the cached variant. Use the same gear,
wave, seed, speed, window size and driver for comparison. Do not force an
unreviewed change in resolution or simulation cadence to improve FPS.

`[PERF]` retains wall-frame intervals and FPS; `[PERF_WORK]` includes mean and
peak main-thread simulation-step pipeline wall time (including callbacks), total
steps executed and mean/peak draw-call monitor samples. These are separate
observations, not pure simulation or GPU timings. Scope or reported window/viewport size changes flush the previous window
before starting a new one; partial windows and last-frame counters must be
distinguished. `[PERF_CONFIG]`
identifies the cache variant. See the current Milo handoff for native QA.
