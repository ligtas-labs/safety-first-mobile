extends Node3D
## Tools follow the two-link arm while the worker is at the bench.
@export var welding := false
@onready var worker := get_parent()
@onready var skeleton: Skeleton3D = $"../Model/CrewRig/Skeleton3D"
var clock := 0.0
var working := false
var last_beat := -1

func _ready() -> void:
	_basis_cache()
	hide()


var bones: Dictionary = {}
func _basis_cache() -> void:
	for side in [".R", ".L"]:
		for part in ["UpperArm", "Forearm", "Hand"]:
			bones[part + side] = skeleton.find_bone(part + side)


func _aim(side: String, goal: Vector3) -> void:
	var upper: int = bones["UpperArm" + side]
	var fore: int = bones["Forearm" + side]
	var hand: int = bones["Hand" + side]
	var shoulder := skeleton.get_bone_global_rest(upper).origin
	var a := skeleton.get_bone_rest(fore).origin
	var b := skeleton.get_bone_rest(hand).origin
	var reach := goal - shoulder
	var d := clampf(reach.length(), 0.12, a.length() + b.length() - 0.001)
	var along := (a.length_squared() - b.length_squared() + d*d) / (2*d)
	var bend := Vector3(-0.45 if side == ".R" else 0.45, -1, -0.4)
	var axis := reach.normalized()
	var elbow := shoulder + axis*along + bend.slide(axis).normalized()*sqrt(maxf(0, a.length_squared()-along*along))
	for index in [upper, fore]:
		var pose := skeleton.get_bone_global_rest(index)
		var rest_vector := pose.basis * (a if index == upper else b)
		var desired := elbow-shoulder if index == upper else shoulder+axis*d-elbow
		pose.basis = Basis(Quaternion(rest_vector.normalized(), desired.normalized())) * pose.basis
		pose.origin = shoulder if index == upper else elbow
		skeleton.set_bone_global_pose(index, pose)


func _process(delta: float) -> void:
	var active: bool = worker.state == "idle" and worker.is_visible_in_tree()
	if active != working:
		working = active
		visible = active
		if active:
			worker.animator.stop()
			skeleton.reset_bone_poses()
			$Hammer.visible = not welding
			$Torch.visible = welding
			$Shield.visible = welding
		else:
			$Sound.stop()
	if not working: return
	clock += delta
	var period := 2.8 if welding else 0.66
	var beat := int(clock / period)
	var phase := fmod(clock, period) / period
	var lift := pow(sin(phase * PI), 2.0) if beat % 5 != 4 else 0.0
	var grip := Vector3(-0.2, 1.065 + lift*0.28, 0.32)
	if welding: grip = Vector3(-0.24 + 0.18*sin(clock*2.0), 1.16, 0.38)
	_aim(".R", grip)
	_aim(".L", Vector3(0.23, 1.04, 0.36))
	var tool: Node3D = $Torch if welding else $Hammer
	tool.global_position = skeleton.to_global(skeleton.get_bone_global_pose(bones["Hand.R"]).origin)
	tool.rotation.x = 0.0 if welding else -lift * 0.85
	$Spark.visible = welding and phase < 0.65
	$Spark.position = grip + Vector3(0, -0.15, 0.24)
	$Spark.scale = Vector3.ONE * (0.85 + 0.15*sin(clock*23))
	if beat != last_beat:
		last_beat = beat
		if (welding or beat % 5 != 4) and DisplayServer.get_name() != "headless":
			$Sound.pitch_scale = 0.98 + sin(beat*2.1)*0.04
			$Sound.play()
