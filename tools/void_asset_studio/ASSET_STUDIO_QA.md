# V0.1 independent QA · local asset studio only

**Tested candidate:** `db3f473f60fa6cc812c46ffc3bd44aca2895a5b6` on `experiment/void-asset-studio-r01`. Baseline: `19a1f44abf64dd147535b76e5000b2646f33302e`. **Decision: PASS for tested Linux staging workflows; target Windows/A1000 and production promotion remain unqualified.** This is not a W2 playtest.

**Reproduced and closed:** (1) a real indexed PNG with tRNS alpha range 0–255 was rejected as opaque at baseline (HTTP 400); accepted on candidate (200); (2) enter invalid PNG cols=9, switch to ComfyUI: a hidden form input blocked submission on baseline; on candidate hidden input is disabled, form valid. Baseline 5/5 unit tests missed these; candidate 10/10 passed. Both paths were checked through Chromium, not just unit assertions.

| Gate | Independent result |
|---|---|
| Bootstrap / third-party origin | **PASS Linux**: fresh CPython 3.12.16 venv installed the three exact wheels. Checked all three vendor scripts + LICENSE byte-for-byte against a separately fetched upstream rev `5375f7d274acc40ef20638d9bcc9777dc6eba599`. Passed stills + clip processing with Python `socket.connect`, DNS and bind blocked for the processor and descendants. Does not assert OS firewall coverage or offline *first* install. |
| Workspace path | **PASS Linux Unicode + spaces**, entire entry point, files, Forge child and outputs passed under a path containing `Đường thử nghiệm/VOID Asset Studio`. Windows x64 binary wheel files independently ZIP-tested and SHA-256 matched official PyPI; quoted batch launchers reviewed, **NOT_RUN native Windows**. |
| Browser | **PASS**: headless Chromium 158, Playwright, actual `studio.py` on 127.0.0.1:8787. Selected all 8 sprites; checked per-sprite stats, pixel change/restore with flip & pivot toggle, stage backdrop, 4 input keys and cell options (128–512), kind, FPS, rows/cols, model/prompt/seed, PNG/ZIP downloads, history. No uncaught JS errors. |
| Import/export | **PASS** alpha, indexed transparency and green/magenta/blue keys; 4×2 multi-grid at 8 FPS, real playback and stop, no synthesized poses. Rejected corrupt/non-PNG, >4 MP, >16 MiB, invalid rows/cols/FPS, opaque RGB in alpha mode and >2048 output axis. Browser downloads, preview URL, ZIP atlas and manifest checksum matched. |
| Portable Godot | **PASS** fresh project from actual downloaded ZIPs: 8 packages, 14 static scene registrations (8 bundled + 6 single imports), 1 imported clip with 8 region/pivot/RID frames, clip autoplay, reported 8 FPS. The sheet probe uses a grid of supplied stills to test order and timing only, **not authored enemy animations**. |
| History | **PASS** selected job survives reload in same browser profile. A full server restart + fresh browser context listed all seven checked jobs, reloaded a saved job and produced the same PNG hash. Fresh browsers need not remember last selection. |
| ComfyUI adapter | **PASS fixture only**: no service originally on 8188. Started controlled localhost HTTP fixture then reconnected, checked 512/384 batch=1, fixed seed, 1 pending poll then completed, PNG retrieval + saved `input.png` and `workflow.json`; error/OOM + completed-without-image reached UI. Timed the *real client* against indefinitely pending HTTP history with shortened 0.25 s deadline: one POST, no cancel/automatic retry. Normal configured deadline 900 s (not a 15-min soak). No paid services, weights or fallback art. |
| Real diffusion | **BLOCKED / NOT_RUN**: no connected Windows laptop, GPU device or running ComfyUI/checkpoint. No generation time, peak physical VRAM or 4 GB fit claimed. An HTTP fixture is not real inference. |
| Art / compatibility | **PASS static registration only**. Exact atlas `9792c907ccf398ee72b72f15d6f1d564c69be4a48a12340247b80c854fb6a13d`, 1536×768 RGBA, 8 non-overlapping 384² tiles with >=4 px transparent guard and cell-local pivots. Reimported .tscn regions, offsets, filter and shared texture. Source hash is declared; original source PNG unavailable for independent hash comparison. |

## Native visual and load review

Fresh temporary project, untouched production game/save. Ran `python validation/run_native.py --out EVIDENCE` with a dedicated X11 dummy server, Godot 4.8 Standard Compatibility, Linux llvmpipe, 1280×720. Checked 8 enemies, both facings and 48/64/96/128 **cell sizes** (not visible sprite heights), alongside production Kane and all 8 original enemy scenes. Swarmer claw extends 11 source px below declared foot pivot, Shieldbearer shield 4; not the same as misplaced feet. Spitter sac and Colossus orange facets still read at 48; Warden crown and facial details need 96–128. R01's denser painted surfaces contrast with Kane's sparse outline. A uniform 128px cell makes Brute/Warden/Colossus smaller than stock; approve per-role size and authored motion before considering integration.

| Isolated static actors | frame p50 / p95 / p99 (ms) | median draw calls | sampled process peak RSS (MiB) |
|---:|---:|---:|---:|
| 30 | 9.16 / 21.09 / 63.22 | 1 | 207.6 |
| 60 | 10.68 / 26.56 / 57.49 | 1 | 205.8 |
| 100 | 11.42 / 36.41 / 53.20 | 1 | 205.7 |
| 200 | 15.32 / 29.76 / 71.96 | 1 | 205.8 |

Each run: 61 warm-up frames + 120 measured intervals, transforms move the still actors, 1 shared texture RID. These observations describe this **software renderer** only (no gamespeed/AI, hits, particles, signed Win64, iGPU or A1000 acceptance). Driver-reported texture/video counters in JSON aren't measured physical VRAM. No full-game suite, Windows launcher or enemy animation acceptance. See [machine-readable receipt](qa/evidence/independent_results.json), [actual browser library](qa/evidence/browser-bestiary.png), [actual sheet playback panel](qa/evidence/browser-sheet.png), and [the Godot images](validation/evidence/).
