extends ActorDefinition
## Test-only definition with nested Resource containers.

@export var external_part: Resource = null
@export var parts: Array[Resource] = []
@export var part_table: Dictionary = {}
