# Run → anticipation → strike → follow → recovery → Run

**Verdict: FAIL the requested action quality gate.** Stable wrist attachment, art-independent rig and positions are not equivalent to fluid dynamics.

| Clip time | Observation |
|---|---|
| 1.44 s | Right touchdown aligns to the Run phase, but stance X velocity changes from about −460 to 0 logical px/s. Left ankle velocity vector changes by ~443 px/s, pelvis ~115 and sword tip ~264. On screen the legs hit a brake as the torso winds back. |
| 1.62–1.82 s | 0.20 s strike sweeps decisively from windup to reach. The near elbow reverses bend twice (including ~1.545 and 1.735 s), which can read rubbery at quarter speed. The planted hips mostly pivot over a fixed logical stance rather than transferring visibly into a step. |
| 1.82–2.10 s | Follow-through and recovery are distinct poses; each target eases toward zero derivative in its own segment, which leaves an unconvincing beat rather than one long release. Both feet remain locally anchored to within 0.000023 px; that does not establish off-belt or world-space contact relative to gameplay. |
| 2.28 s | Reaches the correct Run position but restores the same abrupt stance X velocity (0→−460). The quick rest-to-run change remains visible in mirrored playback. |

Across sampled action joins, ±0.1 ms position difference was below 0.046 logical px internally (0.092 at loop wrap); this is **position**, not velocity. No animation-level or gameplay teleport. Minimum sword-tip floor clearance ~61.51 logical px in the independent native probe. At 1× the windup, directional swipe and follow are legible; 2× still shows the direction, but the planted beat/quick rebound are obvious. At 4× the 0.20 s strike is about 2.5 captured frames at 50 fps, 3 on a 60 Hz client; silhouette direction reads but the sequence does not communicate convincingly weighted windup/contact/recovery at that speed.

**Grip and silhouettes.** The blade now pivots on the actual handle, whose origin coincides with dominant wrist and marker at all tested samples. The cap overlaps the grip rather than hiding the arm. Foreground sword stays legible even at small size and mirror poses match. But the blade centerline passes inside the head at 1.503–1.519 and 1.706–1.716 s (closest ~29.44 logical px to center vs 40 px radius). It crosses the off-hand in ~24% of armed Run samples. Those are geometric overlap tests, not a measured screen-pixel coverage ratio, and the foreground draw compounds the effect. [Godot overlap frames](Sword-Occlusion.jpg).

[Godot footage](Action-and-Mirror.mp4): right 1× 0–9 s; right 2× 9–13.5 s; right 4× 13.5–16.5 s; mirrored 1× 16.5–22.5 s; mirrored 0.25× 22.5–34.5 s. No tweened video, effects, shake, or cut within each condition. [Pose sheet](Action-Contact-Sheet.jpg).
