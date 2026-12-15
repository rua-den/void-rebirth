extends Resource
## Offline-baked rects and pivot offsets, kept as a Godot resource for exports.
@export var version: int = 1
@export var source_scene: String
@export var bake_scale: int
@export var atlas_size: Vector2i
@export var parts: Dictionary
