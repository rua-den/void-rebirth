class_name FrontierCombatContent
extends RefCounted
## W13 and W14 encounter records using the same action definitions and simulation.

const ORB := {"channel": DamageRequest.MAGIC, "coefficient_bps": 12000,
	"range": 240.0, "windup_ticks": 40, "projectile": {
		"speed": 180.0, "radius": 10.0, "travel": 300.0, "expiry_ticks": 100, "guide": 30}}
const REHEARSAL := {"channel": DamageRequest.MAGIC, "windup_ticks": 90,
	"range": 200.0, "radius": 80.0, "shelter": true, "center_source": false}
const CASTER_ORB := &"v101_caster_orb"
const SIGIL := &"v101_caster_sigil"
const HART_ORB := &"v101_briar_hart_orb"
const HART_SHELTER := &"v101_briar_hart_shelter"
const SWEEP := &"v101_weeping_stag_sweep"
const VOLLEY := &"v101_weeping_stag_volley"
const LAMENT := &"v101_weeping_stag_lament"

const PHASER_SWING := &"v101_phaser_melee"
const PHASER_BLINK := &"v101_phaser_blink"
const PHASER_FAST := &"v101_phaser_followup"
const KEEPER_SWING := &"v101_rift_keeper_melee"
const KEEPER_RIFT := &"v101_rift_keeper_rift"
const HERALD_MELEE := &"v101_herald_melee"
const HERALD_BOLT := &"v101_herald_bolt"
const HERALD_BLINK := &"v101_herald_blink"
const COLLAPSE := &"v101_herald_collapse"

const ENCOUNTERS := {
	&"phaser": {
		"interval_ticks": 50, "allow_rewardless_actions": true,
		"actions": {
			PHASER_SWING: {"channel": DamageRequest.PHYSICAL, "windup_ticks": 12, "range": 24.0, "melee": true},
			PHASER_FAST: {"channel": DamageRequest.PHYSICAL, "windup_ticks": 6, "range": 1000.0,
				"contact_range": 24.0, "melee": true},
			PHASER_BLINK: {"channel": DamageRequest.PHYSICAL, "windup_ticks": 20, "radius": 14.0,
				"center_source": false, "blink_offset": 20.0, "signal_only": true, "recovery_ticks": 1},
		},
		"phases": [{"enter_hp_bps": 10000, "periodic": {"action": PHASER_BLINK, "interval": 180,
			"followup": PHASER_FAST}}],
		"rotation": [PHASER_SWING],
	},
	&"rift_keeper": {
		"interval_ticks": 60,
		"actions": {
			KEEPER_SWING: {"channel": DamageRequest.PHYSICAL, "windup_ticks": 12, "range": 24.0, "melee": true},
			KEEPER_RIFT: {"channel": DamageRequest.MAGIC, "windup_ticks": 45,
				"radius": 30.0, "center_source": true, "signal_only": true},
		},
		"phases": [
			{"enter_hp_bps": 10000},
			{"enter_hp_bps": 5000, "priority": {"action": KEEPER_RIFT, "interval": 0}},
		],
		"rotation": [KEEPER_SWING], "rift_release": KEEPER_RIFT,
		"rifts": {"source": &"lesson_rift", "count": 1, "adds": [&"phaser"], "summon_once": true,
			"clean_adds_on_parent_death": true},
	},
	&"caster": {
		"interval_ticks": 120, "allow_rewardless_actions": true,
		"actions": {
			CASTER_ORB: ORB,
			SIGIL: {"channel": DamageRequest.MAGIC, "coefficient_bps": 16000,
				"range": 240.0, "windup_ticks": 45, "reports_release": true, "radius": 50.0, "center_source": false, "idle_evade": true},
		},
		"phases": [{"enter_hp_bps": 10000}],
		"rotation": [CASTER_ORB, CASTER_ORB, SIGIL], "release_rotation": true,
	},
	&"briar_hart": {
		"interval_ticks": 180,
		"actions": {HART_ORB: {"channel": DamageRequest.MAGIC, "coefficient_bps": 12000,
			"range": 200.0, "windup_ticks": 40, "projectile": ORB["projectile"]},
			HART_SHELTER: REHEARSAL},
		"phases": [{"enter_hp_bps": 10000}],
		"rotation": [HART_ORB, HART_SHELTER],
	},
}

const BOSSES := {
	&"herald_of_the_void": {
		"soft_enrage_start_ticks": 18000,
		"max_hp": 62000, "patk": 300, "matk": 300, "pdef": 32, "mdef": 32, "move_speed": 60.0,
		"radius": 42.0, "range": 50.0, "interval_ticks": 60,
		"actions": {
			HERALD_MELEE: {"channel": DamageRequest.PHYSICAL, "windup_ticks": 45, "range": 50.0,
				"radius": 50.0, "center_source": true, "locks_movement": true, "idle_evade": true},
			HERALD_BOLT: {"channel": DamageRequest.MAGIC, "coefficient_bps": 12000, "range": 260.0,
				"windup_ticks": 45, "projectile": {"speed": 260.0, "radius": 10.0, "travel": 260.0,
					"expiry_ticks": 60}, "ends_with_source": true},
			HERALD_BLINK: {"channel": DamageRequest.PHYSICAL, "coefficient_bps": 20000, "windup_ticks": 45,
				"radius": 55.0, "center_source": false, "blink_offset": 48.0, "behind_target": true,
				"locks_movement": true, "idle_evade": true},
			COLLAPSE: {"channel": DamageRequest.MAGIC, "windup_ticks": 60, "collapse": true,
				"center_source": true, "signal_only": true},
		},
		"phases": [
			{"enter_hp_bps": 10000, "periodic": {"action": HERALD_BLINK, "interval": 300}},
			{"enter_hp_bps": 6500, "periodic": {"action": HERALD_BLINK, "interval": 300}, "open_rifts": true},
			{"enter_hp_bps": 3000, "periodic": {"action": HERALD_BLINK, "interval": 200},
				"priority": {"action": COLLAPSE, "interval": 0}},
		],
		"rotation": [HERALD_MELEE, HERALD_BOLT], "periodic_first_interval": 300,
		"rifts": {"source": &"encounter_rift", "count": 2, "adds": [&"phaser", &"caster"]},
	},
	&"weeping_stag": {
		"soft_enrage_start_ticks": 18000,
		"max_hp": 46000, "patk": 150, "matk": 245, "pdef": 26, "mdef": 30, "move_speed": 65.0,
		"radius": 46.0, "range": 60.0, "interval_ticks": 75,
		"actions": {
			SWEEP: {"channel": DamageRequest.PHYSICAL, "coefficient_bps": 15000,
				"range": 60.0, "windup_ticks": 45, "cone": Vector2(90.0, 100.0),
				"center_source": true, "locks_movement": true, "idle_evade": true},
			VOLLEY: {"channel": DamageRequest.MAGIC, "coefficient_bps": 11000,
				"windup_ticks": 45, "projectile": ORB["projectile"], "fan": [-36.0, -18.0, 0.0, 18.0, 36.0],
				"ends_with_source": true},
			LAMENT: {"channel": DamageRequest.MAGIC, "coefficient_bps": 25000,
				"windup_ticks": 60, "radius": 80.0, "shelter": true, "center_source": false},
		},
		"phases": [
			{"enter_hp_bps": 10000, "periodic": {"action": VOLLEY, "interval": 240}},
			{"enter_hp_bps": 6000, "periodic": {"action": VOLLEY, "interval": 200},
				"adds": {"archetype_id": &"caster", "count": 3, "scale_wave": 20, "rewardless": true}},
			{"enter_hp_bps": 3000, "periodic": {"action": VOLLEY, "interval": 200},
				"priority": {"action": LAMENT, "interval": 420}},
		],
		"rotation": [SWEEP], "periodic_first_interval": 240,
	},
}
