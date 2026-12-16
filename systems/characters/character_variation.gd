class_name CharacterVariation
extends RefCounted
## Deterministic character profile generator for contemporary Philippine construction roles.
## Helmet and uniform colors are configurable project conventions, not regulatory mandates.

const CharacterProfileScript := preload("res://systems/characters/character_profile.gd")

const SKIN_TONES: Array[Color] = [
	Color("d8a382"),
	Color("bf8059"),
	Color("a86547"),
	Color("884930"),
	Color("6e3b28"),
]

const HAIR_COLORS: Array[Color] = [
	Color("14100e"),
	Color("1f1814"),
	Color("2a211b"),
	Color("352c27"),
]

const FACIAL_HAIR_OPTIONS: Array[String] = ["none", "none", "stubble", "mustache"]

const ROLE_PRESETS := {
	"GeneralWorker": {
		"helmet": Color("ffbf12"),
		"shirt": Color("243856"),
		"vest": Color("ff7515"),
		"trousers": Color("233551"),
		"eyewear": "clear_glasses",
		"gloves": true,
		"clipboard": false,
		"id_card": false,
	},
	"Carpenter": {
		"helmet": Color("eab308"),
		"shirt": Color("5c6b57"),
		"vest": Color("d97706"),
		"trousers": Color("3b332b"),
		"eyewear": "clear_glasses",
		"gloves": true,
		"clipboard": false,
		"id_card": false,
	},
	"SteelWorker": {
		"helmet": Color("1d6fa5"),
		"shirt": Color("334155"),
		"vest": Color("ea580c"),
		"trousers": Color("1e293b"),
		"eyewear": "clear_goggles",
		"gloves": true,
		"clipboard": false,
		"id_card": false,
	},
	"Engineer": {
		"helmet": Color("fff8ed"),
		"shirt": Color("92bada"),
		"vest": Color("b7d92a"),
		"trousers": Color("2a3647"),
		"eyewear": "clear_glasses",
		"gloves": false,
		"clipboard": true,
		"id_card": true,
	},
	"SafetyOfficer": {
		"helmet": Color("fefefe"),
		"shirt": Color("246289"),
		"vest": Color("ff6818"),
		"trousers": Color("1f2937"),
		"eyewear": "clear_glasses",
		"gloves": false,
		"clipboard": true,
		"id_card": true,
	},
	"SiteSupervisor": {
		"helmet": Color("f68118"),
		"shirt": Color("42665b"),
		"vest": Color("d2ed39"),
		"trousers": Color("2b3440"),
		"eyewear": "clear_glasses",
		"gloves": false,
		"clipboard": true,
		"id_card": true,
	},
	"Surveyor": {
		"helmet": Color("f68118"),
		"shirt": Color("42665b"),
		"vest": Color("d2ed39"),
		"trousers": Color("2b3440"),
		"eyewear": "clear_glasses",
		"gloves": false,
		"clipboard": true,
		"id_card": true,
	},
	"Visitor": {
		"helmet": Color("ffc216"),
		"shirt": Color("243856"),
		"vest": Color("ff7515"),
		"trousers": Color("233551"),
		"eyewear": "clear_glasses",
		"gloves": true,
		"clipboard": false,
		"id_card": true,
	},
}


static func generate(role_name: String, attempt_seed: int, character_id: String = "") -> Resource:
	var preset: Dictionary = ROLE_PRESETS.get(role_name, ROLE_PRESETS["GeneralWorker"])
	var key := "%d:%s:%s" % [attempt_seed, role_name, character_id]
	var h := absi(key.hash())

	var profile := CharacterProfileScript.new()
	profile.role = role_name if ROLE_PRESETS.has(role_name) else "GeneralWorker"
	profile.skin_tone = SKIN_TONES[h % SKIN_TONES.size()]
	profile.face_variant = (h / 7) % 4
	profile.hair_variant = (h / 29) % 4
	profile.hair_color = HAIR_COLORS[(h / 113) % HAIR_COLORS.size()]
	profile.facial_hair = FACIAL_HAIR_OPTIONS[(h / 431) % FACIAL_HAIR_OPTIONS.size()]
	profile.helmet_color = preset.helmet
	profile.shirt_color = preset.shirt
	profile.vest_color = preset.vest
	profile.trouser_color = preset.trousers
	profile.eyewear = preset.eyewear
	profile.gloves = preset.gloves
	profile.has_clipboard = preset.clipboard
	profile.has_id_card = preset.id_card
	profile.boots_color = Color("212732")
	profile.height_scale = 0.96 + float((h / 17) % 9) * 0.01
	profile.build_scale = 0.97 + float((h / 53) % 7) * 0.01
	return profile
