extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for size in [Vector2i(844, 390), Vector2i(568, 320), Vector2i(1512, 648), Vector2i(400, 700)]:
		await _check_scene("res://content/cases/hot_work/hirac_tutorial.tscn", size)
	await _check_scene("res://gyms/controls_test.tscn", Vector2i(844, 390))
	print("Movement integration: %d failures" % failures)
	quit(1 if failures else 0)


func _check_scene(path: String, size: Vector2i) -> void:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.world_3d = World3D.new()
	root.add_child(viewport)
	var scene = load(path).instantiate()
	viewport.add_child(scene)
	await process_frame
	var player = scene.get_node_or_null("Player")
	_check(player != null, "Scene provides the reusable Player: " + path)
	if player == null:
		viewport.free()
		return
	var controls = scene.get_node("HUD/MobileControls")
	await _frames(25)
	var animation: AnimationPlayer = player.hand_animation
	if path.contains("controls_test"):
		await _frames(130)
		_check(animation.is_playing() and animation.current_animation == "relax", "Hands keep animating after the first idle cycle")
	var animation_position := animation.current_animation_position
	var origin: Vector3 = player.position
	_check(player.is_on_floor(), "Player settles on a solid floor")
	var joystick: Vector2 = controls.base.get_global_rect().get_center()
	_touch(viewport, 0, joystick, true)
	_drag(viewport, 0, joystick + Vector2(36, 0), Vector2(36, 0))
	await _frames(12)
	_check(player.position.distance_to(origin) > 0.2, "Joystick moves the player")
	_check(animation.is_playing() and not is_equal_approx(animation.current_animation_position, animation_position), "Hand animation advances while walking")
	if path.contains("controls_test"):
		player.enter_slippery_surface()
		controls.open_book_button.pressed.emit()
		var reading: Transform3D = player.transform
		await _frames(6)
		controls.hazard_book.close_book()
		_drag(viewport, 0, joystick + Vector2(36, 0), Vector2(36, 0))
		await _frames(4)
		_check(player.transform.is_equal_approx(reading), "A held drag cannot restart motion after reading")
		_touch(viewport, 0, joystick, false)
		player.exit_slippery_surface()
		_touch(viewport, 0, joystick, true)
		_drag(viewport, 0, joystick + Vector2(36, 0), Vector2(36, 0))
		await _frames(6)
		_check(player.position.distance_to(reading.origin) > 0.05, "Fresh joystick input resumes movement")
	var look_start: Vector3 = player.rotation
	var look_point := Vector2(size) * Vector2(0.55, 0.4)
	_touch(viewport, 1, look_point, true)
	_drag(viewport, 1, look_point + Vector2(40, 0), Vector2(40, 0))
	_touch(viewport, 1, look_point + Vector2(40, 0), false)
	_check(not player.rotation.is_equal_approx(look_start), "A second finger rotates the view while walking")
	if path.contains("hot_work"):
		var worksheet = scene.get_node("WorksheetLayer/HiracWorksheet")
		var shutter: Button = scene.get_node("CameraLayer/TakePhoto")
		var hands: Node3D = player.get_node("Camera3D/Hands")
		var camera_slot: Button = scene.get_node("CameraLayer/ItemSelector/Camera")
		var empty_slot: Button = scene.get_node("CameraLayer/ItemSelector/EmptyHands")
		_check(hands.visible and empty_slot.button_pressed and not shutter.is_visible_in_tree(), "Empty hands is the default and hides capture controls")
		shutter.pressed.emit()
		_check(not worksheet.visible and scene.identified_hazard_ids().is_empty(), "Capture is disabled with empty hands")
		var aim_before_slot: Transform3D = player.camera.transform
		_touch(viewport, 1, camera_slot.get_global_rect().get_center(), true)
		_touch(viewport, 1, camera_slot.get_global_rect().get_center(), false)
		_check(controls.look_finger == -1 and player.camera.transform.is_equal_approx(aim_before_slot), "Equipment taps do not acquire look input")
		_check(not hands.visible and shutter.is_visible_in_tree() and camera_slot.button_pressed, "Camera selection hides hands and shows capture")
		var hud = scene.get_node("CameraLayer")
		for available in [true, false]:
			hud.set_reassessment_available(available)
			await process_frame
			await process_frame
			var selector: Control = hud.get_node("ItemSelector")
			_check(is_equal_approx(selector.get_global_rect().get_center().x, size.x / 2.0), "Item selector stays centered")
			var occupied := [controls.base.get_global_rect(), shutter.get_global_rect()]
			for slot: Button in selector.get_children():
				if not slot.visible: continue
				var bounds := slot.get_global_rect()
				_check(Rect2(Vector2.ZERO, Vector2(size)).encloses(bounds), "Slot fits at %s" % size)
				for other: Rect2 in occupied:
					_check(not other.intersects(bounds), "Slot overlaps another control at %s" % size)
				occupied.append(bounds)
		player.camera.look_at(scene.get_node("Workshop/SparksTarget").global_position)
		empty_slot.disabled = true
		_touch(viewport, 2, shutter.get_global_rect().get_center(), true)
		_check(controls.look_finger == -1, "The shutter does not acquire a look finger")
		_touch(viewport, 2, shutter.get_global_rect().get_center(), false)
		_check(not worksheet.visible and scene.get_node("CameraLayer/CapturePreview").visible, "Capture previews the photo before opening the worksheet")
		_check(controls.move_input == Vector2.ZERO and player.velocity == Vector3.ZERO, "The photo animation immediately clears movement")
		var preview_position: Transform3D = player.transform
		var preview_aim: Transform3D = player.camera.transform
		_drag(viewport, 0, joystick + Vector2(40, 0), Vector2(4, 0))
		_touch(viewport, 1, look_point, true)
		_drag(viewport, 1, look_point + Vector2(60, 0), Vector2(60, 0))
		await _frames(8)
		_check(player.transform.is_equal_approx(preview_position) and player.camera.transform.is_equal_approx(preview_aim), "Gestures during the snapshot cannot move or rotate the player")
		var deadline := Time.get_ticks_msec() + 2000
		while not worksheet.visible and Time.get_ticks_msec() < deadline:
			await process_frame
		_check(empty_slot.disabled and not camera_slot.disabled, "Preview restores prior button states")
		empty_slot.disabled = false
		_check(worksheet.visible, "Capture opens the worksheet while joystick is held")
		_check(controls.move_input == Vector2.ZERO and player.velocity == Vector3.ZERO, "Opening the worksheet clears movement")
		var stopped: Transform3D = player.transform
		var camera_stopped: Transform3D = player.camera.transform
		_drag(viewport, 0, joystick + Vector2(40, 0), Vector2(4, 0))
		_touch(viewport, 1, look_point, true)
		_drag(viewport, 1, look_point + Vector2(60, 0), Vector2(60, 0))
		await _frames(8)
		_check(player.transform.is_equal_approx(stopped) and player.camera.transform.is_equal_approx(camera_stopped), "Worksheet gestures cannot move or rotate the player")
		worksheet.get_node("%Close").pressed.emit()
		await _frames(8)
		_check(player.transform.is_equal_approx(stopped), "Closing the worksheet resumes with no held input")
		_check(controls.move_finger == -1 and controls.look_finger == -1, "All fingers reset")
		_check(camera_slot.button_pressed and not hands.visible, "Camera selection persists after the worksheet closes")
		empty_slot.pressed.emit()
		_check(hands.visible and not shutter.is_visible_in_tree() and not scene.get_node("CameraLayer/Reticle").visible, "Switching back restores hands and hides camera UI")
		scene.get_node("CameraLayer/ItemSelector/OpenWorksheet").pressed.emit()
		_check(worksheet.visible, "The worksheet remains accessible with empty hands")
		worksheet.get_node("%Close").pressed.emit()
		# Old finger events after closing cannot resume the previous gesture.
		_drag(viewport, 0, joystick + Vector2(40, 0), Vector2(4, 0))
		await _frames(4)
		_check(player.transform.is_equal_approx(stopped), "A stale joystick drag cannot restart movement")
		_touch(viewport, 0, joystick, true)
		_drag(viewport, 0, joystick + Vector2(30, 0), Vector2(30, 0))
		controls.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		_check(controls.move_input == Vector2.ZERO and controls.move_finger == -1, "Losing focus clears the joystick")
		# The target layer is visible to the camera ray but does not block walking.
		_check(player.collision_mask == 1, "Player collides only with solid scenery")
		player.position = Vector3(0, 1.01, 2.0)
		player.rotation = Vector3.ZERO
		controls.move_input = Vector2(0, -1)
		await _frames(60)
		_check(player.position.z > 1.1, "The bench blocks walking")
		player.position = Vector3(6.4, 1.01, 3)
		controls.move_input = Vector2(1, 0)
		await _frames(30)
		_check(player.position.x < 6.7, "The map boundary blocks walking")
		# Walk over the thin photo target to confirm it is not an invisible wall.
		player.position = Vector3(2.23, 1.01, 3.5)
		controls.move_input = Vector2(0, -1)
		await _frames(25)
		_check(player.position.z < 2.5, "The cable target permits walking through the route")
	else:
		_touch(viewport, 0, joystick, false)
		player.position = Vector3(0, 1, -0.8)
		player.rotation = Vector3.ZERO
		player.camera.rotation = Vector3.ZERO
		await _frames(4)
		controls.inspect_pressed.emit()
		_check(controls.feedback.text == "Sample Block", "Existing Inspect feedback is preserved: " + controls.feedback.text)
		await _frames(175)
		_check(animation.is_playing() and animation.current_animation == "relax", "Inspect returns to a continuously playing idle animation")
	_check(Rect2(Vector2.ZERO, Vector2(viewport.size)).encloses(controls.base.get_global_rect()), "Joystick fits the screen")
	player.set_input_enabled(false)
	_check(controls.move_input == Vector2.ZERO, "Input can be disabled and reset")
	viewport.free()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _touch(viewport: SubViewport, index: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	viewport.push_input(event, true)


func _drag(viewport: SubViewport, index: int, point: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	event.relative = relative
	viewport.push_input(event, true)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
