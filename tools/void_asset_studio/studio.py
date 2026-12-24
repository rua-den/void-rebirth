"""Loopback-only VOID Asset Studio. No access to arbitrary file paths or graphs."""
import argparse
import base64
import binascii
import io
import json
import re
import secrets
import threading
import webbrowser
import zipfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import comfy
import pipeline as forge

ROOT = forge.ROOT
JOBS = ROOT / "output"
LOCK = threading.Lock()
BUNDLE = ROOT / "library/void_r01"
JOB_ID = re.compile("[0-9a-f]{16}")
BODY_LIMIT = 23 * 1024 * 1024


def folder(name):
    if name == "void_r01":
        return BUNDLE
    if JOB_ID.fullmatch(name):
        return JOBS / name
    raise ValueError("Invalid asset")


def create(cfg):
    if not isinstance(cfg, dict):
        raise ValueError("Expected a JSON object")
    if cfg.get("source") not in ("PNG", "ComfyUI") or cfg.get("key") not in ("alpha", "magenta", "green", "blue"):
        raise ValueError("Unknown source or background key")
    for key, values in {"cell": (128, 256, 384, 512), "cols": range(1, 9), "rows": range(1, 9),
                        "fps": range(0, 31), "size": (384, 512), "seed": range(2**32)}.items():
        if type(cfg.get(key)) is not int or cfg[key] not in values:
            raise ValueError("Invalid " + key)
    if max(cfg["rows"], cfg["cols"]) * cfg["cell"] > 2048:
        raise ValueError("Maximum atlas size is 2048 × 2048")

    graph = None
    if cfg["source"] == "ComfyUI":
        if cfg["key"] == "alpha" or cfg["cols"] * cfg["rows"] != 1 or cfg["fps"]:
            raise ValueError("ComfyUI generates one keyed still per job")
        model, prompt = cfg.get("model"), cfg.get("prompt")
        if not isinstance(model, str) or not isinstance(prompt, str) or not 0 < len(prompt.strip()) <= 800:
            raise ValueError("Select an installed checkpoint and enter a prompt (1–800 characters)")
        if model not in comfy.models():
            raise ValueError("Selected checkpoint is not installed. Reconnect to refresh the list.")
        graph = comfy.workflow(model, prompt.strip(), cfg["size"], cfg["seed"], cfg["key"])
        raw = comfy.render(graph)
    else:
        encoded = cfg.get("png")
        if not isinstance(encoded, str) or not encoded:
            raise ValueError("Select a PNG file")
        if len(encoded) > 4 * ((comfy.LIMIT + 2) // 3):
            raise ValueError("16 MiB PNG file limit")
        try:
            raw = base64.b64decode(encoded, validate=True)
        except (ValueError, binascii.Error) as exc:
            raise ValueError("Invalid PNG upload encoding") from exc
    if not 0 < len(raw) <= comfy.LIMIT:
        raise ValueError("PNG must be non-empty and at most 16 MiB")

    # Reject malformed uploads before generating on-disk work. Keep valid
    # sources that fail visual/Forge checks so the user can inspect them.
    forge.validate_png(io.BytesIO(raw))
    name = secrets.token_hex(8)
    path = folder(name)
    path.mkdir(parents=True)
    (path / "input.png").write_bytes(raw)
    if graph is not None:
        forge.write_json(path / "workflow.json", graph)
    try:
        forge.process(path, cfg)
    except (ValueError, TimeoutError) as exc:
        raise ValueError(f"{exc} • Source saved in output/{name}") from exc
    return name


def archive(path):
    data = io.BytesIO()
    with zipfile.ZipFile(data, "w", zipfile.ZIP_DEFLATED) as z:
        for file in sorted(path.iterdir()):
            if file.is_file() and (file.name in ("manifest.json", "atlas.png", "enemies.png", "clip.tres") or file.suffix == ".tscn"):
                z.write(file, path.name + "/" + file.name)
    return data.getvalue()


class Handler(BaseHTTPRequestHandler):
    def send(self, value, mime="application/json", status=200):
        data = value if isinstance(value, bytes) else json.dumps(value).encode()
        try:
            self.send_response(status)
            self.send_header("Content-Type", mime)
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Content-Security-Policy", "default-src 'self'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'")
            self.end_headers()
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def valid(self):
        host = f"127.0.0.1:{self.server.server_port}"
        return self.headers.get("Host") == host and self.headers.get("Origin", "http://" + host) == "http://" + host

    def do_GET(self):
        if not self.valid():
            return self.send({"error": "Local Studio origin required"}, status=403)
        try:
            if self.path in ("/", "/app.js"):
                html = self.path == "/"
                return self.send((ROOT / ("index.html" if html else "app.js")).read_bytes(),
                                 "text/html; charset=utf-8" if html else "text/javascript; charset=utf-8")
            if self.path == "/models":
                return self.send(comfy.models())
            if self.path == "/jobs":
                manifests = [p for p in JOBS.glob("*/manifest.json") if JOB_ID.fullmatch(p.parent.name)]
                return self.send(["void_r01"] + [p.parent.name for p in sorted(
                    manifests, key=lambda p: (p.stat().st_mtime_ns, p.parent.name), reverse=True)])
            parts = self.path.split("/")
            if len(parts) != 3 or parts[1] not in ("info", "atlas", "export"):
                return self.send({"error": "Not found"}, status=404)
            _, action, name = parts
            path = folder(name)
            doc = json.loads((path / "manifest.json").read_bytes())
            if action == "info":
                return self.send(doc)
            if action == "atlas":
                return self.send((path / ("enemies.png" if name == "void_r01" else "atlas.png")).read_bytes(), "image/png")
            return self.send(archive(path), "application/zip")
        except comfy.ComfyError as exc:
            return self.send({"error": str(exc)}, status=503)
        except (FileNotFoundError, ValueError):
            return self.send({"error": "Asset not found or no longer available"}, status=404)
        except OSError as exc:
            self.log_error("%s", exc)
            return self.send({"error": "Could not read the local Studio files. Check the console."}, status=500)

    def do_POST(self):
        if not self.valid() or self.path != "/build" or self.headers.get_content_type() != "application/json":
            return self.send({"error": "Local Studio JSON request required"}, status=403)
        if not LOCK.acquire(False):
            return self.send({"error": "Studio busy. Wait for the current job."}, status=409)
        try:
            try:
                length = int(self.headers.get("Content-Length", "0"))
            except ValueError:
                return self.send({"error": "Invalid request length"}, status=400)
            if not 0 < length <= BODY_LIMIT:
                return self.send({"error": "Request too large or empty"}, status=413)
            self.connection.settimeout(30)
            body = self.rfile.read(length)
            if len(body) != length:
                return self.send({"error": "Incomplete upload"}, status=400)
            try:
                cfg = json.loads(body)
            except (ValueError, UnicodeError, RecursionError):
                return self.send({"error": "Malformed JSON upload"}, status=400)
            return self.send({"id": create(cfg)})
        except comfy.ComfyError as exc:
            return self.send({"error": str(exc)}, status=502)
        except TimeoutError as exc:
            return self.send({"error": str(exc)}, status=504)
        except ValueError as exc:
            return self.send({"error": str(exc)}, status=400)
        except OSError as exc:
            self.log_error("%s", exc)
            return self.send({"error": "Could not write to Studio's output directory. Check the console."}, status=500)
        finally:
            LOCK.release()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--no-browser", action="store_true", help="print the URL without launching a browser")
    parser.add_argument("--port", type=int, default=8787, help="loopback port (default: 8787)")
    args = parser.parse_args()
    if not 0 <= args.port <= 65535:
        parser.error("port must be 0–65535")
    try:
        server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    except OSError as exc:
        parser.exit(1, f"Could not bind Studio to 127.0.0.1:{args.port}: {exc}\n")
    with server:
        url = f"http://127.0.0.1:{server.server_port}"
        print(url, "- Ctrl+C to stop", flush=True)
        if not args.no_browser:
            webbrowser.open(url)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
