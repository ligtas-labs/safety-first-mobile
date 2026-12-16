@tool
class_name SiteDialogueLine
extends Resource

@export var speaker := "Site officer"
@export_multiline var english := ""
@export_multiline var filipino := ""
@export var voice: AudioStream
@export_range(0.5, 15, 0.1) var seconds := 3.0
