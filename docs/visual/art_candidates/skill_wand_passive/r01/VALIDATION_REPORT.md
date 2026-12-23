# Validation scope

Pipeline: VOID Production Art v3.4, pinned main `04761928f20d847de56c902ccd579ecd0ae5971d`.

- Canonical packer checked RGBA8 PNG, 128×128, ≥8 px alpha margin, one registered semantic icon. Icon-only assets do not need an atlas.
- Reproducible intake: `python .claude/skills/void-production-art/scripts/validate_handoff.py <candidate> --publish --reference-root <pinned-main> --base-sha 04761928f20d847de56c902ccd579ecd0ae5971d`. SHA256SUMS binds every file.
- Current dev semantic source `2c60371d8a960e60fdf294a39571361044039f90`. No gameplay or equipment edits.
- Godot import/rig fit/user appearance/runtime integration: NOT_RUN at sealing. Independent visual review, screenshot, Windows/iGPU or release qualification not claimed.
