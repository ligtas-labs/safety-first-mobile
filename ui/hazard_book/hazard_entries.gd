extends RefCounted

const CATEGORIES := ["Physical", "Electrical", "Ergonomic", "Chemical"]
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
	},

	"RoofEdgeCard": {
		"id": "roof_edge",
		"name": "Unprotected Roof Edge",
		"type": "Physical",
		"task": "Roofing",
		"keywords": "bubong taas hulog falls yero heights",
		"description": "A roofer fitting corrugated sheets works beside an open roof edge without fall protection.",
		"people": "Roofers and helpers moving sheets.",
		"harm": "A fall to a lower level can cause fractures, head injuries or death.",
		"control": "Install edge protection. Where needed, provide a suitable fall arrest system before roof work begins.",
		"image": preload("res://content/hazard_book/images/roof_edge.webp"),
		"sources": [
			{
				"title": "Fall Protection",
				"organization": "DOLE-OSHC",
				"locator": "PDF 33",
				"url": "https://drive.google.com/file/d/1DtpS9sYgUtIZAfgnBIHSRCyOSQF5A80w/view"
			},
			{"title": MANUAL, "locator": "pp. 95–96 · PDF 97–98"},
		],
	},

	"FloorOpeningCard": {
		"id": "floor_opening",
		"name": "Uncovered Floor Opening",
		"type": "Physical",
		"task": "Slab work",
		"keywords": "butas sahig hulog falls shaft heights",
		"description": "An unfinished stairwell opening lies across a route used to carry materials on an upper floor.",
		"people": "Workers carrying materials and anyone crossing the slab.",
		"harm": "A person can fall through the opening and suffer serious injuries.",
		"control": "Secure a suitable cover over the opening or install guardrails. Keep people away until protection is in place.",
		"image": preload("res://content/hazard_book/images/floor_opening.webp"),
		"sources": [
			{"title": MANUAL, "locator": "p. 96 · PDF 98"},
		],
	},

	"ScaffoldCard": {
		"id": "scaffold",
		"name": "Unsafe Scaffolding",
		"type": "Physical",
		"task": "Exterior plastering",
		"keywords": "andamyo hulog falls scaffold heights",
		"description": "A scaffold used for plastering a hollow-block wall has gaps in its platform and no guardrails.",
		"people": "Plasterers, scaffold users and workers below.",
		"harm": "Workers can fall through gaps or over the edge.",
		"control": "Use a fully planked platform with proper guardrails and safe access. Have a competent person check it before use.",
		"image": preload("res://content/hazard_book/images/scaffold.webp"),
		"sources": [
			{
				"title": "Temporary Structure",
				"organization": "DOLE-OSHC",
				"locator": "PDF 51, 61",
				"url": "https://drive.google.com/file/d/1_J5s_D1Nw3TwtnOxatN6aLI2myrFCkrv/view"
			},
			{"title": MANUAL, "locator": "pp. 68–70 · PDF 70–72"},
		],
	},

	"FallingToolsCard": {
		"id": "falling_tools",
		"name": "Falling Tools and Materials",
		"type": "Physical",
		"task": "Overhead work",
		"keywords": "martilyo nahulog struck-by scaffold",
		"description": "A hammer left at the edge of a scaffold can fall onto the work area below.",
		"people": "Workers and visitors passing beneath the platform.",
		"harm": "A falling tool can cause head injuries or fractures.",
		"control": "Secure tools and materials. Use toe boards or screens and block access beneath overhead work.",
		"image": preload("res://content/hazard_book/images/falling_tools.webp"),
		"sources": [
			{
				"title": "Fall Protection",
				"organization": "DOLE-OSHC",
				"locator": "PDF 3",
				"url": "https://drive.google.com/file/d/1DtpS9sYgUtIZAfgnBIHSRCyOSQF5A80w/view"
			},
			{"title": MANUAL, "locator": "pp. 68, 96 · PDF 70, 98"},
		],
	},

	"CraneLoadCard": {
		"id": "crane_load",
		"name": "Suspended Crane Load",
		"type": "Physical",
		"task": "Lifting rebar",
		"keywords": "bakal bakalero crane buhat struck-by rigging",
		"description": "A worker stands beneath a bundle of reinforcing bars being lifted by a crane.",
		"people": "Riggers, signalers and crews along the lifting route.",
		"harm": "A swinging or slipping load can strike or crush a person.",
		"control": "Keep people clear of suspended loads. Inspect the lifting gear and follow the designated signaler's directions.",
		"image": preload("res://content/hazard_book/images/crane_load.webp"),
		"sources": [
			{
				"title": "Construction Machinery (Crane Safety)",
				"organization": "DOLE-OSHC",
				"locator": "PDF 18",
				"url": "https://drive.google.com/file/d/14FvrprAXRV0yVRiiNt4NAde-LBeFt_eK/view"
			},
			{"title": MANUAL, "locator": "pp. 45, 61–63 · PDF 47, 63–65"},
		],
	},

	"MixerCard": {
		"id": "mixer",
		"name": "Caught in Moving Machinery",
		"type": "Physical",
		"task": "Mixer maintenance",
		"keywords": "panghalo semento gears caught-in pinch point lockout",
		"description": "Exposed gears on a concrete mixer can move unexpectedly while a worker clears a jam.",
		"people": "Mixer operators, helpers and maintenance workers.",
		"harm": "Hands or clothing can be drawn into the gears, causing crushing injuries or loss of fingers.",
		"control": "Keep guards fitted. Before servicing, have authorized workers isolate and lock out energy, control stored energy and verify that movement has stopped.",
		"image": preload("res://content/hazard_book/images/mixer.webp"),
		"sources": [
			{"title": MANUAL, "locator": "pp. 23, 42 · PDF 25, 44"},
		],
	},

	"CaveInCard": {
		"id": "cave_in",
		"name": "Trench Cave-In",
		"type": "Physical",
		"task": "Excavation",
		"keywords": "hukay lupa guho ulan collapse",
		"description": "After heavy rain, water collects in a utility trench and soil breaks away from its steep sides.",
		"people": "Pipe layers and helpers inside the excavation.",
		"harm": "Collapsing soil can bury, crush or suffocate a worker.",
		"control": "Keep workers out until a competent person checks the excavation and suitable shoring or sloping and water controls are in place.",
		"image": preload("res://content/hazard_book/images/cave_in.webp"),
		"sources": [
			{
				"title": "Excavation Safety",
				"organization": "DOLE-OSHC",
				"locator": "PDF 5–11",
				"url": "https://drive.google.com/file/d/1oxn6NYFpr5529BWu4XhEzf1AqzZdvyL8/view"
			},
			{"title": MANUAL, "locator": "pp. 50–53 · PDF 52–55"},
		],
	},

	"NoHelmetCard": {
		"id": "no_helmet",
		"name": "Missing Head Protection",
		"type": "Physical",
		"task": "Overhead work",
		"keywords": "helmet hard hat ulo PPE struck-by",
		"description": "A helper walks below scaffold work without a hard hat where tools may fall.",
		"people": "Helpers, delivery crews and visitors below the work.",
		"harm": "A falling object can cause a serious head injury.",
		"control": "Keep people out of the drop zone. Require a suitable, correctly fitted hard hat where falling objects are a risk.",
		"image": preload("res://content/hazard_book/images/no_helmet.webp"),
		"sources": [
			{
				"title": "Personal Protective Equipment",
				"organization": "DOLE-OSHC",
				"locator": "PDF 9–12",
				"url": "https://drive.google.com/file/d/1A7M4HMdeTKqiCyI41YcS8qwd3nb1p0KA/view"
			},
			{"title": MANUAL, "locator": "pp. 68, 84–85 · PDF 70, 86–87"},
		],
	},

	"HeatCard": {
		"id": "heat",
		"name": "Heat Stress",
		"type": "Physical",
		"task": "Outdoor work",
		"keywords": "init araw pagod dehydration heat exhaustion",
		"description": "A crew pours concrete in direct afternoon sun for long periods with few breaks.",
		"people": "Concrete crews, roofers and other outdoor workers.",
		"harm": "Excess heat can lead to cramps, heat exhaustion or heat stroke.",
		"control": "Provide drinking water and regular rest breaks. Rotate strenuous work and provide ventilation where possible.",
		"image": preload("res://content/hazard_book/images/heat.webp"),
		"sources": [
			{"title": MANUAL, "locator": "p. 107 · PDF 109"},
		],
	},

	"DamagedCableCard": {
		"id": "damaged_cable",
		"name": "Damaged Electrical Cables",
		"type": "Electrical",
		"task": "Temporary power",
		"keywords": "kuryente kawad saksakan shock extension cord",
		"description": "A damaged extension cord on a building site exposes conductors beneath torn insulation.",
		"people": "Tool users and anyone handling the cord.",
		"harm": "Contact with energized conductors can cause electric shock or burns.",
		"control": "Inspect cords before use. Take damaged cords out of service and have qualified personnel repair or replace them.",
		"image": preload("res://content/hazard_book/images/damaged_cable.webp"),
		"sources": [
			{"title": MANUAL, "locator": "pp. 39–41 · PDF 41–43"},
		],
	},

	"PowerLinesCard": {
		"id": "power_lines",
		"name": "Overhead Power Line Contact",
		"type": "Electrical",
		"task": "Scaffold erection",
		"keywords": "kuryente kawad andamyo electrocution shock",
		"description": "Steel scaffold tubes are being raised close to overhead lines beside a roadside building project.",
		"people": "Scaffold crews and anyone touching connected metalwork.",
		"harm": "Contact with an energized line can cause severe burns or fatal electric shock.",
		"control": "Identify lines before erection. Arrange isolation with the utility or maintain the required clearance under competent supervision.",
		"image": preload("res://content/hazard_book/images/power_lines.webp"),
		"sources": [
			{"title": MANUAL, "locator": "pp. 68–69 · PDF 70–71"},
		],
	},

	"GroundingCard": {
		"id": "grounding",
		"name": "Improper Equipment Grounding",
		"type": "Electrical",
		"task": "Power tools",
		"keywords": "kuryente ground earth plug shock",
		"description": "The grounding pin has broken off the plug of a construction tool that requires grounding.",
		"people": "Tool operators and helpers handling the equipment.",
		"harm": "An electrical fault can energize the metal casing and shock the user.",
		"control": "Check grounding connections before use. Remove faulty equipment from service until a qualified person restores and verifies grounding.",
		"image": preload("res://content/hazard_book/images/grounding.webp"),
		"sources": [
			{"title": MANUAL, "locator": "pp. 40–41 · PDF 42–43"},
		],
	},

	"WeldingCard": {
		"id": "welding",
		"name": "Faulty Welding Equipment",
		"type": "Electrical",
		"task": "Steel fabrication",
		"keywords": "kuryente hinang bakal welder shock",
		"description": "The insulated grip on an electrode holder is damaged, leaving conductive metal exposed during gate fabrication.",
		"people": "Welders and helpers handling the equipment.",
		"harm": "Touching an energized part can cause electric shock or burns.",
		"control": "Check the holder, leads and protective devices before welding. Stop using defective equipment until it is repaired and checked.",
		"image": preload("res://content/hazard_book/images/welding.webp"),
		"sources": [
			{"title": MANUAL, "locator": "pp. 40–41 · PDF 42–43"},
		],
	},

	"PaintDustCard": {
		"id": "paint_dust",
		"name": "Hazardous Construction Dust",
		"type": "Chemical",
		"task": "Paint removal",
		"keywords": "alikabok pintura tingga lead respiratory",
		"description": "Removing old paint during building renovation releases dust that may contain lead.",
		"people": "Workers preparing surfaces and nearby trades.",
		"harm": "Breathing contaminated dust may harm the lungs or cause lead exposure.",
		"control": "Assess the old coating before disturbing it. Control dust at the source, use suitable respiratory protection and wash before eating.",
		"image": preload("res://content/hazard_book/images/paint_dust.webp"),
		"sources": [
			{"title": MANUAL, "locator": "pp. 117, 121 · PDF 119, 123"},
		],
	},

	"ThinnerCard": {
		"id": "thinner",
		"name": "Paint Thinner Fumes",
		"type": "Chemical",
		"task": "Interior painting",
		"keywords": "pintura singaw amoy solvent respiratory",
		"description": "Open containers of thinner release vapors in a poorly ventilated room during finishing work.",
		"people": "Painters, helpers and other workers inside the room.",
		"harm": "Breathing solvent vapors can cause irritation, dizziness or headache.",
		"control": "Provide effective ventilation and keep containers closed between uses. Select suitable respiratory protection for the product and exposure.",
		"image": preload("res://content/hazard_book/images/thinner.webp"),
		"sources": [
			{"title": MANUAL, "locator": "pp. 117, 121 · PDF 119, 123"},
		],
	},
}
