extends RefCounted
## Scores submitted worksheet answers against the attempt's pinned criteria.

static func evaluate(rubric: Array, worksheets: Dictionary) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for criterion: Dictionary in rubric:
		if not worksheets.has(criterion.stage):
			return []
		var worksheet: Dictionary = worksheets[criterion.stage]
		var earned: Variant
		match criterion.type:
			"priority":
				earned = _score_priority(criterion, worksheet)
			"discovery", "choice", "set":
				earned = _score_hazard(criterion, worksheet)
				if earned == null:
					return []
			_:
				return []
		results.append({
			"id": criterion.id,
			"area": criterion.area,
			"earned": earned,
			"possible": 3 if criterion.type == "choice" else 1,
		})
	return results


static func _score_hazard(criterion: Dictionary, worksheet: Dictionary) -> Variant:
	if criterion.hazard not in worksheet.identified:
		return 0
	if criterion.type == "discovery":
		return 1

	var draft: Dictionary = worksheet.drafts.get(criterion.hazard, {})
	var answer: Variant = draft.get(criterion.field)
	if answer == null:
		return 0
	if criterion.type == "set":
		if answer is not Array:
			return 0
		for accepted: Array in criterion.sets:
			if _same_set(answer, accepted):
				return 1
		return 0

	var key: String
	if answer is String or answer is StringName:
		key = String(answer)
	elif answer is int or (answer is float and answer == floor(answer)):
		key = str(int(answer))
	else:
		return 0
	if not criterion.scores.has(key):
		return 0
	var points := int(criterion.scores[key])
	return points if points in [1, 2, 3] else null


static func _score_priority(criterion: Dictionary, worksheet: Dictionary) -> Variant:
	var identified: Array = worksheet.identified
	if identified.size() < 2:
		return null
	var order: Array = worksheet.order
	if order.size() != identified.size() or not _same_set(order, identified):
		return 0
	for pair: Array in criterion.before:
		if pair[0] in identified and pair[1] in identified and order.find(pair[0]) >= order.find(pair[1]):
			return 0
	return 1


static func _same_set(left: Array, right: Array) -> bool:
	return left.all(func(value: Variant) -> bool: return value in right) and right.all(
		func(value: Variant) -> bool: return value in left
	)
