# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A small, single-purpose Godot 4 addon: `C3Recorder`, a drop-in node that records
microphone input to an `AudioStreamWAV`. It exists because the documented Godot
approach (`AudioStreamMicrophone` → bus → `AudioEffectRecord`) is broken on Web
exports (see [godotengine/godot#102316](https://github.com/godotengine/godot/issues/102316)).
Instead it reads frames directly from `AudioServer`'s input API
(`get_input_frames()` / `get_input_frames_available()`, added in Godot 4.6),
bypassing the bus/effect system entirely.

There is no build system, package manager, or test suite — this is GDScript run
inside the Godot editor/engine.

## Layout

- `c3-recorder/c3_recorder.gd` — the entire addon: a single `@tool` class_name
  `C3Recorder extends Node`. This is the file consumers copy into their own
  project (e.g. as `addons/c3-recorder/`).
- `c3-recorder/c3_recorder.tscn` — trivial scene wrapping the script, so users
  can instance a ready-made node instead of attaching the script manually.
- `examples/recorder_demo/` — a runnable demo scene (the project's
  `run/main_scene`) showing hold-to-record / release-to-stop / playback usage.
- `project.godot` — required project settings for microphone capture to work:
  `audio/driver/enable_input=true` and `audio/driver/mix_rate.web=0` (the
  latter lets Web exports use the browser's native sample rate instead of a
  fixed rate that can silently mismatch the mic's hardware rate).

## Architecture notes

- `C3Recorder` is a `@tool` script and implements `_get_configuration_warnings()`
  to surface a Scene-dock warning if `audio/driver/enable_input` isn't enabled
  in the consuming project — check this if editor warnings seem wrong.
- Recording loop: `start_recording()` activates the input device via
  `AudioServer.set_input_device_active(true)` and turns on `_process()`, which
  drains `AudioServer.get_input_frames_available()` each frame into a
  `PackedFloat32Array`. `stop_recording()` does one final drain (to avoid
  losing the tail end), deactivates the device, and converts samples to a
  16-bit PCM `AudioStreamWAV` via `_to_wav()`.
- Playback is handled internally: `play()` uses a caller-supplied
  `AudioStreamPlayer` or lazily creates/reuses one child `AudioStreamPlayer`
  (`_get_default_player()`).
- Public surface is intentionally small: `start_recording()`, `stop_recording()`,
  `is_recording()`, `play()`, the `recording` property, and the
  `recording_finished` signal. Keep changes to this file backward compatible
  with that API unless doing an intentional breaking change (note it in
  `CHANGELOG.md`).

## Running / testing changes

There's no CLI test runner. To verify changes, open the project in the Godot 4
editor (Godot 4.6+ required — `AudioServer.get_input_frames()` doesn't exist
before that) and run the main scene (`examples/recorder_demo/recorder_demo.tscn`),
which exercises the full record → stop → playback flow. For Web export testing,
serve over HTTPS or `localhost` (browsers require a secure context for
microphone access).

## Code style (from CONTRIBUTING.md)

- **Tabs**, never spaces, for indentation. Soft 80-character line limit.
- Multi-line function signatures: params indented one tab, closing
  `) -> ReturnType:` on its own line at zero indent, never sharing a line with
  a parameter.
- Type-hint everything. Use `:=` for variable declarations to infer type from
  the RHS; always annotate function params/return types explicitly. Use an
  explicit annotation when inference would widen the type (e.g.
  `instantiate()` returning `Node`). Awaiting a **signal** requires an
  explicit type annotation (GDScript can't infer it); awaiting a **function
  call** works fine with `:=`.
- Comments explain *why*, not *what* — avoid comments that just restate the
  code. Use `##` doc comments (BBCode-capable, shown in the editor) on
  classes, exported vars, and public methods where the signature alone isn't
  enough; use single-`#` doc comments (prose, not BBCode) for non-obvious
  private methods.
- Declaration order within a class: `class_name`, `extends`, class doc
  comment, signals, enums, constants, `@export` vars, public vars, private
  vars (`_`-prefixed), `@onready` vars, virtual methods (`_ready`, etc.),
  public methods, private methods, inner classes.
- Open an issue before starting significant work (see `CONTRIBUTING.md`).
