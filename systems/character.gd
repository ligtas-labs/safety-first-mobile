extends CharacterBody3D

signal inspected(target: Node)

const HEAD_LAYER := 20
# Contact points in the left hand's local space for the hold_extinguisher pose.
const PIN_PINCH := Vector3(0.04, 0.122, 0.05)
const HOSE_GRASP := Vector3(0.03, 0.102, 0.0)
const MAX_GRIP_ANGLE := deg_to_rad(34.0)
const NOZZLE_ELBOW := Vector3(1, -0.28, 0)
const REACH_ITERATIONS := 4
const ELBOW_MARGIN := 0.005
const HEAD_MESHES := ["HeadMesh", "PPEHelmet", "PPEMask", "PPEGlasses", "PPEEarplugs"]
const BODY_PPE := ["Helmet", "Mask", "Glasses", "Earplugs", "Vest", "Harness", "Boots"]

@export var walk_speed := 3.0
@export var slippery_speed_factor := 0.46
@export var look_sensitivity := 0.003
@export var invert_y := false
@export_node_path("Control") var controls_path := NodePath("../HUD/MobileControls")
@export var inspection_enabled := true

var _input_enabled := true
var _equipped_ppe: Array = []
var _slippery_contacts := 0
var _previous_height := 0.0
var contextual_interact: Callable

@onready var camera: Camera3D = $Camera3D
@onready var inspect_ray: RayCast3D = $Camera3D/InspectRay
@onready var controls = get_node(controls_path)
@onready var hand_animation: AnimationPlayer = $Body/Model/AnimationPlayer
@onready var locomotion: AnimationTree = $Body/LocomotionTree
@onready var skeleton: Skeleton3D = $Body/Model/ArmsRig/Skeleton3D
@onready var hands: Node3D = $Camera3D/Hands
@onready var arm_placement: Node3D = $Camera3D/Hands/ArmPlacement
@onready var gloves: MeshInstance3D = skeleton.get_node("GlovesMesh")
@onready var shadow: Skeleton3D = $Body/Shadow/ArmsRig/Skeleton3D
@onready var extinguisher: Node3D = $Camera3D/HeldExtinguisher
@onready var grip: Node3D = $Camera3D/HeldExtinguisher/Rig
@onready var pin_ring: Node3D = $Camera3D/HeldExtinguisher/Rig/PinPivot/PinRing
@onready var nozzle: Node3D = $Camera3D/HeldExtinguisher/Nozzle
@onready var left_arm := skeleton.find_bone("upper_arm.L")
@onready var left_forearm := skeleton.find_bone("forearm.L")
@onready var left_hand := skeleton.find_bone("hand.L")
@onready var right_arm := skeleton.find_bone("upper_arm.R")
@onready var right_forearm := skeleton.find_bone("forearm.R")
@onready var right_hand := skeleton.find_bone("hand.R")
@onready var thumb_base := skeleton.find_bone("thumb.01.L")
@onready var thumb_joint := skeleton.find_bone("thumb.02.L")
@onready var right_thumb := skeleton.find_bone("thumb.02.R")
@onready var handle_fingers := [
	skeleton.find_bone("f_index.02.R"), skeleton.find_bone("f_middle.02.R"),
	skeleton.find_bone("f_ring.02.R"), skeleton.find_bone("f_pinky.02.R"),
]
@onready var lever: Node3D = $Camera3D/HeldExtinguisher/Rig/LeverPivot/TopLever
@onready var handle: Node3D = $Camera3D/HeldExtinguisher/Rig/LowerHandle


func _ready() -> void:
	_prepare_character_animations()
	
	camera.set_cull_mask_value(HEAD_LAYER, false)
	for mesh in skeleton.get_children():
		if mesh is MeshInstance3D:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mesh.name in HEAD_MESHES:
				mesh.layers = 1 << (HEAD_LAYER - 1)
	
	for mesh in shadow.get_children():
		if mesh is MeshInstance3D:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mesh.skeleton = mesh.get_path_to(skeleton)
	$Body/Shadow.show()
	for part in ["ArmsMesh", "GlovesMesh", "Sleeves"]:
		var mesh: MeshInstance3D = skeleton.get_node(part)
		mesh.reparent(arm_placement, false)
		mesh.skeleton = mesh.get_path_to(skeleton)
		if part == "ArmsMesh":
			# The separate shadow body can cast a second elbow across the view arms.
			var skin := mesh.get_active_material(0).duplicate() as StandardMaterial3D
			skin.disable_receive_shadows = true
			mesh.set_surface_override_material(0, skin)
	hand_animation.animation_started.connect(_sync_arm_swing)
	hand_animation.mixer_applied.connect(_fit_extinguisher_hand)
	extinguisher.visibility_changed.connect(_sync_grip)
	_sync_grip()
	inspect_ray.add_exception(self)
	controls.look_dragged.connect(_look_around)
	controls.inspect_pressed.connect(_inspect)
	controls.book_opened.connect(_stop_movement)
	_bind_settings()
	_sync_ppe()


func _sync_arm_swing(gesture: StringName) -> void:
	skeleton.set_bone_enabled(skeleton.find_bone("Swing.L"), gesture != &"hold_extinguisher")
	skeleton.set_bone_enabled(skeleton.find_bone("Swing.R"), gesture not in [&"push_R", &"hold_extinguisher"])


func _sync_grip() -> void:
	var holding := extinguisher.visible and locomotion.active
	var anchor: Node3D = $Body if extinguisher.visible else hands
	grip.visible = locomotion.active
	$Body/TankShadow.visible = holding
	if arm_placement.get_parent() != anchor:
		arm_placement.reparent(anchor, false)
		for mesh in arm_placement.get_children():
			mesh.skeleton = mesh.get_path_to(skeleton)
	if locomotion.active:
		hand_animation.clear_queue()
		var blend := 0.12 if hand_animation.current_animation == &"climb" else 0.0
		hand_animation.play(&"hold_extinguisher" if holding else &"relax", blend)


func _fit_extinguisher_hand() -> void:
	if not extinguisher.visible or hand_animation.current_animation != &"hold_extinguisher":
		return
	# Solve in body space from the authored pose, without accumulating offsets.
	var local := arm_placement.global_transform.affine_inverse()
	var previous_grip := grip.position
	grip.position = extinguisher.rig_home
	var valve := local.basis * grip.global_basis
	var bar := _handle_target(local, valve)
	var shift := _reach_adjustment(right_arm, right_forearm, right_hand, bar.origin)
	var pin := Transform3D.IDENTITY
	if not nozzle.visible and pin_ring.is_visible_in_tree():
		# Keep the palm steady while the ring turns. Both hands share one prop.
		var palm := valve * Basis(Vector3.UP, 1.03) * Basis(Vector3.BACK, -1.0)
		# Keep the forearm above the sightline while reaching for the pin overhead.
		palm = Basis(valve.z, -0.55 * smoothstep(0.0, 1.2, camera.rotation.x)) * palm
		pin = Transform3D(palm, local * pin_ring.global_position - palm * PIN_PINCH)
		for i in REACH_ITERATIONS:
			var adjust := _reach_adjustment(left_arm, left_forearm, left_hand, pin.origin + shift)
			if adjust.is_zero_approx():
				break
			shift += adjust
			shift += _reach_adjustment(right_arm, right_forearm, right_hand, bar.origin + shift)
	if not shift.is_zero_approx():
		grip.global_position += arm_placement.global_basis * shift
	bar.origin += shift
	_fit_handle(local, bar)
	if nozzle.visible:
		_fit_nozzle(local, not previous_grip.is_equal_approx(grip.position))
	elif pin_ring.is_visible_in_tree():
		pin.origin += shift
		_reach_hand(left_arm, left_forearm, left_hand, pin, 1.0)


func _reach_adjustment(arm: int, forearm: int, hand: int, wrist: Vector3) -> Vector3:
	var reach := wrist - skeleton.get_bone_global_pose(arm).origin
	var length := skeleton.get_bone_pose_position(forearm).length() + skeleton.get_bone_pose_position(hand).length()
	# Leave a small bend to avoid locking the elbow at full extension.
	return reach.limit_length(length - ELBOW_MARGIN) - reach


func _nozzle_target(collar: Transform3D) -> Transform3D:
	# Cup the narrow end of the horn from below, with the thumb along its axis.
	var contact := collar * Vector3(0, 0, -0.023)
	# Roll around the nozzle first, keeping the fingers wrapped across the barrel.
	var elbow := _elbow_for(left_arm, left_forearm, left_hand, contact, NOZZLE_ELBOW, HOSE_GRASP.y)
	var forward := elbow.direction_to(contact)
	var local_forward := forward * collar.basis
	var roll := clampf(atan2(maxf(local_forward.x, 0.1), -local_forward.y), 1.10, 2.05)
	var palm := collar.basis * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, PI + 0.30)
	var angle := forward.angle_to(palm.y)
	if angle > MAX_GRIP_ANGLE:
		var correction := Quaternion(palm.y.normalized(), forward)
		palm = Basis(Quaternion.IDENTITY.slerp(correction, 1.0 - MAX_GRIP_ANGLE / angle)) * palm
	return Transform3D(palm, contact - palm * HOSE_GRASP)


func _fit_nozzle(local: Transform3D, valve_moved: bool) -> void:
	# The nozzle moves independently. Recompute its orientation as the wrist moves.
	var pose: Transform3D = extinguisher.nozzle_pose(extinguisher.to_global(extinguisher.nozzle_home))
	var target := _nozzle_target(local * pose)
	for i in REACH_ITERATIONS:
		var adjust := _reach_adjustment(left_arm, left_forearm, left_hand, target.origin)
		if adjust.is_zero_approx():
			break
		pose = extinguisher.nozzle_pose(pose.origin + arm_placement.global_basis * adjust)
		target = _nozzle_target(local * pose)
	if valve_moved or not pose.is_equal_approx(nozzle.global_transform):
		nozzle.global_transform = pose
		extinguisher.refresh_aim()
	var collar := local * pose
	_reach_hand(left_arm, left_forearm, left_hand, target, 1.0)
	var thumb_pad := collar * Vector3(-0.019, 0.027, -0.052)
	_point_joint(thumb_base, thumb_pad - skeleton.get_bone_global_pose(thumb_base).origin)
	var thumb_tip := collar * Vector3(-0.012, 0.039, -0.093)
	_point_joint(thumb_joint, thumb_tip - skeleton.get_bone_global_pose(thumb_joint).origin)


func _handle_target(local: Transform3D, valve: Basis) -> Transform3D:
	# Center the grip between the fixed bar and the moving squeeze lever.
	var center := local * handle.global_position.lerp(lever.global_position, 0.5)
	var palm := valve * Basis(Vector3.UP, 0.42) * Basis(Vector3.RIGHT, 0.25)
	palm *= Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT)
	return Transform3D(palm, center - palm * Vector3(-0.028, 0.097, 0))


func _fit_handle(local: Transform3D, target: Transform3D) -> void:
	_reach_hand(right_arm, right_forearm, right_hand, target, -1.0)
	var thumb_tip := local * lever.to_global(Vector3(-0.055, 0.004, 0.016))
	_point_joint(right_thumb, thumb_tip - skeleton.get_bone_global_pose(right_thumb).origin)
	for joint in handle_fingers:
		var rest := skeleton.get_bone_rest(joint).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(joint, rest * Quaternion(Vector3.RIGHT, 1.25))


func _point_joint(joint: int, direction: Vector3) -> void:
	# Rebuild from rest each frame. Repeated global pose decomposition can
	# accumulate nonuniform scale on thumb bones without keyed scale tracks.
	var parent := skeleton.get_bone_parent(joint)
	var local := skeleton.get_bone_global_pose(parent).basis.inverse() * direction
	var rest := skeleton.get_bone_rest(joint).basis
	var turn := Quaternion(rest.y.normalized(), local.normalized())
	skeleton.set_bone_pose_rotation(joint, (turn * rest.get_rotation_quaternion()).normalized())


func _elbow_for(arm_id: int, forearm_id: int, hand_id: int, goal: Vector3, bend: Vector3, extra: float = 0.0) -> Vector3:
	var shoulder := skeleton.get_bone_global_pose(arm_id).origin
	var reach := goal - shoulder
	var axis := reach.normalized()
	var pole := bend.slide(axis).normalized()
	var upper_sq := skeleton.get_bone_pose_position(forearm_id).length_squared()
	var length := skeleton.get_bone_pose_position(hand_id).length() + extra
	var along := (reach.length_squared() + upper_sq - length * length) / (2.0 * reach.length())
	return shoulder + axis * along + pole * sqrt(maxf(0.0, upper_sq - along * along))


func _reach_hand(arm_id: int, forearm_id: int, hand_id: int, target: Transform3D, side: float) -> void:
	# Solve the two arm segments after animation, keeping the elbow down and out.
	var upper := skeleton.get_bone_global_pose(arm_id)
	var lower := skeleton.get_bone_global_pose(forearm_id)
	var hand := skeleton.get_bone_global_pose(hand_id)
	var supporting := arm_id == left_arm and nozzle.visible
	var bend := NOZZLE_ELBOW if supporting else Vector3(0.9 * side, -1, 0)
	if arm_id == left_arm and not supporting:
		bend.z = -0.45 * smoothstep(0.0, 1.2, camera.rotation.x)
	var elbow := _elbow_for(arm_id, forearm_id, hand_id, target.origin, bend)
	var arm_turn := Quaternion(upper.origin.direction_to(lower.origin), upper.origin.direction_to(elbow))
	upper.basis = (Basis(arm_turn) * upper.basis).orthonormalized()
	# Carry the nozzle's roll through the forearm so the wrist doesn't twist shut.
	var reference := target.basis if supporting else lower.basis
	var direction := target.basis.y.normalized() if supporting else lower.origin.direction_to(hand.origin)
	var wrist_turn := Quaternion(direction, elbow.direction_to(target.origin))
	lower.basis = (Basis(wrist_turn) * reference).orthonormalized()
	lower.origin = elbow
	skeleton.set_bone_global_pose(arm_id, upper)
	skeleton.set_bone_global_pose(forearm_id, lower)
	skeleton.set_bone_global_pose(hand_id, target.orthonormalized())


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
	for mesh_node in arm_placement.get_children():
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
	
	var run = get_parent().get("run") if get_parent() else null
	if run is Dictionary and run.get("ppe") is Array and equipped == ("Gloves" in run.ppe):
		set_equipped_ppe(run.ppe)
		return
	if equipped and "Gloves" not in _equipped_ppe:
		_equipped_ppe.append("Gloves")
	elif not equipped:
		_equipped_ppe.erase("Gloves")
	if is_node_ready():
		gloves.visible = equipped


func set_equipped_ppe(items: Array) -> void:
	_equipped_ppe = items.duplicate()
	if is_node_ready():
		_sync_ppe()


func _sync_ppe() -> void:
	gloves.visible = "Gloves" in _equipped_ppe
	skeleton.get_node("Shoes").visible = "Boots" not in _equipped_ppe
	for item in BODY_PPE:
		var equipped: bool = item in _equipped_ppe
		skeleton.get_node("PPE" + item).visible = equipped
		var silhouette := shadow.get_node_or_null("Shadow" + item)
		if silhouette:
			silhouette.visible = equipped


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
	if not is_input_enabled():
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
			var step_track := bone.get_slice(".", 0) in ["Thigh", "Shin", "Foot", "Toe", "Swing"]
			if clip_name != &"climb" and step_track != is_step:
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
	
	$Body.visible = camera.current
	
	var rise := position.y - _previous_height
	_previous_height = position.y
	
	if camera.current and absf(rise) > 0.001 and absf(rise) < 0.5:
		if locomotion.active:
			locomotion.active = false
			_sync_grip()
			hand_animation.play(&"climb", 0.1, signf(rise), rise < 0.0)
	else:
		_finish_climb_animation()


func _finish_climb_animation() -> void:
	if not locomotion.active:
		locomotion.active = true
		_sync_grip()


func _update_character_animation(delta: float) -> void:
	var local_velocity := global_basis.inverse() * get_real_velocity()
	var motion := Vector2(local_velocity.x, local_velocity.z) / maxf(walk_speed, 0.001)
	var blend: Vector2 = locomotion.get("parameters/blend_position")
	locomotion.set("parameters/blend_position", blend.move_toward(motion.limit_length(), delta * 10.0))


func _look_around(amount: Vector2) -> void:
	if not is_input_enabled():
		return
	var vertical := -amount.y if invert_y else amount.y
	rotate_y(-amount.x * look_sensitivity)
	camera.rotation.x = clampf(
		camera.rotation.x - vertical * look_sensitivity,
		deg_to_rad(-80),
		deg_to_rad(80)
	)


func _inspect() -> void:
	if not is_input_enabled() or not inspection_enabled:
		return
	inspect_ray.force_raycast_update()
	var target := inspect_ray.get_collider() as Node
	if target != null and target.is_in_group("inspectable"):
		if not extinguisher.visible and hand_animation.current_animation != "push_R":
			hand_animation.play("push_R", 0.08)
			hand_animation.queue("relax")
		get_node("/root/AudioManager").at("inspect", inspect_ray.get_collision_point())
		if inspected.has_connections():
			inspected.emit(target)
		else:
			controls.show_feedback(target.name.capitalize())
	elif contextual_interact.is_valid() and contextual_interact.call():
		if not extinguisher.visible and hand_animation.current_animation != "push_R":
			hand_animation.play("push_R", 0.08)
			hand_animation.queue("relax")
	else:
		controls.show_feedback("Aim at a nearby object to inspect it.")


func is_input_enabled() -> bool:
	# Gameplay can change its own input lock while the book is open.
	return _input_enabled and not controls.book_is_open


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	_previous_height = position.y
	if enabled:
		$Body.show()
		_finish_climb_animation()
	_stop_movement()
	controls.set_input_enabled(enabled)


func _stop_movement() -> void:
	velocity = Vector3.ZERO
	locomotion.set("parameters/blend_position", Vector2.ZERO)
