@tool
class_name C3Recorder
extends Node
## Records microphone input and exposes it as an [AudioStreamWAV].
##
## Reads frames directly from [AudioServer]'s input API (Godot 4.6+) instead
## of routing an [AudioStreamMicrophone] through a bus with an
## [AudioEffectRecord], which is unreliable on Web exports
## (godotengine/godot#102316).
##
## Requires the project setting [code]audio/driver/enable_input[/code] to be
## [code]true[/code], and, for Web exports, [code]audio/driver/mix_rate.web[/code]
## set to [code]0[/code] so the browser's native sample rate is used instead
## of a fixed rate that may not match the microphone's hardware rate.

## Emitted when a recording finishes and is available on [member recording].
## [param stream] is [code]null[/code] if nothing was captured.
signal recording_finished(stream: AudioStreamWAV)

const VERSION := "v0.1.0"

## The most recently completed recording, or [code]null[/code] if none has
## finished yet.
var recording: AudioStreamWAV

var _samples: PackedFloat32Array
var _recording := false
var _player: AudioStreamPlayer
var _audio_input := AudioInput.new()


## Thin wrapper around [AudioServer]'s input API so it can be swapped for a
## test double; the default implementation just forwards to [AudioServer].
class AudioInput:
	func set_active(active: bool) -> Error:
		return AudioServer.set_input_device_active(active)

	func get_frames_available() -> int:
		return AudioServer.get_input_frames_available()

	func get_frames(frames: int) -> PackedVector2Array:
		return AudioServer.get_input_frames(frames)

	func get_mix_rate() -> float:
		return AudioServer.get_input_mix_rate()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if not ProjectSettings.get_setting("audio/driver/enable_input", false):
		warnings.append(
			"Microphone input requires the project setting "
			+ "\"audio/driver/enable_input\" to be enabled."
		)
	return warnings


func _process(_delta: float) -> void:
	if not _recording:
		return
	var available := _audio_input.get_frames_available()
	if available > 0:
		for frame in _audio_input.get_frames(available):
			_samples.append(frame.x)


## Requests microphone access without starting a recording. On Web exports,
## the browser's permission prompt only appears when the input device is
## activated, which otherwise happens on the first [method start_recording]
## call; calling this early (e.g. on scene [code]_ready[/code]) surfaces the
## prompt as soon as the page loads instead of interrupting the first
## recording.
func request_microphone_access() -> Error:
	var err := _audio_input.set_active(true)
	if err != OK:
		return err
	_audio_input.set_active(false)
	return OK


## Starts capturing microphone input. Returns an error if the input device
## could not be activated (e.g. the browser denied microphone permission).
func start_recording() -> Error:
	if _recording:
		return OK
	var err := _audio_input.set_active(true)
	if err != OK:
		return err
	_samples.clear()
	_recording = true
	set_process(true)
	return OK


## Stops capturing and returns the finished recording (also emitted via
## [signal recording_finished]). Returns [code]null[/code] if nothing was
## captured.
func stop_recording() -> AudioStreamWAV:
	if not _recording:
		return recording
	_recording = false
	set_process(false)

	# Drain any frames still buffered so the tail end of the recording isn't lost.
	var remaining := _audio_input.get_frames_available()
	if remaining > 0:
		for frame in _audio_input.get_frames(remaining):
			_samples.append(frame.x)
	_audio_input.set_active(false)

	recording = null if _samples.is_empty() else _to_wav(_samples)
	recording_finished.emit(recording)
	return recording


## Returns [code]true[/code] while actively recording.
func is_recording() -> bool:
	return _recording


## Plays back [member recording] on [param target], or on an internally
## managed [AudioStreamPlayer] if none is given. Does nothing if there is no
## recording yet.
func play(target: AudioStreamPlayer = null) -> void:
	if recording == null:
		return
	var stream_player := target if target != null else _get_default_player()
	stream_player.stream = recording
	stream_player.play()


func _get_default_player() -> AudioStreamPlayer:
	if _player == null:
		_player = AudioStreamPlayer.new()
		add_child(_player)
	return _player


func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		pcm.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(_audio_input.get_mix_rate())
	wav.stereo = false
	wav.data = pcm
	return wav
