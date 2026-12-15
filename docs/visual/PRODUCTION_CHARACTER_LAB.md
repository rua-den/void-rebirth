# V01/V03 experiment — owner-requested production cutout base

**Historical prototype record (2026-12-15):** Live adoption and runtime promotion are integrated at foundation main `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`. The lab remains authoring/preview only; not a runtime dependency. [Character lock](CHARACTER_BASE_LOCK.md), [architecture](../ARCHITECTURE.md) and [visual status](../VISUAL_UX_OVERHAUL.md) supersede original isolated candidate instructions. Old render/verification statements below are historical.

Status: **REVIEW / prototype only**. Explicitly requested by owner on 2026-12-13, not approval of the full visual overhaul.

Base: `b6f416f5e9aa31d82505ac6656f99f7299fb5b84` (main at start). Scope: isolated prototype assets, rig, Character Lab and reusable production-art skill. No existing files changed, no main merge. This does not supersede the existing V00–V15 specifications or approval gates.

- Canonical workflow: [void-production-art](../../.claude/skills/void-production-art/SKILL.md); thin Codex discovery entry in .agents/skills.
- Art provenance and limitations: [assets/characters/production_core/ASSET.md](../../assets/characters/production_core/ASSET.md).
- Local run, controls and evidence checklist: [Character Lab](../../game/presentation/characters/production_lab/README.md).
- Owner must compare actual Godot rendering and motion against exact source. Approve the visual before locking the core rig or dispatching class/evolution variants.
- Existing gameplay rig, normal game entry, domain contracts, timing, collision, save and balance untouched. Do not confuse preview attack/dash/hit timings with simulation. No V01/V03 acceptance status changed.

Structural atlas and pivot validation PASS; neutral cutout inspected outside Godot. Engine import/smoke/render, independent reviewer and target laptop evidence NOT_RUN. No production asset or gameplay acceptance claimed.

## Concept branch alignment

Preserve all five documentation/import-tool additions from `art/visual-concept-lock-v1` at `62e45abc351ef52197bf196156830492b3693bf7`. The small preview is adjusted to approximately 98 px, within the draft 90–105 px target. The concept branch manifest still marks original PNG imports pending; the chat-derived cutout is not asserted to be byte-identical to `00-main-stickman.png`. The art branch itself and main remain unchanged. Godot validation remains NOT_RUN.

## V0.2 candidate — owner requested upgrade before concept replacement

See [candidate and retest record](reviews/character-lab-v02/CANDIDATE.md). The V0.1 review remains tied to 4433509. The V0.2 candidate has offline geometry checks but requires fresh pinned-engine and visual verification; no concept files have been changed.
