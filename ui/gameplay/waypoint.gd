extends Control
## A passive overlay. The floor trail still supplies the walkable route.

var camera: Camera3D
var anchor: Vector3
var last_distance := -1
var in_reach := false
@onready var guide: Control = get_node("../GuidePanel")
@onready var arrow: Polygon2D = $Direction


func track(view: Camera3D, feet: Vector3, destination: Vector3, title: String, hint: String, can_interact: bool) -> void:
	camera = view
	# Targets include ground markers and the raised office window.
	anchor = destination + Vector3.UP * maxf(0.0, 1.4 - destination.y)
	var distance := feet.distance_to(Vector3(destination.x, 0, destination.z))
	var decimeters := roundi(distance * 10)
	if decimeters != last_distance:
		last_distance = decimeters
		$Distance.text = "%.1f m" % (decimeters / 10.0)
	var instruction := "Tap Interact" if can_interact else hint
	if not visible or $Title.text != title or in_reach != can_interact or $Hint.text != instruction:
		in_reach = can_interact
		$Title.text = title
		$Hint.text = instruction
		show()
		_place()


func _process(_delta: float) -> void:
	if visible and camera != null:
		_place()


func _place() -> void:
	var screen := get_viewport_rect().size
	var local := camera.to_local(anchor)
	var behind := local.z >= -0.01
	var point := Vector2(screen.x if local.x >= 0 else 0.0, screen.y * 0.46)
	if not behind:
		point = camera.unproject_position(anchor)
	var margin := 27.0
	var left := point.x < margin or (behind and local.x < 0)
	var right := point.x > screen.x - margin or (behind and local.x >= 0)
	var min_x := margin if left else 9.0
	var max_x := screen.x - size.x - (margin if right else 9.0)
	var x := clampf(point.x - size.x * 0.5, min_x, max_x)
	var y := screen.y * 0.4 if left or right else point.y - size.y - 34.0
	if in_reach and not (left or right):
		y = minf(y, 16.0)
	var top := 28.0 if point.y < 48 else 12.0
	var bottom := screen.y - size.y - 96.0
	if guide.is_visible_in_tree() and x < guide.get_global_rect().end.x + 8:
		top = guide.get_global_rect().end.y + 9
		if top > bottom:
			x = minf(max_x, guide.get_global_rect().end.x + 8)
			top = 32.0
	position = Vector2(x, clampf(y, top, bottom)).round()
	if left or right:
		arrow.position = Vector2(-11 if left else size.x + 11, size.y * 0.5)
		arrow.rotation = PI / 2 if left else -PI / 2
	else:
		var above := point.y < position.y + size.y * 0.5
		arrow.position = Vector2(clampf(point.x - position.x, 32, size.x - 22), -10 if above else size.y + 10)
		arrow.rotation = PI if above else 0.0
