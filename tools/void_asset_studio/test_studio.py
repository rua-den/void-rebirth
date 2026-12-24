"""Run with python -m unittest -v. The local fixture never loads a model."""
import base64
import hashlib
import io
import json
import tempfile
import threading
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

import studio
import comfy
import pipeline


class Fixture(studio.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith("/object_info/"):
            data = {"CheckpointLoaderSimple":{"input":{"required":{"ckpt_name":[["test.safetensors"]]}}}}
        elif self.path == "/history/job":
            data = {"job":{"outputs":{"7":{"images":[dict(filename="test.png",subfolder="",type="temp")]}}}}
        elif self.path.startswith("/view?"):
            data = (studio.BUNDLE/"enemies.png").read_bytes()
        else:
            self.send_error(404)
            return
        self.send_response(200)
        self.end_headers()
        self.wfile.write(data if isinstance(data,bytes) else json.dumps(data).encode())

    def do_POST(self):
        self.server.graph = json.loads(self.rfile.read(int(self.headers["Content-Length"])))["prompt"]
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b'{"prompt_id":"job"}')


class Studio(unittest.TestCase):
    def setUp(self):
        self.png = (studio.BUNDLE/"enemies.png").read_bytes()
        self.cfg = dict(cols=4, rows=2, cell=128, fps=0, key="alpha", size=384,
                        seed=12, source="PNG", png=base64.b64encode(self.png).decode())
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        jobs = patch.object(studio,"JOBS",Path(tmp.name))
        jobs.start()
        self.addCleanup(jobs.stop)

    def test_library(self):
        m = json.loads((studio.BUNDLE/"manifest.json").read_bytes())
        self.assertEqual(hashlib.sha256(self.png).hexdigest(),m["sha256"])
        self.assertEqual([r["id"] for r in m["sprites"]],list(pipeline.ROSTER))
        self.assertEqual(len(set(tuple(r["rect"]) for r in m["sprites"])),8)
        with zipfile.ZipFile(io.BytesIO(studio.archive(studio.BUNDLE))) as z:
            self.assertIsNone(z.testzip())
            self.assertEqual(len(z.namelist()),10)

    def test_local_comfy_protocol(self):
        with studio.ThreadingHTTPServer(("127.0.0.1",0),Fixture) as server:
            threading.Thread(target=server.serve_forever,daemon=True).start()
            try:
                with patch.object(comfy,"BASE","http://127.0.0.1:%d"%server.server_port):
                    graph = comfy.workflow(comfy.models()[0],"imp",384,123,"green")
                    self.assertEqual(comfy.render(graph),self.png)
                    self.assertEqual(server.graph["2"]["inputs"],dict(batch_size=1,width=384,height=384))
                    self.assertEqual(server.graph["5"]["inputs"]["seed"],123)
            finally:
                server.shutdown()

    def test_clip(self):
        directory = studio.folder(studio.create(dict(self.cfg,fps=8)))
        self.assertTrue((directory/"clip.tres").exists())
        rows = json.loads((directory/"manifest.json").read_bytes())["sprites"]
        self.assertEqual(len({tuple(r["pivot_px"]) for r in rows}),1)
        self.assertEqual(len(json.loads((directory/"manifest.json").read_bytes())["sprites"]),8)

    def test_stills(self):
        directory = studio.folder(studio.create(self.cfg))
        self.assertEqual(len(list(directory.glob("*.tscn"))),8)
        self.assertTrue((directory/"forge/pipeline-meta.json").exists())

    def test_rejections(self):
        for values in [dict(cols=9),dict(cell=512,rows=5),dict(png="!"),dict(key="unknown")]:
            with self.assertRaises(ValueError):
                studio.create(dict(self.cfg,**values))
        with self.assertRaises(ValueError):
            studio.folder("../")
