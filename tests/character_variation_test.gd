extends SceneTree

const CharacterVariation := preload("res://systems/characters/character_variation.gd")
const CharacterAppearance := preload("res://systems/characters/character_appearance.gd")
const WorkerScene := preload("res://content/shared/construction/worker.tscn")

var failed := false


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func _run() -> void:
	# 1. Deterministic variation across attempts and roles.
	var p1 := CharacterVariation.generate("Engineer", 42, "eng_1")
	var p2 := CharacterVariation.generate("Engineer", 42, "eng_1")
	var p3 := CharacterVariation.generate("SafetyOfficer", 42, "so_1")
	check(p1.skin_tone == p2.skin_tone and p1.face_variant == p2.face_variant, "deterministic profile")
	check(p1.vest_color != p3.vest_color, "distinct role uniform")

	for role_name in ["GeneralWorker", "Carpenter", "SteelWorker", "Engineer", "SafetyOfficer", "SiteSupervisor", "Visitor"]:
		var p := CharacterVariation.generate(role_name, 7, role_name)
		check(p.role == role_name, "supported role " + role_name)

	# 2. Per-instance material isolation (changing one worker must not mutate another).
	var w1 := WorkerScene.instantiate()
	w1.name = "Engineer"
	var w2 := WorkerScene.instantiate()
	w2.name = "SafetyOfficer"
	root.add_child(w1)
	root.add_child(w2)
	await process_frame

	var custom_a := CharacterVariation.generate("Engineer", 1, "a")
	custom_a.skin_tone = Color("d8a382")
	var custom_b := CharacterVariation.generate("SafetyOfficer", 1, "b")
	custom_b.skin_tone = Color("6e3b28")
	CharacterAppearance.apply_profile(w1.get_node("Model"), custom_a)
	CharacterAppearance.apply_profile(w2.get_node("Model"), custom_b)

	var m1 := _find_skin_override(w1)
	var m2 := _find_skin_override(w2)
	check(m1 != null and m2 != null, "per-instance skin overrides created")
	check(m1 != m2, "distinct material instances")
	check(m1.albedo_color.is_equal_approx(Color("d8a382")), "worker 1 skin tone applied")
	check(m2.albedo_color.is_equal_approx(Color("6e3b28")), "worker 2 skin tone isolated")

	for variant in 4:
		custom_a.hair_variant = variant
		custom_a.face_variant = 3 - variant
		CharacterAppearance.apply_profile(w1.get_node("Model"), custom_a)
		for idx in 4:
			check(w1.get_node("Model/Cut%d" % idx).visible == (idx == variant), "Selected haircut")
			check(w1.get_node("Model/Face%d" % idx).visible == (idx == 3 - variant), "Selected face")
	w1.free()
	w2.free()
	print("Character variation failed: ", failed)
	quit(int(failed))


func _find_skin_override(worker: Node) -> StandardMaterial3D:
	for node in worker.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src != null and src.resource_name == "Skin":
				return mi.get_surface_override_material(i) as StandardMaterial3D
	return null
