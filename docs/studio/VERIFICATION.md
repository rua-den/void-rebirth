# Studio v1 verification — developer evidence

Base: bceec397bc58272a73fd61a4e83e4e9b4f217dcb (detached docs-only worktree). UI/UX agent Astra 6.2 Ultra; this is developer verification, not an independent Tester/Reviewer gate.

## Executed
- python source/build.py --repo ../.. --scene-pack [verified local packet] --review [verified local review HTML] — exit 0; source ZIP CRC, SHA provenance and baseline assertions; generated 33 states / 107 references / 33 enemy profiles.
- python tests/verify.py — PASS; 101 unique DOM IDs, 33 source states, 71 original source PNG/SVG assets digest-checked, 107 real reference preview images decoded, 74 actual art stills, 101 actual pixel-distinct cropped cells, 45 initial R01 source clips, 130 frame references. Role counts 20 mob / 5 miniboss / 8 boss; 8 R01 alternates, 25 painted-only. Archive/pending labels verified.
- node --test tests/model.test.cjs — 5 tests, 5 pass, zero fail. Exercised draft coordinate inheritance including HBox gap, immutable source, exact field guards, no-op/reset semantics, separate annotations, checksummed JSON and tamper/wrong-baseline rejection, SHA-256 known vectors.
- node --check source/model.js and node --check source/view.js — exit 0.
- Local non-rendering actual-HTML DOM test: pinned jsdom 26.1.0 in an external test cache, Node 24.24.0, NODE_PATH=[cache]/node_modules node tests/dom.test.cjs — PASS. Route scope/search; state/locale/720p scaling choice; actual source-label selection and edit including literal script text safely; reset layer/screen; export actual checksummed draft; valid and corrupt/mismatched imports; note annotations; filtered EN 720p evidence; 33 profiles, 25 painted, 8 R01, R01 boss filtering, clip/manual frame scrub; review/history and manifest export. Zero remote resource requests, no DOM script errors. This is not pixel rendering.
- Rebuild from own embedded data with --reuse and compare the two file checksums; immutable manifest matches baselines/2027.01.02-v1.1.json; original v1 remains byte-identical.
- Ownership: only docs/studio paths. Existing docs/board, art/runtime scripts, Figma and Penpot originals unchanged by this milestone.

## Reviewer P2 correction — v1.1
- Independent review identified two regressions in d346b0fc: missing readable full font license in the standalone download, and all R2 photos bulk-associated with routes. Failing tests reproduced missing notice and 6 wrong Enhance/Salvage previews before the correction.
- Full installed Apache-2.0 text and both actual font copyright/complete OFL notices are present in readable footer, no JS required, plus complete repo notices and stored distro attribution. Source TTF data unchanged.
- Explicit route primary remains first even if selected locale/resolution differs; cap is at most six same-route cards including primary. Route 23 shows historical Salvage at 1600×900 (locale not asserted); no standalone Enhance, lock or rejected transaction photo. R2 inspector context separated and labeled, not presented as route evidence. Route 28 only actual battle-Pack + historic battle-Pack weapon-swap capture. Boss-specific and general HUD context separation verified in tests.
- Prior v1 immutable manifest retained; v1.1 manifest and visible history record distribution/association correction, with all underlying source state records, captures, assets, fonts, art and source digests unchanged.
- Updated static checks, complete license equality, explicit primary/context mapping, actual HTML DOM interaction and Node model tests rerun. No browser/pixel/runtime claim.

## NOT_RUN / BLOCKED
- Actual browser canvas visual inspection: system chromium wrapper has no binary; official Playwright headless shell download returned HTTP 403. Normal cloud browser refused file:// (browser URL policy permits only HTTP/HTTPS). No alternate hosting, tunneling or policy workaround. The local actual-HTML DOM test and source image decode are separate from browser visual QA. Owner can open the single HTML file directly from disk in normal browser.
- Game/Godot render, GUT, physical 720p and gamepad validation on this docs-only slice: NOT_RUN (not a runtime change; existing previous evidence accurately referenced). EN semantic retry, accepted changed-state layout refresh, and final enemy motion polish manifest remain pending. No claim of complete gameplay coverage or current pixel parity.

Corrected standalone index SHA-256: e230b9ea65f97bc9dbefe2047015f2f4f3b229df4246c9cd4553130ea6d10b9d (10,376,552 bytes). Source equality independently checked by extracting both original d346b0fc and corrected embedded datasets: all 33 full state records/6,524 nodes, 71 asset records with payload bytes, 107 actual photo records with previews, all art/profile/preview data, same font bytes and original route evidence metadata are equal. Only curated derived route associations, distribution metadata/notices and version history changed.
