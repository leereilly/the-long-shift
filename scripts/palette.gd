class_name FlightPalette
extends RefCounted

# Stable save identifiers; the four columns are background, UI/ship, hazard, reward.
const SCHEMES := {
	"defaultamber": ["Default Amber", "#120b08", "#ffb32e", "#ff8c24", "#ffb32e"],
	"greenterminal": ["Green Terminal", "#050D08", "#75FF85", "#FF866B", "#FFF0A3"],
	"arcticradar": ["Arctic Radar", "#06121C", "#91E8FF", "#FF716B", "#FFE39A"],
	"synthwavesunset": ["Synthwave Sunset", "#160B25", "#57F5E3", "#FF689C", "#FFE078"],
	"lunarmonochrome": ["Lunar Monochrome", "#090C12", "#EDF2FA", "#FF856B", "#A5DDFF"],
	"martiandust": ["Martian Dust", "#180D0B", "#FFD5AC", "#FF695E", "#8FF3DC"],
	"deepseasonar": ["Deep-Sea Sonar", "#031414", "#66F2C2", "#FF8C86", "#FFE596"],
	"ultraviolet": ["Ultraviolet", "#10091D", "#D5B4FF", "#FF805E", "#BCFF76"],
	"solarflare": ["Solar Flare", "#160B08", "#FFF1BB", "#FF705C", "#72EEFF"],
	"bubblegumarcade": ["Bubblegum Arcade", "#190D1C", "#FFBCE6", "#FFA15F", "#86FFE0"],
	"electricblueprint": ["Electric Blueprint", "#06112B", "#A7DFFF", "#FF8980", "#FFE56B"],
}

var id := "defaultamber"
var background := Color("#120b08")
var primary := Color("#ffb32e")
var hazard := Color("#ff8c24")
var reward := Color("#ffb32e")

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
	hazard = Color(scheme[3])
	reward = Color(scheme[4])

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
