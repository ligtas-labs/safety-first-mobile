extends Control
## Both pages share the same shift snapshot. IDs stay live even in the loupe.

const DECK := preload("res://content/cases/work_at_height/textures/gallery_deck.jpg")
const GATE := preload("res://content/cases/work_at_height/textures/gallery_gate.jpg")
const YARD := preload("res://content/cases/work_at_height/textures/gallery_yard.jpg")

@onready var keys := [%Key0, %Key1, %Key2, %Key3]
@onready var values := [%Value0, %Value1, %Value2, %Value3]
@onready var data := [%Data0, %Data1, %Data2, %Data3]


func bind(id: String, files: Dictionary) -> void:
	var file: Dictionary = files[id]
	var permit := id == "permit"
	var tag := id == "plate"
	%Title.text = file.title
	%Note.text = file.note
	%Caption.text = "West Gate" if permit else ("Site view" if tag else "East deck")
	%Snapshot.texture = GATE if permit else (YARD if tag else DECK)
	%Equipment.visible = not permit
	%Plan.visible = permit
	%Heading.text = "Assembly plan" if permit else ("Register check" if tag else "Equipment record")
	%UnitID.text = files.plate.value
	%StampText.text = "NEW UNIT" if files.plate.changed else "UNIT TAG"
	%Field0.text = "Register" if tag else "Installed"
	var facts := [files.log.value if tag else files.plate.value, "East facade", files.plate.status, "P-19"]
	for i in keys.size():
		keys[i].text = file.rows[i][0]
		values[i].text = file.rows[i][1]
		data[i].text = facts[i]
	%Circle.size.x = 267 if permit else 184
	%Enlarge.accessibility_name = "Enlarge assembly plan" if permit else "Enlarge installed unit tag"


func magnify(photo: bool) -> void:
	var metal: bool = not photo and %Equipment.visible
	%EnlargedID.visible = metal
	%Detail.texture = %Snapshot.texture if photo else (%Metal.texture if metal else %Plan.texture)
	var caption: String = %Caption.text if photo else ("Installed unit" if metal else "Assembly plan")
	%Legend.text = caption + "    ·    Tap to return"
