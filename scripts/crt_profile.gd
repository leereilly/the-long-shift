class_name CRTProfile
extends RefCounted

const PAGES := ["GLASS GEOMETRY", "SCREEN ALIGNMENT", "GLASS / BEZEL", "PHOSPHOR GLOW",
	"PHOSPHOR PERSISTENCE", "PERMANENT BURN-IN", "SCANLINES", "SYNC / JITTER",
	"VERTICAL HOLD", "GHOSTS / NOISE"]

# Label, default, minimum, maximum, cycle step, calibration page.
const PARAMETERS := {
	"curvature_enabled": ["CURVED GLASS", true, 0, 1, 1, 0],
	"curvature": ["CURVATURE AMOUNT", 0.5, 0.0, 1.0, 0.25, 0],
	"curvature_x": ["HORIZONTAL CURVE", 0.08, 0.0, 0.2, 0.02, 0],
	"curvature_y": ["VERTICAL CURVE", 0.08, 0.0, 0.2, 0.02, 0],
	"corner_distortion": ["CORNER DISTORTION", 0.015, 0.0, 0.1, 0.005, 0],
	"edge_stretch": ["EDGE STRETCH", 0.0, 0.0, 0.1, 0.01, 0],
	"overscan": ["OVERSCAN", 0.0, 0.0, 0.1, 0.01, 0],
	"rounded_corners": ["ROUNDED CORNERS", true, 0, 1, 1, 0],
	"corner_radius": ["CORNER RADIUS", 0.05, 0.0, 0.3, 0.025, 0],
	"alignment_enabled": ["SCREEN ALIGNMENT", true, 0, 1, 1, 1],
	"offset_x": ["HORIZONTAL OFFSET", 0.0, -0.05, 0.05, 0.005, 1],
	"offset_y": ["VERTICAL OFFSET", 0.0, -0.05, 0.05, 0.005, 1],
	"scale_x": ["HORIZONTAL SCALE", 1.0, 0.9, 1.1, 0.025, 1],
	"scale_y": ["VERTICAL SCALE", 1.0, 0.9, 1.1, 0.025, 1],
	"image_rotation": ["ROTATION / DEGREES", 0.0, -3.0, 3.0, 0.25, 1],
	"drift_enabled": ["PERIODIC VERTICAL DRIFT", true, 0, 1, 1, 1],
	"drift_amount": ["DRIFT DISPLACEMENT", 0.0004, 0.0, 0.01, 0.001, 1],
	"drift_speed": ["DRIFT SPEED / HZ", 0.08, 0.0, 1.0, 0.05, 1],
	"vignette_enabled": ["EDGE VIGNETTE", true, 0, 1, 1, 2],
	"vignette": ["VIGNETTE STRENGTH", 0.16, 0.0, 0.8, 0.1, 2],
	"corner_darkness": ["DARKENED CORNERS", 0.12, 0.0, 0.7, 0.1, 2],
	"reflection_enabled": ["GLASS REFLECTION", true, 0, 1, 1, 2],
	"reflection": ["REFLECTION INTENSITY", 0.025, 0.0, 0.2, 0.025, 2],
	"edge_shadow": ["EDGE SHADOW", 0.14, 0.0, 0.8, 0.1, 2],
	"glass_tint": ["AMBER GLASS TINT", 0.06, 0.0, 0.5, 0.05, 2],
	"bezel_shadow": ["INNER BEZEL SHADOW", 0.18, 0.0, 0.8, 0.1, 2],
	"glow_enabled": ["PHOSPHOR GLOW", true, 0, 1, 1, 3],
	"hdr_enabled": ["HDR OUTPUT / SUPPORTED DISPLAYS", true, 0, 1, 1, 3],
	"hdr_peak": ["HDR PEAK / REFERENCE WHITE", 4.0, 1.0, 8.0, 0.5, 3],
	"hdr_thrusters": ["HDR THRUSTERS / EXHAUST", true, 0, 1, 1, 3],
	"hdr_collisions": ["HDR COLLISION SPARKS", true, 0, 1, 1, 3],
	"phosphor_brightness": ["HDR EFFECT INTENSITY", 0.65, 0.0, 1.0, 0.1, 3],
	"warm_highlights": ["WARM HIGHLIGHT BOOST / SDR", 0.85, 0.0, 1.0, 0.1, 3],
	"glow_intensity": ["GLOW INTENSITY", 0.3, 0.0, 1.0, 0.1, 3],
	"glow_radius": ["GLOW RADIUS / PIXELS", 2.0, 0.5, 6.0, 0.5, 3],
	"glow_threshold": ["GLOW THRESHOLD", 0.45, 0.0, 1.0, 0.05, 3],
	"bloom_softness": ["BLOOM SOFTNESS", 0.25, 0.05, 0.8, 0.05, 3],
	"motion_blur": ["LEGACY MOTION BLUR", 0.25, 0.0, 1.0, 0.25, 3],
	"persistence_enabled": ["PHOSPHOR AFTERGLOW", true, 0, 1, 1, 4],
	"persistence_duration": ["PERSISTENCE / SECONDS", 0.32, 0.05, 2.0, 0.05, 4],
	"trail_intensity": ["TRAIL INTENSITY", 0.28, 0.0, 1.0, 0.1, 4],
	"decay_rate": ["DECAY RATE", 1.0, 0.25, 3.0, 0.25, 4],
	"persistence_cap": ["MAXIMUM BRIGHTNESS", 1.0, 0.1, 1.0, 0.1, 4],
	"persistence_threshold": ["HIGHLIGHT THRESHOLD", 0.3, 0.0, 1.0, 0.05, 4],
	"burn_enabled": ["PERMANENT BURN-IN", true, 0, 1, 1, 5],
	"burn_in": ["BURN-IN STRENGTH", 0.25, 0.0, 1.0, 0.25, 5],
	"burn_pattern": ["PATTERN / LOGO GRID HUD", 0.0, 0.0, 2.0, 1.0, 5],
	"burn_x": ["BURN-IN POSITION X", 0.0, -0.5, 0.5, 0.05, 5],
	"burn_y": ["BURN-IN POSITION Y", 0.0, -0.5, 0.5, 0.05, 5],
	"burn_softness": ["BURN SOFTNESS / PIXELS", 1.0, 0.0, 6.0, 0.5, 5],
	"scanlines_enabled": ["PRIMARY SCANLINES", true, 0, 1, 1, 6],
	"scanlines": ["SCANLINE AMOUNT", 0.5, 0.0, 1.0, 0.25, 6],
	"scan_density": ["SCANLINE DENSITY", 450.0, 180.0, 900.0, 30.0, 6],
	"scan_thickness": ["SCANLINE THICKNESS", 0.48, 0.1, 0.9, 0.1, 6],
	"scan_darkness": ["SCANLINE DARKNESS", 0.32, 0.0, 0.8, 0.1, 6],
	"scan_sharpness": ["SCANLINE SHARPNESS", 0.65, 0.0, 1.0, 0.1, 6],
	"roll_enabled": ["ROLLING BRIGHTNESS BAND", true, 0, 1, 1, 6],
	"roll_speed": ["ROLL SPEED / HZ", 0.07, 0.0, 1.0, 0.05, 6],
	"roll_height": ["ROLL BAND HEIGHT", 0.16, 0.02, 0.5, 0.04, 6],
	"roll_brightness": ["ROLL BRIGHTNESS", 0.025, 0.0, 0.2, 0.025, 6],
	"roll_direction": ["ROLL DIRECTION", 1.0, -1.0, 1.0, 2.0, 6],
	"scan_instability_enabled": ["SCANLINE INSTABILITY", true, 0, 1, 1, 6],
	"scan_instability": ["SCANLINE INSTABILITY AMOUNT", 0.04, 0.0, 0.5, 0.05, 6],
	"scan_instability_speed": ["INSTABILITY SPEED / HZ", 1.3, 0.1, 8.0, 0.5, 6],
	"jitter_enabled": ["HORIZONTAL ROW JITTER", true, 0, 1, 1, 7],
	"jitter_intensity": ["JITTER / PIXELS", 0.4, 0.0, 8.0, 0.5, 7],
	"jitter_frequency": ["JITTER EVENTS / SECOND", 0.4, 0.0, 8.0, 0.2, 7],
	"jitter_band": ["JITTER BAND / PIXELS", 18.0, 2.0, 150.0, 8.0, 7],
	"tear_enabled": ["HORIZONTAL TEARING", true, 0, 1, 1, 7],
	"tear_intensity": ["TEAR DISPLACEMENT", 0.003, 0.0, 0.05, 0.002, 7],
	"tear_frequency": ["TEAR EVENTS / SECOND", 0.08, 0.0, 2.0, 0.05, 7],
	"tear_duration": ["TEAR DURATION / SECONDS", 0.07, 0.02, 0.5, 0.02, 7],
	"tear_thickness": ["TEAR BAND HEIGHT", 0.025, 0.005, 0.2, 0.01, 7],
	"hold_enabled": ["VERTICAL HOLD INSTABILITY", true, 0, 1, 1, 8],
	"hold_frequency": ["HOLD EVENTS / SECOND", 0.025, 0.0, 0.5, 0.025, 8],
	"hold_displacement": ["HOLD DISPLACEMENT", 0.012, 0.0, 0.3, 0.01, 8],
	"hold_recovery": ["HOLD RECOVERY SPEED", 6.0, 1.0, 20.0, 1.0, 8],
	"ghost_enabled": ["ANALOG SIGNAL GHOSTS", true, 0, 1, 1, 9],
	"ghost_strength": ["SIGNAL GHOST STRENGTH", 0.035, 0.0, 0.4, 0.025, 9],
	"ghost_separation": ["GHOST SEPARATION / PIXELS", 3.0, 1.0, 24.0, 1.0, 9],
	"ghost_samples": ["GHOST SAMPLE COUNT", 2.0, 1.0, 3.0, 1.0, 9],
	"noise_enabled": ["ELECTRONIC NOISE", true, 0, 1, 1, 9],
	"noise_intensity": ["NOISE INTENSITY", 0.008, 0.0, 0.1, 0.005, 9],
	"noise_grain": ["NOISE GRAIN / PIXELS", 1.0, 1.0, 8.0, 1.0, 9]
}

static func defaults() -> Dictionary:
	var values: Dictionary = {}
	for key: String in PARAMETERS:
		values[key] = PARAMETERS[key][1]
	return values

static func valid(key: String, value: Variant) -> bool:
	var spec: Array = PARAMETERS[key]
	if spec[1] is bool:
		return value is bool
	if not (value is float or value is int) or not is_finite(float(value)):
		return false
	if float(value) < float(spec[2]) or float(value) > float(spec[3]):
		return false
	if key in ["burn_pattern", "ghost_samples"]:
		return float(value) == floorf(float(value))
	if key == "roll_direction":
		return absf(float(value)) == 1.0
	return true

static func cycle(key: String, value: Variant) -> Variant:
	var spec: Array = PARAMETERS[key]
	if spec[1] is bool:
		return not value
	var next := snappedf(float(value) + float(spec[4]), 0.0001)
	return float(spec[2]) if next > float(spec[3]) + 0.00001 else next

static func decay(dt: float, duration: float, rate: float) -> float:
	return exp(-log(100.0) * maxf(dt, 0.0) * rate / duration)
