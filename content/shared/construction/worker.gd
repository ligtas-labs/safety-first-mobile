extends StaticBody3D

const CharacterVariation := preload("res://systems/characters/character_variation.gd")
const CharacterAppearance := preload("res://systems/characters/character_appearance.gd")

var profile: Resource


func _ready() -> void:
	apply_uniform()
	var player := $Model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player and player.has_animation("Survey"):
		player.get_animation("Survey").loop_mode = Animation.LOOP_LINEAR
		player.play("Survey")
		if has_meta("variant"): player.seek(1.3, true)


const ROLES := {
	"Engineer": {"Helmet":"fff8ed", "Shirt":"92bada", "Vest":"b7d92a", "Skin":"bf8059"},
	"SafetyOfficer": {"Helmet":"fefefe", "Shirt":"246289", "Vest":"ff6818", "Skin":"87482f"},
	"Surveyor": {"Helmet":"f68118", "Shirt":"42665b", "Vest":"d2ed39", "Skin":"ad623e"},
}


func apply_uniform(seed_value := 0) -> void:
	var role_name := str(name)
	if not CharacterVariation.ROLE_PRESETS.has(role_name):
		return
	profile = CharacterVariation.generate(role_name, seed_value, role_name)
	CharacterAppearance.apply_profile($Model, profile)
