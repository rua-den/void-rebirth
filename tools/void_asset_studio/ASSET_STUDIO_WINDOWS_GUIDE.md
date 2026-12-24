# Windows playbook · Studio V0.1

**Target, not a passed machine test:** Windows x64, RTX A1000 Laptop 4 GB, 32 GB RAM. The branch was exercised on Linux. Cross-downloading Windows wheels and exercising a Unicode directory on Linux are not evidence that a native Windows launcher or driver has run.

## Start locally

1. Check out **experiment/void-asset-studio-r01**, not main. Open `tools\void_asset_studio` in Explorer. A path such as `C:\Game Dev\Mỹ thuật VOID\` should be acceptable; keep the **whole folder** together. Avoid read-only locations. For a pre-existing install after moving it, recreate the disposable venv instead of moving a Windows venv between paths. Keep `output\` (job history/sources) backed up.
2. Install 64-bit CPython 3.12, including the Windows launcher. In a terminal: `py -3.12 --version` and `py -3.12 -c "import struct; print(struct.calcsize('P') * 8)"` (expect 64). Start.cmd builds a Studio-only environment. Inspect errors in its console; `http://127.0.0.1:8787/` opens the workbench. Leave the console running. Use only loopback, do not forward ports or bind to a public interface.
3. Double-click **Start.cmd**. The first install normally needs PyPI. After installation the art library, imports, previews and exports require neither Internet nor ChatGPT credentials. A paid AI subscription is not part of this pipeline. No checkpoint is included. Dry test: select **VOID • Bestiary R01**, choose Grunt, toggle flip, backdrop and pivot. Download PNG and ZIP. Reopen the ZIP in a disposable Godot project, **outside** a `.gdignore` parent.
4. Offline bootstrap if needed: on a connected machine stage the exact CPython 3.12 x64 wheels. In the Studio folder:
   ```bat
   py -3.12 -m pip download --only-binary=:all: --platform win_amd64 --implementation cp --python-version 3.12 --abi cp312 -r requirements.txt -d wheelhouse
   ```
   Copy Studio and the wheelhouse to the disconnected target, then in its Studio directory:
   ```bat
   set "PIP_NO_INDEX=1"
   set "PIP_FIND_LINKS=wheelhouse"
   call Start.cmd
   ```
   Use a relative wheelhouse path (the launcher opens the Studio folder) to avoid splitting a spaced path. Keep exact wheel bytes. The current requirements pin versions, not hashes. Do not commit the wheelhouse, model files or venv. Never mix packages from portable ComfyUI into this venv.
5. Existing art: select **Nhập PNG**. For an already transparent source choose alpha; for a known solid matte pick the matching key absent from the sprite. Specify the real regular grid, and choose animation only for independently authored poses. For 4×2 use at most 512 px output cells (2048 px per axis). Wrong key/grid must be fixed in source settings, not by treating a failed pack as accepted. Test history by stopping the server (Ctrl+C), restarting, reopening the same job and re-exporting it.

## Optional local inference — not required to use Forge

- Use a trusted installed ComfyUI portable distribution with its own embedded Python. Supply your own authorized **SD 1.5-compatible**, single-file checkpoint *with* CLIP + VAE in `ComfyUI\models\checkpoints\`. Avoid untrusted executable model formats and unreviewed custom nodes. No weights are fetched by Studio. The upstream [ComfyUI CLI definitions](https://github.com/Comfy-Org/ComfyUI/blob/master/comfy/cli_args.py) describe the current flags; your installed portable build is authoritative. Leave the two services separate.
- Drag the folder containing **both** `python_embeded` and `ComfyUI` onto **Comfy-4GB.cmd**. One service on `127.0.0.1:8188`. Keep `--lowvram --cpu-vae --reserve-vram 0.7 --preview-method none` and batch **1**; CPU VAE moves the decoder cost, it does not prove a VRAM ceiling. Newer dynamic VRAM implementations may manage low-VRAM mode differently: preserve console diagnostics, don't quietly remove the reserve or change providers.
- In Studio choose ComfyUI, reconnect, select an explicitly compatible checkpoint, short subject and a key absent from its palette. Start at **512×512**, Euler, 20 steps, batch 1. Close games/Blender before running. If OOM, confirm no queued/running duplicate in ComfyUI, try **384×384** with CPU VAE and one batch. Reducing the export cell is not the same as lowering inference resolution. Do not drop the safety reserve or auto-retry a timed-out queue item.
- If the node list or checkpoint is empty, first confirm the service and correct folder. A listed filename does not prove architecture, license, compatibility or available memory. Missing queue output/timeout: inspect ComfyUI history and console, do not charge another service or synthesize placeholder art. Save successful `input.png` and `workflow.json` with the job output.
- Record: branch + full SHA, `godot --version`, Python/ComfyUI versions, NVIDIA driver/CUDA, checkpoint **identifier or digest** (no file sharing needed), available dedicated GPU memory at idle, total run time incl. first load vs warm run, system peak RAM, peak dedicated GPU memory and source/atlas hashes. If available run `nvidia-smi --query-gpu=timestamp,name,memory.total,memory.used --format=csv -lms 500` in a second terminal. These are polled device-wide readings; WDDM may not report per-process VRAM. Say “not exposed” where appropriate. Prove actual inference by preserving executable workflow, successful history/returned PNG and real generated pixels, not just a discovered checkpoint.

## Native art bench (Godot 4.8 Standard)

Put the official Godot 4.8 Standard console executable on PATH or pass its full path. From the Studio directory in a terminal:

```bat
.venv\Scripts\python.exe validation\run_native.py --godot "C:\Godot\Godot_v4.8-stable_win64_console.exe" --out "%TEMP%\VOID R01 check"
```

This copies fixtures to a fresh temp project, imports vendor-neutral Godot resources, renders both facings, then samples four crowd sizes. Add `--preview` to open the isolated Kane + eight-foe scene and close the window manually; that option is a viewer, not a benchmark. Check actual engine/device in JSON before treating results as hardware evidence. Don't run on a display session that substitutes a software adapter. For a full product acceptance playtest, target W2 needs **separate owner authorization**; this tool does not touch game saves or change the live renderer.

## Troubleshooting in one minute

|Symptom|First check|
|---|---|
|No browser tab|Keep console open; go to literal `http://127.0.0.1:8787/`. If port occupied, stop your other Studio process.|
|Install/permissions error|Python 3.12 x64, writable folder, matching wheels, available disk; don't run the Studio server as administrator.|
|Black/opaque sprite or missing limbs|Wrong key or input transparency, nonmatching grid or clipped source; inspect on both backgrounds. Purple subjects often need green, not magenta.|
|Static sprite “doesn't animate”|Correct for all eight bundled R01 enemies. Import real pose frames before using playback or a clip export.|
|Godot can't find atlas|Extract the complete ZIP into a fresh test project outside the Studio's ignored folder, preserving relative paths. Wait for import then open the scene, not raw JSON.|
