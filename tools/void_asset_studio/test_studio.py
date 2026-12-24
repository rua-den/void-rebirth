"""Run with python -m unittest -v. HTTP fixtures never load a model."""
import base64
import hashlib
import io
import json
import tempfile
import threading
import unittest
import urllib.error
import urllib.parse
import urllib.request
import zipfile
from contextlib import contextmanager
from pathlib import Path
from unittest.mock import patch

from PIL import Image, ImageDraw

import comfy
import pipeline
import studio


def sheet(mode="RGBA", key=(0, 0, 0, 0), size=(180, 180), *, indexed=False):
    """Small geometry-only test signal, not an art source."""
    image = Image.new(mode, size, key)
    brush = ImageDraw.Draw(image)
    for y in (0, 90):
        for x in (0, 90):
            brush.rectangle((x + 23, y + 17, x + 58, y + 65), fill="#745297")
    if indexed:
        image = image.convert("P")
        image.info["transparency"] = image.getpixel((0, 0))
    output = io.BytesIO()
    image.save(output, "PNG")
    return output.getvalue()


def encode(png):
    return base64.b64encode(png).decode()


@contextmanager
def running(handler):
    with studio.ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield server, f"http://127.0.0.1:{server.server_port}"
        finally:
            server.shutdown()
            thread.join()


class Fixture(studio.BaseHTTPRequestHandler):
    def respond(self, data):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(data if isinstance(data, bytes) else json.dumps(data).encode())

    def do_GET(self):
        if self.path.startswith("/object_info/"):
            choices = getattr(self.server, "choices", [["Tếst model.safetensors"]])
            data = {"CheckpointLoaderSimple": {"input": {"required": {"ckpt_name": choices}}}}
        elif self.path == "/history/job":
            self.server.polls = getattr(self.server, "polls", 0) + 1
            if self.server.polls == 1:
                data = {}
            else:
                data = getattr(self.server, "history", {"job": {
                    "status": {"completed": True, "status_str": "success"},
                    "outputs": {"7": {"images": [dict(filename="Ảnh 01.png", subfolder="tmp folder", type="temp")]}}
                }})
        elif self.path.startswith("/view?"):
            self.server.view = urllib.parse.parse_qs(urllib.parse.urlsplit(self.path).query)
            data = getattr(self.server, "image", sheet("RGB", (0, 255, 0)))
        else:
            return self.send_error(404)
        self.respond(data)

    def do_POST(self):
        if self.path != "/prompt":
            return self.send_error(404)
        if getattr(self.server, "reject_prompt", False):
            return self.send_error(400, "Invalid workflow")
        self.server.graph = json.loads(self.rfile.read(int(self.headers["Content-Length"])))["prompt"]
        self.respond(getattr(self.server, "prompt_reply", {"prompt_id": "job"}))


class Studio(unittest.TestCase):
    def setUp(self):
        self.png = (studio.BUNDLE / "enemies.png").read_bytes()
        self.cfg = dict(cols=4, rows=2, cell=128, fps=0, key="alpha", size=384,
                        seed=12, source="PNG", png=encode(self.png))
        tmp = tempfile.TemporaryDirectory(prefix="Studio thử ")
        self.addCleanup(tmp.cleanup)
        jobs = patch.object(studio, "JOBS", Path(tmp.name))
        jobs.start()
        self.addCleanup(jobs.stop)

    def test_library(self):
        m = json.loads((studio.BUNDLE / "manifest.json").read_bytes())
        self.assertEqual(hashlib.sha256(self.png).hexdigest(), m["sha256"])
        self.assertEqual([r["id"] for r in m["sprites"]], list(pipeline.ROSTER))
        self.assertEqual(len(set(tuple(r["rect"]) for r in m["sprites"])), 8)
        with zipfile.ZipFile(io.BytesIO(studio.archive(studio.BUNDLE))) as z:
            self.assertIsNone(z.testzip())
            self.assertEqual(len(z.namelist()), 10)

    def test_local_comfy_protocol(self):
        with running(Fixture) as (server, address), patch.object(comfy, "BASE", address), patch.object(comfy, "POLL_INTERVAL", 0.001):
            # Fixture still is cropped to one intentionally isolated keyed test shape.
            with Image.open(io.BytesIO(sheet("RGB", (0, 255, 0)))) as grid:
                out = io.BytesIO()
                grid.crop((0, 0, 90, 90)).save(out, "PNG")
                server.image = out.getvalue()
            model = comfy.models()[0]
            for size in (384, 512):
                server.polls = 0
                cfg = dict(self.cfg, source="ComfyUI", model=model, prompt="  test shape  ",
                           cols=1, rows=1, key="green", size=size, seed=123)
                directory = studio.folder(studio.create(cfg))
                self.assertEqual((directory / "input.png").read_bytes(), server.image)
                self.assertEqual(server.graph["2"]["inputs"], dict(batch_size=1, width=size, height=size))
                self.assertEqual(server.graph["5"]["inputs"]["seed"], 123)
                self.assertEqual(server.graph["5"]["inputs"]["sampler_name"], "euler")
                self.assertEqual(server.graph["5"]["inputs"]["steps"], 20)
                self.assertTrue(server.graph["3"]["inputs"]["text"].endswith(", test shape"))
                self.assertEqual(json.loads((directory / "workflow.json").read_bytes()), server.graph)
                self.assertEqual(server.view, {"filename": ["Ảnh 01.png"], "subfolder": ["tmp folder"], "type": ["temp"]})
                self.assertEqual(server.polls, 2)
                self.assertEqual(json.loads((directory / "manifest.json").read_bytes())["source"], "ComfyUI")

    def test_comfy_discovery_variants(self):
        with running(Fixture) as (server, address), patch.object(comfy, "BASE", address):
            server.choices = [[]]
            self.assertEqual(comfy.models(), [])
            server.choices = ["COMBO", {"options": ["one.safetensors"]}]
            self.assertEqual(comfy.models(), ["one.safetensors"])
            server.choices = ["wrong"]
            with self.assertRaisesRegex(comfy.ComfyError, "CheckpointLoaderSimple"):
                comfy.models()

    def test_comfy_failures_and_deadline(self):
        graph = comfy.workflow("model.safetensors", "imp", 384, 123, "green")
        with running(Fixture) as (server, address), patch.object(comfy, "BASE", address):
            server.reject_prompt = True
            with self.assertRaisesRegex(comfy.ComfyError, "HTTP 400"):
                comfy.render(graph)
            server.reject_prompt = False
            server.prompt_reply = {}
            with self.assertRaisesRegex(comfy.ComfyError, "prompt ID"):
                comfy.render(graph)
            server.prompt_reply = {"prompt_id": "job"}
            server.polls = 1
            server.history = {"job": {"status": {"status_str": "error", "messages": [
                ["execution_error", {"exception_type": "torch.OutOfMemoryError", "exception_message": "CUDA out of memory"}]
            ]}}}
            with self.assertRaisesRegex(comfy.ComfyError, "384 px"):
                comfy.render(graph)
            server.history = {"job": {"status": {"completed": True}}}
            with self.assertRaisesRegex(comfy.ComfyError, "without a PreviewImage"):
                comfy.render(graph)
            server.history = {"job": {"outputs": {"7": {"images": [{}]}}}}
            with self.assertRaisesRegex(comfy.ComfyError, "unexpected history"):
                comfy.render(graph)
            del server.history
            server.image = b"broken"
            with self.assertRaisesRegex(comfy.ComfyError, "not a PNG"):
                comfy.render(graph)
            server.history = {}
            with self.assertRaisesRegex(TimeoutError, "not cancelled"):
                comfy.render(graph, timeout=0.05, poll_interval=0.005)

    def test_clip(self):
        directory = studio.folder(studio.create(dict(self.cfg, fps=8)))
        self.assertTrue((directory / "clip.tres").exists())
        rows = json.loads((directory / "manifest.json").read_bytes())["sprites"]
        self.assertEqual(len({tuple(r["pivot_px"]) for r in rows}), 1)
        self.assertEqual(len(rows), 8)
        rects = [(128 * (i % 4), 128 * (i // 4), 128, 128) for i in range(8)]
        self.assertEqual([tuple(row["rect"]) for row in rows], rects)
        text = (directory / "clip.tres").read_text()
        self.assertIn('"speed": 8.0', text)
        for rect in rects:
            self.assertIn("region = Rect2(" + ", ".join(map(str, rect)) + ")", text)
        px, py = rows[0]["pivot_px"]
        self.assertIn(f"offset = Vector2({-px}, {-py})", (directory / "clip.tscn").read_text())
        with zipfile.ZipFile(io.BytesIO(studio.archive(directory))) as z:
            self.assertIsNone(z.testzip())
            self.assertEqual({Path(n).name for n in z.namelist()}, {"atlas.png", "clip.tres", "clip.tscn", "manifest.json"})

    def test_stills(self):
        directory = studio.folder(studio.create(self.cfg))
        self.assertEqual(len(list(directory.glob("*.tscn"))), 8)
        self.assertTrue((directory / "forge/pipeline-meta.json").exists())

    def test_indexed_alpha_and_chroma_multigrid(self):
        for key, png in (("alpha", sheet(indexed=True)), ("magenta", sheet("RGB", (255, 0, 255))),
                         ("green", sheet("RGB", (0, 255, 0))), ("blue", sheet("RGB", (0, 0, 255)))):
            with self.subTest(key=key):
                directory = studio.folder(studio.create(dict(self.cfg, cols=2, rows=2, key=key, png=encode(png))))
                manifest = json.loads((directory / "manifest.json").read_bytes())
                with Image.open(directory / "atlas.png") as atlas:
                    self.assertEqual((atlas.mode, atlas.size), ("RGBA", (256, 256)))
                    alpha = atlas.getchannel("A")
                    for i, row in enumerate(manifest["sprites"]):
                        x, y = i % 2 * 128, i // 2 * 128
                        self.assertEqual(row["rect"], [x, y, 128, 128])
                        self.assertEqual(row["bounds"], list(alpha.crop((x, y, x+128, y+128)).getbbox()))
                        self.assertGreaterEqual(min(*row["bounds"][:2], 128-row["bounds"][2], 128-row["bounds"][3]), 4)

    def test_rejections(self):
        unsupported = {
            "apng": (lambda dest: Image.new("RGBA", (16, 16), "red").save(
                dest, "PNG", save_all=True, append_images=[Image.new("RGBA", (16, 16), "blue")])),
            "jpeg": lambda dest: Image.new("RGB", (16, 16)).save(dest, "JPEG"),
            "large": lambda dest: Image.new("RGBA", (2049, 2048)).save(dest, "PNG"),
        }
        for values in [dict(cols=9), dict(cell=512, rows=5), dict(png="!"), dict(key="unknown"),
                       dict(seed=2**32), dict(rows=True), dict(fps=-1), dict(png=4),
                       dict(png=encode(self.png[:200])), dict(png="A" * 22_369_632)]:
            with self.subTest(values=list(values)):
                with self.assertRaises(ValueError):
                    studio.create(dict(self.cfg, **values))
        for variant, save in unsupported.items():
            with self.subTest(variant=variant):
                out = io.BytesIO()
                save(out)
                with self.assertRaisesRegex(ValueError, "still PNG"):
                    studio.create(dict(self.cfg, png=encode(out.getvalue())))
        self.assertEqual(list(studio.JOBS.iterdir()), [])
        with self.assertRaises(ValueError):
            studio.folder("../")

    def test_forge_failure_retains_valid_source(self):
        with self.assertRaisesRegex(ValueError, "background key.*Source saved"):
            studio.create(dict(self.cfg, png=encode(sheet("RGB", (0, 255, 0)))))
        saved = list(studio.JOBS.iterdir())
        self.assertEqual(len(saved), 1)
        self.assertTrue((saved[0] / "input.png").is_file())
        self.assertFalse((saved[0] / "manifest.json").exists())

    def test_http_requests_and_history_after_restart(self):
        def get(addr, route="/jobs", **kwargs):
            request = urllib.request.Request(addr + route, **kwargs)
            with urllib.request.urlopen(request, timeout=15) as response:
                return response.status, response.read()

        with running(studio.Handler) as (_, addr):
            self.assertEqual(json.loads(get(addr)[1]), ["void_r01"])
            for route, args, expected in [
                ("/build", {"data": b"[]", "headers": {"Content-Type": "application/json"}}, 400),
                ("/build", {"data": b"{", "headers": {"Content-Type": "application/json"}}, 400),
                ("/jobs", {"headers": {"Origin": "https://example.invalid"}}, 403),
                ("/invalid", {}, 404),
            ]:
                with self.subTest(route=route):
                    with self.assertRaises(urllib.error.HTTPError) as caught:
                        get(addr, route, **args)
                    self.assertEqual(caught.exception.code, expected)
            with studio.LOCK, self.assertRaises(urllib.error.HTTPError) as caught:
                get(addr, "/build", data=b"{}", headers={"Content-Type": "application/json"})
            self.assertEqual(caught.exception.code, 409)
            _, body = get(addr, "/build", data=json.dumps(self.cfg).encode(),
                          headers={"Content-Type": "application/json; charset=utf-8"})
            job = json.loads(body)["id"]
        with running(studio.Handler) as (_, addr):
            self.assertEqual(json.loads(get(addr)[1]), ["void_r01", job])
            self.assertEqual(json.loads(get(addr, "/info/" + job)[1])["source"], "PNG")
            self.assertTrue(get(addr, "/atlas/" + job)[1].startswith(comfy.PNG_SIGNATURE))
            with zipfile.ZipFile(io.BytesIO(get(addr, "/export/" + job)[1])) as z:
                self.assertIsNone(z.testzip())
                self.assertEqual(len(z.namelist()), 10)
