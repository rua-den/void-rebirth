extends SceneTree
## Run with the imported game project and --headless -s res://tools/balance/w15_loot.gd.
## Outputs CSV on stdout. Time is indexed by eligible weapon drops, independent of kill rate.

const N := 10000


func _initialize() -> void:
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	print("mode,area,profession,family,expected_count,observed_count,z,longest_off_class,first_on_class")
	for index: int in range(2, 9):
		var area := StringName("area_%02d" % index)
		var pool := V101W2EquipmentRewards.create_policy(V101W2TrialRewardContent.family_weights(),
			catalog, diag) if index < 4 else V101W2EquipmentRewards.create_frontier_policy(area, catalog, diag, 3 if index >= 6 else 2)
		if not diag.is_valid() or pool == null:
			push_error(diag.summary())
			quit(1)
			return
		for profession: StringName in V101ItemTemplate.CLASSES:
			if profession != &"base":
				_sample(pool, area, profession, false)
				_sample(pool, area, profession, true)
	quit()


func _sample(pool: V101W2EquipmentRewards.Policy, area: StringName, profession: StringName, smart: bool) -> void:
	var families: Array[StringName] = []
	var weights: Array[int] = []
	var total := 0
	for i: int in pool._families.size():
		var family := pool._families[i]
		if smart or family in V101ItemTemplate.TRIAL_FAMILIES or family in [&"saber", &"hammer", &"claws"]:
			families.append(family)
			weights.append(pool._weights[i])
			total += pool._weights[i]
	var counts := {}
	var first := 0
	var longest := 0
	var streak := 0
	for seed: int in N:
		var prefix := "w15|%s|%s|%d" % [area, profession, seed]
		var ticket := pool.family_ticket(prefix, profession) if smart else V101W2EquipmentRewards._uniform(prefix, "family", 1, total)
		var result := LootRoller.id_for_weight_roll(families, weights, ticket)
		counts[result] = int(counts.get(result, 0)) + 1
		if V101ItemTemplate.FAMILY_CLASSES[result] == profession:
			if first == 0:
				first = seed + 1
			streak = 0
		else:
			streak += 1
			longest = maxi(longest, streak)
	for i: int in families.size():
		var p := float(weights[i]) / total
		if smart:
			p *= 0.3
			if V101ItemTemplate.FAMILY_CLASSES[families[i]] == profession:
				p += 0.7 * weights[i] / pool.profession_weight(profession)
		var observed := int(counts.get(families[i], 0))
		var z := (observed - N * p) / sqrt(N * p * (1.0 - p))
		print("%s,%s,%s,%s,%.4f,%d,%.3f,%d,%d" % ["smart" if smart else "baseline",
			area, profession, families[i], N * p, observed, z, longest, first])
