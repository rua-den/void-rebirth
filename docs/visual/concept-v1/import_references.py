"""Import exact concept references from the original ZIP, then optionally commit/push."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
from zipfile import ZipFile

BRANCH = "art/visual-concept-lock-v1"
ROOT = Path(__file__).resolve().parents[3]
PACK = Path("docs/visual/concept-v1")

def git(*args, capture=False):
    return subprocess.run(["git", *args], cwd=ROOT, check=True, text=True,
                          capture_output=capture).stdout

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip", type=Path, help="Original visual concept ZIP")
    parser.add_argument("--push", action="store_true", help="Commit and push the verified references")
    args = parser.parse_args()
    if git("branch", "--show-current", capture=True).strip() != BRANCH:
        raise SystemExit("Checkout " + BRANCH + " first; main is not an import target.")
    if git("status", "--porcelain", capture=True).strip():
        raise SystemExit("Use a clean worktree. Keep the ZIP outside the repository.")
    pack = ROOT / PACK
    manifest_path = pack / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    expected = {entry["path"]: entry["sha256"] for entry in manifest["files"]}
    checksums = dict((p, h) for h, p in
                     (line.split("  ", 1) for line in
                      (pack / "SHA256SUMS").read_text(encoding="utf-8").splitlines()))
    if len(expected) != 11 or expected != checksums:
        raise SystemExit("Unexpected reference manifest; aborting.")
    validated = {}
    with ZipFile(args.zip.expanduser().resolve()) as archive:
        for relative, digest in expected.items():
            rel = Path(relative)
            if len(rel.parts) != 2 or rel.parts[0] != "images" or rel.suffix != ".png":
                raise SystemExit("Invalid reference path: " + relative)
            member = (PACK / rel).as_posix()
            if archive.namelist().count(member) != 1:
                raise SystemExit("Missing or duplicate ZIP member: " + member)
            data = archive.read(member)
            if hashlib.sha256(data).hexdigest() != digest:
                raise SystemExit("SHA-256 mismatch: " + member)
            target = pack / rel
            if target.exists() and target.read_bytes() != data:
                raise SystemExit("Refusing to overwrite different reference: " + member)
            validated[target] = data
            print("Verified:", member)
    for target, data in validated.items():
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    manifest["reference_transfer_status"] = "ORIGINAL_PNGS_IMPORTED_SHA256_VERIFIED"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    readme = pack / "README.md"
    old = "The original PNG pack is generated in the conversation but its binary transfer to GitHub is pending. The expected destination is `docs/visual/concept-v1/images/`. Do not claim files exist or approve art before importing and verifying the originals."
    new = "The eleven original PNG concept references were imported into `docs/visual/concept-v1/images/` after verification against SHA256SUMS. Owner review and runtime implementation remain pending."
    readme.write_text(readme.read_text(encoding="utf-8").replace(old, new), encoding="utf-8")
    if args.push:
        git("add", "--", *[(p.relative_to(ROOT)).as_posix() for p in validated],
            (PACK / "README.md").as_posix(), (PACK / "manifest.json").as_posix())
        if git("diff", "--cached", "--name-only", capture=True).strip():
            git("commit", "-m", "art: import verified original visual concept PNGs")
        git("push", "origin", "HEAD:refs/heads/" + BRANCH)
        print("Pushed verified references to", BRANCH)
    else:
        print("Imported 11 verified PNGs locally; no commit or push requested.")

if __name__ == "__main__":
    main()
