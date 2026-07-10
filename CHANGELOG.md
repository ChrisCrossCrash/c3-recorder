# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2026-07-10

### Added

- `C3Recorder` node for recording microphone input to an `AudioStreamWAV`, using `AudioServer`'s direct input API so it works on Web exports (unlike the built-in `AudioStreamMicrophone` + `AudioEffectRecord` approach, see [godotengine/godot#102316](https://github.com/godotengine/godot/issues/102316)).
- `C3Recorder.request_microphone_access()` to trigger the browser's microphone permission prompt (on Web exports) ahead of the first recording, e.g. on scene load.
- `recorder_demo` example scene demonstrating hold-to-record, playback, and error handling.

[0.1.0]: https://github.com/ChrisCrossCrash/c3-recorder/releases/tag/v0.1.0
