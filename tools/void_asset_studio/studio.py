"""Loopback-only VOID Asset Studio. No access to arbitrary file paths or graphs."""
import base64
import io
import json
import os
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


def folder(name):
    if name == "void_r01":
        return BUNDLE
    if re.fullmatch("[0-9a-f]{16}", name):
        return JOBS / name
    raise ValueError("Invalid asset")


def create(cfg):
    if cfg.get("source") not in ("PNG", "ComfyUI") or cfg.get("key") not in ("alpha","magenta","green","blue"):
        raise ValueError("Unknown input")
    for key, values in {"cell":[128,256,384,512], "cols":range(1,9), "rows":range(1,9),
                        "fps":range(0,31), "size":[384,512], "seed":range(2**32)}.items():
        if type(cfg.get(key)) is not int or cfg[key] not in values:
            raise ValueError("Invalid " + key)
    if max(cfg["rows"],cfg["cols"])*cfg["cell"] > 2048:
        raise ValueError("Maximum atlas size is 2048 × 2048")
    if cfg["source"] == "ComfyUI":
        if cfg["key"] == "alpha" or cfg["cols"]*cfg["rows"] != 1 or cfg["fps"]:
            raise ValueError("ComfyUI generates one keyed still per job")
        if cfg["model"] not in comfy.models() or not 0 < len(cfg["prompt"].strip()) <= 800:
            raise ValueError("Select an installed checkpoint and enter a prompt")
        graph = comfy.workflow(cfg["model"], cfg["prompt"], cfg["size"], cfg["seed"], cfg["key"])
        raw = comfy.render(graph)
    else:
        raw = base64.b64decode(cfg.pop("png"), validate=True)
    if len(raw) > comfy.LIMIT:
        raise ValueError("16 MiB file limit")
    name = secrets.token_hex(8)
    path = folder(name)
    path.mkdir(parents=True)
    (path/"input.png").write_bytes(raw)
    if cfg["source"] == "ComfyUI":
        forge.write_json(path/"workflow.json", graph)
    try:
        forge.process(path, cfg)
    except Exception as exc:
        raise ValueError(f"{exc} • Source saved in output/{name}") from exc
    return name


def archive(path):
    data = io.BytesIO()
    with zipfile.ZipFile(data, "w", zipfile.ZIP_DEFLATED) as z:
        for file in path.iterdir():
            if file.name in ("manifest.json","atlas.png","enemies.png","clip.tres") or file.suffix == ".tscn":
                z.write(file, path.name + "/" + file.name)
    return data.getvalue()


class Handler(BaseHTTPRequestHandler):
    def send(self, value, mime="application/json", status=200):
        data = value if isinstance(value,bytes) else json.dumps(value).encode()
        self.send_response(status)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Content-Security-Policy", "default-src 'self'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'")
        self.end_headers()
        self.wfile.write(data)

    def valid(self):
        host = f"127.0.0.1:{self.server.server_port}"
        return self.headers.get("Host") == host and self.headers.get("Origin", "http://"+host) == "http://"+host

    def do_GET(self):
        if not self.valid():
            return self.send({}, status=403)
        try:
            if self.path in ("/","/app.js"):
                html = self.path == "/"
                return self.send((ROOT/("index.html" if html else "app.js")).read_bytes(),
                                 "text/html; charset=utf-8" if html else "text/javascript")
            if self.path == "/models":
                return self.send(comfy.models())
            if self.path == "/jobs":
                return self.send(["void_r01"] + [p.parent.name for p in sorted(
                    JOBS.glob("*/manifest.json"), key=os.path.getmtime, reverse=True)
                    if re.fullmatch("[0-9a-f]{16}",p.parent.name)])
            _, action, name = self.path.split("/")
            path = folder(name)
            doc = json.loads((path/"manifest.json").read_bytes())
            if action == "info":
                return self.send(doc)
            if action == "atlas":
                return self.send((path/("enemies.png" if name=="void_r01" else "atlas.png")).read_bytes(),"image/png")
            if action == "export":
                return self.send(archive(path),"application/zip")
            return self.send({},status=404)
        except Exception as exc:
            return self.send({"error":str(exc)},status=400)

    def do_POST(self):
        if not self.valid() or self.path != "/build" or self.headers.get("Content-Type") != "application/json":
            return self.send({},status=403)
        if not LOCK.acquire(False):
            return self.send({"error":"Studio busy"},status=409)
        try:
            length = int(self.headers.get("Content-Length",0))
            if not 0 < length <= 23*1024*1024:
                return self.send({"error":"Request too large"},status=413)
            self.connection.settimeout(30)
            cfg = json.loads(self.rfile.read(length))
            self.send({"id":create(cfg)})
        except Exception as exc:
            self.send({"error":str(exc)},status=400)
        finally:
            LOCK.release()


if __name__ == "__main__":
    with ThreadingHTTPServer(("127.0.0.1", 8787), Handler) as server:
        url = "http://127.0.0.1:8787"
        print(url, "- Ctrl+C to stop")
        webbrowser.open(url)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
