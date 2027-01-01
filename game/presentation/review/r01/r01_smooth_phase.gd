extends RefCounted
## Reviewed supplemental cells; original atlas and cues stay on the old page.
## The source-key name is not a timing hint: use exact phase start arrays.

const EXTRA_KEYS := {
	&"grunt": ["idle_in01","idle_in02","idle_in03","idle_in04","idle_in06","idle_in07","idle_in08","idle_in09","walk_inab","walk_inbc","walk_incd","walk_inda","death_inab","idle_mid"],
	&"quarry_colossus": ["idle_in01","idle_in02","idle_in03","idle_in04","idle_in06","idle_in07","idle_in08","idle_in09","walk_inab","walk_inbc","walk_incd","walk_inda","idle_mid"],
	&"hollow_warden": ["idle_08","idle_20","idle_15","idle_50","idle_30","idle_85","walk_ab","walk_bc","walk_cd","walk_da"],
	&"mire_matron": ["idle_08","idle_20","idle_30","idle_45","idle_85","idle_92","walk_ab","walk_bc","walk_cd","walk_da"],
	&"shieldbearer": ["idle_10","idle_23","idle_39","idle_50","idle_77","idle_91","walk_ab","walk_bc","walk_cd","walk_da"],
	&"brute": ["idle_12","idle_62","idle_37","idle_50s","idle_87","idle_75s","walk_ab","walk_bc","walk_cds","walk_da"],
	&"spitter": ["idle_12","idle_25","idle_37","idle_62","idle_50","idle_87","walk_ab","walk_bcr","walk_cd","walk_da"],
	&"swarmer": ["idle_12","idle_25s","idle_37","idle_50s","idle_62","idle_75s","idle_87","walk_ab","walk_bc","walk_cd","walk_da"],
}

const ORIGINAL_SIZE := {
	&"grunt": Vector2(1024, 768),
	&"quarry_colossus": Vector2(2048, 2048),
	&"hollow_warden": Vector2(2048, 2048),
	&"mire_matron": Vector2(1536, 1536),
	&"shieldbearer": Vector2(1536, 1536),
	&"brute": Vector2(1536, 1152),
	&"spitter": Vector2(1024, 1024),
	&"swarmer": Vector2(1024, 768),
}

const EXTRA_SIZE := {
	&"grunt": Vector2(1024, 1024),
	&"quarry_colossus": Vector2(2048, 2048),
	&"hollow_warden": Vector2(2048, 1536),
	&"mire_matron": Vector2(1920, 768),
	&"shieldbearer": Vector2(1920, 768),
	&"brute": Vector2(1536, 1152),
	&"spitter": Vector2(1024, 768),
	&"swarmer": Vector2(1024, 768),
}

const OFFSETS := {
	&"grunt": Vector2(-128.0, -202.0),
	&"quarry_colossus": Vector2(-256.0, -404.0),
	&"hollow_warden": Vector2(-256, -404),
	&"mire_matron": Vector2(-192, -303),
	&"shieldbearer": Vector2(-192, -303),
	&"brute": Vector2(-192, -303),
	&"spitter": Vector2(-128, -202),
	&"swarmer": Vector2(-128, -202),
}

const CLIPS := {
	&"grunt": {
		&"idle": {"keys": ["idle_a","idle_in01","idle_in02","idle_in03","idle_in04","idle_mid","idle_in06","idle_in07","idle_in08","idle_in09","idle_b","idle_in09","idle_in08","idle_in07","idle_in06","idle_mid","idle_in04","idle_in03","idle_in02","idle_in01"], "starts": [0.0,0.05,0.1,0.15,0.2,0.25,0.3,0.35,0.4,0.45,0.5,0.55,0.6,0.65,0.7,0.75,0.8,0.85,0.9,0.95], "duration": 2.4},
		&"walk": {"keys": ["walk_a","walk_inab","walk_b","walk_inbc","walk_c","walk_incd","walk_d","walk_inda"], "starts": [0.0,0.125,0.25,0.375,0.5,0.625,0.75,0.875], "duration": 1.0},
		&"death": {"keys": ["idle_a","death_a","death_inab","death_b"], "starts": [0,0.1,0.31,0.52], "duration": 0.8},
	},
	&"quarry_colossus": {
		&"idle": {"keys": ["idle_a","idle_in01","idle_in02","idle_in03","idle_in04","idle_mid","idle_in06","idle_in07","idle_in08","idle_in09","idle_b","idle_in09","idle_in08","idle_in07","idle_in06","idle_mid","idle_in04","idle_in03","idle_in02","idle_in01"], "starts": [0.0,0.05,0.1,0.15,0.2,0.25,0.3,0.35,0.4,0.45,0.5,0.55,0.6,0.65,0.7,0.75,0.8,0.85,0.9,0.95], "duration": 2.4},
		&"walk": {"keys": ["walk_a","walk_inab","walk_b","walk_inbc","walk_c","walk_incd","walk_d","walk_inda"], "starts": [0.0,0.125,0.25,0.375,0.5,0.625,0.75,0.875], "duration": 1.0},
	},
	&"hollow_warden": {
		&"idle": {"keys": ["idle_a","idle_08","idle_20","idle_15","idle_50","idle_30","idle_85","idle_b","idle_85","idle_30","idle_50","idle_15","idle_20","idle_08"], "starts": [0.0,0.07142857142857142,0.14285714285714285,0.21428571428571427,0.2857142857142857,0.35714285714285715,0.42857142857142855,0.5,0.5714285714285714,0.6428571428571429,0.7142857142857143,0.7857142857142857,0.8571428571428571,0.9285714285714286], "duration": 2.4},
		&"walk": {"keys": ["walk_a","walk_ab","walk_b","walk_bc","walk_c","walk_cd","walk_d","walk_da"], "starts": [0.0,0.125,0.25,0.375,0.5,0.625,0.75,0.875], "duration": 1.0},
	},
	&"mire_matron": {
		&"idle": {"keys": ["idle_a","idle_08","idle_20","idle_30","idle_45","idle_85","idle_92","idle_b","idle_92","idle_85","idle_45","idle_30","idle_20","idle_08"], "starts": [0.0,0.07142857142857142,0.14285714285714285,0.21428571428571427,0.2857142857142857,0.35714285714285715,0.42857142857142855,0.5,0.5714285714285714,0.6428571428571429,0.7142857142857143,0.7857142857142857,0.8571428571428571,0.9285714285714286], "duration": 2.4},
		&"walk": {"keys": ["walk_a","walk_ab","walk_b","walk_bc","walk_c","walk_cd","walk_d","walk_da"], "starts": [0.0,0.125,0.25,0.375,0.5,0.625,0.75,0.875], "duration": 1.0},
	},
	&"shieldbearer": {
		&"idle": {"keys": ["idle_a","idle_10","idle_23","idle_39","idle_50","idle_77","idle_91","idle_b","idle_91","idle_77","idle_50","idle_39","idle_23","idle_10"], "starts": [0.0,0.07142857142857142,0.14285714285714285,0.21428571428571427,0.2857142857142857,0.35714285714285715,0.42857142857142855,0.5,0.5714285714285714,0.6428571428571429,0.7142857142857143,0.7857142857142857,0.8571428571428571,0.9285714285714286], "duration": 2.4},
		&"walk": {"keys": ["walk_a","walk_ab","walk_b","walk_bc","walk_c","walk_cd","walk_d","walk_da"], "starts": [0.0,0.125,0.25,0.375,0.5,0.625,0.75,0.875], "duration": 1.0},
	},
	&"brute": {
		&"idle": {"keys": ["idle_a","idle_12","idle_62","idle_37","idle_50s","idle_87","idle_75s","idle_b","idle_75s","idle_87","idle_50s","idle_37","idle_62","idle_12"], "starts": [0.0,0.07142857142857142,0.14285714285714285,0.21428571428571427,0.2857142857142857,0.35714285714285715,0.42857142857142855,0.5,0.5714285714285714,0.6428571428571428,0.7142857142857143,0.7857142857142857,0.8571428571428572,0.9285714285714286], "duration": 2.4},
		&"walk": {"keys": ["walk_a","walk_ab","walk_b","walk_bc","walk_c","walk_cds","walk_d","walk_da"], "starts": [0,0.125,0.25,0.375,0.5,0.625,0.75,0.875], "duration": 1.0},
	},
	&"spitter": {
		&"idle": {"keys": ["idle_a","idle_12","idle_25","idle_37","idle_62","idle_50","idle_87","idle_b","idle_87","idle_50","idle_62","idle_37","idle_25","idle_12"], "starts": [0.0,0.07142857142857142,0.14285714285714285,0.21428571428571427,0.2857142857142857,0.35714285714285715,0.42857142857142855,0.5,0.5714285714285714,0.6428571428571428,0.7142857142857143,0.7857142857142857,0.8571428571428572,0.9285714285714286], "duration": 2.4},
		&"walk": {"keys": ["walk_a","walk_ab","walk_b","walk_bcr","walk_c","walk_cd","walk_d","walk_da"], "starts": [0,0.125,0.25,0.375,0.5,0.625,0.75,0.875], "duration": 1.0},
	},
	&"swarmer": {
		&"idle": {"keys": ["idle_a","idle_12","idle_25s","idle_37","idle_50s","idle_62","idle_75s","idle_87","idle_b","idle_87","idle_75s","idle_62","idle_50s","idle_37","idle_25s","idle_12"], "starts": [0.0,0.0625,0.125,0.1875,0.25,0.3125,0.375,0.4375,0.5,0.5625,0.625,0.6875,0.75,0.8125,0.875,0.9375], "duration": 1.2},
		&"walk": {"keys": ["walk_a","walk_ab","walk_b","walk_bc","walk_c","walk_cd","walk_d","walk_da"], "starts": [0,0.125,0.25,0.375,0.5,0.625,0.75,0.875], "duration": 1.0},
	},
}
