extends StaticBody3D
## Realistic construction wood-plank & flammable-material fire source.
## Grows organically up to a bounded limit, chars & collapses planks if neglected,
## and shrinks cleanly in real time as the trainee sweeps foam over the base.

signal extinguished
signal material_collapsed

@onready var flames_root: Node3D = $Flames
@onready var glow: OmniLight3D = $Glow
@onready var smoke: CPUParticles3D = $Smoke
@onready var sparks: CPUParticles3D = $Sparks
@onready var top_plank: MeshInstance3D = $Planks/TopPlank
@onready var mid_plank: MeshInstance3D = $Planks/MidPlank
@onready var bot_plank: MeshInstance3D = $Planks/BotPlank

var intensity := 0.95       # 0.0 (extinguished) .. 1.65 (bounded peak)
var burn_damage := 0.0      # 0.0 (fresh pine) .. 1.0 (charred/collapsed)
var is_extinguished := false
var _collapsed := false
var _flicker_t := 0.0
var _plank_mat: StandardMaterial3D
var _flame_mat: ShaderMaterial
var _collapse_tween: Tween


func _ready() -> void:
	if bot_plank != null and bot_plank.mesh != null:
		var base_mat: Material = bot_plank.get_active_material(0)
		if base_mat is StandardMaterial3D:
			_plank_mat = base_mat.duplicate() as StandardMaterial3D
			for p in [bot_plank, mid_plank, top_plank]:
				if p != null:
					p.material_override = _plank_mat
	for child in flames_root.get_children():
		if child is MeshInstance3D:
			if _flame_mat == null:
				var sm: Material = child.get_active_material(0)
				if sm is ShaderMaterial:
					_flame_mat = sm.duplicate() as ShaderMaterial
			if _flame_mat != null:
				child.material_override = _flame_mat
	reset_fire()


func reset_fire() -> void:
	if _collapse_tween != null and _collapse_tween.is_valid():
		_collapse_tween.kill()
		_collapse_tween = null
	intensity = 0.95
	burn_damage = 0.0
	is_extinguished = false
	_collapsed = false
	if top_plank != null:
		top_plank.position = Vector3(0.06, 0.24, -0.02)
		top_plank.rotation_degrees = Vector3(0.0, 14.0, 2.0)
	if mid_plank != null:
		mid_plank.position = Vector3(-0.04, 0.14, 0.03)
		mid_plank.rotation_degrees = Vector3(0.0, -8.0, 0.0)
	if _plank_mat != null:
		_plank_mat.albedo_color = Color(0.66, 0.44, 0.22, 1.0)
	if smoke != null:
		smoke.emitting = true
	if sparks != null:
		sparks.emitting = true
	flames_root.visible = true
	glow.visible = true
	_sync_visuals()


func apply_extinguish(amount: float) -> bool:
	if is_extinguished:
		return true
	intensity = maxf(0.0, intensity - amount)
	_sync_visuals()
	if intensity <= 0.06:
		is_extinguished = true
		intensity = 0.0
		flames_root.visible = false
		glow.visible = false
		if sparks != null:
			sparks.emitting = false
		if smoke != null:
			smoke.emitting = false
		extinguished.emit()
		return true
	return false


func _process(delta: float) -> void:
	if not visible or is_extinguished:
		return
	_flicker_t += delta
	# Uncontrolled growth up to bounded max intensity (1.65)
	intensity = minf(1.65, intensity + delta * 0.022)
	# Char & weaken wood planks over time if trainee delays response
	burn_damage = minf(1.0, burn_damage + delta * 0.014 * intensity)
	if not _collapsed and burn_damage >= 0.65:
		_collapsed = true
		if top_plank != null:
			_collapse_tween = create_tween().set_parallel(true)
			_collapse_tween.tween_property(top_plank, "position", Vector3(0.32, 0.07, 0.18), 0.45)
			_collapse_tween.tween_property(top_plank, "rotation_degrees", Vector3(14.0, 34.0, -24.0), 0.45)
		material_collapsed.emit()
	_sync_visuals()


func _sync_visuals() -> void:
	var scale_f := clampf(intensity, 0.05, 1.65)
	if flames_root != null:
		flames_root.scale = Vector3(0.85 + 0.35 * scale_f, 0.72 + 0.52 * scale_f, 0.85 + 0.35 * scale_f)
	if _flame_mat != null:
		# Keep the last flame visible until the sweep that puts it out.
		_flame_mat.set_shader_parameter("intensity", maxf(0.48, scale_f))
	if glow != null:
		var pulse := 1.0 + 0.16 * sin(_flicker_t * 14.0)
		glow.light_energy = 2.6 * scale_f * pulse
		glow.omni_range = 6.0 + 2.5 * scale_f
	if _plank_mat != null:
		var fresh := Color(0.66, 0.44, 0.22, 1.0)
		var charred := Color(0.11, 0.09, 0.08, 1.0)
		_plank_mat.albedo_color = fresh.lerp(charred, burn_damage)
