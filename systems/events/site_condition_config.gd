class_name SiteConditionConfig
extends Resource
## Reusable time-of-day / weather condition preset for site environments.
## Special events (Fire / Earthquake) are automatically suppressed on rainy conditions
## where wet hazards (slippery floors + sparking wet wiring) apply instead.

@export var condition_id: String = "afternoon"
@export var display_name: String = "Afternoon"
@export var sun_angle: Vector3 = Vector3(-47, -35, 0)
@export var sun_color: Color = Color("fff3d9")
@export var sun_energy: float = 0.68
@export var sky_energy: float = 1.0
@export var fog_density: float = 0.005
@export var fog_color: Color = Color("c5d1d9")
@export var ambient_energy: float = 0.46
@export var fog_sky_affect: float = 0.0
@export var is_rainy: bool = false
@export var enable_floodlights: bool = false
@export var allow_special_events: bool = true
