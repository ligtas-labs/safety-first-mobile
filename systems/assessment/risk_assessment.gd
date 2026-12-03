extends RefCounted

const UNANSWERED := 0


static func evaluate(likelihood: int, severity: int, matrix: Array) -> Dictionary:
	if likelihood < 1 or likelihood > matrix.size():
		return {}
	var row: Array = matrix[likelihood - 1]
	if severity < 1 or severity > row.size():
		return {}
	return {"score": likelihood * severity, "label": row[severity - 1]}
