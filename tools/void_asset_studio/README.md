# VOID Asset Studio

Local Windows workbench for static sprites and pre-drawn animation sheets. The included bestiary is a staging library. The enclosing .gdignore keeps the workbench, venv and source art out of the game's import tree. No changes to combat, saves, launch flow or the live renderer.

## Start

1. Install 64-bit Python 3.12 with the Windows Python launcher. Check with `py -3.12 --version`.
2. Double-click **Start.cmd** in this folder. The first launch needs an internet connection for three Python wheels. The isolated .venv is separate from ComfyUI. Keep the console open. Visit http://127.0.0.1:8787 if the browser did not open. Ctrl+C stops Studio.
3. Start with **VOID • Bestiary R01**. Click a creature and use **Lật**, **Nền** and **Neo** to check facing, alpha and feet. **PNG** downloads the atlas. **Gói Godot** exports the current package to a ZIP.
4. To process an existing PNG choose **Nhập PNG**, set columns and rows, and match the actual background. Use Alpha only for true transparency (including indexed PNG transparency). For clips supply a regular grid of existing poses in playback order, left to right then top to bottom. Choose Animation and FPS. The studio does not infer missing poses or synthesize motion from a still.

## ComfyUI on the RTX A1000 Laptop 4 GB

Run your existing local ComfyUI on 127.0.0.1 port 8188. Alternatively drag the Windows portable folder containing python_embeded and ComfyUI onto **Comfy-4GB.cmd**. Use one instance. It starts a dedicated session with built-in nodes, CPU VAE, preview disabled, a 0.7 GB reserve, offline mode and low-VRAM mode (may be ignored by dynamic VRAM). Close competing GPU apps. If an older release rejects an option, use its normal launcher. Do not expose either port publicly.

Bring a trusted, licensed SD 1.5-compatible single-file checkpoint with CLIP and VAE in ComfyUI/models/checkpoints. No weights, cloud credentials or paid calls are included. The menu lists all local checkpoint names and cannot determine architecture. Choose a compatible one. Select **ComfyUI**, **Kết nối lại**, enter a short English subject and select a key color absent from the subject. Generate one 512 px image at a time, batch 1, Euler, 20 steps. Try 384 px on memory pressure. Reducing the output cell alone does not reduce sampling memory. The 4 GB settings are a starting point, not a hardware benchmark.

ComfyUI supplies a still via PreviewImage. Studio keeps input.png and workflow.json under output/<id> along with Forge diagnostics when available. On a poor matte inspect the source, change key or regenerate with a new seed. For purple creatures prefer green if they have no green details. No automatic code-art fallback. A timeout does not cancel a job already submitted to ComfyUI. The studio has no cloud mode. After installing dependencies and weights the core workflow runs locally.

## Godot 4.8

Extract a package inside a test project outside any .gdignore folder. Keep the files together. For the bundled pack you can also copy library/void_r01 directly. Each .tscn uses one region of the shared PNG. Instance the root at ground contact, uniformly scale to the desired display size and mirror once about the root for left facing. Keep collisions and damage in the existing simulation. The manifest uses top-left cell-local pivots in pixels, +X facing, +Y down, and [x,y,w,h] atlas rectangles. The bounds are [left,top,right,bottom) within each cell. Its schema is for Studio staging. Live registration and gameplay approval remain separate.

For imported animation sheets instance `clip.tscn` to loop the authored frames at the selected FPS with the manifest’s fixed pivot. To wire an existing node, assign `clip.tres` to `AnimatedSprite2D.sprite_frames`, select `preview`, use `centered=false` and offset equal to the negative manifest pivot. Treat FPS as presentation only. Review pose alignment visually. The QA label reports Forge's own checks and cannot guarantee correct key selection, likeness or anatomical contact.

Inputs are still PNGs up to 16 MiB and 4 megapixels. Each output axis is capped at 2048 px, at most eight rows or columns, with four transparent guard pixels required. Each job that reaches Forge gets a separate output directory in this checkout. Completed jobs persist across restarts; a rejected matte can leave a source and diagnostics without publishing a package. Back it up before moving or deleting Studio. Generated jobs, weights and venv are excluded from Git.

## Provenance and testing

R01 uses original ChatGPT ImageGen art with a magenta key, soft matte and two-pixel edge despill. The 1536 × 768 packed atlas holds eight separate stills in 384 px cells, five foes and three bosses. It is not an animation. Pivots are individually adjusted, especially the Swarmer claw and Shieldbearer shield. Only the packed atlas is needed for the scenes. Source hash and final PNG hash are in the manifest.

The vendor folder contains the three unchanged Python processing modules from [Agent Sprite Forge](https://github.com/0x0funky/agent-sprite-forge/tree/5375f7d274acc40ef20638d9bcc9777dc6eba599/skills/generate2dsprite/scripts) with its MIT license. Studio uses the local sheet processor directly. It does not install global agent skills.

Run `.venv\Scripts\python.exe -m unittest -v` here. The tests exercise the real Forge scripts and a fixture implementing the local ComfyUI HTTP protocol. For a browser smoke test on another loopback port, run `python studio.py --no-browser --port 8788` in the isolated Studio environment. A real checkpoint, Windows launcher, target GPU measurements and the full VOID regression suite require separate qualification.

Branch owner: VOID project owner. Base db649f4b494167b700fe546208d993e7d4a2f88e. Retire only after owner-directed integration or archival.
