#!/usr/bin/env python3
"""Prepare a single-threaded Godot 4.8 Web export for static HTTPS hosting."""
import gzip
import re
import shutil
import sys
from pathlib import Path


def once(text, old, new):
    if text.count(old) != 1:
        raise ValueError(f"Unexpected Godot Web template ({old!r})")
    return text.replace(old, new, 1)


def pack(directory):
    wasm = directory / "index.wasm"
    packed = directory / "index.wasm.gz"
    with wasm.open("rb") as source, packed.open("wb") as target:
        with gzip.GzipFile(filename="", fileobj=target, mode="wb", compresslevel=6, mtime=0) as stream:
            shutil.copyfileobj(source, stream)
    # Preserve Godot's preloader/progress and return an application/wasm stream.
    js = directory / "index.js"
    js_text = once(js.read_text(encoding="utf-8"), "return fetch(file).then(function (response) {", """const wasmGzip = file === 'index.wasm';
        return fetch(wasmGzip ? file + '.gz' : file).then(function (response) {""")
    js_text = once(js_text, "const tr = getTrackedResponse(response, tracker[file]);", """const tr = getTrackedResponse(response, tracker[file]);
            if (wasmGzip) {
                return new Response(tr.body.pipeThrough(new DecompressionStream('gzip')), {
                    headers: {'Content-Type': 'application/wasm'}
                });
            }""")
    html = directory / "index.html"
    html_text = html.read_text(encoding="utf-8")
    html_text, matches = re.subn(r'("index\.wasm":)\d+', lambda m: m[1] + str(packed.stat().st_size), html_text)
    if matches != 1:
        raise ValueError("Missing Godot Web download size")
    html_text = once(html_text, 'device-width, user-scalable=no, initial-scale=1.0', 'device-width, initial-scale=1.0, viewport-fit=cover')
    html_text = once(html_text, '\t\t<script src="index.js"></script>', '''        <div id="web-entry" style="position:fixed;inset:0;z-index:5;display:grid;place-content:center;padding:20px;text-align:center;background:#101320;font:16px system-ui">
            <h1 style="margin:0;letter-spacing:.12em">VOID REBIRTH</h1>
            <p>Web playtest · W2 / v1.0.1<br>Điện thoại: xoay ngang để chơi.</p>
            <button id="web-play" type="button" style="font:700 1rem system-ui;min-height:48px;color:white;background:#533695;border:1px solid #8f70d1;border-radius:8px;padding:12px">Vào game</button>
        </div>
        <script src="index.js"></script>''')
    html_text = once(html_text, "const engine = new Engine(GODOT_CONFIG);", """const engine = new Engine(GODOT_CONFIG);
const startupErrors = [];
let openingProfile = true;
function captureError(...parts) {
    console.error(...parts);
    if (openingProfile) {
        startupErrors.push(parts.join(' ').slice(0, 500));
        if (startupErrors.length > 12) startupErrors.shift();
    }
}
window.voidRebirthShowProfileFailure = (detail) => {
    openingProfile = false;
    const panel = document.createElement('div');
    panel.setAttribute('role', 'alert');
    panel.style.cssText = 'position:fixed;z-index:10;inset:8% 12%;overflow:auto;padding:18px;background:#171b2a;color:white;border:1px solid #786895;font:16px system-ui;touch-action:pan-y';
    const title = document.createElement('strong');
    title.textContent = 'W2: Không nạp được hồ sơ';
    const hint = document.createElement('p');
    hint.textContent = 'Chụp ô này gửi lại để kiểm tra. Không xoá dữ liệu Chrome.';
    const details = document.createElement('pre');
    details.style.whiteSpace = 'pre-wrap';
    details.textContent = [detail || 'PROFILE_LOAD_FAILED: không có mã lỗi từ game', ...startupErrors].join(String.fromCharCode(10));
    panel.append(title, hint, details);
    document.body.append(panel);
};""")
    html_text = once(html_text, "setStatusMode('progress');\n\t\tengine.startGame({",
        """document.getElementById('web-play').addEventListener('click', () => {
        if (!navigator.locks) {
            displayFailureNotice('Hãy mở bản chơi thử bằng Chrome hoặc Edge qua HTTPS.');
            return;
        }
        document.getElementById('web-entry').remove();
        if (matchMedia('(pointer: coarse)').matches && document.documentElement.requestFullscreen) {
            document.documentElement.requestFullscreen().then(() => {
                if (screen.orientation && screen.orientation.lock) screen.orientation.lock('landscape').catch(() => {});
            }).catch(() => {});
        }
        setStatusMode('progress');
        navigator.locks.request('void-rebirth-w2-profile-v1', {ifAvailable: true}, async (lock) => {
            if (!lock) throw new Error('Game đang mở ở tab khác. Đóng tab đó rồi tải lại trang này.');
            window.voidRebirthW2LeaseHeld = true;
            let release;
            const exited = new Promise((resolve) => { release = resolve; });
            try {
                await engine.startGame({
                    onExit: () => { release(); location.reload(); },
                    onPrintError: captureError,
                    onPrint: (...parts) => {
                        console.log(...parts);
                        if (parts.join(' ').includes('profile_ready')) openingProfile = false;
                    },""")
    html_text = once(html_text, "}).then(() => {\n\t\t\tsetStatusMode('hidden');\n\t\t}, displayFailureNotice);", """});
                setStatusMode('hidden');
                await exited;
            } finally {
                window.voidRebirthW2LeaseHeld = false;
            }
        }).catch(displayFailureNotice);
        }, {once: true});""")
    html_text = once(html_text, "console.error(err);", "console.error(err);\n        document.getElementById('web-entry')?.remove();")
    html_text = once(html_text, "if (missing.length !== 0) {", """if (typeof DecompressionStream !== 'function') {
        displayFailureNotice('Trình duyệt chưa hỗ trợ giải nén. Hãy mở bằng Chrome hoặc Edge đã cập nhật.');
        return;
    }
    if (missing.length !== 0) {""")
    js.write_text(js_text, encoding="utf-8", newline="\n")
    html.write_text(html_text, encoding="utf-8", newline="\n")
    wasm.unlink()


if __name__ == "__main__":
    pack(Path(sys.argv[1]).resolve())
