extends Control
## Demonstrates the reusable C3Recorder node: a self-contained microphone
## recorder that works on Web exports without any audio bus setup.

@onready var play_button: Button = $UI/PlayButton
@onready var status_label: Label = $UI/StatusLabel
@onready var recorder: C3Recorder = $C3Recorder


func _ready() -> void:
	recorder.recording_finished.connect(_on_recording_finished)
	recorder.request_microphone_access()


func _on_record_button_button_down() -> void:
	var err := recorder.start_recording()
	if err != OK:
		status_label.text = "Could not access the microphone."
		return
	status_label.text = "Recording..."


func _on_record_button_button_up() -> void:
	recorder.stop_recording()


func _on_recording_finished(stream: AudioStreamWAV) -> void:
	if stream == null:
		play_button.disabled = true
		status_label.text = "Nothing was recorded."
		return
	play_button.disabled = false
	status_label.text = "Recorded %.2f s." % stream.get_length()


func _on_play_button_pressed() -> void:
	recorder.play()
