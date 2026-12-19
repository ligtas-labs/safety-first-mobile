class_name ConditionsManager
extends Node
## Reusable Day-Time & Weather Condition controller.
## Supports Morning, Afternoon, Evening (Night/Dusk), and Rainy conditions.
## Rule: Rainy weather spawns slippery-floor + wet-wiring hazards and disables
## extra Fire/Earthquake evacuation events (rain does not require site evacuation).

signal condition_changed(condition_id: String, preset: SiteConditionConfig)

var presets: Dictionary = {}   # String -> SiteConditionConfig
var current_id: String = "afternoon"


func _init() -> void:
	_register_default_presets()


func _register_default_presets() -> void:
	register_preset(_make("morning", "Morning", Vector3(-29, 61, 0), Color("ffd49a"), 0.78, 0.85, 0.009, Color("c5d1d9"), 0.46, 0.0, false, false, true))
	register_preset(_make("afternoon", "Afternoon", Vector3(-47, -35, 0), Color("fff3d9"), 0.68, 1.0, 0.005, Color("c5d1d9"), 0.46, 0.0, false, false, true))
	register_preset(_make("rainy", "Rainy", Vector3(-68, 12, 0), Color("cee1f2"), 0.22, 0.42, 0.015, Color("c5d1d9"), 0.46, 0.75, true, true, false))
	register_preset(_make("evening", "Night / Dusk", Vector3(-12, -65, 0), Color("ff995c"), 0.28, 0.22, 0.013, Color("635779"), 0.29, 0.31, false, true, true))


static func _make(
	id: String, label: String, angle: Vector3, sun_col: Color, sun_e: float,
	sky_e: float, fog_d: float, fog_col: Color, amb_e: float, fog_sky: float,
	rainy: bool, lights: bool, events_ok: bool
) -> SiteConditionConfig:
	var cfg := SiteConditionConfig.new()
	cfg.condition_id = id
	cfg.display_name = label
	cfg.sun_angle = angle
	cfg.sun_color = sun_col
	cfg.sun_energy = sun_e
	cfg.sky_energy = sky_e
	cfg.fog_density = fog_d
	cfg.fog_color = fog_col
	cfg.ambient_energy = amb_e
	cfg.fog_sky_affect = fog_sky
	cfg.is_rainy = rainy
	cfg.enable_floodlights = lights
	cfg.allow_special_events = events_ok
	return cfg


func register_preset(cfg: SiteConditionConfig) -> void:
	if cfg != null and not cfg.condition_id.is_empty():
		presets[cfg.condition_id] = cfg


func get_preset(condition_id: String) -> SiteConditionConfig:
	if presets.has(condition_id):
		return presets[condition_id] as SiteConditionConfig
	return presets["afternoon"] as SiteConditionConfig


func is_rainy(condition_id: String = "") -> bool:
	var key := current_id if condition_id.is_empty() else condition_id
	return get_preset(key).is_rainy


func allows_special_events(condition_id: String = "") -> bool:
	var key := current_id if condition_id.is_empty() else condition_id
	return get_preset(key).allow_special_events


func apply_to_scene(
	condition_id: String,
	sun: DirectionalLight3D,
	sky_env: WorldEnvironment,
	ground_mat: ShaderMaterial,
	rain_particles: Node3D,
	floodlights: Node3D
) -> SiteConditionConfig:
	var preset := get_preset(condition_id)
	current_id = preset.condition_id
	if sun != null:
		sun.rotation_degrees = preset.sun_angle
		sun.light_color = preset.sun_color
		sun.light_energy = preset.sun_energy
		sun.shadow_enabled = not preset.is_rainy and not (current_id == "evening" and OS.has_feature("android"))
	if sky_env != null and sky_env.environment != null:
		var env := sky_env.environment
		env.fog_density = preset.fog_density
		env.fog_light_color = preset.fog_color
		env.ambient_light_energy = preset.ambient_energy
		env.background_energy_multiplier = preset.sky_energy
		env.fog_sky_affect = preset.fog_sky_affect
	if ground_mat != null:
		ground_mat.set_shader_parameter("rain", 1.0 if preset.is_rainy else 0.0)
	if rain_particles != null:
		rain_particles.visible = preset.is_rainy
		if "emitting" in rain_particles:
			rain_particles.emitting = preset.is_rainy
	if floodlights != null:
		floodlights.visible = preset.enable_floodlights
	condition_changed.emit(current_id, preset)
	return preset
