@tool
class_name SiteDialogueLine
extends Resource

@export var speaker := "Site officer"
@export_multiline var english := ""
@export_multiline var filipino := ""
@export var voice: AudioStream
## Minimum screen time. Playback always leaves a breath after the last word.
@export_range(0.5, 15, 0.1) var seconds := 3.0
@export_range(-18, 6, 0.5, "suffix:dB") var voice_gain := 0.0
@export_range(0.2, 2.0, 0.05, "suffix:s") var pause_after := 0.35
