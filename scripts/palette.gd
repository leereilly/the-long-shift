class_name FlightPalette
extends RefCounted

# Stable save identifiers; alternate backgrounds use the foreground hue at their authored brightness.
const SCHEMES := {
	"defaultamber": ["Default Amber", "#120b08", "#ffb32e"],
	"greenterminal": ["Green Terminal", "#050D08", "#75FF85"],
	"arcticradar": ["Arctic Radar", "#06121C", "#91E8FF"],
	"synthwavesunset": ["Synthwave Sunset", "#160B25", "#57F5E3"],
	"lunarmonochrome": ["Lunar Monochrome", "#090C12", "#EDF2FA"],
	"martiandust": ["Martian Dust", "#180D0B", "#FFD5AC"],
	"deepseasonar": ["Deep-Sea Sonar", "#031414", "#66F2C2"],
	"ultraviolet": ["Ultraviolet", "#10091D", "#D5B4FF"],
	"solarflare": ["Solar Flare", "#24170D", "#FFF6D6"],
	"bubblegumarcade": ["Bubblegum Arcade", "#190D1C", "#FFBCE6"],
	"electricblueprint": ["Electric Blueprint", "#06112B", "#A7DFFF"],
	"redalert": ["Red Alert", "#1A0508", "#FF8888"],
}
const ARTWORK_SHADER := preload("res://scripts/palette_artwork.gdshader")

var id := "defaultamber"
var background := Color("#120b08")
var primary := Color("#ffb32e")
var hazard := Color("#ff8c24")
var reward := Color("#ffb32e")
var _artwork_material: ShaderMaterial

static func valid(value: Variant) -> bool:
	return value is String and SCHEMES.has(value)

static func next(value: String) -> String:
	var keys := SCHEMES.keys()
	return keys[(keys.find(value) + 1) % keys.size()]

func _init(value := "defaultamber") -> void:
	id = value if valid(value) else "defaultamber"
	var scheme: Array = SCHEMES[id]
	background = Color(scheme[1])
	primary = Color(scheme[2])
	if id != "defaultamber":
		background = Color.from_hsv(primary.h, primary.s, background.v)
	hazard = Color("#ff8c24") if id == "defaultamber" else primary.darkened(0.15)
	reward = primary if id == "defaultamber" else primary.lightened(0.12)

func artwork_material(tint_amber := false) -> ShaderMaterial:
	if id == "defaultamber" and not tint_amber:
		return null
	if _artwork_material == null:
		_artwork_material = ShaderMaterial.new()
		_artwork_material.shader = ARTWORK_SHADER
		_artwork_material.set_shader_parameter("phosphor_color", primary)
		_artwork_material.set_shader_parameter("ink_value", background.v)
		_artwork_material.set_shader_parameter("linear_pipeline",
			RenderingServer.get_current_rendering_method() != "gl_compatibility")
	return _artwork_material

func backdrop_material() -> ShaderMaterial:
	var material := artwork_material(true).duplicate() as ShaderMaterial
	material.set_shader_parameter("backdrop_ink", background)
	return material

# Preserve every original amber shade, deriving secondary tones only for new schemes.
func color(original: String) -> Color:
	var amber := Color(original)
	if id == "defaultamber":
		return amber
	match original.to_lower():
		"#120b08": return background
		"#ffb32e", "#ffe1a3": return primary
		"#ff8c24": return hazard
		"#ed701c": return background.lerp(hazard, 0.85)
		"#b7844f", "#c6945d": return background.lerp(primary, 0.62)
		"#d99a36": return background.lerp(reward, 0.75)
		"#80603e": return background.lerp(primary, 0.38)
		"#69431f": return background.lerp(primary, 0.3)
		"#39220e", "#30200f": return background.lerp(primary, 0.12)
		"#38200e", "#27180f", "#21140d": return background.lerp(hazard, 0.08)
		"#594020", "#48311a": return background.lerp(primary, 0.24)
		_: return background.lerp(primary, 0.045)
