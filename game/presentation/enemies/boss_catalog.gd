extends RefCounted
## Which enemy ids are presented as bosses (large bar, full animation rate, boss feedback).
## Area bosses are read from their content records; the Hollow Warden has the stock route.

const WARDEN: StringName = &"hollow_warden"


static func is_boss(definition_id: StringName) -> bool:
	return definition_id == WARDEN or AreaBossContent.has_boss(definition_id)
