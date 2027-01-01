class_name V101TierArt
extends RefCounted
## Closed registration table of the owner-approved Tier II/III looks (and the Tier I Bow).
## Display only. Rank I item IDs resolve to existing registrations. Rows are transcribed from
## each candidate's manifest.json; textures load on first use, never at script load.
## Weapon keys are the candidate visual keys; wearable keys extend the w2_wear_t<tier>_<slot> form.

const EQUIPMENT_DIR := "res://assets/characters/equipment/w2_tier/"
const EFFECT_DIR := "res://assets/vfx/w2_tier/"
const Z_FAR := 1
const Z_TORSO := 2
const Z_NEAR_LIMB := 3

static var _held: Dictionary = {}

const WEAPONS: Dictionary = {
	&"archer_t1_bronze_bow_woodcrest": {"family": &"bow", "tier": 1, "stem": "archer_t1_bronze_bow_woodcrest_r02", "atlas_size": Vector2(111.0, 300.0),
		"atlas_sha256": "04ace53190cc14a7f54ad7271b8032754892a9b0b0be09af03219d9b4d654deb",
		"icon_sha256": "2a8d4fe4c5f327be1840e7ce5c5e93d2d6506ed42fd3828affb85b0819614c30",
		"parts": [
		{"part_id": "bow", "mount": "main_hand", "region": Rect2(0, 0, 111, 300),
			"pivot": Vector2(36.2, 142.51), "rotation_degrees": 0.0, "scale": Vector2(-0.4, 0.47), "z": 5},
	]},
	&"weapon_archer_t2_bow": {"family": &"bow", "tier": 2, "stem": "weapon_archer_t2_bow_r02", "atlas_size": Vector2(108.0, 256.0),
		"atlas_sha256": "6c83dff54e1d02522a3a0bbab5e8ff8d3e8610b46c87ed2a1626c36f644c9b5f",
		"icon_sha256": "fd23047d1bc776408995b7c3b438e34aa23bd00767c5d9c2ddd2cb7a91d5cf03",
		"parts": [
		{"part_id": "bow", "mount": "main_hand", "region": Rect2(0, 0, 108, 256),
			"pivot": Vector2(23.0, 125.0), "rotation_degrees": 0.0, "scale": Vector2(-0.559322033898305, 0.559322033898305), "z": 5},
	]},
	&"weapon_archer_t2_crossbow": {"family": &"crossbow", "tier": 2, "stem": "weapon_archer_t2_crossbow_r01", "atlas_size": Vector2(256.0, 187.0),
		"atlas_sha256": "903e9bed242253f69e4082c35a69f08767a383b14c2da4a715ada8f24fbdda81",
		"icon_sha256": "9cbf07b81abd7fdcd357f9eea3fcc4fd2a2864d5af7be94cadb98a72aad55a84",
		"parts": [
		{"part_id": "crossbow", "mount": "main_hand", "region": Rect2(0, 0, 256, 187),
			"pivot": Vector2(128.0, 146.0), "rotation_degrees": 90.0, "scale": Vector2(0.3389830508474576, 0.3389830508474576), "z": 5},
	]},
	&"weapon_archer_t2_slingshot": {"family": &"slingshot", "tier": 2, "stem": "weapon_archer_t2_slingshot_r02", "atlas_size": Vector2(234.0, 164.0),
		"atlas_sha256": "ef581f6edd16d07ccacbc5cf7a774efc7c3881f479ff7557e4dc93cd256eaecd",
		"icon_sha256": "55057409f600f8422dc3aac3cea0b3cba26ae576f35142eef33d539c29e50e31",
		"parts": [
		{"part_id": "fork", "mount": "main_hand", "region": Rect2(0, 0, 104, 164),
			"pivot": Vector2(52.0, 119.0), "rotation_degrees": 0.0, "scale": Vector2(0.38, 0.38), "z": 5, "endpoints": [Vector2(21.0, 27.0), Vector2(83.0, 27.0)]},
		{"part_id": "elastic", "mount": "main_hand", "region": Rect2(104, 0, 80, 26),
			"pivot": Vector2(12.0, 13.0), "rotation_degrees": 0.0, "scale": Vector2(0.38, 0.38), "z": 5, "endpoints": [Vector2(12.0, 13.0), Vector2(68.0, 13.0)]},
		{"part_id": "pouch", "mount": "off_hand", "region": Rect2(184, 0, 50, 38),
			"pivot": Vector2(24.0, 18.0), "rotation_degrees": 0.0, "scale": Vector2(0.38, 0.38), "z": 5},
	]},
	&"weapon_archer_t3_bow": {"family": &"bow", "tier": 3, "stem": "weapon_archer_t3_bow_r02", "atlas_size": Vector2(95.0, 256.0),
		"atlas_sha256": "531d399d531d28710f198f4f6055b329ea98b3f3c0beed3f1d6e6fd230b19ebe",
		"icon_sha256": "12b26f6ce00dceb62b060788d304850280f4c71c77bb76f9538b13ad69b92878",
		"parts": [
		{"part_id": "bow", "mount": "main_hand", "region": Rect2(0, 0, 95, 256),
			"pivot": Vector2(24.0, 126.0), "rotation_degrees": 0.0, "scale": Vector2(-0.559322033898305, 0.559322033898305), "z": 5},
	]},
	&"weapon_archer_t3_crossbow": {"family": &"crossbow", "tier": 3, "stem": "weapon_archer_t3_crossbow_r01", "atlas_size": Vector2(256.0, 187.0),
		"atlas_sha256": "f5fa082ee90b5a856030f49e43e85a35a3136881790649eaaaccd98c65a077fc",
		"icon_sha256": "13d74ab5d192e65f5cf720198e2e226e2126978134a7973daeeab3c2c39da1fd",
		"parts": [
		{"part_id": "crossbow", "mount": "main_hand", "region": Rect2(0, 0, 256, 187),
			"pivot": Vector2(128.0, 146.0), "rotation_degrees": 90.0, "scale": Vector2(0.3389830508474576, 0.3389830508474576), "z": 5},
	]},
	&"weapon_archer_t3_slingshot": {"family": &"slingshot", "tier": 3, "stem": "weapon_archer_t3_slingshot_r01", "atlas_size": Vector2(234.0, 164.0),
		"atlas_sha256": "3dbe06993fef8e4da2421561fb1284fdf39b176a3d9561c7fb46039f9248d114",
		"icon_sha256": "53deafd5162f9e26fd2f02a8f0bcce8eba5724110acf3b5717e83eaa03c3b57a",
		"parts": [
		{"part_id": "fork", "mount": "main_hand", "region": Rect2(0, 0, 104, 164),
			"pivot": Vector2(52.0, 119.0), "rotation_degrees": 0.0, "scale": Vector2(0.38, 0.38), "z": 5, "endpoints": [Vector2(21.0, 27.0), Vector2(83.0, 27.0)]},
		{"part_id": "elastic", "mount": "main_hand", "region": Rect2(104, 0, 80, 26),
			"pivot": Vector2(12.0, 13.0), "rotation_degrees": 0.0, "scale": Vector2(0.38, 0.38), "z": 5, "endpoints": [Vector2(12.0, 13.0), Vector2(68.0, 13.0)]},
		{"part_id": "pouch", "mount": "off_hand", "region": Rect2(184, 0, 50, 38),
			"pivot": Vector2(24.0, 18.0), "rotation_degrees": 0.0, "scale": Vector2(0.38, 0.38), "z": 5},
	]},
	&"weapon_assassin_t2_curved_sword": {"family": &"curved_sword", "tier": 2, "stem": "weapon_assassin_t2_curved_sword_r03", "atlas_size": Vector2(108.0, 256.0),
		"atlas_sha256": "177b86d3414a64e8d8d711ce9fd4809c4aee163d73514764f12c711c2f3ff3eb",
		"icon_sha256": "832710240bd6ddefa63c2eb870bec803a6d6ffefc1e78c619f0d32d597e64453",
		"parts": [
		{"part_id": "curved_sword", "mount": "main_hand", "region": Rect2(0, 0, 108, 256),
			"pivot": Vector2(32.0, 211.0), "rotation_degrees": 90.0, "scale": Vector2(0.3983050847457627, 0.3983050847457627), "z": 5},
	]},
	&"weapon_assassin_t2_dagger": {"family": &"dagger", "tier": 2, "stem": "weapon_assassin_t2_dagger_r03", "atlas_size": Vector2(96.0, 192.0),
		"atlas_sha256": "9d888c0de176f9e801b8271cd0d593d147c0fa178f41b1c75967f62204699ca5",
		"icon_sha256": "d95549d6d6704d1b61cb6ca9d676b5c73b15f633e6ac2fbf62a52e721b287183",
		"parts": [
		{"part_id": "dagger", "mount": "main_hand", "region": Rect2(0, 0, 96, 192),
			"pivot": Vector2(47.51, 148.41), "rotation_degrees": 90.0, "scale": Vector2(0.58, 0.58), "z": 5},
	]},
	&"weapon_assassin_t2_dual_blades": {"family": &"dual_blades", "tier": 2, "stem": "weapon_assassin_t2_dual_blades_r03", "atlas_size": Vector2(116.0, 256.0),
		"atlas_sha256": "fd0c2826629fef07750107079845d7a2605ba8ffe54989ec8705128e0560d28f",
		"icon_sha256": "8feec37633f14ab731f6e3ad6c0a521588b447b8ffb8c730c57a292169c06f68",
		"parts": [
		{"part_id": "dual_blades_r", "mount": "main_hand", "region": Rect2(0, 0, 58, 256),
			"pivot": Vector2(24.0, 206.0), "rotation_degrees": 90.0, "scale": Vector2(0.2669491525423729, 0.2669491525423729), "z": 5},
		{"part_id": "dual_blades_l", "mount": "off_hand", "region": Rect2(58, 0, 58, 256),
			"pivot": Vector2(33.0, 206.0), "rotation_degrees": 90.0, "scale": Vector2(0.2669491525423729, 0.2669491525423729), "z": -1},
	]},
	&"weapon_assassin_t3_curved_sword": {"family": &"curved_sword", "tier": 3, "stem": "weapon_assassin_t3_curved_sword_r01", "atlas_size": Vector2(155.0, 256.0),
		"atlas_sha256": "1e158981336df03b4d608ab92981f8fa1ecb705cfab474fdb9819bb7c6bc3de8",
		"icon_sha256": "a1942f5f97af0633c1a2c217195c487cd140c093002272d4e06c1f295d26544c",
		"parts": [
		{"part_id": "curved_sword", "mount": "main_hand", "region": Rect2(0, 0, 155, 256),
			"pivot": Vector2(50.0, 220.0), "rotation_degrees": 90.0, "scale": Vector2(0.3983050847457627, 0.3983050847457627), "z": 5},
	]},
	&"weapon_assassin_t3_dagger": {"family": &"dagger", "tier": 3, "stem": "weapon_assassin_t3_dagger_r02", "atlas_size": Vector2(96.0, 192.0),
		"atlas_sha256": "2e53dba559eefc89c53f5dd700d8cb6a821d08667b070505435016e74c326016",
		"icon_sha256": "18e373d88c8dbfe7373b9c006d74aab87927ad06851afb70f94e707219d2af3c",
		"parts": [
		{"part_id": "dagger", "mount": "main_hand", "region": Rect2(0, 0, 96, 192),
			"pivot": Vector2(47.51, 148.41), "rotation_degrees": 90.0, "scale": Vector2(0.58, 0.58), "z": 5},
	]},
	&"weapon_assassin_t3_dual_blades": {"family": &"dual_blades", "tier": 3, "stem": "weapon_assassin_t3_dual_blades_r03", "atlas_size": Vector2(166.0, 256.0),
		"atlas_sha256": "c2a781afb15c416d45a91f249677ddf9e3212e30d8c17e76f6d3fe6281941485",
		"icon_sha256": "bfedbc33b0b15be487fcdf64a65027bec46053fba93700c109dc20037b92c89e",
		"parts": [
		{"part_id": "dual_blades_r", "mount": "main_hand", "region": Rect2(0, 0, 83, 256),
			"pivot": Vector2(35.0, 202.0), "rotation_degrees": 90.0, "scale": Vector2(0.2669491525423729, 0.2669491525423729), "z": 5},
		{"part_id": "dual_blades_l", "mount": "off_hand", "region": Rect2(83, 0, 83, 256),
			"pivot": Vector2(47.0, 202.0), "rotation_degrees": 90.0, "scale": Vector2(0.2669491525423729, 0.2669491525423729), "z": -1},
	]},
	&"weapon_brawler_t2_claws": {"family": &"claws", "tier": 2, "stem": "weapon_brawler_t2_claws_r02", "atlas_size": Vector2(358.0, 256.0),
		"atlas_sha256": "6ffbeaad872541c4c1fcb7db43131e0f201a1b89045fb1eea04f33140c8226b4",
		"icon_sha256": "429ca3aaf437ef4b589b630a0872e4be228f9b3de99b6bdfadc59adebc81cf82",
		"parts": [
		{"part_id": "claws_r", "mount": "main_hand", "region": Rect2(0, 0, 179, 256),
			"pivot": Vector2(82.0, 78.0), "rotation_degrees": -90.0, "scale": Vector2(0.2033898305084746, 0.2033898305084746), "z": 5},
		{"part_id": "claws_l", "mount": "off_hand", "region": Rect2(179, 0, 179, 256),
			"pivot": Vector2(96.0, 78.0), "rotation_degrees": -90.0, "scale": Vector2(0.2033898305084746, 0.2033898305084746), "z": -1},
	]},
	&"weapon_brawler_t2_gloves": {"family": &"gloves", "tier": 2, "stem": "weapon_brawler_t2_gloves_r02", "atlas_size": Vector2(362.0, 213.0),
		"atlas_sha256": "10e484c55873e95efe3464f2179561c2c5b01f8f9c7bb4bcd5e5700db9e7986d",
		"icon_sha256": "2a2547f6b98165ae161bedea5fd163b6dd4d151dc101cd08b2dcf5c248bc71ef",
		"parts": [
		{"part_id": "glove_r", "mount": "main_hand", "region": Rect2(0, 0, 181, 213),
			"pivot": Vector2(97.0, 69.0), "rotation_degrees": -90.0, "scale": Vector2(0.17, 0.17), "z": 5},
		{"part_id": "glove_l", "mount": "off_hand", "region": Rect2(181, 0, 181, 213),
			"pivot": Vector2(83.0, 69.0), "rotation_degrees": -90.0, "scale": Vector2(0.17, 0.17), "z": -1},
	]},
	&"weapon_brawler_t2_knuckle_dusters": {"family": &"knuckle_dusters", "tier": 2, "stem": "weapon_brawler_t2_knuckle_dusters_r01", "atlas_size": Vector2(512.0, 165.0),
		"atlas_sha256": "469fea9bea2b525f169c73399b94a8655c823ac0294d1fe7f63e846936baa9f1",
		"icon_sha256": "9624d3dfe577822a154c639718544f00f3ab6c3faa468c945866faf4eae3804e",
		"parts": [
		{"part_id": "knuckle_dusters_r", "mount": "main_hand", "region": Rect2(0, 0, 256, 165),
			"pivot": Vector2(127.0, 134.0), "rotation_degrees": 90.0, "scale": Vector2(0.1483050847457627, 0.1483050847457627), "z": 5},
		{"part_id": "knuckle_dusters_l", "mount": "off_hand", "region": Rect2(256, 0, 256, 165),
			"pivot": Vector2(128.0, 134.0), "rotation_degrees": 90.0, "scale": Vector2(0.1483050847457627, 0.1483050847457627), "z": -1},
	]},
	&"weapon_brawler_t3_claws": {"family": &"claws", "tier": 3, "stem": "weapon_brawler_t3_claws_r01", "atlas_size": Vector2(286.0, 256.0),
		"atlas_sha256": "cdcefd5b6b2a9e6ea67fb9958acd38854823f1ce5c1d414b83fd70a01297f6f9",
		"icon_sha256": "7e81e7cfab8c7b6b972f7f6a2d1cd41b60a8df277155715c90b28e3371e4c852",
		"parts": [
		{"part_id": "claws_r", "mount": "main_hand", "region": Rect2(0, 0, 143, 256),
			"pivot": Vector2(71.0, 70.0), "rotation_degrees": -90.0, "scale": Vector2(0.2033898305084746, 0.2033898305084746), "z": 5},
		{"part_id": "claws_l", "mount": "off_hand", "region": Rect2(143, 0, 143, 256),
			"pivot": Vector2(71.0, 70.0), "rotation_degrees": -90.0, "scale": Vector2(0.2033898305084746, 0.2033898305084746), "z": -1},
	]},
	&"weapon_brawler_t3_gloves": {"family": &"gloves", "tier": 3, "stem": "weapon_brawler_t3_gloves_r03", "atlas_size": Vector2(394.0, 213.0),
		"atlas_sha256": "65025d3f45d53a2b8218b66a4680931bc01ef0126de74132c587b4c2d5067ebc",
		"icon_sha256": "0e43bd55ed672a9669c0342147bfe585e6ca827412dde47f32cb353d627c0439",
		"parts": [
		{"part_id": "glove_r", "mount": "main_hand", "region": Rect2(0, 0, 197, 213),
			"pivot": Vector2(105.0, 69.0), "rotation_degrees": -90.0, "scale": Vector2(0.17, 0.17), "z": 5},
		{"part_id": "glove_l", "mount": "off_hand", "region": Rect2(197, 0, 197, 213),
			"pivot": Vector2(91.0, 69.0), "rotation_degrees": -90.0, "scale": Vector2(0.17, 0.17), "z": -1},
	]},
	&"weapon_brawler_t3_knuckle_dusters": {"family": &"knuckle_dusters", "tier": 3, "stem": "weapon_brawler_t3_knuckle_dusters_r01", "atlas_size": Vector2(320.0, 160.0),
		"atlas_sha256": "b5093495ce7d7ac31f8fb436bc257d5d3a778f116f5b830859d82cbe78de2114",
		"icon_sha256": "a850789b270142a679c9af0a3598ee769a00340bfd670fe0b4c994b2b1a98df8",
		"parts": [
		{"part_id": "knuckle_r", "mount": "main_hand", "region": Rect2(0, 0, 160, 160),
			"pivot": Vector2(60.0, 89.0), "rotation_degrees": 0.0, "scale": Vector2(0.23, 0.23), "z": 5},
		{"part_id": "knuckle_l", "mount": "off_hand", "region": Rect2(160, 0, 160, 160),
			"pivot": Vector2(60.0, 89.0), "rotation_degrees": 0.0, "scale": Vector2(0.23, 0.23), "z": -1},
	]},
	&"weapon_warrior_t2_hammer": {"family": &"hammer", "tier": 2, "stem": "weapon_warrior_t2_hammer_r01", "atlas_size": Vector2(154.0, 256.0),
		"atlas_sha256": "731c3a2394456894b733acbbf2b78a77acaf47749b4cde354549daf74194a18f",
		"icon_sha256": "e9f3f4f557a7a968692ac73d069cd9522a894e37ae902c3566025dc1afa3016e",
		"parts": [
		{"part_id": "hammer", "mount": "main_hand", "region": Rect2(0, 0, 154, 256),
			"pivot": Vector2(78.0, 206.0), "rotation_degrees": 90.0, "scale": Vector2(0.4745762711864407, 0.4745762711864407), "z": 5},
	]},
	&"weapon_warrior_t2_saber": {"family": &"saber", "tier": 2, "stem": "weapon_warrior_t2_saber_r01", "atlas_size": Vector2(97.0, 256.0),
		"atlas_sha256": "191bd24e000b7696b5a914f97943057804f92e42e333332927fff44af6385c39",
		"icon_sha256": "891ce416b553ae9afe8af994cacb8741b3cff1295047eb085f3f38510c1fd944",
		"parts": [
		{"part_id": "saber", "mount": "main_hand", "region": Rect2(0, 0, 97, 256),
			"pivot": Vector2(46.0, 202.0), "rotation_degrees": 90.0, "scale": Vector2(0.5, 0.5), "z": 5},
	]},
	&"weapon_warrior_t2_sword": {"family": &"sword", "tier": 2, "stem": "weapon_warrior_t2_sword_r02", "atlas_size": Vector2(125.0, 305.0),
		"atlas_sha256": "0c09318ad8f6094107ea53758e6aa61de5b196f12f2f28da7c6c2382461e8013",
		"icon_sha256": "658c42058cf888b1e8245b1975a0edba986504d60aa4d4958ac25c43c9258eae",
		"parts": [
		{"part_id": "sword", "mount": "main_hand", "region": Rect2(0, 0, 125, 305),
			"pivot": Vector2(65.0, 237.0), "rotation_degrees": 90.0, "scale": Vector2(0.32, 0.523), "z": 5},
	]},
	&"weapon_warrior_t3_hammer": {"family": &"hammer", "tier": 3, "stem": "weapon_warrior_t3_hammer_r01", "atlas_size": Vector2(160.0, 256.0),
		"atlas_sha256": "9ada7586d38def3973a1576906d5ce9ac40cf0434346b0614b22925182b8d72e",
		"icon_sha256": "4a258eddfc87e8ef9a6acddcf06778dc72e08489e831e1c38b87c5c16c5017db",
		"parts": [
		{"part_id": "hammer", "mount": "main_hand", "region": Rect2(0, 0, 160, 256),
			"pivot": Vector2(80.0, 200.0), "rotation_degrees": 90.0, "scale": Vector2(0.4745762711864407, 0.4745762711864407), "z": 5},
	]},
	&"weapon_warrior_t3_saber": {"family": &"saber", "tier": 3, "stem": "weapon_warrior_t3_saber_r01", "atlas_size": Vector2(135.0, 256.0),
		"atlas_sha256": "02b3964ac1090dd0e8f9cbe0def68a5a09181d2424fc9108121fdce50d89fcb2",
		"icon_sha256": "65f88cd6d02637754d1ad1249d615fde06c8156987743231c3e86765ca16cc7b",
		"parts": [
		{"part_id": "saber", "mount": "main_hand", "region": Rect2(0, 0, 135, 256),
			"pivot": Vector2(34.0, 204.0), "rotation_degrees": 90.0, "scale": Vector2(0.5, 0.5), "z": 5},
	]},
	&"weapon_warrior_t3_sword": {"family": &"sword", "tier": 3, "stem": "weapon_warrior_t3_sword_r03", "atlas_size": Vector2(125.0, 305.0),
		"atlas_sha256": "d31647473dd9c1055278b8bfacd5101fb2bdc3c3bbcfd4613bceb17e2e510c24",
		"icon_sha256": "fb7d25b2eb8a3043571944e88449c8e4981f60e0acf4a1cfece40d9d8b976b1a",
		"parts": [
		{"part_id": "sword", "mount": "main_hand", "region": Rect2(0, 0, 125, 305),
			"pivot": Vector2(65.0, 237.0), "rotation_degrees": 90.0, "scale": Vector2(0.32, 0.523), "z": 5},
	]},
	&"weapon_wizard_t2_rod": {"family": &"rod", "tier": 2, "stem": "weapon_wizard_t2_rod_r03", "atlas_size": Vector2(62.0, 256.0),
		"atlas_sha256": "52c15cbe7373afb824ed75951180c767a2e34615a09449105f0adb05e0cabaef",
		"icon_sha256": "b537e2a7b6125a5ae45b75dd1ad93f43ef38b89ebfe9d031a54e3cddb400ff46",
		"parts": [
		{"part_id": "rod", "mount": "main_hand", "region": Rect2(0, 0, 62, 256),
			"pivot": Vector2(40.0, 202.0), "rotation_degrees": 90.0, "scale": Vector2(0.4957627118644068, 0.4957627118644068), "z": 5},
	]},
	&"weapon_wizard_t2_spellbook": {"family": &"spellbook", "tier": 2, "stem": "weapon_wizard_t2_spellbook_r01", "atlas_size": Vector2(256.0, 197.0),
		"atlas_sha256": "f2c8f0b92d5c8dbe1473544066ec7f0967f39a9c65364022fded3ed0759a1998",
		"icon_sha256": "4fc9f1f7321e561c5ee821a6bb9c8f6c40fb3a12557c0fd98a281ad23f4c2644",
		"parts": [
		{"part_id": "spellbook", "mount": "main_hand", "region": Rect2(0, 0, 256, 197),
			"pivot": Vector2(127.0, 168.0), "rotation_degrees": 0.0, "scale": Vector2(0.2584745762711864, 0.2584745762711864), "z": 5},
	]},
	&"weapon_wizard_t2_wand": {"family": &"wand", "tier": 2, "stem": "weapon_wizard_t2_wand_r02", "atlas_size": Vector2(96.0, 320.0),
		"atlas_sha256": "f040e76dd60cbf34144dd05b8301602d488d40c83d50bb339c35cc6d9f63d548",
		"icon_sha256": "1acb3a8765967391535d1c82c7c238e5c05cca27cbff5bad088051357bfd2d86",
		"parts": [
		{"part_id": "wand", "mount": "main_hand", "region": Rect2(0, 0, 96, 320),
			"pivot": Vector2(47.03, 232.99), "rotation_degrees": 90.0, "scale": Vector2(0.35, 0.35), "z": 5},
	]},
	&"weapon_wizard_t3_rod": {"family": &"rod", "tier": 3, "stem": "weapon_wizard_t3_rod_r03", "atlas_size": Vector2(72.0, 256.0),
		"atlas_sha256": "261e8e84a9c83fa7fabc8de2f6c39fbfa90892b83d8b424a3458fbb49323b843",
		"icon_sha256": "cf419eedd08f8a875168858137cc0b57232cf2d3b800f5083399b50405e28ad4",
		"parts": [
		{"part_id": "rod", "mount": "main_hand", "region": Rect2(0, 0, 72, 256),
			"pivot": Vector2(36.0, 204.0), "rotation_degrees": 90.0, "scale": Vector2(0.4957627118644068, 0.4957627118644068), "z": 5},
	]},
	&"weapon_wizard_t3_spellbook": {"family": &"spellbook", "tier": 3, "stem": "weapon_wizard_t3_spellbook_r01", "atlas_size": Vector2(256.0, 178.0),
		"atlas_sha256": "35c771352136c6e74b748128ccbfdb06e602e1ca5e17374b7566e550b1cbe081",
		"icon_sha256": "8ba88bccc3d50462c53710ae6561c9f68d702a0881c60fc9bf19b5ea542d9090",
		"parts": [
		{"part_id": "spellbook", "mount": "main_hand", "region": Rect2(0, 0, 256, 178),
			"pivot": Vector2(127.0, 157.0), "rotation_degrees": 0.0, "scale": Vector2(0.2584745762711864, 0.2584745762711864), "z": 5},
	]},
	&"weapon_wizard_t3_wand": {"family": &"wand", "tier": 3, "stem": "weapon_wizard_t3_wand_r03", "atlas_size": Vector2(130.0, 320.0),
		"atlas_sha256": "e4d2e0de7ab794c190f1e3149b422c66f023a27fab203351b0201c36c478c7e9",
		"icon_sha256": "d1127a658a2460aefa76eb531b77d9606747fbe8012c81e8800b2c38fd385491",
		"parts": [
		{"part_id": "wand", "mount": "main_hand", "region": Rect2(0, 0, 130, 320),
			"pivot": Vector2(64.03, 232.99), "rotation_degrees": 90.0, "scale": Vector2(0.35, 0.35), "z": 5},
	]},
}

const WEARABLES: Dictionary = {
	&"w2_wear_t2_boots": {"slot": &"boots", "tier": 2, "stem": "gear_shared_t2_boots_r03", "atlas_size": Vector2(256.0, 128.0),
		"atlas_sha256": "a6c7227d6e322951cb729fbefa381d29116cfa6d0b7efbdac9c8c7c903957984",
		"icon_sha256": "e92948f5b70c507f21db77dd1ea290cb015ef9ad2d41e3b28d5e8df2114e2bd1",
		"parts": [
		{"part_id": "boot_l", "mount": "boot_l", "region": Rect2(0, 0, 128, 128),
			"pivot": Vector2(52.0, 55.0), "rotation_degrees": 0.0, "scale": Vector2(0.22, 0.22), "z": Z_FAR},
		{"part_id": "boot_r", "mount": "boot_r", "region": Rect2(128, 0, 128, 128),
			"pivot": Vector2(52.0, 55.0), "rotation_degrees": 0.0, "scale": Vector2(0.22, 0.22), "z": Z_NEAR_LIMB},
	]},
	&"w2_wear_t2_chest": {"slot": &"chest", "tier": 2, "stem": "gear_shared_t2_chest_r05", "atlas_size": Vector2(128.0, 128.0),
		"atlas_sha256": "e2eb1cf5a8857a1e30591df7d9a0d672869bcf1632b215ffbbe2689f221f637a",
		"icon_sha256": "9ded373d34bf5d9e8af48acc5e1ce57bf4ce0721238f671276d986f0ae6682e0",
		"parts": [
		{"part_id": "chest_shell", "mount": "chest", "region": Rect2(0, 0, 128, 128),
			"pivot": Vector2(64.0, 64.0), "rotation_degrees": 90.0, "scale": Vector2(0.625, 0.625), "z": Z_TORSO},
	]},
	&"w2_wear_t2_gloves": {"slot": &"gloves", "tier": 2, "stem": "gear_shared_t2_gloves_r04", "atlas_size": Vector2(256.0, 128.0),
		"atlas_sha256": "7d1f3526be209edcc065f4a660275f95e809b4cf0bba150a703f77ea41056c82",
		"icon_sha256": "0bf1286ac78204a2740975d6e892495a64c5e8349474a98baf5edb8c5c72a39c",
		"parts": [
		{"part_id": "bracer_l", "mount": "forearm_l", "region": Rect2(0, 0, 128, 128),
			"pivot": Vector2(64.0, 64.0), "rotation_degrees": -90.0, "scale": Vector2(0.1927710843373494, 0.1927710843373494), "z": Z_FAR},
		{"part_id": "bracer_r", "mount": "forearm_r", "region": Rect2(128, 0, 128, 128),
			"pivot": Vector2(64.0, 64.0), "rotation_degrees": -90.0, "scale": Vector2(0.1927710843373494, 0.1927710843373494), "z": Z_NEAR_LIMB},
	]},
	&"w2_wear_t2_helmet": {"slot": &"helmet", "tier": 2, "stem": "gear_shared_t2_helmet_r03", "atlas_size": Vector2(128.0, 128.0),
		"atlas_sha256": "e73ad0a97573b6fe071e1c1ade790379b433010397ae63db62892332c427e677",
		"icon_sha256": "a28d0eac24d8ada4ca122de50285ef13e7d2502fc27306a3675c14aaa866683e",
		"parts": [
		{"part_id": "helmet_cap", "mount": "helmet_center", "region": Rect2(0, 0, 128, 128),
			"pivot": Vector2(64.0, 94.0), "rotation_degrees": 90.0, "scale": Vector2(0.7115384615384616, 0.7115384615384616), "z": Z_TORSO},
	]},
	&"w2_wear_t2_necklace": {"slot": &"necklace", "tier": 2, "stem": "gear_shared_t2_necklace_r02", "atlas_size": Vector2.ZERO,
		"atlas_sha256": "",
		"icon_sha256": "e5a3ba5e298d5eea4b7e8e5fd32d0a3fe58a275f02c7a89aa86f66095b7ab6b9",
		"parts": []},
	&"w2_wear_t2_pants": {"slot": &"pants", "tier": 2, "stem": "gear_shared_t2_pants_r02", "atlas_size": Vector2(384.0, 128.0),
		"atlas_sha256": "6b363d4b21b1894b76b4c67eb73d5dd33a8e6de65004497fabb63e561e3e1ee2",
		"icon_sha256": "350c7ecbe40790dfe9efa6e76156553bbf265a80ac7b0c350cec587ab209d629",
		"parts": [
		{"part_id": "waist_band", "mount": "waist", "region": Rect2(0, 0, 128, 128),
			"pivot": Vector2(64.0, 64.0), "rotation_degrees": 0.0, "scale": Vector2(0.28846153846153844, 0.28846153846153844), "z": Z_TORSO},
		{"part_id": "cuisse_l", "mount": "leg_l", "region": Rect2(128, 0, 128, 128),
			"pivot": Vector2(64.0, 64.0), "rotation_degrees": -90.0, "scale": Vector2(0.3018867924528302, 0.3018867924528302), "z": Z_FAR},
		{"part_id": "cuisse_r", "mount": "leg_r", "region": Rect2(256, 0, 128, 128),
			"pivot": Vector2(64.0, 64.0), "rotation_degrees": -90.0, "scale": Vector2(0.3018867924528302, 0.3018867924528302), "z": Z_NEAR_LIMB},
	]},
	&"w2_wear_t2_ring": {"slot": &"ring", "tier": 2, "stem": "gear_shared_t2_ring_r02", "atlas_size": Vector2.ZERO,
		"atlas_sha256": "",
		"icon_sha256": "28cc4944e31adaa01cd27ca21adb6a80e51f4567cc0b4a722528d59e3467aa32",
		"parts": []},
	&"w2_wear_t3_boots": {"slot": &"boots", "tier": 3, "stem": "gear_shared_t3_boots_r03", "atlas_size": Vector2(256.0, 128.0),
		"atlas_sha256": "c1afc31918ebd50febab1d3500222ba1c9e60d9d07642e205d8b9c6f6c73de81",
		"icon_sha256": "efea3dc18a4666765d348340604e561005882dc104ceb96da103626e58dbaac9",
		"parts": [
		{"part_id": "boot_l", "mount": "boot_l", "region": Rect2(0, 0, 128, 128),
			"pivot": Vector2(52.0, 69.0), "rotation_degrees": 0.0, "scale": Vector2(0.22916666666666666, 0.22916666666666666), "z": Z_FAR},
		{"part_id": "boot_r", "mount": "boot_r", "region": Rect2(128, 0, 128, 128),
			"pivot": Vector2(52.0, 69.0), "rotation_degrees": 0.0, "scale": Vector2(0.22916666666666666, 0.22916666666666666), "z": Z_NEAR_LIMB},
	]},
	&"w2_wear_t3_chest": {"slot": &"chest", "tier": 3, "stem": "gear_shared_t3_chest_r05", "atlas_size": Vector2(256.0, 128.0),
		"atlas_sha256": "1c04bb40373ca5ec3df8919229390a159e3ce7f14250efcb1755ff7359366aee",
		"icon_sha256": "260b51829cd18f95263fa0af19ad44d2902f10a4065c51bac3dc40f8c2793e04",
		"parts": [
		{"part_id": "chest_shell", "mount": "chest", "region": Rect2(0, 0, 128, 128),
			"pivot": Vector2(64.0, 64.0), "rotation_degrees": 90.0, "scale": Vector2(0.625, 0.625), "z": Z_TORSO},
		{"part_id": "near_shoulder_cap", "mount": "shoulder_r", "region": Rect2(128, 0, 128, 128),
			"pivot": Vector2(49.0, 64.0), "rotation_degrees": 0.0, "scale": Vector2(0.2558139534883721, 0.2558139534883721), "z": Z_NEAR_LIMB},
	]},
	&"w2_wear_t3_gloves": {"slot": &"gloves", "tier": 3, "stem": "gear_shared_t3_gloves_r02", "atlas_size": Vector2(256.0, 128.0),
		"atlas_sha256": "609979ff4d78adc97935ca3b76cdfd313364026462c73539409905c549082142",
		"icon_sha256": "65bd6df7b81d9c3548a7679cd60f214408d7713dd361b1a676b402bd2cca3ce8",
		"parts": [
		{"part_id": "bracer_l", "mount": "forearm_l", "region": Rect2(0, 0, 128, 128),
			"pivot": Vector2(64.0, 64.0), "rotation_degrees": -90.0, "scale": Vector2(0.2191780821917808, 0.2191780821917808), "z": Z_FAR},
		{"part_id": "bracer_r", "mount": "forearm_r", "region": Rect2(128, 0, 128, 128),
			"pivot": Vector2(64.0, 64.0), "rotation_degrees": -90.0, "scale": Vector2(0.2191780821917808, 0.2191780821917808), "z": Z_NEAR_LIMB},
	]},
	&"w2_wear_t3_helmet": {"slot": &"helmet", "tier": 3, "stem": "gear_shared_t3_helmet_r04", "atlas_size": Vector2(128.0, 128.0),
		"atlas_sha256": "a0b84f9eb1bb35deed26f91dcea629c038996fed64d8a80ed804947e375e8ad9",
		"icon_sha256": "ba4fffb55eafa8c8060e514cd6e221dfad8163656c48d9a572b780182f98261e",
		"parts": [
		{"part_id": "helmet_cap", "mount": "helmet_center", "region": Rect2(0, 0, 128, 128),
			"pivot": Vector2(64.0, 94.0), "rotation_degrees": 90.0, "scale": Vector2(0.7115384615384616, 0.7115384615384616), "z": Z_TORSO},
	]},
	&"w2_wear_t3_necklace": {"slot": &"necklace", "tier": 3, "stem": "gear_shared_t3_necklace_r03", "atlas_size": Vector2.ZERO,
		"atlas_sha256": "",
		"icon_sha256": "91d1d9e595397fe42260242e207f192b958fcde34e3bb5b833a2cad2c335ef3c",
		"parts": []},
	&"w2_wear_t3_pants": {"slot": &"pants", "tier": 3, "stem": "gear_shared_t3_pants_r04", "atlas_size": Vector2(384.0, 128.0),
		"atlas_sha256": "9bd77b71642a30e5ec02ad199f9c02ef99e02bb677b426599d1a06abd9d0ec03",
		"icon_sha256": "948d6219da07b8172e335901e450526d9e8de7d06df2865876f616583cc8b31b",
		"parts": [
		{"part_id": "waist_band", "mount": "waist", "region": Rect2(0, 0, 128, 128),
			"pivot": Vector2(64.0, 64.0), "rotation_degrees": 0.0, "scale": Vector2(0.28846153846153844, 0.28846153846153844), "z": Z_TORSO},
		{"part_id": "cuisse_l", "mount": "leg_l", "region": Rect2(128, 0, 128, 128),
			"pivot": Vector2(64.0, 64.0), "rotation_degrees": -90.0, "scale": Vector2(0.3333333333333333, 0.3333333333333333), "z": Z_FAR},
		{"part_id": "cuisse_r", "mount": "leg_r", "region": Rect2(256, 0, 128, 128),
			"pivot": Vector2(64.0, 64.0), "rotation_degrees": -90.0, "scale": Vector2(0.3333333333333333, 0.3333333333333333), "z": Z_NEAR_LIMB},
	]},
	&"w2_wear_t3_ring": {"slot": &"ring", "tier": 3, "stem": "gear_shared_t3_ring_r02", "atlas_size": Vector2.ZERO,
		"atlas_sha256": "",
		"icon_sha256": "b368a2461f1070ff7d0785f96e112bab6fd1d7a0045c0bc58ece19fc84e30a49",
		"parts": []},
}

## Keyed "<family>_<tier>". Cue rows: source x of the first 128 px frame, local pivot,
## uniform scale, frame milliseconds. Registered but unbound: combat rows carry no weapon tier.
const EFFECTS: Dictionary = {
	&"bow_2": {"family": &"bow", "tier": 2, "stem": "vfx_archer_t2_bow_active_r01",
		"size": Vector2(768.0, 128.0), "sha256": "9ac34b53dcde1997074ab407c30bbb51684abac053c5a0c5a8697d56ada21b4f",
		"cues": {&"flight": [0, Vector2(110.0, 64.0), 0.32, [45, 70, 65]], &"contact": [384, Vector2(64.0, 64.0), 0.32, [45, 70, 80]]}},
	&"crossbow_2": {"family": &"crossbow", "tier": 2, "stem": "vfx_archer_t2_crossbow_active_r01",
		"size": Vector2(768.0, 128.0), "sha256": "2b9105304c6bb1e4d7bb88e7a1bd59a7b3593a59479dd74f58c82af196ad5754",
		"cues": {&"flight": [0, Vector2(110.0, 64.0), 0.32, [45, 70, 65]], &"contact": [384, Vector2(64.0, 64.0), 0.32, [45, 70, 80]]}},
	&"slingshot_2": {"family": &"slingshot", "tier": 2, "stem": "vfx_archer_t2_slingshot_active_r02",
		"size": Vector2(1152.0, 128.0), "sha256": "785d89602cd73703f3c31ebdcc49fb38ee7fabbbe9f842da06467ba5ed19136e",
		"cues": {&"release": [0, Vector2(64.0, 64.0), 0.45, [45, 95, 100]], &"flight": [384, Vector2(112.0, 64.0), 0.27, [50, 60, 50]], &"contact": [768, Vector2(64.0, 64.0), 0.34, [40, 80, 80]]}},
	&"bow_3": {"family": &"bow", "tier": 3, "stem": "vfx_archer_t3_bow_active_r01",
		"size": Vector2(768.0, 128.0), "sha256": "9b934155fd2307177c7feac6e4df69fc8eccaa7cdef9d27dddc8a4895b8e8457",
		"cues": {&"flight": [0, Vector2(110.0, 64.0), 0.32, [45, 70, 65]], &"contact": [384, Vector2(64.0, 64.0), 0.32, [45, 70, 80]]}},
	&"crossbow_3": {"family": &"crossbow", "tier": 3, "stem": "vfx_archer_t3_crossbow_active_r01",
		"size": Vector2(768.0, 128.0), "sha256": "c452d1a50ac7715fa228fca1d5d1ef7184793a5ede87ecd857487a2520ac75f3",
		"cues": {&"flight": [0, Vector2(110.0, 64.0), 0.32, [45, 70, 65]], &"contact": [384, Vector2(64.0, 64.0), 0.32, [45, 70, 80]]}},
	&"slingshot_3": {"family": &"slingshot", "tier": 3, "stem": "vfx_archer_t3_slingshot_active_r02",
		"size": Vector2(1152.0, 128.0), "sha256": "0381a5897b05b2652124492a08fe4d84310d7caf1fe544e1a1a211ad34fc6d22",
		"cues": {&"release": [0, Vector2(64.0, 64.0), 0.45, [45, 95, 100]], &"flight": [384, Vector2(112.0, 64.0), 0.27, [50, 60, 50]], &"contact": [768, Vector2(64.0, 64.0), 0.34, [40, 80, 80]]}},
	&"curved_sword_2": {"family": &"curved_sword", "tier": 2, "stem": "vfx_assassin_t2_curved_sword_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "158461ab3ea2eafde2028e5ef7d8ead67ecc62a4a40fa7906e2f4324a2fafd35",
		"cues": {&"sweep": [0, Vector2(110.0, 64.0), 0.32, [45, 70, 80]]}},
	&"dagger_2": {"family": &"dagger", "tier": 2, "stem": "vfx_assassin_t2_dagger_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "0958e2b2034105e1a0b3975637835151982ac844d311cf403f185a0f3e6555a2",
		"cues": {&"contact": [0, Vector2(64.0, 64.0), 0.26, [40, 80, 80]]}},
	&"dual_blades_2": {"family": &"dual_blades", "tier": 2, "stem": "vfx_assassin_t2_dual_blades_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "8fc5c5011d922bd38086fc3938cf8f8879839ebd5aff7cd3134954a760519cba",
		"cues": {&"contact": [0, Vector2(64.0, 64.0), 0.32, [45, 70, 80]]}},
	&"curved_sword_3": {"family": &"curved_sword", "tier": 3, "stem": "vfx_assassin_t3_curved_sword_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "7e7e109c3e366f278870f4740747ed249e75e6a3f2cc85364c2f80994f56f8cf",
		"cues": {&"sweep": [0, Vector2(110.0, 64.0), 0.32, [45, 70, 80]]}},
	&"dagger_3": {"family": &"dagger", "tier": 3, "stem": "vfx_assassin_t3_dagger_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "23425a5bcc601cc633740f6a1ea8d59011e0aa6ed84c851f28fa6621ebf063cb",
		"cues": {&"contact": [0, Vector2(64.0, 64.0), 0.26, [40, 80, 80]]}},
	&"dual_blades_3": {"family": &"dual_blades", "tier": 3, "stem": "vfx_assassin_t3_dual_blades_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "11ebfbd767e031de14c56378608df32c9aa68014e2a6bd14d2040bc663805c44",
		"cues": {&"contact": [0, Vector2(64.0, 64.0), 0.32, [45, 70, 80]]}},
	&"claws_2": {"family": &"claws", "tier": 2, "stem": "vfx_brawler_t2_claws_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "77facc55daa64da07df53277d46b804fb3651a5b372c3f2ff25c08ec19a19eca",
		"cues": {&"contact": [0, Vector2(64.0, 64.0), 0.32, [45, 70, 80]]}},
	&"gloves_2": {"family": &"gloves", "tier": 2, "stem": "vfx_brawler_t2_gloves_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "7900386cbbeff20450577ca043d926df57f41c51af8d118057eaf61bca1fa044",
		"cues": {&"contact": [0, Vector2(64.0, 64.0), 0.34, [40, 80, 80]]}},
	&"knuckle_dusters_2": {"family": &"knuckle_dusters", "tier": 2, "stem": "vfx_brawler_t2_knuckle_dusters_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "403acd8a0b07fc810c15ed635a97a76051c396d28381715c75b8ad10395690f5",
		"cues": {&"shock": [0, Vector2(110.0, 64.0), 0.32, [45, 70, 80]]}},
	&"claws_3": {"family": &"claws", "tier": 3, "stem": "vfx_brawler_t3_claws_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "ce18797cb3d4b1a857b8fdccc68bb49ccb7b32c904fdd8b727603cf9cfb23317",
		"cues": {&"contact": [0, Vector2(64.0, 64.0), 0.32, [45, 70, 80]]}},
	&"gloves_3": {"family": &"gloves", "tier": 3, "stem": "vfx_brawler_t3_gloves_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "28899754f8c577f3971065f06893d879d2a28d0b135b69cadfd5c53e6622f53f",
		"cues": {&"contact": [0, Vector2(64.0, 64.0), 0.34, [40, 80, 80]]}},
	&"knuckle_dusters_3": {"family": &"knuckle_dusters", "tier": 3, "stem": "vfx_brawler_t3_knuckle_dusters_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "0fe944c29c3d0feead7824b4926c0e5435098f928408323355ee91d4fe65bf69",
		"cues": {&"shock": [0, Vector2(110.0, 64.0), 0.32, [45, 70, 80]]}},
	&"hammer_2": {"family": &"hammer", "tier": 2, "stem": "vfx_warrior_t2_hammer_active_r02",
		"size": Vector2(384.0, 128.0), "sha256": "0eb6f37264e53b5e5a338b9c28909d5c992c72586e3a5381c0ce7ae925dd181c",
		"cues": {&"ground_hit": [0, Vector2(64.0, 91.0), 0.32, [45, 70, 80]]}},
	&"saber_2": {"family": &"saber", "tier": 2, "stem": "vfx_warrior_t2_saber_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "9dbcdd4f294f916acb1ce5dd236042b50eb369a69fb42424da96a8a1416358a0",
		"cues": {&"sweep": [0, Vector2(110.0, 64.0), 0.32, [45, 70, 80]]}},
	&"sword_2": {"family": &"sword", "tier": 2, "stem": "vfx_warrior_t2_sword_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "33f08d4350f1de169fe117ca50f51cd880a172ae328088f1947578f21eb8e9a2",
		"cues": {&"contact": [0, Vector2(112.0, 64.0), 0.64, [45, 95, 100]]}},
	&"hammer_3": {"family": &"hammer", "tier": 3, "stem": "vfx_warrior_t3_hammer_active_r02",
		"size": Vector2(384.0, 128.0), "sha256": "f1f0473802bc9d532b46879bd1f9d245c59f1c979520db7fa89464093d97a7a9",
		"cues": {&"ground_hit": [0, Vector2(64.0, 91.0), 0.32, [45, 70, 80]]}},
	&"saber_3": {"family": &"saber", "tier": 3, "stem": "vfx_warrior_t3_saber_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "93ba7c12246b3601d973ab419edf7a36b69306fd736c9d7c195d908f399e5d0c",
		"cues": {&"sweep": [0, Vector2(110.0, 64.0), 0.32, [45, 70, 80]]}},
	&"sword_3": {"family": &"sword", "tier": 3, "stem": "vfx_warrior_t3_sword_active_r02",
		"size": Vector2(384.0, 128.0), "sha256": "4225f4cacbcc6893726aead91eecb7f65a0eb1b0a8e58a5ccfbdaf890849e157",
		"cues": {&"contact": [0, Vector2(112.0, 64.0), 0.64, [45, 95, 100]]}},
	&"rod_2": {"family": &"rod", "tier": 2, "stem": "vfx_wizard_t2_rod_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "500cdbc68434e4f4e660886d6720d3c9dc3262a869eb0e7809d4f726a4b4cc7b",
		"cues": {&"link": [0, Vector2(110.0, 64.0), 0.32, [45, 70, 65]]}},
	&"spellbook_2": {"family": &"spellbook", "tier": 2, "stem": "vfx_wizard_t2_spellbook_active_r02",
		"size": Vector2(384.0, 128.0), "sha256": "89440d51b7d0c427083fe2f8109f5ed220236f2aeb2faf53496030e375f5e248",
		"cues": {&"sigil": [0, Vector2(64.0, 64.0), 0.32, [45, 70, 80]]}},
	&"wand_2": {"family": &"wand", "tier": 2, "stem": "vfx_wizard_t2_wand_active_r03",
		"size": Vector2(1152.0, 128.0), "sha256": "5ae92d741dca0ec9011af7b191b86875dd0069736c4e3c29cc9e304427ea1590",
		"cues": {&"release": [0, Vector2(64.0, 64.0), 0.45, [45, 95, 100]], &"flight": [384, Vector2(112.0, 64.0), 0.27, [50, 60, 50]], &"contact": [768, Vector2(64.0, 64.0), 0.45, [60, 120, 140]]}},
	&"rod_3": {"family": &"rod", "tier": 3, "stem": "vfx_wizard_t3_rod_active_r01",
		"size": Vector2(384.0, 128.0), "sha256": "2f5a1132ff9e537ed4701e1bd58734abe5a7979e8577ec86a9dc03da82ad8756",
		"cues": {&"link": [0, Vector2(110.0, 64.0), 0.32, [45, 70, 65]]}},
	&"spellbook_3": {"family": &"spellbook", "tier": 3, "stem": "vfx_wizard_t3_spellbook_active_r02",
		"size": Vector2(384.0, 128.0), "sha256": "c49f4b6367f327de5295660438afc316de36a6248f54fb5d3a333003948cb793",
		"cues": {&"sigil": [0, Vector2(64.0, 64.0), 0.32, [45, 70, 80]]}},
	&"wand_3": {"family": &"wand", "tier": 3, "stem": "vfx_wizard_t3_wand_active_r02",
		"size": Vector2(1152.0, 128.0), "sha256": "2d2b8874c82f00ae20b9cd11c7cf2eaeafc62418045dd0816ffa2fe28656b3dd",
		"cues": {&"release": [0, Vector2(64.0, 64.0), 0.45, [45, 95, 100]], &"flight": [384, Vector2(112.0, 64.0), 0.27, [50, 60, 50]], &"contact": [768, Vector2(64.0, 64.0), 0.45, [60, 120, 140]]}},
}


static func _campaign_gear_key(id: StringName) -> String:
	if not V101RustEquipmentContent.display_name(id).is_empty():
		return String(V101RustEquipmentContent.key_of(id))
	if not V101CinderEquipmentContent.display_name(id).is_empty():
		return String(id).trim_prefix("w2_cinder_t2_")
	if not V101AbbeyEquipmentContent.display_name(id).is_empty():
		return String(id).trim_prefix("w2_abbey_t2_")
	return ""


static func _campaign_tier(id: StringName) -> int:
	var tier := V101RustEquipmentContent.tier_of(id)
	return tier if tier > 0 else 2


## Tier IV and V wear Tier III's art but stay their own tier, so tier-exact bindings hold
## (V101-D100).
static func _at_tier(row: Dictionary, tier: int) -> Dictionary:
	if row.is_empty() or tier <= V101TierTwoEquipmentContent.TIER_THREE:
		return row
	var out := row.duplicate()
	out["tier"] = tier
	return out


static func weapon(id: StringName) -> Dictionary:
	var key := _campaign_gear_key(id)
	if not key.is_empty():
		var family := StringName(key)
		if V101ItemTemplate.supports_weapon_family(family):
			var tier := _campaign_tier(id)
			return _at_tier(WEAPONS.get(weapon_id(family, V101TierTwoEquipmentContent.art_tier(tier)), {}), tier)
	return WEAPONS.get(id, {})


static func wearable(id: StringName) -> Dictionary:
	var key := _campaign_gear_key(id)
	if not key.is_empty():
		if key != "gloves":
			var tier := _campaign_tier(id)
			return _at_tier(WEARABLES.get(StringName("w2_wear_t%d_%s" % [
				V101TierTwoEquipmentContent.art_tier(tier), key.trim_prefix("wear_")]), {}), tier)
	return WEARABLES.get(id, {})


static func weapon_id(family: StringName, tier: int) -> StringName:
	for id: StringName in WEAPONS:
		if WEAPONS[id]["family"] == family and WEAPONS[id]["tier"] == tier:
			return id
	return &""


static func effect(family: StringName, tier: int) -> Dictionary:
	return EFFECTS.get(StringName("%s_%d" % [family, tier]), {})


static func effect_texture(family: StringName, tier: int) -> Texture2D:
	var row := effect(family, tier)
	return null if row.is_empty() else _load(EFFECT_DIR + String(row["stem"]) + ".png", row["size"])


static func icon(row: Dictionary) -> Texture2D:
	return null if row.is_empty() else _load(EQUIPMENT_DIR + String(row["stem"]) + "_icon.png", Vector2(128, 128))


## Null for icon-only rows, unknown rows and a file whose size differs from its registration.
static func atlas(row: Dictionary) -> Texture2D:
	if row.is_empty() or (row["parts"] as Array).is_empty():
		return null
	return _load(EQUIPMENT_DIR + String(row["stem"]) + "_atlas.png", row["atlas_size"])


## A CanvasItem draw keeps only the texture RID, so a successful load is held here: at most the
## registered files, and only those something has asked for.
static func _load(path: String, size: Vector2) -> Texture2D:
	var held: Texture2D = _held.get(path)
	if held != null:
		return held
	if not ResourceLoader.exists(path, "Texture2D"):
		return null
	var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
	if texture == null or texture.get_size() != size:
		return null
	_held[path] = texture
	return texture
