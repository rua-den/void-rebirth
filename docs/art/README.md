# VOID REBIRTH art intake

Start here for any new drawing, generated image or replacement. In a new session, give the artist the exact ID, intended screen, current reference image and requested change. An artist without repository access can work from the offline skill gallery. The integration session needs the repository.

## Pick the path by where the art appears

| Request | Source of truth | What to return |
|---|---|---|
| Class skill, Rank I card, combat skill or weapon ability | [Skill slots](skills/slots.json) and the commands below | One square illustration per ID, no UI or trim |
| Weapon on a hero, equipment, boots, cuffs, inventory item | [Production skill](../../.claude/skills/void-production-art/SKILL.md), [weapon registration](../../.claude/skills/void-production-art/references/weapon-registration.md) | Registered transparent parts with actual sockets, matching 128px inventory icon and candidate handoff |
| Ordinary HUD symbol such as HP, currency or lock | [UI registry](../../game/presentation/ui/icons/ui_icon_registry.gd) and [icon guide](../../assets/ui/icons/ASSET.md) | Exact semantic ID and transparent icon, verify fallback and dark-panel contrast |
| Enemy body or animation | [Roster](../maintenance/ENEMY_OVERHAUL_STATUS.md), [rig](../../game/presentation/enemies/rig/) and [production skill](../../.claude/skills/void-production-art/SKILL.md) | Exact profile and articulated parts, both facings and motion evidence |
| Effect, hit, projectile or trail | [Asset and animation contract](../v1.0.1/ASSET_ANIMATION_LOCK.md) and [production skill](../../.claude/skills/void-production-art/SKILL.md) | Ordered frames with alpha, origin and timing, separate from equipment |

For example, `skill_sword_active` is a combat skill tile. `weapon_sword` is an item glyph. A sword held by the hero uses registered geometry. Preserve that distinction when a request says “kiếm”. Ask which surface only if the context and reference cannot resolve it.

## Generate elsewhere

From the project root, run the following with Python 3. No game engine or account is required for the first four commands.

```sh
python tools/art/skill_art.py gallery /tmp/void-art.html
python tools/art/skill_art.py list slash
python tools/art/skill_art.py brief warrior_rending_slash
python tools/art/skill_art.py sheet warrior
```

Open the HTML locally. It embeds all 125 thumbnails and works offline. Select an entry, download its reference and copy the brief. Send both to the generator. The reference includes a UI border for context. Request one unframed 512×512 sRGB PNG on near-black navy, with a strong silhouette and clear margins. Name the returned file after the exact ID. Keep the source, generation prompt, reference and provenance with the handoff. A screenshot, concept sheet or preview alone cannot replace the original PNG.

## Integrate a reviewed skill tile

1. From a clean working branch copy that PNG to `docs/art/skills/overrides/<id>.png` (create the directory if needed). A single override wins over its sheet cell. No changes to the catalog, other skills, original sheet or runtime mapping are necessary. Remove only your own override to revert to the original illustration.
2. Install the pinned Godot 4.8 and run the bake and check. The bake rebuilds all generated tiles. Expect only the intended IDs and manifest to differ. Check mode never rewrites tiles. Use a separate worktree for experiments.
3. Verify the result at 720p and 1080p in both languages, including locked, selected, equipped, on cooldown and ready states. Run V06, V101_W2_SKILLTREE and V101_LOOP_SKILL_UI. Attach native renders to review. Keep candidate publication separate from runtime approval.

```sh
python tools/bootstrap/setup.py --engine
python tools/art/skill_art.py bake
python tools/art/skill_art.py check
git status --short
```

The Godot tool validates IDs against the live class catalog and 15 weapon families × 3 roles plus one level 5 mastery icon per family (`skill_<family>_mastery`). It reads the eight original 4×4 sheets in row-major order, then applies overrides. The last star in each arms and mastery sheet is unused. It generates 128px RGBA PNGs with 8px transparent padding and a [source hash manifest](skills/manifest.json). The bevel marks active skills in cyan, passive in amber, core or normal in mint, mastery in orange and capstones in violet. Godot imports individual mipmapped textures. Only the requested icons load during gameplay. Keep the tracked .import files. The legacy files in assets/ui/icons are fallback art. Never paint directly over generated outputs.

For an entire sheet, use the sheet command, the current sheet as a style reference and [prompts](skills/prompts.json). Preserve the slot order. Inspect each cell for spill, incorrect subjects and truncation. The validator can check file structure and deterministic pixels but cannot judge composition.

## Source and delivery

The initial seven sheets were generated for this project with OpenAI image generation on base `868f75cc03d54c0af0b7c33b345424cfa23f05ea`. The mastery sheet was generated with OpenAI image generation on base `ac726d70`. The Warrior sheet established the visual style for the others. No source sheets ship in game exports. The original skill IDs and role data remain authoritative.

For registered non-skill candidates use [delivery and validation](../../.claude/skills/void-production-art/references/delivery.md) including the file manifest, preview and registration. Use the canonical validator for those candidates. The separate skill bake is for the fixed set of skill tiles only. Record the base, changed IDs, source, intended surface, validation results and remaining review status in every handoff.
