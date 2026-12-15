---
name: void-production-art
description: Convert a user drawing, generated image, or visual reference into original, modular VOID REBIRTH Godot 4 art. Use when the owner selects this skill and attaches an image with a compact tier-class input such as "2 - Assasin", or requests weapon, equipment, body, enemy, item/skill icon, VFX sprite or atlas generation, image-generation prompts, registration, packing, fit review, animation handoff or authorized candidate branch delivery. Preserve the V1.0.1 rig, grip and combat timing contracts. Always deliver a verified asset ZIP for generated assets; support optional authorized GitHub branch delivery as well as ChatGPT web image generation and offline packaging; never confuse a generated concept with validated game assets.
---

# VOID REBIRTH production art v3.1

Use [references/asset-contract.md](references/asset-contract.md) for offline/web constraints and [references/acceptance.md](references/acceptance.md) for evidence. In a repository checkout read AGENTS.md, docs/REVIEW_HANDOFF.md, docs/v1.0.1/ASSET_ANIMATION_LOCK.md and applicable skill/data/reuse contracts first. Current repository contracts supersede bundled snapshots; report discrepancies. Access GitHub only through available authorized tools. Do not require a checkout to make a prompt or candidate image.

Read [references/visual-style.md](references/visual-style.md) for the proposed style gate and [references/delivery.md](references/delivery.md) for the mandatory ZIP and authorized GitHub workflow. For compact asset requests, default to ZIP plus candidate branch delivery to `rua-den/void-rebirth` when authorized and supported; honor `zip only` or `no push`. A skill never grants repository write permission by itself. For other requests follow the delivery contract.

## 1. Intake and routing

### Fast path: image + tier + class

When the selected skill receives a single attached reference image and a line such as `2 - Assasin`, interpret it as an end-to-end asset generation request, not a request to write a prompt. No extra activation phrase, asset name, JSON, delivery flag or repetitive confirmation is needed. Accept case-insensitive `<tier> - <class>` (optionally `Tier 2`), with optional natural-language overrides such as `Silver`, `dagger`, `zip only` or `no push`. Default to one original asset based on the object shown, not a full class kit.

- Resolve the positive integer as equipment tier, not rank or quality. Read current `docs/v1.0.1/contracts/LOCK_V1.json`, `DECISIONS.md` and `DATA_CONTRACT_LOCK.md` before choosing family/slot. Normalize obvious class aliases (`Assasin`/`Assassin` -> `assassin`, `Mage` -> `wizard`); use canonical IDs. Do not silently change an unknown class. Infer the family or equipment slot from the image and class eligibility; ask one short question only if the object/class combination is genuinely ambiguous or conflicts with the lock. If current contracts cannot be reached, use bundled constraints and label unresolved eligibility as provisional.
- Keep tier and quality separate. Reuse the existing catalog quality/appearance if explicitly known, otherwise use a restrained Bronze-inspired material as a **provisional art default**, not an approved item quality, roll, catalog ID or rank mapping; accept an explicit quality override if valid. Tier above Base Tier 1 has unresolved tier-to-rank mapping unless newer approved contracts say otherwise; generate art candidates only, do not invent stats, rank requirements or equip eligibility. Never create a new family or motion ID by assumption.
- Generate the English image brief internally. Follow style, registration, packing and fit gates. Build the complete verified ZIP and review preview; default to candidate-branch delivery within the authorized repository scope. Treat use of this configured fast path as the user's request for candidate delivery, not permission to bypass actual access, approval or write boundaries. Do not ask for the same permission already given. If access or binary transfer is blocked, return ZIP with the reason. If art fails, return rejected evidence, not a promoted asset. Never merge main.
- Keep the owner-facing result concise: inferred asset/class/tier (and provisional assumptions), one ZIP link, optional preview, branch URL/head if actually pushed, and only meaningful blockers or NOT_RUN gates. Do not return a long prompt for the owner to copy. Prompt-only and review-only requests still follow their own explicit scope.

Accept an attached drawing/image plus an asset description (e.g. "Sword Tier 1 Bronze"). Infer category from clear context; ask only for an essential missing type, reference or registration. Record asset_id, visual purpose, reference filename/hash if available, source/rights, target family/slot/quality and scope. An external reference is inspiration: create an original design in the VOID style; do not ship copied art without authorization. Do not claim unknown rights are verified.

Choose the output based on the asset type:
- Icon: one 128x128 RGBA PNG, no baked UI border or text.
- Weapon: registered isolated RGBA sprite, grip/pivot, mount/axis/scale/layer; paired weapons or gloves require explicit R/L pieces. Moving string, projectiles and trails separate.
- Equipment: isolated pieces per anatomical side/mount, modular overlay atlas. Do not alter the locked body. Jewelry can be icon-first.
- Body/enemy: separated overlapping parts, rig/pose manifest and animation mapping; preserve approved character identity, bones and contacts. Use existing body renderer/rig as appropriate, not a new combat skeleton.
- VFX: isolated sprite or ordered transparent frames; cue, anchor, frame duration, scale and footprint. Gameplay phase/area comes from an approved skill/action spec, not from the picture.
- Motion reference: map poses to the existing rig and semantic phases; propose new motion only if necessary. A still image is not an animation or timing oracle.

## 2. Prompt and generate

Use the actual input as reference. Inspect owner-approved character/gear art and actual gameplay scale where accessible; apply the visual style gate before generation and after normalization. Make a short English generation/edit prompt stating original design, locked viewpoint, silhouette, orientation, palette, grip/attachment, exact target cell size and padding, transparent RGBA, no character/hands, labels, guides, shadows or background in gear cells. For an existing registered variant preserve its shape and grip. For a new shape, obtain the approved registration or mark a candidate; never invent approved coordinates. Keep the annotated registration guide separate from runtime pixels.

If the user asks only for a prompt, return the prompt and expected output contract, not invented image files. If the user requests generation and an image tool is available, invoke it for the isolated source image(s). Generate one cell at a time, or a consistent frame sequence if explicitly requested; never trust an AI-generated grid as a packed atlas. If generation is unavailable return the prompt and report generation NOT_RUN. If generated pixels are not accessible as files, ask the user to attach the PNG for deterministic processing. Do not claim a download/package exists until created.

## 3. Register and pack

Read the existing reference registration and use the locked 15-bone/17-mount rig. For a new cell, record a candidate pixel canvas, grip/pivot, orientation, scale, layer, mirror policy and reference basis; do not move a socket to fit artwork. Normalize a source only with a documented translation/uniform scale and approved reference; reject perspective/grip drift and do not silently stretch or auto-crop. Keep source art; preserve alpha; use deterministic code for final dimensions and atlas assembly.

For new W1 sprite/icon/VFX packages use [registration template](references/registration.example.json) and run:

    python scripts/pack_asset.py registration.json output_directory

Requires Pillow. The registration file references existing normalized PNGs relative to itself. The script checks paths, RGBA, exact size, transparent border, visible pixels, registered pivot/mount, and frame order, then packs up to one 2048x2048 page. Output contains sprite files, optional icon.png, atlas.png when needed, manifest.json, preview.png (offline pixel preview with registration marks), validation.json and a repackable registration.json plus source_registration.json. Add prompt.md, provenance/rights and permitted reference evidence. Always finalize and byte-verify a single complete asset ZIP with `scripts/zip_handoff.py` using the delivery contract and type-specific required files. Include the ZIP link prominently, even in repo mode; individual links are optional. Do not confuse the asset ZIP with the skill ZIP. For existing Sword/Bow/Gauntlet lab cells use the repository's exact gear_lock.json and validate_and_pack.py in addition to any new packaging; their legacy geometry and thresholds are not replaced. For body/enemy rig work use the appropriate rig layout and the existing legacy body validator scripts/validate_layout.py; the new packer intentionally handles equipment, icons and VFX only. Do not substitute one schema for another.

## 4. Verify, hand off, integrate

Inspect the source, alpha, semantic painted grip, silhouettes and pixel preview. Geometry PASS is not visual acceptance. In a repository environment run the pinned Godot import and isolated fit preview, both facings, idle/run/attack/cast/recovery and normal camera; bind actual committed cues and compare exact tick trace for combat effects. Use the existing rig, projection and manifest conventions; no gameplay stat, timing, collision, save, scene-default or renderer-default edits in an art task. Reuse [acceptance checklist](references/acceptance.md). If Godot/repo/runtime is unavailable, return a candidate package with Godot fit, visual approval and integration explicitly NOT_RUN; do not assert production-ready or push without authorization. If the user later supplies it to a repo agent, review and promote it after actual tests. Include exact changed paths, base/head if applicable, source/license, commands/exits and limitations. Do not mass-generate until the pilot passes.

## 5. Delivery gate

Apply the [delivery contract](references/delivery.md). Do not publish a structural or visual FAIL as an accepted candidate. If explicitly authorized for repository delivery, create a new candidate branch from the pinned current base, commit actual asset bytes and scoped handoff files only, and verify remote HEAD and binary hashes. Native fit NOT_RUN remains candidate-only. No automatic runtime integration, main merge, force push, or deployment. If binary transfer, permissions or repository verification are unavailable, report the exact blocker and provide the verified ZIP.
