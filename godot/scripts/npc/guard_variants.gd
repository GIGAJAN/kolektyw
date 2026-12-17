# The four railway guard bodies (#534), ported 1:1 from VARIANTS in src/raid/guardModel.js.
# Every number is in metres, so the guard stands next to a 1.7 m player correctly. Heads are deliberately
# a touch large for the body: it reads better at a distance and leaves room for a face you can see.
# Keys left out fall back to the defaults in get_variant() (the JS `?? C.coat` lines).
class_name GuardVariants
extends RefCounted

const NAMES := ["kaban", "suchar", "kapiszon", "musor"]

const VARIANTS := {
	# The swollen one: barrel torso wider than the hips, small-looking head, thin legs.
	# Angry knitted brows, a walrus moustache, a double chin and a roll of neck at the back.
	"kaban": {
		"skin": Palette.GUARD_SKIN_SWOLLEN, "skinShade": Palette.GUARD_SKIN_SWOLLEN_SHADE,
		"hipY": 0.78, "legLen": 0.74, "legR": 0.105, "legSpread": 0.135,
		"boot": [0.17, 0.12, 0.30],
		"torso": [0.62, 0.68, 0.44], "torsoY": 1.12,
		# The open jacket over a real drum belly (guard_jacket.gd): half width and depth of the trunk,
		# how far the belly sticks out and widens the sides, and heights: where it starts on the chest,
		# its widest point, where it tucks in over the belt.
		"jacket": {"A": 0.29, "B": 0.19, "out": 0.23, "side": 0.04, "chest": 1.38, "peak": 0.99, "beltTop": 0.85,
			"top": 1.47, "bottom": 0.76, "hem": 0.70},
		"armLen": 0.62, "armR": 0.085, "shoulderY": 1.40, "shoulderX": 0.345,
		"neckY": 1.49, "neckR": 0.085, "neckH": 0.10,
		"headR": 0.158, "headY": 1.64, "headStretch": 1.0,
		"capR": 0.172, "capTilt": -0.10, "hat": "cap",
		"hollow": false,
		"browTilt": 0.30, "moustache": "walrus", "noseScale": 1.15, "doubleChin": true, "goldTooth": false,
	},
	# The dried one: narrow, taller, coat hanging like on a hanger, cap too big.
	# Sad lifted brows, a thin moustache, sunken cheeks and a slack mouth with a gold tooth.
	"suchar": {
		"skin": Palette.GUARD_SKIN_DRIED, "skinShade": Palette.GUARD_SKIN_DRIED_SHADE,
		"hipY": 0.86, "legLen": 0.82, "legR": 0.080, "legSpread": 0.110,
		"boot": [0.155, 0.11, 0.29],
		"torso": [0.44, 0.74, 0.28], "torsoY": 1.23,
		"armLen": 0.70, "armR": 0.070, "shoulderY": 1.54, "shoulderX": 0.250,
		"neckY": 1.63, "neckR": 0.062, "neckH": 0.14,
		"headR": 0.136, "headY": 1.80, "headStretch": 1.24,
		"capR": 0.186, "capTilt": 0.06, "hat": "ushanka",
		"hollow": true,
		"browTilt": -0.24, "moustache": "thin", "noseScale": 0.85, "doubleChin": false, "goldTooth": true,
	},
	# The second crew reuses the same builder with a few switches: tidy / young (clean face, pressed
	# kit, the revolver holster at the hip) and an old heavy man (militia grey-blue, the white baton, cuffs).
	# KAPISZON: thin, tall for his age, uniform too neat, cap straight, eager.
	"kapiszon": {
		"skin": Palette.GUARD_SKIN_YOUNG, "skinShade": Palette.GUARD_SKIN_YOUNG_SHADE,
		"hipY": 0.84, "legLen": 0.80, "legR": 0.082, "legSpread": 0.105,
		"boot": [0.15, 0.11, 0.28],
		"torso": [0.42, 0.70, 0.27], "torsoY": 1.19,
		"armLen": 0.68, "armR": 0.068, "shoulderY": 1.50, "shoulderX": 0.245,
		"neckY": 1.59, "neckR": 0.058, "neckH": 0.12,
		"headR": 0.132, "headY": 1.74, "headStretch": 1.12,
		"capR": 0.150, "capTilt": 0.0, "hat": "cap",
		"hollow": false, "young": true, "tidy": true,
		"coatColor": Palette.GUARD_TIDY_COAT,
		"trousers": Palette.GUARD_TIDY_COAT_DARK, "belt": Palette.GUARD_TIDY_BELT,
		"capCrown": Palette.GUARD_TIDY_CAP_CROWN, "capTop": Palette.GUARD_TIDY_CAP_TOP,
		"browTilt": 0.04, "moustache": "none", "noseScale": 0.75, "doubleChin": false, "goldTooth": false,
		"holster": true,
	},
	# MUSOR: old, wide and heavy, belly over the belt, jowls. A militia-grey coat, a big flat cap,
	# the white rubber baton and the handcuffs on his belt.
	"musor": {
		"skin": Palette.GUARD_SKIN_DRIED, "skinShade": Palette.GUARD_SKIN_DRIED_SHADE,
		"hipY": 0.80, "legLen": 0.76, "legR": 0.115, "legSpread": 0.15,
		"boot": [0.18, 0.12, 0.31],
		"torso": [0.66, 0.70, 0.44], "torsoY": 1.16,
		"armLen": 0.62, "armR": 0.095, "shoulderY": 1.43, "shoulderX": 0.37,
		"neckY": 1.52, "neckR": 0.10, "neckH": 0.09,
		"headR": 0.165, "headY": 1.66, "headStretch": 0.98,
		"capR": 0.19, "capTilt": -0.05, "hat": "cap",
		"hollow": false, "old": true, "belly": 0.13, "slyEyes": true, "stubbleDays": 3,
		"coatColor": Palette.GUARD_OLD_COAT,
		"trousers": Palette.GUARD_OLD_TROUSERS,
		"capCrown": Palette.GUARD_OLD_CAP_CROWN, "capTop": Palette.GUARD_OLD_CAP_TOP,
		"browTilt": 0.18, "moustache": "thin", "noseScale": 1.05, "doubleChin": false, "goldTooth": false,
		"whiteBaton": true, "cuffs": true,
	},
}

## The variant with every optional key filled in (the JS `v.coatColor ?? C.coat` fallbacks). Unknown name: kaban.
static func get_variant(variant_name: String) -> Dictionary:
	var v: Dictionary = (VARIANTS.get(variant_name, VARIANTS["kaban"]) as Dictionary).duplicate()
	v["name"] = variant_name if VARIANTS.has(variant_name) else "kaban"
	v["coatColor"] = v.get("coatColor", Palette.GUARD_COAT)
	v["belt"] = v.get("belt", Palette.GUARD_BELT)
	v["capCrown"] = v.get("capCrown", Palette.GUARD_CAP_CROWN)
	v["capTop"] = v.get("capTop", Palette.GUARD_CAP_CROWN_TOP)
	return v
