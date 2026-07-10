extends GutTest
## Unit tests for [C3Recorder]. Uses [FakeAudioInput] in place of the real
## [AudioServer]-backed [C3Recorder.AudioInput] so recording can be driven
## deterministically without a microphone.

var _recorder: C3Recorder
var _audio: FakeAudioInput


## Records calls and returns canned data instead of touching [AudioServer].
@warning_ignore("missing_tool")
class FakeAudioInput extends C3Recorder.AudioInput:
	var active := false
	var activate_calls := 0
	var activate_error := OK
	var mix_rate := 44100.0
	var frames: PackedVector2Array = PackedVector2Array()

	func set_active(is_active: bool) -> Error:
		activate_calls += 1
		if is_active and activate_error != OK:
			return activate_error
		active = is_active
		return OK

	func get_frames_available() -> int:
		return frames.size()

	func get_frames(count: int) -> PackedVector2Array:
		var result := frames.slice(0, count)
		frames = frames.slice(count)
		return result

	func get_mix_rate() -> float:
		return mix_rate


func before_each() -> void:
	_recorder = add_child_autofree(C3Recorder.new())
	_audio = FakeAudioInput.new()
	_recorder._audio_input = _audio


func test_initial_state_has_no_recording() -> void:
	assert_null(_recorder.recording)
	assert_false(_recorder.is_recording())


func test_request_microphone_access_activates_then_deactivates_input() -> void:
	var err := _recorder.request_microphone_access()
	assert_eq(err, OK)
	assert_eq(_audio.activate_calls, 2)
	assert_false(_audio.active)
	assert_false(_recorder.is_recording())


func test_request_microphone_access_propagates_activation_error() -> void:
	_audio.activate_error = ERR_UNAVAILABLE
	var err := _recorder.request_microphone_access()
	assert_eq(err, ERR_UNAVAILABLE)
	assert_eq(_audio.activate_calls, 1)


func test_start_recording_activates_input_and_sets_recording_flag() -> void:
	var err := _recorder.start_recording()
	assert_eq(err, OK)
	assert_true(_audio.active)
	assert_true(_recorder.is_recording())


func test_start_recording_twice_only_activates_once() -> void:
	_recorder.start_recording()
	_recorder.start_recording()
	assert_eq(_audio.activate_calls, 1)


func test_start_recording_propagates_activation_error() -> void:
	_audio.activate_error = ERR_UNAVAILABLE
	var err := _recorder.start_recording()
	assert_eq(err, ERR_UNAVAILABLE)
	assert_false(_recorder.is_recording())


func test_process_appends_available_frames_while_recording() -> void:
	_recorder.start_recording()
	_audio.frames = PackedVector2Array([Vector2(0.5, 0.5), Vector2(-0.25, -0.25)])
	_recorder._process(0.0)
	var wav := _recorder.stop_recording()
	assert_not_null(wav)
	assert_eq(wav.data.size(), 2 * 2)


func test_process_does_nothing_when_not_recording() -> void:
	_audio.frames = PackedVector2Array([Vector2(1.0, 1.0)])
	_recorder._process(0.0)
	assert_eq(_audio.frames.size(), 1)


func test_stop_recording_when_not_recording_returns_current_recording() -> void:
	var result := _recorder.stop_recording()
	assert_null(result)
	assert_eq(_audio.activate_calls, 0)


func test_stop_recording_drains_remaining_buffered_frames() -> void:
	_recorder.start_recording()
	_audio.frames = PackedVector2Array([Vector2(0.5, 0.5)])
	var wav := _recorder.stop_recording()
	assert_not_null(wav)
	assert_eq(wav.data.size(), 2)


func test_stop_recording_deactivates_input() -> void:
	_recorder.start_recording()
	_recorder.stop_recording()
	assert_false(_audio.active)


func test_stop_recording_with_no_samples_returns_null() -> void:
	_recorder.start_recording()
	var wav := _recorder.stop_recording()
	assert_null(wav)
	assert_null(_recorder.recording)


func test_stop_recording_emits_recording_finished_signal() -> void:
	watch_signals(_recorder)
	_recorder.start_recording()
	_audio.frames = PackedVector2Array([Vector2(0.5, 0.5)])
	var wav := _recorder.stop_recording()
	assert_signal_emitted_with_parameters(_recorder, "recording_finished", [wav])


func test_stop_recording_updates_public_recording_property() -> void:
	_recorder.start_recording()
	_audio.frames = PackedVector2Array([Vector2(0.5, 0.5)])
	var wav := _recorder.stop_recording()
	assert_eq(_recorder.recording, wav)


func test_to_wav_encodes_format_and_mix_rate() -> void:
	_audio.mix_rate = 48000.0
	var wav := _recorder._to_wav(PackedFloat32Array([0.0]))
	assert_eq(wav.format, AudioStreamWAV.FORMAT_16_BITS)
	assert_eq(wav.mix_rate, 48000)
	assert_false(wav.stereo)


func test_to_wav_encodes_sample_values() -> void:
	var wav := _recorder._to_wav(PackedFloat32Array([0.0, 1.0, -1.0]))
	assert_eq(wav.data.decode_s16(0), 0)
	assert_eq(wav.data.decode_s16(2), 32767)
	assert_eq(wav.data.decode_s16(4), -32767)


func test_to_wav_clamps_out_of_range_samples() -> void:
	var wav := _recorder._to_wav(PackedFloat32Array([2.0, -2.0]))
	assert_eq(wav.data.decode_s16(0), 32767)
	assert_eq(wav.data.decode_s16(2), -32767)


func test_play_does_nothing_without_a_recording() -> void:
	var target: AudioStreamPlayer = add_child_autofree(AudioStreamPlayer.new())
	_recorder.play(target)
	assert_null(target.stream)
	assert_false(target.playing)


func test_play_uses_provided_target() -> void:
	_recorder.recording = _recorder._to_wav(PackedFloat32Array([0.0]))
	var target: AudioStreamPlayer = add_child_autofree(AudioStreamPlayer.new())
	_recorder.play(target)
	assert_eq(target.stream, _recorder.recording)
	assert_true(target.playing)


func test_play_lazily_creates_and_reuses_default_player() -> void:
	_recorder.recording = _recorder._to_wav(PackedFloat32Array([0.0]))
	_recorder.play()
	var default_player := _recorder._get_default_player()
	assert_eq(default_player.get_parent(), _recorder)
	_recorder.play()
	assert_eq(_recorder._get_default_player(), default_player)


func test_configuration_warnings_empty_when_input_enabled() -> void:
	ProjectSettings.set_setting("audio/driver/enable_input", true)
	assert_eq(_recorder._get_configuration_warnings().size(), 0)


func test_configuration_warnings_flagged_when_input_disabled() -> void:
	var original: bool = ProjectSettings.get_setting("audio/driver/enable_input", false)
	ProjectSettings.set_setting("audio/driver/enable_input", false)
	assert_eq(_recorder._get_configuration_warnings().size(), 1)
	ProjectSettings.set_setting("audio/driver/enable_input", original)
