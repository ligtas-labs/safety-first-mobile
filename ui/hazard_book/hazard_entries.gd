extends RefCounted

const DATA := {
	"HousekeepingCard": {
		"id": "walkway",
		"name": "Debris in a Walkway",
		"type": "Physical",
		"task": "Housekeeping",
		"keywords": "scraps clutter trip waste housekeeping",
		"description": "Construction debris and scattered materials obstruct a designated walkway.",
		"people": "Construction workers, supervisors and visitors.",
		"harm": "Trips, falls, bruises and sprains.",
		"control": "Remove unnecessary materials, dispose of waste properly and keep walkways clear.",
		"source": "COSH Training Manual, pages 96 and 122.",
		"practice": "clear_walkway"
	},

	"MaterialHandlingCard": {
		"id": "carrying",
		"name": "Blocked View",
		"type": "Ergonomic",
		"task": "Material Handling",
		"keywords": "lifting carrying heavy box load",
		"description": "A worker carries a large box that obstructs their view of the walking route.",
		"people": "Workers carrying materials and nearby personnel.",
		"harm": "Collisions, trips and falls.",
		"control": "Plan a way to transport materials that maintains clear visibility.",
		"source": "COSH Training Manual, page 44."
	},

	"PaintingCard": {
		"id": "painting",
		"name": "Paint Splashes",
		"type": "Chemical",
		"task": "Painting Handrails",
		"keywords": "paint chemical splash eyes",
		"description": "Paint may splash into a worker's eyes while painting elevated surfaces.",
		"people": "Painters and nearby workers.",
		"harm": "Eye irritation and possible eye injury.",
		"control": "Use eye protection appropriate to the painting task and product.",
		"source": "COSH Training Manual, page 121."
	},

	"ExcavationCard": {
		"id": "trench",
		"name": "Open Trench",
		"type": "Physical",
		"task": "Excavation",
		"keywords": "excavation trench hole fall crossing",
		"description": "An open excavation interrupts a pedestrian route on the construction site.",
		"people": "Construction workers and pedestrians.",
		"harm": "Falls into the excavation and possible serious injuries.",
		"control": "Use designated protected crossings and maintain appropriate barriers.",
		"source": "COSH Training Manual, page 53."
	},

	"HeavyEquipmentCard": {
		"id": "truck",
		"name": "Truck Blind Spot",
		"type": "Physical",
		"task": "Heavy Equipment",
		"keywords": "truck vehicle reversing blind spot equipment",
		"description": "A worker stands in an area that a reversing truck driver cannot see.",
		"people": "Workers on foot and equipment operators.",
		"harm": "Struck-by incidents and crushing injuries.",
		"control": "Separate pedestrian routes from vehicle movements and avoid equipment blind spots.",
		"source": "COSH Training Manual, page 58."
	}
}
