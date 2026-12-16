# Validation — Warrior Sword R02

- Base: `c0d821a9e68c5aa139d44d89172f379a9fd39b25`; skill v3.4.
- Exact pinned Git blobs: template `bf4a4f610a5af84e53d22b5a3d702a03312043dc`; gear contract `717fcf8b96a7449679287e773a538ed13d8319a1`; vocabulary `ac62abe81823f2fd973ae0cd3d1cbe212ad12d07`.
- Structure: PASS. Cell 125x305; grip (65,237); rotation 90; scale (0.32,0.523); main_hand, rig_once. No rig or runtime changes.
- `check_weapon_lock.py CANDIDATE PINNED_LOCK_DIR`: PASS, IoU 0.9994336684128557 (minimum 0.78), bbox delta 1 px (maximum 5). Template SHA-256 `b304bc9d4568c4ca0b9a23627f8309178ae3a8a2ef3e5f7dad94479988369334`; contract SHA-256 `21c0d4ef65cbb5a63e8ca79c7e1575e2f6ba3d9b9eb7cb959bd28f42fc6eb6ca`.
- Upstream `validate_and_pack.py` with a temporary sword-only slice of the unchanged pinned thresholds/registration: PASS sword, RGBA 125x305, overlap 0.999, grip present. Full four-part legacy atlas not tested; candidate uses the independent skill atlas.
- `validate_handoff.py --publish --reference-root PINNED_ROOT --base-sha c0d821a9e68c5aa139d44d89172f379a9fd39b25`: PASS (review-only publication gate).
- Formal both-facing style, Godot import, animation/rig fit, performance, owner approval, rights verification and runtime integration: NOT_RUN. Do not promote from this evidence alone.
