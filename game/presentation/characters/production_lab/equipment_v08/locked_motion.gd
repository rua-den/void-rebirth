extends "res://game/presentation/characters/production_lab/motion_v07/motion_library.gd"
## Validated, narrowly scoped V0.8.1 overlay. Original data and old labs
## remain reproducible. Existing drills consume the revised source tracks.
const Baseline = preload("res://game/presentation/characters/production_lab/motion_v07/motion_library.gd")
const PATCH := "res://game/presentation/characters/production_lab/equipment_v08/lock_overrides.json"
const EDITED := ["cast_release","combo_3","heavy_slash"]

func load_locked_library() -> bool:
    if not super.load_library():
        return false
    var revision := Baseline.new()
    if not revision.load_library(PATCH):
        return _fail("Lock overlay: "+revision.error)
    if revision.get_ids().size()!=EDITED.size():
        return _fail("Unexpected lock overlay inventory")
    for id: String in EDITED:
        if not revision._clips.has(id) or not _clips.has(id):
            return _fail("Missing lock clip "+id)
        var old: Dictionary = _clips[id]
        var revised: Dictionary = revision._clips[id]
        for field: String in ["label","group","gear","loop","duration"]:
            if old[field]!=revised[field]:
                return _fail("Lock metadata changed "+id+"/"+field)
        if old["keys"][0]!=revised["keys"][0] or old["keys"][-1]!=revised["keys"][-1]:
            return _fail("Lock endpoints changed "+id)
    for id: String in EDITED:
        _clips[id] = revision._clips[id].duplicate(true)
    return true
