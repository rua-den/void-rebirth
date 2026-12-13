extends "res://game/presentation/characters/production_lab/weapon_silhouette/weapon_rig.gd"
## Only the glove artwork is replaced; wrist transforms and motion are inherited.
const Art = preload("res://game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_art.gd")
var _art: Array[Art] = []

func _ready() -> void:
    super._ready()
    for glove: Node2D in _gloves:
        _clear_art(glove)
        var art := Art.new()
        glove.add_child(art)
        _art.append(art)

func set_heat(value: bool) -> void:
    for art: Art in _art:
        art.set_heat(value)
