# VOID Studio Local Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans for this scoped implementation (owner selected direct build). Validate each slice; OC owns integration.

**Goal:** Self-contained repo-native offline UI, evidence, review and enemy atlas with reversible semantic draft edits.
**Architecture:** Python stdlib/Pillow builder reads exact source ZIP and visual-review data, produces embedded JSON, an immutable manifest and one index.html; vanilla HTML/CSS/JS handles viewing/editing/export. No requests or remote assets. Node tests exercise pure data/draft and an actual headless browser if available.
**Tech Stack:** Python 3, Pillow, HTML/CSS/Vanilla JS, Node built-in test, optional local Playwright.
**Spec:** SPEC.md

## Global constraints
- Only docs/studio/; owner approved no website hosting, no game runtime mutations; no push by UI/UX agent.
- bceec397 accepted base; source-specific SHAs and raw hashes. Old W1/W2/W3/ascension archived, distinct reference coverages/unknowns.
- Full HD master; 720p normalized preview not game render; EN missing native layout, no invented labels. Exact 107 evidence references, 33 route families, 33 observed semantic states incl historical Away.
- 33 real enemy profiles, 8 existing R01 alternates and 25 painted-only; artist refresh pending. Use exact source, clip parse, still/frame previews.
- Immutable baseline; edits separate; no remote loads, no eval or unsafe HTML; draft JSON checksum and exact baseline guard; explicit actions only.

## Tasks
1. Data package (source/build.py): local tests first assert source snapshot count, route mappings, references count/hash, modified surfaces archival, enemy roles/registration/clip regions validated. Generate manifest and embed all source dataset from authorized source files. Acceptance: inputs digests and 33 profile and 8 R01 counts checked, no fake current claims.
2. Model (source/model.js), tests/model.test.cjs: pure canonical JSON, exact source guard, draft patch/reset, inherited x/y/gap preview, annotations and SHA with async browser fallback. Tests reject unknown node, unsafe font/NaN, wrong baseline/tampered import, preserve original, deterministic checksums, coordinate/multiselect isolation.
3. App (source/template.html, source/view.js): one offline screen library/evidence/model inspector/art/audit/history. DOM source layers (not screenshot), source filter, EN read-only if absent, 720 scale, accessible native form, reset/export/import with error, actual preview clips manual scrub, status labels and keyboard controls. Verify browser flows browse routes, select/edit, export, reset, restore, change locale/size, filter art, add annotation; no outgoing requests. Headless browser availability recorded honestly.
4. Package and handoff (README.md, manifest.json, tests/verify.py, index.html): documented exact dependencies/procedure, baseline SHA/digest history, repeatable generated output and checks, SHA of delivered file, static verify and browser/Node tests. Write only docs/studio; OC independently checks docs-only before integration. No synthetic Godot/physical acceptance.

## Review focus
- Wrong SHA or locale: explicit archive/unavailable rather than pretending current.
- Corrupt or malicious draft import: reject invalid JSON shape/checksum/unknown IDs or fields; no eval, no execution.
- Parent edit plus gap: deterministic inherited coordinates, one state only, reset clean source.
- Long Vietnamese text/very large coordinates: bounded numeric fields, preserved data, clear font/platform caveat.
- Art status: eight R01 alternate registrations only; correct role counts, pixel-distinct and clip references verified against actual atlas, initial snapshots labeled pending polish.
