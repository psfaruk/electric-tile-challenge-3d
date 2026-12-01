# Android adaptive 3D resolution controller.
# Keeps the selected quality preset (lighting, shadows and effects) intact,
# adjusting only render resolution when frame rate is persistently low.
# Desktop/CI and LOW quality are deliberately untouched.
extends Node

const SAMPLE_WINDOW := 2.0
const WARMUP_SECONDS := 8.0
const LOW_WINDOWS_TO_SCALE_DOWN := 2
const HIGH_WINDOWS_TO_SCALE_UP := 3
const FPS_FLOOR := 48.0
const FPS_RECOVERY := 56.0
const SCALE_STEP := 0.05

var _viewport: Viewport
var _quality := 0
var _base_scale := 1.0
var _min_scale := 1.0
var _elapsed := 0.0
var _sample_elapsed := 0.0
var _sample_frames := 0
var _low_windows := 0
var _high_windows := 0

func setup(viewport: Viewport, quality: int) -> void:
        _viewport = viewport
        _quality = clampi(quality, 0, 2)
        _base_scale = 0.70 if _quality == 0 else (0.85 if _quality == 1 else 1.0)
        _min_scale = 0.68 if _quality == 1 else 0.78
        set_process(OS.has_feature("android") and _quality >= 1)

func _process(delta: float) -> void:
        if not is_instance_valid(_viewport):
                set_process(false)
                return
        _elapsed += delta
        if _elapsed < WARMUP_SECONDS:
                return

        _sample_elapsed += delta
        _sample_frames += 1
        if _sample_elapsed < SAMPLE_WINDOW:
                return

        var measured_fps := float(_sample_frames) / maxf(_sample_elapsed, 0.001)
        _sample_elapsed = 0.0
        _sample_frames = 0

        var current_scale := _viewport.scaling_3d_scale
        if measured_fps < FPS_FLOOR and current_scale > _min_scale + 0.001:
                _low_windows += 1
                _high_windows = 0
                if _low_windows >= LOW_WINDOWS_TO_SCALE_DOWN:
                        _set_scale(maxf(_min_scale, current_scale - SCALE_STEP))
                        _low_windows = 0
        elif measured_fps > FPS_RECOVERY and current_scale < _base_scale - 0.001:
                _high_windows += 1
                _low_windows = 0
                if _high_windows >= HIGH_WINDOWS_TO_SCALE_UP:
                        _set_scale(minf(_base_scale, current_scale + SCALE_STEP))
                        _high_windows = 0
        else:
                # Neutral band resets both counters to prevent stale samples
                # from causing a resolution change after a single bad window.
                _low_windows = 0
                _high_windows = 0

func _set_scale(value: float) -> void:
        _viewport.scaling_3d_scale = snappedf(clampf(value, _min_scale, _base_scale), 0.01)
