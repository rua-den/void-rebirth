# Offline intake: photos and art observations, not editable geometry

No service, automatic acceptance, branch creation, game edit, push or overwrite. Use a *new*
staging directory on Linux. Source never discovers an artifact by “latest”. The parent Studio
bundle and the production **game commit on main** are different inputs. A later docs commit
can contain the resulting HTML without retroactively becoming its game source.

## OC acceptance contract

Obtain an explicit OC decision **after** native, Full, and visual review; collect its SHA-256
via the trusted approval channel, separately from the input packet. A self-reported digest or
GitHub “success” alone is not approval. For W1.2/W2 only the pinned corrected native verifier
is supported; a future format/script requires another reviewed adapter. Old artifact
18422224023, proof 57f913e9 and source 063911cb are HOLD even if relabeled. Never supplement
the 64 native PNGs with other runs. Source trees may differ only under docs/studio. Any other
delta needs a new source-matched review; do not relax the comparison.

Packet layout: OC manifest, sibling receipt files (relative paths), separate original extracted
native artifact, and the pinned verifier folder with all original sidecars. Production tree
lookup uses local Git objects, not the working tree. The publication receipt is the saved single
row of `git ls-remote origin refs/heads/main`, containing SHA, tab, ref and newline; collect it
at publication and keep unchanged. `gates.native.file` for W1.2/W2 contains the exact stdout
of the pinned successful native verifier; the intake rechecks the artifact and compares stdout.
The visual receipt is the human/independent reviewer’s actual inspection, including score and
loss geometry; the Full receipt is the actual complete suite summary/log, not the local bootstrap.
If Full ran on the exact synthetic proof merge, include `gates.full.synthetic_merge` with exact
`sha`, `proof`, `reviewed`, `tree`, hashed `review_receipt` of independent proof/merge tree
identity, and hashed `proof_patch`. The adapter independently reconstructs the tree with a
temporary index and rejects any nonproof delta; local proof or merge Git objects, if present,
must match. No unverifiable implicit merge equivalence.
OC binds those raw bytes to verdict and exact source/proof in its manifest; the adapter does not
pretend to independently repeat the visual review or all Godot tests.

Envelope example (placeholders; deliberately not acceptable):
```json
{
  "schema": "void-studio/oc-release-v1", "kind": "w12", "decision": "HOLD",
  "version": "2027.01.02-v1.2",
  "production": "<published 40 hex>", "reviewed": "<reviewed 40 hex>", "proof": "<native proof head 40 hex>",
  "run_id": "<decimal>", "artifact_id": "<decimal>",
  "parent_manifest_sha256": "<hash of current manifest.json>", "parent_html_sha256": "<hash of current index.html>",
  "artifact_tree_sha256": "<directory fingerprint, below>",
  "published": {"ref":"refs/heads/main","sha":"<production>","file":"main.txt","sha256":"<raw digest>"},
  "gates": {
    "native": {"verdict":"HOLD","reviewed":"<reviewed>","proof":"<proof>","file":"native-verifier.log","sha256":"<raw digest>"},
    "visual": {"verdict":"HOLD","reviewed":"<reviewed>","proof":"<proof>","file":"visual.md","sha256":"<raw digest>","inspected_native_frames":0},
    "full": {"verdict":"HOLD","reviewed":"<reviewed>","proof":"<proof>","file":"full.log","sha256":"<raw digest>","suite":"Full","tested_sha":"<exact Full source>","executed":0,"failed":null,"errors":null}
  }
}
```

```sh
python docs/studio/source/refresh.py --fingerprint-artifact "$EXTRACTED"
# Only after separately supplied approval pin:
python docs/studio/source/refresh.py --base docs/studio --repo . \
  --acceptance "$PACKET/oc.json" --oc-sha256 "$INDEPENDENT_OC_PIN" \
  --production-sha "$PUBLISHED_GAME_SHA" --artifact "$EXTRACTED" \
  --verifier "$PINNED_R1_SIDECARS/verify_artifact.py" --dest "$NEW_STAGING_DIRECTORY"
python docs/studio/tests/verify.py --studio "$NEW_STAGING_DIRECTORY"
node --test docs/studio/tests/model.test.cjs
# Optional, uses already-installed jsdom; no network/browser required:
STUDIO_DIR="$NEW_STAGING_DIRECTORY" node docs/studio/tests/dom.test.cjs
```

Only `index.html`, `manifest.json`, and `baselines/<new-version>.json` need publication
after final independent docs review. Browser QA can be NOT_RUN where a local browser is unavailable; do not report pixel parity. The staging directory also contains all earlier baseline
records byte for byte. Re-running the adapter with identical inputs to a **different new**
directory must produce identical artifacts in the same Pillow/libwebp environment. The 64 new native previews are scaled 768×432 RGB WebP (LANCZOS, quality 58, method 4, lossy), from actual frames, not pixel-identical originals or new source renders. The manifest records the exact encoder versions/settings and per-preview dimensions. Each photo carries the
unscaled PNG SHA-256, independent thumbnail SHA-256, stage, route, physical dimensions, locale,
proof/build/production identity, exact artifact subpath and run/artifact URL (remote link opened
only on user action; the gallery itself is offline). Inspect and archive original files before
the external artifact expires. A stage proves only what is pictured there. Skills and Loadout
are reference-only; locked/worn markers are not a lock transaction; hub Pack is not battle Pack.

Editable VI state bytes/keys/digests, draft model, 107 previous captures, source art and fonts
are not replaced. No new EN or VI geometry is reconstructed. Historical route primaries remain visibly distinct alongside current native primaries and
full manifests remain available; new photos do not resolve old review issues automatically.
Changed routes retain archive-only geometry until a separate trusted semantic fixture exists.

## Separate art release

Do not fold private artist work into a W1.2/W2 photo release. To append a catalog after
verified art reaches main, rerun on the latest approved Studio as `--base`, increment its
revision by exactly one, use `kind: "art"`, no `--verifier` argument, and supply applicable
actual native/visual/Full receipts. Add `catalog: {"file":"runtime-catalog.json","sha256":"…"}`.
The catalog must carry `schema: "void-studio/art-runtime-v1"`, the exact `production`, `proof`,
and a `profiles` array listing **all 33 distinct original IDs**. Each row:

- `id`, `forms: ["R0 stock","R0 painted"]` plus `"R01 alternate"` only for the eight registered profiles.
- `runtime:"pending"` for an unverified profile, no fabricated image or evidence.
- For an accepted observation only: `runtime:"accepted"`, `tested_form` (one declared form),
  nonempty `observed_action`, `source_files:[{"file":"<repo path>","sha256":"…"}]` for the exact
  production data/resources used by that observation and `frame: {"file":"<artifact PNG>","sha256":"…"}`.
  Use the independent source manifest/receipts, not counts inferred from sprite sheets.
- The adapter displays that exact scoped observation beside, not instead of, the older R0 stills
  and R01 body-only scrubber. This is a runtime coverage catalog, not a claim to have captured
  every action, nor a parser for unverified future supplemental atlases. A changed registry,
  new motions, additional playable animations, or semantic scene geometry requires a separate intake.

Adapter tests use the pinned v1.1 source from local Git history if the checkout has advanced. Run adapter unit tests: `python docs/studio/tests/refresh_test.py`. Tests use temporary synthetic
files, never game evidence. Do not commit test output or use it as OC approval.
