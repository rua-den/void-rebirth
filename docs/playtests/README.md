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
