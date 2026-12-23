extends "res://content/shared/hazards/weather/slippery_puddle.gd"
## Rainy-weather sparking wet electrical outlet / exposed cable hazard.
## Emits periodic blue-white electric sparks + flickering arc light while active.

@onready var sparks: CPUParticles3D = $Sparks
@onready var arc_light: OmniLight3D = $ArcLight
var _t := 0.0


func _process(delta: float) -> void:
	super(delta)
	if not visible:
		return
	_t += delta
	var pulse := sin(_t * 23.0) * sin(_t * 11.3)
	if arc_light != null:
		arc_light.light_energy = 2.4 if pulse > 0.55 else 0.12
	if sparks != null:
		sparks.emitting = visible
