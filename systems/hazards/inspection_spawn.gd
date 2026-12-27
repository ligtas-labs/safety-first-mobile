@tool
extends Marker3D
## Move this marker under Site/HazardSpawns. One allowed variant can occupy it per attempt.
## Copy exact variant keys from this level's variants dictionary. An empty list disables this point.
@export var allowed_variants: PackedStringArray
