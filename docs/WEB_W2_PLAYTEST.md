# W2 web playtest

Export preset: "Web Playtest". The packer rewrites the Godot 4.8 template and stops if the template text changed.
Use official Godot 4.8 (6b1d9928d) and the matching export templates.

```sh
mkdir -p artifacts/web/w2
godot --headless --editor --path . --import
godot --headless --path . --export-release "Web Playtest" artifacts/web/w2/index.html
python3 tools/web/pack_static.py artifacts/web/w2
```

Serve the output directory over HTTPS at `/w2/`. No cross-origin isolation
is required (single-threaded GL Compatibility). Do not set a
Content-Encoding header on the .wasm.gz file; the loader decompresses it
as WebAssembly. Use a current Chrome or Edge build with WebGL 2 and Web
Locks. Fullscreen and landscape lock are best effort; rotate the phone
manually if needed.

W2 launches normally, using its authored reward-playtest profile namespace.
The browser release uses an exclusive Web Lock across the session because
browsers cannot bind native UDP sockets. The checked save protocol and native
loopback lease are otherwise retained. One active W2 tab per browser origin.
Browser save data is local to the browser and separate from APK and W1.
No gameplay, balance or save schema changes; not a public release.

## Limits

- Keep `variant/thread_support=false`. The save lease reads the page through `JavaScriptBridge`, which works only on the main thread; with threads the checkpoint worker would report the save as busy.
- The Web Lock excludes other tabs, not a second save store inside the same page.
- Checked 2026-12-23: export, packing and boot to the menu in headless Edge. NOT_RUN: combat, save and reload, two tabs, touch, a real phone. A few symbols render as boxes because browsers have no system fallback font.
