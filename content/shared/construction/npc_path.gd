@tool
class_name NpcPath3D
extends Path3D
## Editable 3D NPC walk / evacuation path with visible guide line in Godot Editor
## and optional runtime debug visibility (toggle in Dev Debugger -> "Show NPC Paths").

@export var path_color: Color = Color(0.18, 0.86, 0.98, 0.92):
	set(value):
		path_color = value
		_rebuild_visual()

@export var line_height_offset: float = 0.14:
	set(value):
		line_height_offset = value
		_rebuild_visual()

@export var show_in_game: bool = false:
	set(value):
		show_in_game = value
		_update_visibility()

var _line_mesh_node: MeshInstance3D
var _line_mat: StandardMaterial3D


func _ready() -> void:
	if not curve_changed.is_connected(_rebuild_visual):
		curve_changed.connect(_rebuild_visual)
	_ensure_visual()
	_rebuild_visual()
	_update_visibility()


func set_debug_visible(enabled: bool) -> void:
	show_in_game = enabled


func get_world_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	if curve == null:
		return pts
	for i in curve.point_count:
		pts.append(to_global(curve.get_point_position(i)))
	return pts


func _ensure_visual() -> void:
	if _line_mesh_node != null and is_instance_valid(_line_mesh_node):
		return
	_line_mesh_node = get_node_or_null("_PathPreviewLine") as MeshInstance3D
	if _line_mesh_node == null:
		_line_mesh_node = MeshInstance3D.new()
		_line_mesh_node.name = "_PathPreviewLine"
		_line_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_line_mesh_node)
	_line_mat = StandardMaterial3D.new()
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_mat.albedo_color = path_color
	_line_mat.no_depth_test = false
	_line_mesh_node.material_override = _line_mat


func _update_visibility() -> void:
	if _line_mesh_node != null and is_instance_valid(_line_mesh_node):
		_line_mesh_node.visible = Engine.is_editor_hint() or show_in_game


func _rebuild_visual() -> void:
	if not is_inside_tree():
		return
	_ensure_visual()
	if _line_mat != null:
		_line_mat.albedo_color = path_color
	if curve == null or curve.point_count < 2:
		_line_mesh_node.mesh = null
		return
	var im := ImmediateMesh.new()
	var offset := Vector3(0.0, line_height_offset, 0.0)
	# Draw main continuous path line
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _line_mat)
	for i in curve.point_count:
		im.surface_add_vertex(curve.get_point_position(i) + offset)
	im.surface_end()
	# Draw vertical waypoint tick posts + little directional chevrons at each point
	im.surface_begin(Mesh.PRIMITIVE_LINES, _line_mat)
	for i in curve.point_count:
		var p: Vector3 = curve.get_point_position(i)
		im.surface_add_vertex(p)
		im.surface_add_vertex(p + Vector3(0.0, 0.52, 0.0))
		if i < curve.point_count - 1:
			var nxt: Vector3 = curve.get_point_position(i + 1)
			var mid: Vector3 = p.lerp(nxt, 0.5) + offset
			var dir: Vector3 = (nxt - p)
			dir.y = 0.0
			if dir.length() > 0.05:
				dir = dir.normalized()
				var side := Vector3(-dir.z, 0.0, dir.x) * 0.22
				var tip := mid + dir * 0.26
				im.surface_add_vertex(tip)
				im.surface_add_vertex(mid - dir * 0.14 + side)
				im.surface_add_vertex(tip)
				im.surface_add_vertex(mid - dir * 0.14 - side)
	im.surface_end()
	_line_mesh_node.mesh = im
	_update_visibility()
