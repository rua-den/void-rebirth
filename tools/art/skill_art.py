"""Build portable briefs or an offline index for the game's exact skill IDs."""
import argparse
import base64
import json
import hashlib
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "docs/art/skills"
OUT = ROOT / "assets/ui/skills"
SLOTS = json.loads((SRC / "slots.json").read_text(encoding="utf-8"))
PROMPTS = json.loads((SRC / "prompts.json").read_text(encoding="utf-8"))
INDEX = {key: (sheet, i) for sheet, keys in SLOTS.items() for i, key in enumerate(keys)}
STYLE = ("Create ONE original square 512x512 PNG for VOID REBIRTH, a dark fantasy action RPG. "
         "Use the reference for subject and style only. Strong angular cel-shaded facets, heavy "
         "ink outer contours, bright ivory highlights, a restrained luminous accent. One legible "
         "symbol centered on almost black navy, clear silhouette at 32px. Leave 10% clear on "
         "all sides. No text, lettering, border, frame, UI, badge, logo, grid or watermark.")


def brief(key):
    sheet, i = INDEX[key]
    return {
        "id": key,
        "prompt": STYLE + " Subject: " + key.replace("_", " ") + "."
                  + (" Add a small gold winged chevron and spark beneath the weapon." if sheet == "mastery" else ""),
        "reference": f"assets/ui/skills/{key}.png",
        "sheet": f"docs/art/skills/sheets/{sheet}.png",
        "row": i // 4 + 1, "column": i % 4 + 1,
        "deliver": f"docs/art/skills/overrides/{key}.png",
        "review": "Inspect in Godot before accepting. Runtime adds trim automatically.",
    }


def manifest():
    records = []
    sources = {}
    for key, (sheet, index) in INDEX.items():
        spec = brief(key)
        override = (ROOT / spec["deliver"]).is_file()
        source = spec["deliver"] if override else spec["sheet"]
        if source not in sources:
            sources[source] = hashlib.sha256((ROOT / source).read_bytes()).hexdigest()
        records.append({"visual_key": key, "variant_key": sheet, "icon": spec["reference"],
                        "source": source, "cell": None if override else index, "parts": []})
    return json.dumps({"schema_version": 1, "size": 128, "padding": 8,
                       "source_sha256": sources, "icons": records}, indent=2) + "\n"


def gallery(dest):
    template = Path(__file__).with_name("skill_gallery.html").read_text(encoding="utf-8")
    entries = []
    for key in INDEX:
        item = brief(key)
        item["image"] = base64.b64encode((ROOT / item["reference"]).read_bytes()).decode("ascii")
        entries.append(item)
    data = json.dumps(entries).replace("<", r"\u003c")
    dest.write_text(template.replace("/*ENTRIES*/", data), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["list", "brief", "sheet", "gallery", "check", "bake"])
    parser.add_argument("name", nargs="?")
    args = parser.parse_args()
    key = args.name
    if len(INDEX) != 125 or sum(map(len, SLOTS.values())) != len(INDEX):
        parser.error("Expected 125 unique IDs")
    for name in INDEX:
        if not name.isascii() or not name.isidentifier():
            parser.error("Invalid ID " + name)
    if args.action == "list":
        for name in INDEX:
            if not key or key.lower() in name:
                print(name)
    elif args.action == "brief":
        if key not in INDEX:
            parser.error("Use list to find the exact ID")
        print(json.dumps(brief(key), indent=2))
    elif args.action == "sheet":
        if key not in SLOTS:
            parser.error("Choose " + ", ".join(SLOTS))
        print(PROMPTS["template"] + PROMPTS[key])
        print("Cell order", *SLOTS[key], sep="\n")
    elif args.action == "gallery":
        if not key or Path(key).suffix.lower() != ".html":
            parser.error("Supply an output .html path")
        gallery(Path(key))
    else:
        if key:
            parser.error("No positional argument needed for this action")
        for folder in (SRC / "overrides", OUT):
            for file in folder.glob("*.png"):
                if file.stem not in INDEX:
                    parser.error("Unknown icon " + str(file))
        engines = list((ROOT / ".tools/godot").glob("Godot*"))
        if len(engines) != 1:
            parser.error("Install the pinned engine with python tools/bootstrap/setup.py --engine")
        def run(*argv):
            subprocess.run([str(engines[0]), "--headless", "--path", ".", *argv], cwd=ROOT, check=True)
        if not (ROOT / ".godot/global_script_class_cache.cfg").exists():
            run("--editor", "--import")
        script = ["-s", "tools/art/bake_skill_icons.gd"]
        if args.action == "bake":
            run(*script, "--", "--write")
            run("--editor", "--import")
        run(*script)
        registration = SRC / "manifest.json"
        current = manifest()
        if args.action == "bake":
            registration.write_text(current, encoding="utf-8")
        elif registration.read_text(encoding="utf-8") != current:
            parser.error("Stale art registration. Verify sources before baking")
        for name in INDEX:
            meta = (OUT / (name + ".png.import")).read_text(encoding="utf-8")
            if "mipmaps/generate=true" not in meta:
                parser.error("Missing mipmaps for " + name)


if __name__ == "__main__":
    main()
