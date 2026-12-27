extends RefCounted

const DATA := {
	"fixture_version": "alternate_hirac_v2",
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
			"hazard_options": [
				{"id": &"uneven_crates", "label": "Crates stacked unevenly"},
				{"id": &"loose_cable", "label": "Cable on the floor"},
			],
			"possible_harm_options": [
				{"id": &"falling_items", "label": "Injury from falling items"},
			],
			"existing_control_options": [
				{"id": &"storage_rack", "label": "Nearby storage rack"},
			],
			"exposed_group_options": [
				{"id": &"restocking_workers", "label": "Workers restocking shelves"},
			],
			"control_options": [
				{
					"id": &"restack", "label": "Restack the crates",
					"reasons": [
						{"id": &"stable_stack", "label": "A stable stack reduces the chance of crates falling on people nearby."},
					],
				},
				{"id": &"lower_shelves", "label": "Move heavy crates to lower shelves"},
			],
		},
	],
}
