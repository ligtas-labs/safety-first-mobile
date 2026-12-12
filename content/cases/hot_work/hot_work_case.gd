extends RefCounted

const SPARK_HAZARD_ID := &"hot_work_grinding_sparks"
const CABLE_HAZARD_ID := &"hot_work_trailing_cable"

const IGNITION_REASON := {
	"id": &"ignition",
	"label": "Reduces the chance of cardboard catching fire and exposing people to burns or smoke.",
}
const TRIP_REASON := {
	"id": &"trip",
	"label": "Reduces the chance that someone carrying parts will catch a foot on the cable and fall.",
}

const DATA := {
	"fixture_version": "hot_work_v4",
	"hazards": [
		{
			"hazard_id": SPARK_HAZARD_ID,
			"tab_label": "Workbench",
			"work_activity": "Grinding a steel bracket.",
			"hazard": "Sparks from the grinder can reach nearby cardboard offcuts.",
			"possible_harm": "The cardboard could catch fire and expose people nearby to burns or smoke.",
			"existing_control": "A spark screen stands on one side of the bench. The offcuts are on the open side.",
			"photos": [
				preload("res://content/cases/hot_work/sparks-overview.jpg"),
				preload("res://content/cases/hot_work/sparks-detail.jpg"),
			],
			"hazard_options": [
				{"id": &"sparks_near_cardboard", "label": "Sparks near cardboard"},
				{"id": &"unstable_workpiece", "label": "Unstable workpiece"},
				{"id": &"blocked_walkway", "label": "Blocked walkway"},
			],
			"possible_harm_options": [
				{"id": &"burns_smoke", "label": "Burns or smoke exposure"},
				{"id": &"sprains", "label": "Sprains from a fall"},
				{"id": &"crush_injury", "label": "Crush injury"},
			],
			"existing_control_options": [
				{"id": &"one_sided_screen", "label": "Spark screen on one side"},
				{"id": &"marked_perimeter", "label": "Marked work perimeter"},
				{"id": &"enclosed_storage", "label": "Enclosed storage bin"},
			],
			"exposed_group_options": [
				{"id": &"operator", "label": "Bench operator"},
				{"id": &"nearby", "label": "Nearby workers"},
				{"id": &"passersby", "label": "People using the walkway"},
			],
			"control_options": [
				{
					"id": &"move_cardboard", "label": "Move cardboard away",
					"reasons": [
						{"id": &"distance", "label": "Moving the offcuts puts the cardboard beyond the path of the sparks."},
						IGNITION_REASON,
						{"id": &"visibility", "label": "It gives the operator a clearer view of the grinding wheel."},
					],
				},
				{
					"id": &"replace_storage", "label": "Use noncombustible storage",
					"reasons": [
						{"id": &"containment", "label": "Noncombustible storage shields the cardboard offcuts from direct sparks."},
						IGNITION_REASON,
						{"id": &"visibility", "label": "It gives the operator a clearer view of the grinding wheel."},
					],
				},
			],
		},
		{
			"hazard_id": CABLE_HAZARD_ID,
			"tab_label": "Walkway",
			"work_activity": "Carrying parts from the bench to the storage rack.",
			"hazard": "An extension cable crosses the walkway beside the workbench.",
			"possible_harm": "A person carrying parts could trip and fall.",
			"existing_control": "The walkway is marked on the floor.",
			"photos": [preload("res://content/cases/hot_work/cable-walkway.jpg")],
			"hazard_options": [
				{"id": &"cable_crossing", "label": "Cable across the walkway"},
				{"id": &"uneven_floor", "label": "Uneven floor surface"},
				{"id": &"unstable_storage", "label": "Unstable stacked materials"},
			],
			"possible_harm_options": [
				{"id": &"trip_fall", "label": "Trips and falls"},
				{"id": &"smoke_exposure", "label": "Smoke exposure"},
				{"id": &"hearing_damage", "label": "Hearing damage"},
			],
			"existing_control_options": [
				{"id": &"floor_markings", "label": "Walkway marked on the floor"},
				{"id": &"fitted_cover", "label": "Cable cover in place"},
				{"id": &"barrier", "label": "Fixed barrier along the route"},
			],
			"exposed_group_options": [
				{"id": &"carriers", "label": "Workers carrying parts"},
				{"id": &"walkers", "label": "People using the walkway"},
				{"id": &"operator", "label": "Bench operator"},
			],
			"control_options": [
				{
					"id": &"reroute_cable", "label": "Reroute the cable",
					"reasons": [
						{"id": &"route", "label": "Moving the cable off the walkway removes the obstruction from the work route."},
						TRIP_REASON,
						{"id": &"storage", "label": "It makes the storage rack easier to see from the bench."},
					],
				},
				{
					"id": &"fit_cable_cover", "label": "Fit a cable cover",
					"reasons": [
						{"id": &"cover", "label": "A cover secures the cable and makes the crossing easier to walk over."},
						TRIP_REASON,
						{"id": &"storage", "label": "It makes the storage rack easier to see from the bench."},
					],
				},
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

static func reassessment_data() -> Dictionary:
	var data: Dictionary = DATA.duplicate(true)
	data.fixture_version = "hot_work_reassessment_v2"
	var cable: Dictionary = data.hazards[1]
	cable.hazard = "A box narrows the walkway beside the trailing cable."
	cable.existing_control = "Floor markings remain, but the box reduces the clear route."
	cable.hazard_options[0].label = "Cable beside a narrowed walkway"
	cable.control_options[0].label = "Clear the route and reroute the cable"
	cable.control_options[0].reasons[0].label = "Clearing the box and moving the cable restores a clear walking route."
	# Same hazard identity, with a photo illustrating its changed conditions.
	cable.photos = [preload("res://content/cases/hot_work/changed-walkway.svg")]
	data.hazards = [cable]
	return data
