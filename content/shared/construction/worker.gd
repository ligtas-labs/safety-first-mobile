extends StaticBody3D

const CharacterVariation := preload("res://systems/characters/character_variation.gd")
const CharacterAppearance := preload("res://systems/characters/character_appearance.gd")

var profile: Resource
var _home_position := Vector3.ZERO
var _home_rotation := Vector3.ZERO
var _evacuating := false
var _evac_target := Vector3.ZERO


func _ready() -> void:
	_home_position = global_position
	_home_rotation = rotation
	apply_uniform()
	var player := $Model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player and player.has_animation("Survey"):
		player.get_animation("Survey").loop_mode = Animation.LOOP_LINEAR
		player.play("Survey")
		if has_meta("variant"): player.seek(1.3, true)


func start_evacuation(target: Vector3) -> void:
	# Only ground-level workers evacuate across the yard to the assembly point.
	if global_position.y > 1.5:
		return
	_evacuating = true
	_evac_target = Vector3(target.x, global_position.y, target.z)


func stop_evacuation() -> void:
	if not _evacuating:
		return
	_evacuating = false
	global_position = _home_position
	rotation = _home_rotation


func _physics_process(delta: float) -> void:
	if not _evacuating:
		return
	var to_exit := _evac_target - global_position
	to_exit.y = 0.0
	if to_exit.length() > 2.2:
		var dir := to_exit.normalized()
		rotation.y = atan2(dir.x, dir.z)
		global_position += dir * 1.9 * delta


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
