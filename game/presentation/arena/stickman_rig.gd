class_name StickmanRig
extends PlayerRig
## Temporary compatibility wrapper (approved by the Orchestrator): ArenaView, the debug scenes and the
## F14 tests keep using StickmanRig while the implementation lives in the shared PlayerRig under
## game/presentation/characters/. Same Pose enum, configure, observe_snapshot, play_combat_action,
## preview_pose, body_height, visual_height and presentation clock API; plus play_hurt/play_death.
