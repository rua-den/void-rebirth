extends "res://game/presentation/characters/production_lab/motion_v05/stickman.gd"
## Thin adapter only; the verified V0.5 rendering, bones and sockets stay intact.
func sample_external(p: Dictionary, armed: bool = false) -> void:
    if not p.is_empty():
        _apply(p, armed)
