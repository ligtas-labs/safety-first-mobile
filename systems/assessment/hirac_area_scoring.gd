extends RefCounted
## Aggregate applicable item scores without rounding across rating boundaries.

static func calculate(applicable_items: Array) -> Dictionary:
	var essentials_met := true
	var totals_by_area := {}
	for item in applicable_items:
		var possible := int(item.possible)
		var earned := int(item.earned)
		var area := String(item.area)
		if area.strip_edges().is_empty() or possible not in [1, 3] or earned < 0 or earned > possible:
			return {}
		if item.get("essential", false) and earned != possible:
			essentials_met = false
		if not totals_by_area.has(area):
			totals_by_area[area] = Vector2i.ZERO
		# Both supported maxima divide evenly into three units per item.
		var earned_units := earned * 3 if possible == 1 else earned
		totals_by_area[area] += Vector2i(earned_units, 3)

	if totals_by_area.is_empty():
		return {}

	var ratings := {}
	var percentages := {}
	var counts := {}
	var points := {}
	var below_minimum := []
	var rating_sum := 0
	var meets_area_minimum := true
	for area: String in totals_by_area:
		var totals: Vector2i = totals_by_area[area]
		var rating := _rating(totals.x, totals.y)
		ratings[area] = rating
		percentages[area] = 100.0 * totals.x / totals.y
		counts[area] = totals.y / 3
		points[area] = totals.x / 3.0
		if rating < 2:
			below_minimum.append(area)
		rating_sum += rating
		meets_area_minimum = meets_area_minimum and rating >= 2

	return {
		"area_ratings": ratings,
		"area_percentages": percentages,
		"area_counts": counts,
		"area_points": points,
		"unmet_conditions": {"overall_below_three": rating_sum < 3 * ratings.size(), "areas": below_minimum},
		"overall_rating": float(rating_sum) / ratings.size(),
		"passes": essentials_met and rating_sum >= 3 * ratings.size() and meets_area_minimum,
	}

static func _rating(earned: int, maximum: int) -> int:
	if earned == maximum:
		return 4
	if earned * 5 >= maximum * 4:
		return 3
	if earned * 5 >= maximum * 3:
		return 2
	return 1
