extends RefCounted

const SPARK_HAZARD_ID := &"hot_work_grinding_sparks"
const CABLE_HAZARD_ID := &"hot_work_trailing_cable"

const DATA := {
	"fixture_version": "hot_work_v3",
	"hazards": [
		{
			"hazard_id": SPARK_HAZARD_ID,
			"work_activity": "Grinding a steel bracket at a workshop bench.",
			"hazard": "Sparks from the grinder can reach nearby cardboard offcuts.",
			"possible_harm": "The cardboard could catch fire and expose people nearby to burns or smoke.",
			"existing_control": "A spark screen stands on one side of the bench. The offcuts are on the open side.",
			"photos": [
				preload("res://content/cases/hot_work/sparks-overview.jpg"),
				preload("res://content/cases/hot_work/sparks-detail.jpg"),
			],
			"control_options": [
				{"id": &"move_cardboard", "label": "Move cardboard away"},
				{"id": &"replace_storage", "label": "Use noncombustible storage"},
			],
		},
		{
			"hazard_id": CABLE_HAZARD_ID,
			"work_activity": "Carrying parts between the bench and the storage rack.",
			"hazard": "An extension cable crosses the walkway beside the workbench.",
			"possible_harm": "A person carrying parts could trip and fall.",
			"existing_control": "The walkway is marked on the floor.",
			"photos": [preload("res://content/cases/hot_work/cable-walkway.jpg")],
			"control_options": [
				{"id": &"reroute_cable", "label": "Reroute the cable"},
				{"id": &"fit_cable_cover", "label": "Fit a cable cover"},
			],
		},
	],
	"rating_options": [1, 2, 3, 4, 5],
	# Rows are likelihood 1–5. Columns are severity 1–5.
	# The reference's “Unlikely” cell (likelihood 3, severity 1) displays as Low risk.
	"risk_matrix": [
		["Low", "Low", "Low", "Medium", "Medium"],
		["Low", "Medium", "Medium", "High", "High"],
		["Low", "Medium", "High", "High", "Extreme"],
		["Low", "Medium", "High", "Very High", "Extreme"],
		["Low", "Medium", "High", "Very High", "Extreme"],
	],
}
