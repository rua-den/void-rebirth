extends ArenaEnvironment
## Host adapter kept for ArenaView, which creates `FloorArt.new()`, sets show_behind_parent and
## calls set_bounds(). The layered environment lives in ArenaEnvironment. ArenaView does not yet
## forward set_boss_enraged / set_presentation_clock to this node (wiring is outside V05's paths).
