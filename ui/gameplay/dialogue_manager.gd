@tool
extends Control
## One editable cue per camera shot. Preview either translation in the Inspector.

@export var intro: Array[SiteDialogueLine]
@export var fire: Array[SiteDialogueLine]
@export var earthquake: Array[SiteDialogueLine]
@export_group("Preview")
@export_enum("intro", "fire", "earthquake") var sequence := "fire"
@export_range(1, 20) var shot := 1
@export var preview_filipino := false
@export_tool_button("Preview line", "Play") var preview := _preview
@export_tool_button("Stop voice", "Stop") var stop := stop_line


func _preview() -> void:
	play_line(sequence, shot - 1)


func play_line(tag: String, index: int) -> float:
	stop_line()
	var lines: Array = {"intro": intro, "fire": fire, "earthquake": earthquake}.get(tag, [])
	if index < 0 or index >= lines.size() or lines[index] == null:
		return 0
	var line: SiteDialogueLine = lines[index]
	var local := preview_filipino
	if not Engine.is_editor_hint():
		local = get_node("/root/SettingsManager").caption_language == "fil"
	$DialogueBox/ShotTitle.text = line.speaker
	$DialogueBox/DialogueLabel.text = line.filipino if local and not line.filipino.is_empty() else line.english
	if line.voice == null:
		return line.seconds
	$Voice.volume_db = line.voice_gain
	$Voice.stream = line.voice
	if DisplayServer.get_name() != "headless":
		$Voice.play()
	return maxf(line.seconds, line.voice.get_length() + line.pause_after)


func stop_line() -> void:
	$Voice.stop()
	$DialogueBox/ShotTitle.text = ""
	$DialogueBox/DialogueLabel.text = ""
