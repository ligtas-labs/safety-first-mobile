extends RefCounted
## Provisional Kentex practice criteria. Pending team and subject-matter review.
## The shared evaluator normalizes each choice, set, discovery and priority item.
## Control and rationale are separate fields. SiteControls owns paired consequences.

const VERSION_ID := "kentex_rubric_v1_provisional"
const LABELS := {
	"hazard_option_id": "Hazard description",
	"possible_harm_option_id": "Possible harm",
	"existing_control_option_id": "Existing control",
	"likelihood_id": "Likelihood",
	"severity_id": "Severity",
	"control_option_id": "Protective measure",
	"control_reason_id": "Rationale",
}

# Entries follow the configured choice_N order. Ratings start at 1.
const HOT_WORK := {
	"hazard_option_id": [
		[1, "Cable damage belongs to Panel 01. Look at the stock beside the welder."],
		[3, "Sparks can reach combustible stock beside the welding station."],
		[1, "The welding evidence concerns nearby fuel. A missing guard is unconfirmed."],
	],
	"possible_harm_option_id": [
		[1, "Sharp edges do not explain ignition of the stock."],
		[1, "This finding concerns welding at floor level."],
		[3, "Ignition exposes workers to burns and smoke."],
	],
	"existing_control_option_id": [
		[3, "DOC-03 records the permit hold pending checks."],
		[1, "The permit requires a fire watch. Its presence is unconfirmed."],
		[1, "The stock is still beside the welder."],
	],
	"likelihood_id": [
		[1, "Nearby fuel makes ignition credible if welding starts."],
		[2, "The permit hold helps, but clearance remains incomplete."],
		[3, "Ignition is plausible given the stock and pending permit."],
		[3, "Sparks could readily reach the stock if work proceeds."],
		[2, "The permit hold makes near certainty hard to establish."],
	],
	"severity_id": [
		[1, "A spreading fire can cause serious burns."],
		[1, "Smoke and burns can require more than minor care."],
		[2, "Injury is credible. Consider spread to adjacent stock."],
		[3, "Fire spread and smoke can cause serious injury."],
		[3, "A spreading stock fire could threaten several lives."],
	],
	"control_option_id": [
		[3, "Suspension prevents ignition during permit review."],
		[1, "An extinguisher alone leaves fuel in the spark path."],
		[3, "Approved storage separates fuel from the spark path."],
	],
	"control_reason_id": [
		[3, "DOC-02 explains why separating flammables from sparks matters."],
		[3, "Incomplete clearance checks justify holding the permit."],
		[1, "Shift timing does not address ignition."],
	],
}
const ELECTRICAL := {
	"hazard_option_id": [
		[3, "The cable beside Panel 01 has split insulation."],
		[1, "DOC-01 records cable damage rather than a lost door."],
		[1, "The inspection log does not establish water ingress."],
	],
	"possible_harm_option_id": [
		[1, "A wrist strain misses the electrical exposure."],
		[3, "Contact with exposed live parts can cause shock or burns."],
		[1, "Noise does not explain the damaged cable risk."],
	],
	"existing_control_option_id": [
		[1, "The log contains no completed repair test."],
		[1, "Isolation is still unconfirmed in DOC-01."],
		[3, "DOC-01 records damage. Logging alone leaves the hazard in place."],
	],
	"likelihood_id": [
		[1, "Exposed insulation damage makes contact credible."],
		[2, "The log alerts staff but does not isolate power."],
		[3, "Contact is plausible near the damaged cable."],
		[3, "Continued use and overdue inspection support frequent exposure."],
		[2, "The evidence does not establish unavoidable contact."],
	],
	"severity_id": [
		[1, "Live contact could cause serious harm."],
		[1, "Shock can cause more than a minor injury."],
		[2, "Burns are plausible. Consider severe shock as well."],
		[3, "Live contact can cause a severe electrical injury."],
		[3, "Potentially fatal shock is credible without verified isolation."],
	],
	"control_option_id": [
		[2, "A sign warns others but leaves the electrical source active."],
		[3, "Qualified isolation addresses the source of exposure."],
		[1, "Waiting leaves a known cable defect in service."],
	],
	"control_reason_id": [
		[1, "A label does not explain the need to isolate."],
		[1, "Operation cannot establish safe insulation."],
		[3, "Split insulation can expose live conductors."],
	],
}
const HOUSEKEEPING := {
	"hazard_option_id": [
		[1, "The walkway evidence shows solid offcuts."],
		[1, "The affected path is beside the work area, away from the stairs."],
		[3, "Loose rubber offcuts obstruct the work path."],
	],
	"possible_harm_option_id": [
		[3, "A worker can catch a foot on the scraps and fall."],
		[1, "These scraps present a footing hazard."],
		[1, "The offcuts show no chemical release."],
	],
	"existing_control_option_id": [
		[1, "The offcuts remain on the floor."],
		[3, "No barrier separates pedestrians from the offcuts."],
		[1, "No marked diversion is visible at the scraps."],
	],
	"likelihood_id": [
		[1, "Scraps lie directly in a walking route."],
		[2, "Visibility helps but no barrier diverts traffic."],
		[3, "A trip is plausible on the obstructed path."],
		[3, "Repeated foot traffic can make a trip likely."],
		[2, "People can step around visible scraps."],
	],
	"severity_id": [
		[1, "A fall can cause injury beyond discomfort."],
		[3, "A same-level fall can cause bruising or a sprain."],
		[3, "A same-level fall can also cause a fracture."],
		[2, "Severe injury is possible but no drop is shown here."],
		[1, "The path shows no height or comparable fatal mechanism."],
	],
	"control_option_id": [
		[2, "Marking warns pedestrians but leaves the obstruction."],
		[1, "Waiting leaves the route obstructed throughout the shift."],
		[3, "Binning the offcuts removes the trip hazard."],
	],
	"control_reason_id": [
		[1, "Visible scraps can still trip someone."],
		[3, "Clearing the path prevents feet catching on scraps."],
		[1, "Lightweight pieces can still obstruct footing."],
	],
}
const FIRE := {
	"hazard_option_id": [
		[3, "Charred material at the welding station is evidence of the fire."],
		[1, "The damaged material still needs inspection."],
		[1, "Charring distinguishes this from routine storage."],
	],
	"possible_harm_option_id": [
		[3, "Residual heat or renewed ignition can cause burns and smoke exposure."],
		[1, "Bruising misses residual heat and smoke."],
		[1, "Sun glare does not explain the fire damage."],
	],
	"existing_control_option_id": [
		[3, "The drill used a portable extinguisher to suppress the flames."],
		[1, "The evidence shows no fireproof cabinet at the burn site."],
		[1, "The response included portable suppression."],
	],
	"likelihood_id": [
		[1, "Visible flame loss cannot exclude a hot spot."],
		[3, "Suppression reduces the likelihood while residual heat remains possible."],
		[3, "Reignition is plausible before the char has been checked."],
		[2, "Residual heat is possible, but the flames were suppressed."],
		[1, "Reignition is not certain after suppression."],
	],
	"severity_id": [
		[1, "Renewed flames can cause serious burns."],
		[1, "Smoke and heat can cause more than minor injuries."],
		[2, "Injury is plausible. Consider the nearby fuel."],
		[3, "Reignition near combustible stock could cause serious harm."],
		[3, "A renewed spreading fire could threaten lives."],
	],
	"control_option_id": [
		[3, "Isolation, a check for hot spots and a fire watch address reignition."],
		[1, "The drill authorizes inspection only. Work clearance is still pending."],
	],
	"control_reason_id": [
		[3, "Smoldering material can reignite after flames disappear."],
		[1, "Schedule pressure does not establish safe restart conditions."],
		[1, "Flame size does not rule out concealed heat."],
	],
}


static func package() -> Dictionary:
	return {"version_id": VERSION_ID, "criteria": criteria()}


static func criteria() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	_append(items, "hot_work", HOT_WORK, ["Welders", "Nearby production workers", "Visitors in the area"])
	_append(items, "electrical", ELECTRICAL, ["Machine operators", "Maintenance staff", "Workers passing the panel"])
	_append(items, "housekeeping", HOUSEKEEPING, ["Production workers", "Maintenance staff", "Visitors using the route"])
	items.append({
		"id": "initial_priority", "stage": "initial", "type": "priority",
		"label": "Priority comparison", "area": "risk_assessment",
		"before": [["hot_work", "housekeeping"], ["electrical", "housekeeping"]],
		"feedback": "Prioritize ignition and live contact ahead of the same-level trip. Either can come first.",
	})
	_append(items, "event_fire", FIRE, ["Ground crew", "Elevated crew", "Visitors"])
	return items


static func _append(items: Array[Dictionary], hazard: String, fields: Dictionary, groups: Array) -> void:
	var changed := hazard == "event_fire"
	var stage := "reassessment" if changed else "initial"
	var prefix := stage + "_" + hazard + "_"
	var risk := "reassessment" if changed else "risk_assessment"
	var discovery := "reassessment" if changed else "hazard_identification"
	items.append({
		"id": prefix + "discovery", "stage": stage, "hazard": hazard,
		"type": "discovery", "area": discovery, "label": "Discovery",
	})
	var feedback := {}
	for i in groups.size():
		var group: String = groups[i]
		if i == 0 or (i == 1 and not changed):
			feedback["choice_%d" % i] = [group + " face direct exposure.", "Include " + group.to_lower() + " in this finding."]
		else:
			feedback["choice_%d" % i] = [group + " require evidence of access.", group + " are not confirmed on site."]
	var sets := [["choice_0"]] if changed else [["choice_0", "choice_1"], ["choice_0", "choice_1", "choice_2"]]
	items.append({
		"id": prefix + "exposure", "stage": stage, "hazard": hazard,
		"type": "set", "area": risk, "label": "Exposed groups", "field": "exposed_group_ids",
		"sets": sets, "group_feedback": feedback,
	})
	for field: String in fields:
		var scores := {}
		var notes := {}
		var rating := field in ["likelihood_id", "severity_id"]
		for i in fields[field].size():
			var key := str(i + 1) if rating else "choice_%d" % i
			var option: Array = fields[field][i]
			scores[key] = option[0]
			notes[key] = option[1]
		var area := risk
		if field == "hazard_option_id":
			area = discovery
		elif not changed and field in ["control_option_id", "control_reason_id"]:
			area = "protective_measures"
		items.append({
			"id": prefix + field, "stage": stage, "hazard": hazard, "type": "choice",
			"area": area, "field": field, "label": LABELS[field], "scores": scores, "feedback": notes,
		})
