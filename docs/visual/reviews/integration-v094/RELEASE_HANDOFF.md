# Codex continuation: V1 release gate, not a new art pass

1. Read [independent review](INDEPENDENT_REVIEW.md). Freeze the V0.9.4 body and the original floor until owner review. Leave unselected card contrast and Warden floor contrast on the V2 list.
2. If distributing a binary, define a reproducible Win64 export preset/workflow and validate the exact bundled executable with an isolated save folder. Ensure the application can read `motion_v07/library.json` and `equipment_v08/lock_overrides.json`. A tested Godot 4.7.2 resource ZIP kept both by default, but this does not certify other presets or executable builds.
3. Use the owner laptop for native performance, audio, minimize/restore and owner feedback. Maintain separate records for source QA, package QA, and target-device QA. Ask the owner to decide when to merge/tag after checks; do not merge or tag proactively.
