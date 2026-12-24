"""Single-image local ComfyUI client. Only standard nodes, no external providers."""
import json
import time
import urllib.error
import urllib.parse
import urllib.request

BASE = "http://127.0.0.1:8188"
LIMIT = 16 * 1024 * 1024
REQUEST_TIMEOUT = 15
RENDER_TIMEOUT = 900
POLL_INTERVAL = 1
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


class ComfyError(ValueError):
    """ComfyUI is unavailable or returned an invalid/failed result."""


class LocalOnly(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        raise ComfyError("Unexpected redirect from ComfyUI")


def api(path, body=None, binary=False, *, timeout=REQUEST_TIMEOUT):
    request = urllib.request.Request(
        BASE + path,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Content-Type": "application/json"},
    )
    client = urllib.request.build_opener(urllib.request.ProxyHandler({}), LocalOnly())
    try:
        with client.open(request, timeout=timeout) as response:
            data = response.read(LIMIT + 1)
    except urllib.error.HTTPError as exc:
        try:
            detail = exc.read(512).decode(errors="replace")
        except OSError:
            detail = ""
        raise ComfyError(f"ComfyUI HTTP {exc.code} at {path.split('?')[0]}: {detail}") from exc
    except (TimeoutError, urllib.error.URLError) as exc:
        if isinstance(exc, TimeoutError) or isinstance(getattr(exc, "reason", None), TimeoutError):
            raise ComfyError("Local ComfyUI did not respond in time. Check its console and queue.") from exc
        raise ComfyError("Cannot connect to ComfyUI on 127.0.0.1:8188. Start it and retry.") from exc
    except OSError as exc:
        raise ComfyError("Connection to ComfyUI interrupted. Check its console.") from exc
    if len(data) > LIMIT:
        raise ComfyError("ComfyUI response exceeds 16 MiB")
    if binary:
        return data
    try:
        value = json.loads(data)
        if not isinstance(value, dict):
            raise ValueError("expected an object")
    except (ValueError, UnicodeError) as exc:
        raise ComfyError("Expected a JSON response from ComfyUI. Check what is running on port 8188.") from exc
    return value


def models():
    doc = api("/object_info/CheckpointLoaderSimple")
    try:
        options = doc["CheckpointLoaderSimple"]["input"]["required"]["ckpt_name"]
        choices = options[0]
        # Newer node schemas can declare a COMBO instead of the legacy list.
        if choices == "COMBO":
            choices = options[1]["options"]
        if not isinstance(choices, list) or not all(isinstance(item, str) and item for item in choices):
            raise TypeError("invalid choices")
    except (KeyError, IndexError, TypeError) as exc:
        raise ComfyError("ComfyUI did not expose usable CheckpointLoaderSimple choices.") from exc
    return choices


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


def _execution_error(status):
    for event in status.get("messages", []):
        if not isinstance(event, (list, tuple)) or len(event) != 2:
            continue
        kind, detail = event
        if kind == "execution_interrupted":
            return "ComfyUI job was interrupted."
        if kind == "execution_error" and isinstance(detail, dict):
            message = str(detail.get("exception_message", ""))[:300]
            marker = (str(detail.get("exception_type", "")) + " " + message).lower()
            hint = " Try 384 px, CPU VAE, and close competing GPU apps." if (
                "outofmemory" in marker or "out of memory" in marker or "oom" in marker) else ""
            return f"ComfyUI execution failed: {message or 'Check the ComfyUI console.'}{hint}"
    return "ComfyUI execution failed. Check its console."


def render(graph, *, timeout=None, poll_interval=None):
    timeout = RENDER_TIMEOUT if timeout is None else timeout
    poll_interval = POLL_INTERVAL if poll_interval is None else poll_interval
    response = api("/prompt", {"prompt": graph})
    job = response.get("prompt_id")
    if not isinstance(job, str) or not job:
        raise ComfyError("ComfyUI did not accept the workflow or return a prompt ID.")
    history_path = "/history/" + urllib.parse.quote(job, safe="")
    end = time.monotonic() + timeout

    def remaining():
        limit = end - time.monotonic()
        if limit <= 0:
            raise TimeoutError("ComfyUI job timed out. It was not cancelled; check the local queue before retrying.")
        return min(REQUEST_TIMEOUT, limit)

    while True:
        history = api(history_path, timeout=remaining()).get(job)
        if history is not None:
            try:
                status = history.get("status", {})
                if status.get("status_str") in ("error", "interrupted"):
                    raise ComfyError(_execution_error(status))
                images = history.get("outputs", {}).get("7", {}).get("images", [])
                if images:
                    item = images[0]
                    query = {k: item[k] for k in ("filename", "subfolder", "type")}
                    if not all(isinstance(value, str) for value in query.values()) or not query["filename"]:
                        raise TypeError("invalid image descriptor")
                    if query["type"] != "temp":
                        raise ComfyError("ComfyUI PreviewImage did not return a temporary output.")
                    png = api("/view?" + urllib.parse.urlencode(query), binary=True, timeout=remaining())
                    if not png.startswith(PNG_SIGNATURE):
                        raise ComfyError("ComfyUI returned a preview that is not a PNG.")
                    return png
                if status.get("completed"):
                    raise ComfyError("ComfyUI finished without a PreviewImage PNG. Check its console.")
            except (AttributeError, KeyError, IndexError, TypeError) as exc:
                raise ComfyError("ComfyUI returned unexpected history or preview metadata.") from exc
        time.sleep(min(poll_interval, remaining()))
