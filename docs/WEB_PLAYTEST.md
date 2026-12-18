# Web playtest (W1)

Development-only build from main `c3dc43ffde18727b6369dd94c065bf68a0f69021`. It uses stock W1 gameplay and the GL Compatibility renderer. No Android preset, release tag, merge or combat/save contract change.

With official Godot 4.7.2 and its matching export templates:

```sh
mkdir -p artifacts/web
godot --headless --editor --path . --import
godot --headless --path . --export-release "Web Playtest" artifacts/web/index.html
python3 tools/web/pack_static.py artifacts/web
```

Serve the generated directory over HTTPS. Do not open the HTML with `file://`. The output is single-threaded and does not require cross-origin isolation. The explicit gzip asset is served as a normal file, without setting Content-Encoding on it; the loader decompresses it into a WebAssembly response. Current Chrome/Edge should be used; mobile fullscreen and landscape lock are best effort. Browser data is separate from Android/desktop saves.

Playtest: tap Vào game → Open Pack → equip starting gear → Start → Return to Menu → reload and confirm the gear remains equipped. In mobile, use landscape and browser touch controls.
