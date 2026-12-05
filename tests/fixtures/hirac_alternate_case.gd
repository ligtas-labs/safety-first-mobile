extends RefCounted

const DATA := {
	"fixture_version": "alternate_hirac_v1",
	"rating_options": [1, 2],
	"risk_matrix": [["Medium", "High"], ["High", "Extreme"]],
	"hazards": [
		{
			"hazard_id": &"walkway_cable",
			"work_activity": "Moving tools across the workshop.",
			"hazard": "A cable crosses the route.",
			"possible_harm": "A person could trip.",
			"existing_control": "The walkway is marked.",
			"photo": preload("res://icon.svg"),
			"control_options": [
				{"id": &"reroute", "label": "Reroute the cable"},
				{"id": &"cable_cover", "label": "Fit a cable cover"},
			],
		},
		{
			"hazard_id": &"stacked_crates",
			"work_activity": "Restocking materials.",
			"hazard": "Crates are stacked unevenly.",
			"possible_harm": "Items could fall onto people below.",
			"existing_control": "A storage rack is nearby.",
			"control_options": [
				{"id": &"restack", "label": "Restack the crates"},
				{"id": &"lower_shelves", "label": "Move heavy crates to lower shelves"},
			],
		},
	],
}
