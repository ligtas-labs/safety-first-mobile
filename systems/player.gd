extends CharacterBody3D

signal inspected(target: Node)

@export var walk_speed := 3.0
@export var slippery_speed_factor := 0.46
@export var look_sensitivity := 0.003
@export var invert_y := false
@export_node_path("Control") var controls_path := NodePath("../HUD/MobileControls")
@export var inspection_enabled := true

var _input_enabled := true
var _gloves_equipped := false
var _slippery_contacts := 0
var _previous_height := 0.0
var contextual_interact: Callable

@onready var camera: Camera3D = $Camera3D
@onready var inspect_ray: RayCast3D = $Camera3D/InspectRay
@onready var controls = get_node(controls_path)
@onready var hand_animation: AnimationPlayer = $Character/PlayerCharacter/AnimationPlayer
@onready var locomotion: AnimationTree = $Character/LocomotionTree
@onready var skeleton: Skeleton3D = $Character/PlayerCharacter/ArmsRig/Skeleton3D
@onready var hands: Node3D = $Camera3D/Hands


func _ready() -> void:
	_prepare_character_animations()
	var head: MeshInstance3D = skeleton.get_node("HeadMesh")
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	# Keep equipment visibility and skin tone on Hands, with a single body-space rig.
	for part in ["ArmsMesh", "GlovesMesh", "Sleeves"]:
		var mesh: MeshInstance3D = skeleton.get_node(part)
		mesh.reparent(hands, false)
		mesh.skeleton = mesh.get_path_to(skeleton)
	hand_animation.play("relax")
	inspect_ray.add_exception(self)
	controls.look_dragged.connect(_look_around)
	controls.inspect_pressed.connect(_inspect)
	_bind_settings()
	set_gloves_equipped(_gloves_equipped)


func _bind_settings() -> void:
	var manager := get_tree().root.get_node_or_null("SettingsManager")
	if manager == null:
		return
	if not manager.settings_changed.is_connected(_apply_settings):
		manager.settings_changed.connect(_apply_settings)
	_apply_settings()


func _apply_settings() -> void:
	var manager := get_tree().root.get_node_or_null("SettingsManager")
	if manager == null:
		return
	look_sensitivity = manager.look_sensitivity
	invert_y = false


func apply_skin_tone(tone: Color) -> void:
	var arms_root := $Camera3D/Hands
	for mesh_node in arms_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null or mesh_instance.name == "GlovesMesh":
			continue
		for surface in mesh_instance.mesh.get_surface_count():
			var source := mesh_instance.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null:
				continue
			if source.resource_name in ["Skin", "Arms"]:
				var mat := mesh_instance.get_surface_override_material(surface) as StandardMaterial3D
				if mat == null:
					mat = source.duplicate() as StandardMaterial3D
					mesh_instance.set_surface_override_material(surface, mat)
				mat.albedo_color = tone


func set_gloves_equipped(equipped: bool) -> void:
	_gloves_equipped = equipped
	if not is_node_ready():
		return
	hands.get_node("GlovesMesh").visible = equipped


func enter_slippery_surface() -> void:
	if _slippery_contacts == 0:
		_stride = 0.0
		get_node("/root/AudioManager").at("splash", global_position)
	_slippery_contacts += 1
	if _slippery_contacts == 1 and controls != null and controls.has_method("show_feedback"):
		controls.show_feedback("Slippery surface")


func exit_slippery_surface() -> void:
	_slippery_contacts = maxi(0, _slippery_contacts - 1)


func is_on_slippery_surface() -> bool:
	return _slippery_contacts > 0


var _stride := 0.0


func _physics_process(delta: float) -> void:
	if not _input_enabled:
		return
	var stick: Vector2 = controls.move_input
	var direction := transform.basis * Vector3(stick.x, 0, stick.y)

	if _slippery_contacts > 0:
		var target_vx := direction.x * walk_speed * slippery_speed_factor
		var target_vz := direction.z * walk_speed * slippery_speed_factor
		var grip := minf(1.0, delta * 3.8)
		velocity.x = lerpf(velocity.x, target_vx, grip)
		velocity.z = lerpf(velocity.z, target_vz, grip)
	else:
		velocity.x = direction.x * walk_speed
		velocity.z = direction.z * walk_speed

	if not is_on_floor():
		velocity += get_gravity() * delta

	move_and_slide()
	if is_on_floor():
		_stride += get_position_delta().length()
		if _stride > 1.32:
			_stride = 0
			get_node("/root/AudioManager").at("splash" if is_on_slippery_surface() else "step", global_position)
	_update_character_animation(delta)


func _prepare_character_animations() -> void:
	# Godot fills missing bone tracks with rest poses. Keep each mixer on its own
	# bones so inspecting while walking doesn't reset the legs or the hands.
	var gestures := AnimationLibrary.new()
	var steps := AnimationLibrary.new()
	for clip_name in hand_animation.get_animation_list():
		var clip: Animation = hand_animation.get_animation(clip_name).duplicate()
		var is_step := clip_name == &"lower_idle" or clip_name.begins_with("walk_")
		for index in range(clip.get_track_count() - 1, -1, -1):
			var bone := clip.track_get_path(index).get_subname(0)
			var leg_track := bone.get_slice(".", 0) in ["Thigh", "Shin", "Foot", "Toe"]
			if clip_name != &"climb" and leg_track != is_step:
				clip.remove_track(index)
		clip.loop_mode = Animation.LOOP_NONE if clip_name == &"push_R" else Animation.LOOP_LINEAR
		if is_step:
			steps.add_animation(clip_name, clip)
		else:
			gestures.add_animation(clip_name, clip)
	hand_animation.remove_animation_library(&"")
	hand_animation.add_animation_library(&"", gestures)
	locomotion.add_animation_library(&"", steps)
	locomotion.active = true


func _process(_delta: float) -> void:
	if _input_enabled:
		return
	# A cinematic uses a separate camera and hides the first-person hands.
	$Character.visible = camera.current
	# Ladder travel is tweened while controls are locked, outside move_and_slide().
	var rise := position.y - _previous_height
	_previous_height = position.y
	# Ignore teleports between starting positions and floor changes.
	if camera.current and absf(rise) > 0.001 and absf(rise) < 0.5:
		if locomotion.active:
			locomotion.active = false
			hand_animation.play(&"climb", 0.1, signf(rise), rise < 0.0)
	else:
		_finish_climb_animation()


func _finish_climb_animation() -> void:
	if not locomotion.active:
		hand_animation.play(&"relax", 0.12)
		locomotion.active = true


func _update_character_animation(delta: float) -> void:
	var local_velocity := global_basis.inverse() * get_real_velocity()
	var motion := Vector2(local_velocity.x, local_velocity.z) / maxf(walk_speed, 0.001)
	var blend: Vector2 = locomotion.get("parameters/blend_position")
	locomotion.set("parameters/blend_position", blend.move_toward(motion.limit_length(), delta * 10.0))


func _look_around(amount: Vector2) -> void:
	if not _input_enabled:
		return
	var vertical := -amount.y if invert_y else amount.y
	rotate_y(-amount.x * look_sensitivity)
	camera.rotation.x = clampf(
		camera.rotation.x - vertical * look_sensitivity,
		deg_to_rad(-80),
		deg_to_rad(80)
	)


func _inspect() -> void:
	if not _input_enabled or not inspection_enabled:
		return
	inspect_ray.force_raycast_update()
	var target := inspect_ray.get_collider() as Node
	if target != null and target.is_in_group("inspectable"):
		if hand_animation.current_animation != "push_R":
			hand_animation.play("push_R", 0.08)
			hand_animation.queue("relax")
		get_node("/root/AudioManager").at("inspect", inspect_ray.get_collision_point())
		if inspected.has_connections():
			inspected.emit(target)
		else:
			controls.show_feedback(target.name.capitalize())
	elif contextual_interact.is_valid() and contextual_interact.call():
		if hand_animation.current_animation != "push_R":
			hand_animation.play("push_R", 0.08)
			hand_animation.queue("relax")
	else:
		controls.show_feedback("Aim at a nearby object to inspect it.")


func is_input_enabled() -> bool:
	return _input_enabled


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	_previous_height = position.y
	if enabled:
		$Character.show()
		_finish_climb_animation()
	velocity = Vector3.ZERO
	locomotion.set("parameters/blend_position", Vector2.ZERO)
	controls.set_input_enabled(enabled)
