# C3Recorder

A drop-in Godot 4 node that reduces microphone recording to a few method calls: `start_recording()`, `stop_recording()`, `play()`. No `AudioStreamMicrophone`, no recording bus, no `AudioEffectRecord` — just an `AudioStreamWAV` handed back to you, ready to play, save, or upload. It also happens to work reliably on Web exports, where the documented Godot approach does not.

## Why C3Recorder?

Godot's built-in recording path — wire an `AudioStreamMicrophone` into an `AudioStreamPlayer`, route that through a bus, capture it with an `AudioEffectRecord`, call `get_recording()` — asks you to assemble four pieces of scene/bus setup just to get a `WAV` out of the microphone. `C3Recorder` collapses that into one node with a start/stop/play API, reading frames directly from `AudioServer`'s input API (`get_input_frames()`, added in Godot 4.6) instead of routing audio through the bus/effect system.

That simpler path also sidesteps a real problem with the built-in approach: it breaks on Web exports.

- Web builds default `AudioStreamPlayer` to Sample playback, and a live microphone stream can't be pre-rendered, so the mic player logs a warning and produces nothing.
- Even forced into Stream playback, `AudioEffectRecord`'s internal buffer never fills on the Web audio driver (this is a still-open Godot engine bug, [godotengine/godot#102316](https://github.com/godotengine/godot/issues/102316)), so `get_recording()` returns `null`.

`C3Recorder` avoids both failure modes and behaves the same way on desktop and Web.

## Requirements

- Godot 4.6 or later (needs `AudioServer.get_input_frames()`).
- Project setting `audio/driver/enable_input` set to `true`.
- For Web exports, project setting `audio/driver/mix_rate.web` set to `0` (the default), so the browser picks its own native sample rate instead of a fixed rate that may not match the microphone's hardware rate (a mismatch can cause the browser to silently deliver empty audio).
- HTTPS (or `localhost`) for Web exports — browsers only expose microphone access in a secure context.

`C3Recorder` checks the `enable_input` setting via `_get_configuration_warnings()`, so a misconfigured project shows a warning on the node in the editor's Scene dock.

## Installation

Copy the `c3-recorder` folder into your project (e.g. as `addons/c3-recorder`, or anywhere else you keep third-party code), then add a `C3Recorder` node to your scene — either by instancing `c3-recorder/c3_recorder.tscn` or by adding an empty `Node` and attaching `c3_recorder.gd`.

## Quick start

```gdscript
@onready var recorder: C3Recorder = $C3Recorder

func _on_record_button_button_down() -> void:
	var err := recorder.start_recording()
	if err != OK:
		push_error("Could not access the microphone: " + error_string(err))

func _on_record_button_button_up() -> void:
	var stream := recorder.stop_recording()
	if stream == null:
		return
	print("Recorded %.2f s" % stream.get_length())
	recorder.play()  # Play it back on an internally managed AudioStreamPlayer.
```

`recorder.recording` holds the most recently completed take (also emitted via the `recording_finished` signal), ready to hand off to anything that accepts an `AudioStream` — playback, upload for transcription, saving to disk, etc.

## API

- `start_recording() -> Error` — activates the input device and begins capturing. Returns a non-`OK` error if the device could not be activated (e.g. microphone permission was denied).
- `stop_recording() -> AudioStreamWAV` — stops capturing and returns the finished recording, or `null` if nothing was captured. Also emitted via `recording_finished`.
- `is_recording() -> bool`
- `play(target: AudioStreamPlayer = null) -> void` — plays `recording` on `target`, or on an internally managed `AudioStreamPlayer` if none is given.
- `recording: AudioStreamWAV` — the most recently completed recording.
- `recording_finished(stream: AudioStreamWAV)` — signal emitted when a recording finishes.

## Examples

- [`examples/recorder_demo/recorder_demo.gd`](examples/recorder_demo/recorder_demo.gd) — hold a button to record, release to stop, then play the recording back
