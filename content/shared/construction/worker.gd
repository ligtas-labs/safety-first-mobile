extends StaticBody3D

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


const TONES := ["bf8059", "884930", "a86547", "ce9069", "754231"]


func apply_uniform(seed_value := 0) -> void:
	if not ROLES.has(str(name)): return
	var palette: Dictionary = ROLES[str(name)].duplicate()
	palette.Skin = TONES[posmod(seed_value + ROLES.keys().find(str(name)), TONES.size())]
	for model in $Model.find_children("*", "MeshInstance3D", true, false):
		for index in model.mesh.get_surface_count():
			var source = model.mesh.surface_get_material(index)
			if source == null or not palette.has(source.resource_name): continue
			var material := source.duplicate() as StandardMaterial3D
			material.albedo_color = Color(palette[source.resource_name])
			model.set_surface_override_material(index, material)
