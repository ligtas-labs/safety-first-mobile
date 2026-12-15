extends RefCounted

const CATEGORIES := ["Physical", "Ergonomic", "Chemical"]
const MANUAL := "Construction Occupational Safety & Health (COSH) Training Manual"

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
		"image": preload("res://content/hazard_book/images/walkway.webp"),
		"sources": [
			{
				"title": "Construction Site Premises",
				"organization": "DOLE-OSHC",
				"locator": "PDF 29–35",
				"url": "https://drive.google.com/file/d/1-m8ja6Qn8NyGae3YLpi1SrDvUgKNX3lT/view"
			},
			{"title": MANUAL, "locator": "pp. 96, 122 · PDF 98, 124"},
		],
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
		"image": preload("res://content/hazard_book/images/carrying.webp"),
		"sources": [
			{
				"title": "Occupational Health in the Construction Industry",
				"organization": "DOLE-OSHC",
				"locator": "PDF 78 · Manual handling context",
				"url": "https://drive.google.com/file/d/1_S0jUQnpzejIcHpv5JsgM_5GELtzWkLb/view"
			},
			{"title": MANUAL, "locator": "p. 44 · PDF 46"},
		],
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
		"image": preload("res://content/hazard_book/images/painting.webp"),
		"sources": [
			{
				"title": "Personal Protective Equipment",
				"organization": "DOLE-OSHC",
				"locator": "PDF 17–21",
				"url": "https://drive.google.com/file/d/1A7M4HMdeTKqiCyI41YcS8qwd3nb1p0KA/view"
			},
			{"title": MANUAL, "locator": "p. 121 · PDF 123"},
		],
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
		"image": preload("res://content/hazard_book/images/trench.webp"),
		"sources": [
			{
				"title": "Excavation Safety",
				"organization": "DOLE-OSHC",
				"locator": "PDF 5, 20",
				"url": "https://drive.google.com/file/d/1oxn6NYFpr5529BWu4XhEzf1AqzZdvyL8/view"
			},
			{"title": MANUAL, "locator": "p. 53 · PDF 55"},
		],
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
		"image": preload("res://content/hazard_book/images/truck.webp"),
		"sources": [
			{
				"title": "Construction Machinery (Mobile Equipment Safety)",
				"organization": "DOLE-OSHC",
				"locator": "PDF 21, 24, 28",
				"url": "https://drive.google.com/file/d/16cFz2C4-FdffA4WjCIig_faxhUKzJguW/view"
			},
			{"title": MANUAL, "locator": "pp. 58–59 · PDF 60–61"},
		],
	}
}
