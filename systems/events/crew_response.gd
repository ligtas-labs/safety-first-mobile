extends RefCounted


static func update(actors: Array, run: Dictionary, evacuate: bool, duck_first: bool = false) -> void:
	var rain: bool = not evacuate and run.weather == "rainy"
	var slot_index := 0
	for actor in actors:
		if actor.has_meta("elevated"):
			var observer: Node = actor.get_node("Observer")
			if duck_first:
				observer.preview_motion("DuckCover")
			elif evacuate or rain:
				observer.preview_motion("Worried" if evacuate else "Rain")
			else:
				observer.preview_motion("Survey")
			continue
		if not actor.has_method("start_evacuation"):
			continue
		# Leave a centre aisle from the west gate to the player's muster point.
		var slot := Vector3([-8.95, -7.9, -6.1, -5.05][slot_index % 4], 0, 14.5 + floorf(slot_index / 4.0) * 1.1)
		if not actor.indoor:
			slot_index += 1
		if not actor.visible:
			continue
		if evacuate:
			if duck_first:
				actor.start_duck_cover(true, 4.2, slot)
			else:
				actor.start_evacuation(slot, "fire")
		elif rain:
			if actor.state not in ["rain", "sheltered"]:
				if run.entered:
					actor.start_evacuation(slot, "rain")
				else:
					# Both gates are closed during check-in.
					actor.wait_under_cover(slot)
		elif actor.state not in ["idle", "patrol"]:
			actor.stop_evacuation()
