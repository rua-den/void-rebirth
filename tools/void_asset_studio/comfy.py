"""Single-image local ComfyUI client. Only standard nodes, no external providers."""
import json
import time
import urllib.error
import urllib.parse
import urllib.request

BASE = "http://127.0.0.1:8188"
LIMIT = 16 * 1024 * 1024


class LocalOnly(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        raise ValueError("Unexpected redirect from ComfyUI")


def api(path, body=None, binary=False):
    request = urllib.request.Request(BASE + path,
        data=json.dumps(body).encode() if body else None,
        headers={"Content-Type": "application/json"})
    client = urllib.request.build_opener(urllib.request.ProxyHandler({}), LocalOnly())
    try:
        with client.open(request, timeout=15) as response:
            data = response.read(LIMIT + 1)
    except urllib.error.HTTPError as exc:
        raise ValueError(f"ComfyUI {exc.code}: {exc.read(512).decode(errors='replace')}") from exc
    except OSError as exc:
        raise ValueError("Start ComfyUI on 127.0.0.1:8188 and retry.") from exc
    if len(data) > LIMIT:
        raise ValueError("ComfyUI response exceeds 16 MiB")
    return data if binary else json.loads(data)


def models():
    return api("/object_info/CheckpointLoaderSimple")["CheckpointLoaderSimple"]["input"]["required"]["ckpt_name"][0]


def workflow(model, prompt, size, seed, key):
    def node(kind, **values):
        return {"class_type": kind, "inputs": values}
    style = ("single isolated full body side view facing right, centered with large empty margins, "
             "dark fantasy chibi game sprite, bold ink outlines, graphite armor, bone details, "
             "cel shading, uniform flat " + key + " background, " + prompt)
    return {
        "1": node("CheckpointLoaderSimple", ckpt_name=model),
        "2": node("EmptyLatentImage", width=size, height=size, batch_size=1),
        "3": node("CLIPTextEncode", clip=["1", 1], text=style),
        "4": node("CLIPTextEncode", clip=["1", 1], text="text, watermark, scenery, floor, shadow, gradient, cropped, duplicate"),
        "5": node("KSampler", model=["1", 0], positive=["3", 0], negative=["4", 0],
                  latent_image=["2", 0], seed=seed, steps=20, cfg=6.5,
                  sampler_name="euler", scheduler="normal", denoise=1.0),
        "6": node("VAEDecode", samples=["5", 0], vae=["1", 2]),
        "7": node("PreviewImage", images=["6", 0])
    }


def render(graph):
    job = urllib.parse.quote(api("/prompt", {"prompt": graph})["prompt_id"], safe="")
    end = time.monotonic() + 900
    while time.monotonic() < end:
        history = api("/history/" + job).get(urllib.parse.unquote(job))
        if history:
            status = history.get("status", {})
            if status.get("status_str") == "error":
                errors = [msg.get("exception_message", "") for kind, msg in status.get("messages", [])
                          if kind == "execution_error"]
                raise ValueError("ComfyUI failed. Try 384 px and CPU VAE. " + " ".join(errors)[:300])
            image = history.get("outputs", {}).get("7", {}).get("images", [])
            if image:
                query = {k: image[0][k] for k in ("filename", "subfolder", "type")}
                return api("/view?" + urllib.parse.urlencode(query), binary=True)
            if status.get("completed"):
                raise ValueError("ComfyUI returned no image")
        time.sleep(1)
    raise TimeoutError("15 minute timeout. Check the local ComfyUI queue before retrying.")
