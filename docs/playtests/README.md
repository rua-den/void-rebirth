# Development playtest log

## Share a session

When running the main scene from the editor (F5), each graphical playtest creates a new
`docs/playtests/sessions/playtest-<UTC>-<process>.jsonl` file. Use **Settings → Open Logs**
to locate the directory. Quit normally to write the last events. Stage the desired file
with Git. Nothing is uploaded automatically.

Each line is a JSON object. The file includes area, wave, weapon, skill state, display options,
boss transitions, performance summaries and bag and floor counts. It excludes click targets,
keys, chat, paths, save contents and raw console text. The final event is `end` after normal
shutdown. A forced stop can leave the last buffered events unwritten. Headless tests and
exported builds do not create repository files.

## Local console

Godot Editor F5 automatically opens the W2
reward playtest and writes `docs/playtests/playtest-local.log`. This path is
project-relative and Git-ignored. It captures stdout, warnings, errors and
`[PERF]`/`[PERF_WORK]` from the editor-launched game.

Quit normally, then attach `playtest-local.log` or paste the relevant lines in
the bug report. Save a separate copy before another run if needed: F5 replaces
the local log. Keep `docs/playtests/latest.log` and other tracked QA logs as
historical evidence. Do not commit saves, caches or exported builds.
Ordinary standalone launches still use `user://logs/godot.log` unless a log path
is explicitly supplied.

## W1 Wand shots (editor F5)

After a normal F5 run, you can share the log without recording video. In PowerShell:

```powershell
Select-String -Path docs/playtests/playtest-local.log -SimpleMatch '[PLAYTEST][PROJECTILE]'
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
& .tools\godot\Godot_v4.7.2-stable_win64_console.exe --path . --log-file docs/playtests/cache-compare-local.log -- --no-static-cache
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
