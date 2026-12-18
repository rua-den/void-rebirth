# W2 web playtest

Base: `e3b6a22563342d90e61cc6dd326be8fd396ffb24` on `develop/v1.0.1`.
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
No gameplay, balance or save schema changes; no merge or release tag.
