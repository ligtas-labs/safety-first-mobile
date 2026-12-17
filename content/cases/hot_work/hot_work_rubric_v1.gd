extends RefCounted
## Versioned content from the reviewed-for-now hot-work rubric draft.

const VERSION_ID := "hot_work_rubric_v1"
const WORKBENCH := "hot_work_grinding_sparks"
const WALKWAY := "hot_work_trailing_cable"

const INITIAL_WORKBENCH := {
	"hazard_option_id": [
		["sparks_near_cardboard",3,"You identified the spark path and the combustible material it can reach."],
		["unstable_workpiece",2,"You focused on the grinding setup. The case shows sparks reaching toward cardboard and gives no evidence that the bracket moves."],
		["blocked_walkway",1,"This workbench finding concerns ignition from grinding sparks. Check what sits in their path."],
	],
	"possible_harm_option_id": [
		["burns_smoke",3,"Cardboard ignition could expose the operator and nearby workers to burns or smoke."],
		["sprains",2,"A fall could cause a sprain. The harm supported by this finding is fire-related burns or smoke exposure."],
		["crush_injury",1,"The case gives no crushing mechanism here. Follow the sparks to the cardboard to identify the likely harm."],
	],
	"existing_control_option_id": [
		["one_sided_screen",3,"The screen intercepts sparks on one side. The cardboard remains on the open side."],
		["marked_perimeter",2,"A marked perimeter could help separate people. The case describes a physical spark screen."],
		["enclosed_storage",1,"The cardboard is exposed. Enclosed storage would be a proposed improvement."],
	],
	"likelihood_id": [
		["1",1,"This rates ignition low despite the exposed spark path."],
		["2",1,"This understates ongoing spark exposure on the open side."],
		["3",2,"Ignition is plausible. The case shows sustained nearby sparks and exposed cardboard."],
		["4",3,"This matches repeated sparks reaching exposed cardboard."],
		["5",2,"Exposure is high, while ignition remains uncertain."],
	],
	"severity_id": [
		["1",1,"This understates potential fire, burns and smoke."],
		["2",1,"A minor consequence misses credible fire-related harm."],
		["3",2,"Injury is credible. The case allows for serious burns or smoke exposure."],
		["4",3,"This matches a serious consequence if cardboard ignites."],
		["5",2,"The maximum needs stronger evidence about fire spread or inability to escape."],
	],
	"control_option_id": [
		["move_cardboard",3,"Removing cardboard from spark exposure addresses the source of this ignition risk."],
		["replace_storage",2,"Engineering control. Closed storage shields cardboard, but the loose cardboard can be moved clear of the sparks to eliminate this exposure."],
		["extend_spark_screen",1,"Engineering control. Screen coverage can leave gaps. Moving the loose cardboard clear of the sparks eliminates this exposure."],
	],
	"control_reason_id": [
		["distance",3,"You explained how moving cardboard reduces ignition and burn risk."],
		["containment",3,"You linked the storage barrier to reduced spark contact and ignition."],
		["intercept_sparks",3,"You explained how the barrier covers the direction the current screen leaves exposed."],
		["ignition",2,"You identified the harm. Explain how the selected measure changes spark exposure."],
		["visibility",1,"Visibility does not explain this measure’s fire-prevention effect."],
	],
}
const INITIAL_WALKWAY := {
	"hazard_option_id": [
		["cable_crossing",3,"You identified the obstacle crossing the walking route."],
		["uneven_floor",2,"You recognized a footing problem. The obstruction is a cable laid across the route."],
		["unstable_storage",1,"This case shows a tripping obstruction and gives no evidence of a stack that might fall."],
	],
	"possible_harm_option_id": [
		["trip_fall",3,"Someone using the route could catch a foot on the cable and fall."],
		["stumble_strain",2,"A stumble can strain a muscle. This case emphasizes the direct risk of tripping and falling."],
		["hearing_damage",1,"There is no noise exposure mechanism in this finding."],
	],
	"existing_control_option_id": [
		["floor_markings",3,"The marking identifies the route. The cable still crosses it."],
		["fitted_cover",2,"A cover could address the cable. This case shows it exposed."],
		["barrier",1,"The case shows markings and an open route without a fixed barrier."],
	],
	"likelihood_id": [
		["1",1,"This understates repeated exposure to the crossing."],
		["2",2,"You recognized the obstacle. Carrying parts makes it harder to avoid."],
		["3",3,"This matches routine crossing with room to maneuver."],
		["4",2,"A higher rating would fit tighter clearance or greater crossing exposure."],
		["5",1,"A fall is possible, and the route still has space to maneuver."],
	],
	"severity_id": [
		["1",1,"This understates the injury a fall while carrying parts could cause."],
		["2",2,"You recognized injury but below the credible consequence here."],
		["3",3,"This matches the proposed credible injury from a fall on the level route."],
		["4",2,"A more serious fall is possible, with limited evidence for the higher category."],
		["5",1,"The case provides no severe secondary fall condition to justify the maximum."],
	],
	"control_option_id": [
		["reroute_cable",3,"Routing the cable clear of the walking route removes the obstruction."],
		["fit_cable_cover",2,"Engineering control. A cover reduces snagging. The movable extension cable can be routed clear of the walkway to eliminate the crossing."],
		["close_and_divert",1,"Administrative control. A diversion depends on walkers following it. Rerouting the movable extension cable eliminates the crossing for everyone."],
	],
	"control_reason_id": [
		["route",3,"You explained how rerouting prevents feet catching on the cable."],
		["cover",3,"You explained how a suitable cover secures the crossing."],
		["avoid_crossing",3,"You explained how the diversion separates walkers from the obstruction while the route is closed."],
		["trip",2,"You identified the harm. Explain how the selected measure changes exposure at the crossing."],
		["storage",1,"Visibility of the rack does not explain the benefit at the crossing."],
	],
}
const REASSESSMENT_WALKWAY := {
	"hazard_option_id": [
		["cable_crossing",3,"You recognized the cable and the reduced space to pass."],
		["uneven_floor",2,"You recognized a footing concern. The change is reduced clearance beside the cable."],
		["unstable_storage",1,"The box narrows the route. The case gives no evidence that it is unstable."],
	],
	"possible_harm_option_id": [
		["trip_fall",3,"With less room to step around the cable, someone could catch a foot on it and fall."],
		["stumble_strain",2,"A stumble can strain a muscle. This case emphasizes the direct risk of tripping and falling."],
		["hearing_damage",1,"There is no noise exposure mechanism in this finding."],
	],
	"existing_control_option_id": [
		["floor_markings",3,"The markings remain, and the box reduces the usable route they mark."],
		["fitted_cover",2,"A cover could reduce snagging. The cable remains exposed."],
		["barrier",1,"The box is an obstruction. The case shows no designed barrier protecting the route."],
	],
	"likelihood_id": [
		["1",1,"This understates exposure on the narrowed route."],
		["2",1,"The box makes the cable harder to step around."],
		["3",2,"You recognized the trip risk. The box increases exposure from the original conditions."],
		["4",3,"This matches the higher likelihood after the box reduces clearance."],
		["5",2,"Reduced clearance increases exposure, while a fall remains uncertain."],
	],
	"severity_id": [
		["1",1,"A fall can still cause injury on a level route."],
		["2",2,"You recognized injury but below the credible consequence here."],
		["3",3,"Narrowing chiefly changes likelihood. The credible fall injury remains comparable."],
		["4",2,"The scene gives limited evidence that the consequences of a fall have increased."],
		["5",1,"The box adds congestion with limited evidence for a maximum-severity fall."],
	],
	"control_option_id": [
		["reroute_cable",3,"Clearing the box restores clearance. Rerouting removes the cable from the walkway."],
		["fit_cable_cover",2,"Engineering control. A cover reduces snagging but leaves little room beside the box. Moving the box and rerouting the loose cable restores clearance and eliminates the crossing."],
		["close_and_divert",1,"Administrative control. Diversion only protects walkers during closure. The box and cable can be moved clear to eliminate the obstruction before reopening."],
	],
	"control_reason_id": [
		["clear_and_reroute",3,"You explained how the measure restores clearance and removes the trip obstruction."],
		["cover_narrow_crossing",3,"You explained the benefit at the narrowed crossing. The box still needs attention."],
		["avoid_narrowed_route",3,"You explained the temporary separation and when the original route can return to use."],
		["trip",2,"You identified the harm. Explain how the selected measure addresses the narrowed crossing."],
		["storage",1,"The rationale should address clearance or footing rather than rack visibility."],
	],
}
const WORKBENCH_GROUPS := {
	"operator": ["The operator works beside the sparks.","Include the operator, who works beside the sparks."],
	"nearby": ["Nearby workers could encounter heat or smoke.","Include nearby workers who could encounter heat or smoke."],
	"passersby": ["The case does not establish that general walkway users are exposed by this finding.","Leaving general walkway users out matches the workbench evidence."],
}
const WALKWAY_GROUPS := {
	"carriers": ["People carrying parts cross the cable.","Include workers carrying parts because they cross the obstacle."],
	"walkers": ["Other users of the route could also trip.","Include other route users, who can trip even while carrying nothing."],
	"operator": ["The case does not establish separate operator exposure at this crossing.","An operator using the route is already covered under walkway users."],
}


static func package() -> Dictionary:
	return {"version_id": VERSION_ID, "criteria": criteria()}


static func criteria() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	_append_hazard(result, "initial", WORKBENCH, INITIAL_WORKBENCH, ["operator", "nearby"], WORKBENCH_GROUPS)
	_append_hazard(result, "initial", WALKWAY, INITIAL_WALKWAY, ["carriers", "walkers"], WALKWAY_GROUPS)
	result.append({
		"id": "initial_priority", "stage": "initial", "type": "priority", "label": "Priority comparison",
		"area": "risk_assessment", "before": [[WORKBENCH, WALKWAY]],
		"feedback": "The reviewed workbench risk ranks above the reviewed walkway risk.",
	})
	_append_hazard(result, "reassessment", WALKWAY, REASSESSMENT_WALKWAY, ["carriers", "walkers"], WALKWAY_GROUPS)
	return result


static func _append_hazard(result: Array[Dictionary], stage: String, hazard: String, fields: Dictionary, groups: Array, group_feedback: Dictionary) -> void:
	var key := "%s_%s" % [stage, hazard]
	var identification := "hazard_identification" if stage == "initial" else "reassessment"
	var risk := "risk_assessment" if stage == "initial" else "reassessment"
	result.append({
		"id": key + "_discovery", "stage": stage, "hazard": hazard,
		"type": "discovery", "area": identification, "label": "Discovery",
	})
	result.append({
		"id": key + "_exposure", "stage": stage, "hazard": hazard, "type": "set",
		"area": risk, "label": "Exposed groups", "field": "exposed_group_ids",
		"sets": [groups], "group_feedback": group_feedback.duplicate(true),
	})
	for field: String in fields:
		var scores := {}
		var feedback := {}
		for option: Array in fields[field]:
			scores[option[0]] = option[1]
			feedback[option[0]] = option[2]
		var area := risk
		if field == "hazard_option_id":
			area = identification
		elif stage == "initial" and field in ["control_option_id", "control_reason_id"]:
			area = "protective_measures"
		result.append({
			"id": key + "_" + field, "stage": stage, "hazard": hazard, "type": "choice",
			"area": area, "field": field, "scores": scores, "feedback": feedback,
			"label": {
				"hazard_option_id": "Hazard description", "possible_harm_option_id": "Possible harm",
				"existing_control_option_id": "Existing control", "likelihood_id": "Likelihood",
				"severity_id": "Severity", "control_option_id": "Protective measure", "control_reason_id": "Rationale",
			}[field],
		})
