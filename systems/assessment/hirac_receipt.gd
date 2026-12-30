extends RefCounted
## The pinned rubric fixes item identity and applicability. The server may revise earned points.

const Scoring = preload("res://systems/assessment/hirac_area_scoring.gd")


static func matches(receipt: Variant, saved: Dictionary, archived := false) -> bool:
	if not receipt is Dictionary or not saved.has("attempt_id") or not is_same(receipt.get("clientAttemptId"), saved.attempt_id):
		return false
	var server_id: Variant = receipt.get("attemptId")
	if not server_id is String or server_id.length() != 36 or server_id == "00000000-0000-0000-0000-000000000000":
		return false
	if server_id[8] != "-" or server_id[13] != "-" or server_id[18] != "-" or server_id[23] != "-":
		return false
	var digits := String(server_id).replace("-", "")
	if digits.length() != 32 or not digits.is_valid_hex_number():
		return false
	var grade: Variant = receipt.get("assessment")
	if not grade is Dictionary or not is_same(grade.get("status"), "confirmed"):
		return false
	if saved.get("format") == 5:
		return grade.get("mode") == "practice" and grade.get("version") == saved.upload.rubricVersionId and not grade.has("overall_rating")
	if saved.get("format") == 3:
		if saved.upload.mode == "guided":
			return grade.get("mode") == "guided" and not grade.has("overall_rating")
		if not grade.get("items") is Array or grade.items.is_empty():
			return false
		var essential_miss := false
		for item in grade.items:
			if not item is Dictionary or not item.get("area") is String or item.get("possible") != 1:
				return false
			if not _is_points(item.get("earned")) or item.earned > 1 or not item.get("essential") is bool:
				return false
			essential_miss = essential_miss or (item.essential and item.earned == 0)
		var calculated := Scoring.calculate(grade.items)
		if calculated.is_empty() or grade.get("passes") != calculated.passes or not _same_number(grade.get("overall_rating"), calculated.overall_rating):
			return false
		if not grade.get("unmet_conditions") is Dictionary or grade.unmet_conditions.get("essential") != essential_miss:
			return false
		for key in ["area_ratings", "area_percentages", "area_counts", "area_points"]:
			if not grade.get(key) is Dictionary or grade[key].size() != 7 or calculated[key].size() != 7:
				return false
			for area in calculated[key]:
				if not _same_number(grade[key].get(area), calculated[key][area]):
					return false
		return true
	var original: Variant = saved.get("assessment", {}).get("items")
	var items: Variant = grade.get("items")
	if not original is Array or not items is Array or items.size() != original.size():
		return false
	var applicable := []
	for index in items.size():
		var item: Variant = items[index]
		if not _matches_item(item, original[index]):
			return false
		if item.earned != null:
			applicable.append(item)
	var totals := Scoring.calculate(applicable)
	if totals.is_empty() or not grade.get("passes") is bool or grade.passes != totals.passes:
		return false
	if not _same_number(grade.get("overall_rating"), totals.overall_rating):
		return false
	# Earlier confirmations predate the additional area totals and retry breakdown.
	var legacy: bool = archived and not grade.has("area_counts") and not grade.has("area_points") and not grade.has("unmet_conditions")
	for key in ["area_ratings", "area_percentages", "area_counts", "area_points"]:
		if legacy and key in ["area_counts", "area_points"]:
			continue
		var values: Variant = grade.get(key)
		if not values is Dictionary or values.size() != totals[key].size():
			return false
		for area in totals[key]:
			if not _same_number(values.get(area), totals[key][area]):
				return false
	return legacy or (grade.get("unmet_conditions") is Dictionary and grade.unmet_conditions == totals.unmet_conditions)


static func _same_number(value: Variant, expected: float) -> bool:
	return (value is int or value is float) and is_finite(value) and is_equal_approx(value, expected)


static func _matches_item(item: Variant, original: Dictionary) -> bool:
	if not item is Dictionary or not item.has("earned") or not item.get("feedback") is String:
		return false
	if item.feedback.strip_edges().is_empty() or item.has("answer_label") or item.has("best_label") or item.has("risk_label"):
		return false
	if not _is_points(item.get("possible")) or item.possible != original.possible:
		return false
	for key in ["id", "stage", "area", "field", "label"]:
		if item.has(key) != original.has(key) or not is_same(item.get(key), original.get(key)):
			return false
	# Priority has no hazard. Anonymous missed items must stay anonymous.
	if not is_same(item.get("hazard", ""), original.get("hazard", "")):
		return false
	if not original.has("id"):
		return (_is_points(item.earned) and item.earned == 0 and item.feedback == "Missed hazard."
			and not item.has("hazard") and not item.has("best_option_ids"))
	if item.has("best_option_ids"):
		if not item.best_option_ids is Array or item.best_option_ids.is_empty():
			return false
		if not item.best_option_ids.all(func(id): return id is String and not id.is_empty()):
			return false
	if original.earned == null:
		return item.earned == null
	return _is_points(item.earned) and item.earned <= original.possible


static func _is_points(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= 0 and value == floor(value)
