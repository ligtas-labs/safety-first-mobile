extends Control

signal worksheet_requested(review_initial: bool)
signal submit_requested
signal confirmed
signal close_requested

var stage := "initial"
var mode := "overview"
var confirming_empty_reassessment := false

func _ready() -> void:
	%Open.pressed.connect(func() -> void: worksheet_requested.emit(false))
	%ReviewInitial.pressed.connect(func() -> void: worksheet_requested.emit(stage != "initial"))
	%Submit.pressed.connect(func() -> void: submit_requested.emit())
	%Confirm.pressed.connect(func() -> void: confirmed.emit())
	%Cancel.pressed.connect(func() -> void: close_requested.emit())
	%Resume.pressed.connect(func() -> void: close_requested.emit())
	resized.connect(_layout)
	%Content.minimum_size_changed.connect(_layout)
	_layout()

func open(current_stage: String, message: String = "") -> void:
	stage = current_stage
	mode = "overview"
	%Heading.text = "Assessment"
	%Status.hide()
	%InitialLabel.text = "Assessment · In progress" if stage == "initial" else "Initial assessment · Submitted"
	%ReassessmentLabel.text = "Reassessment · " + ("Submitted" if stage == "complete" else "In progress")
	%Message.text = message
	%Message.visible = not message.is_empty()
	%InitialBlock.show()
	%ReassessmentBlock.visible = stage != "initial"
	%Open.text = "Open worksheet" if stage == "initial" else ("Review reassessment" if stage == "complete" else "Open reassessment")
	%ReviewInitial.text = "Open worksheet" if stage == "initial" else "Review initial assessment"
	%Submit.visible = stage != "complete"
	%Submit.text = "Submit assessment" if stage == "initial" else "Submit reassessment"
	%Confirm.hide()
	%Cancel.hide()
	%Resume.show()
	%Resume.text = "Resume activity"
	show()
	_layout()
	%ReviewInitial.grab_focus()

func show_confirmation(empty_reassessment := false, priority := PackedStringArray()) -> void:
	confirming_empty_reassessment = empty_reassessment
	mode = "confirmation"
	%Heading.text = "Submit assessment?"
	%Message.text = "Submitting locks these answers. You can review them afterwards, but you cannot edit them."
	%Confirm.text = "Finish" if empty_reassessment else "Submit"
	%Cancel.text = "Keep looking" if empty_reassessment else "Cancel"
	if empty_reassessment:
		%Heading.text = "Finish reassessment with no hazards recorded?"
		%Message.text = "You can keep looking or finish the attempt."
	elif priority.size() > 1:
		%Heading.text = "Confirm priority and submit?"
		%Message.text = "Highest to lowest priority\n%s\nSubmitting locks this order and your answers." % " → ".join(priority)
		%Confirm.text = "Confirm order and submit"
	%Message.show()
	for control in [%InitialBlock, %ReassessmentBlock, %Submit, %Resume]: control.hide()
	%Confirm.show()
	%Cancel.show()
	%Cancel.grab_focus()
	_layout.call_deferred()

func show_transition(instructions: String) -> void:
	open("reassessment")
	mode = "transition"
	%Heading.text = "Conditions have changed"
	%Message.text = instructions
	%Message.show()
	for control in [%InitialBlock, %ReassessmentBlock, %Submit]: control.hide()
	%Resume.text = "Continue activity"
	%Resume.grab_focus()
	_layout.call_deferred()

func show_notice(title: String, message: String) -> void:
	mode = "notice"
	%Heading.text = title
	%Message.text = message
	%Message.show()
	for control in [%InitialBlock, %ReassessmentBlock, %Submit, %Confirm, %Cancel]: control.hide()
	%Resume.text = "Resume activity"
	%Resume.show()
	%Resume.grab_focus()
	_layout.call_deferred()

func _layout() -> void:
	%Footer.visible = %Resume.visible or %Submit.visible
	var footer_height: float = %Footer.get_combined_minimum_size().y + 6 if %Footer.visible else 0
	var desired_height: float = %Content.get_combined_minimum_size().y + footer_height + 20
	var card_size := Vector2(minf(440, size.x - 24), minf(desired_height, size.y - 24))
	%Card.size = card_size
	%Card.position = (size - card_size) / 2
	var focused := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused) and %Content.is_ancestor_of(focused):
		$Card/Body/Scroll.ensure_control_visible.call_deferred(focused)

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_requested.emit()
