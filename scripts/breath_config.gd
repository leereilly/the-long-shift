class_name BreathConfig
extends Resource

@export var enabled := true
@export_range(1.0, 300.0) var activation_distance := 90.0
@export_range(1.0, 310.0) var maximum_force := 140.0
@export_range(1.0, 30.0) var duration := 10.0
@export_range(0.2, 2.0) var calibration_seconds := 0.65
@export_range(0.001, 0.2) var noise_floor := 0.016
@export_range(0.001, 0.2) var noise_margin := 0.012
@export_range(1.0, 5.0) var ambient_multiplier := 2.4
@export_range(0.1, 10.0) var sensitivity := 2.5
@export_range(0.1, 1.0) var sustain_seconds := 0.28
@export_range(0.01, 0.5) var smoothing_seconds := 0.12
@export_range(0.1, 0.99) var tonality_limit := 0.72
@export_range(0.01, 0.8) var low_frequency_ratio := 0.1
@export_range(5.0, 120.0) var device_timeout := 60.0
