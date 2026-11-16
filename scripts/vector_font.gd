class_name VectorFont
extends RefCounted

# SHIFT HAPPENS MONOLINE: an original stroke typeface in the spirit of early
# vector displays. Glyphs are polylines on a 4 x 6 grid, rasterized once at
# startup into a bitmap font, so no font file is bundled or downloaded.
# Lowercase is drawn as small capitals.

const EM := 48
const UNIT := EM * 0.112
const STROKE := EM * 0.096
const ASCENT := EM * 0.98
const DESCENT := EM * 0.3
const SMALL := 0.8
const CELL := Vector2i(40, 52)
const COLUMNS := 16
const O := [[1, 0, 3, 0, 4, 1, 4, 5, 3, 6, 1, 6, 0, 5, 0, 1, 1, 0]]
const P := [[0, 6, 0, 0, 3, 0, 4, 1, 4, 2.5, 3, 3.5, 0, 3.5]]
const S := [[4, 1, 3, 0, 1, 0, 0, 1, 0, 2, 1, 3, 3, 3, 4, 4, 4, 5, 3, 6, 1, 6, 0, 5]]
const DOT := [1.6, 5.3, 2.4, 5.3, 2.4, 6, 1.6, 6, 1.6, 5.3]
const HIGH_DOT := [1.6, 2, 2.4, 2, 2.4, 2.7, 1.6, 2.7, 1.6, 2]
const GLYPHS := {
	"A": [[0, 6, 0, 2, 2, 0, 4, 2, 4, 6], [0, 4, 4, 4]],
	"B": [[0, 0, 3, 0, 4, 1, 4, 2, 3, 3, 0, 3], [3, 3, 4, 4, 4, 5, 3, 6, 0, 6, 0, 0]],
	"C": [[4, 1, 3, 0, 1, 0, 0, 1, 0, 5, 1, 6, 3, 6, 4, 5]],
	"D": [[0, 0, 2.5, 0, 4, 1.5, 4, 4.5, 2.5, 6, 0, 6, 0, 0]],
	"E": [[4, 0, 0, 0, 0, 6, 4, 6], [0, 3, 3, 3]],
	"F": [[4, 0, 0, 0, 0, 6], [0, 3, 3, 3]],
	"G": [[4, 1, 3, 0, 1, 0, 0, 1, 0, 5, 1, 6, 3, 6, 4, 5, 4, 3, 2, 3]],
	"H": [[0, 0, 0, 6], [4, 0, 4, 6], [0, 3, 4, 3]],
	"I": [[1, 0, 3, 0], [2, 0, 2, 6], [1, 6, 3, 6]],
	"J": [[4, 0, 4, 5, 3, 6, 1, 6, 0, 5, 0, 4]],
	"K": [[0, 0, 0, 6], [4, 0, 0, 3.6], [1.3, 2.5, 4, 6]],
	"L": [[0, 0, 0, 6, 4, 6]],
	"M": [[0, 6, 0, 0, 2, 3, 4, 0, 4, 6]],
	"N": [[0, 6, 0, 0, 4, 6, 4, 0]],
	"O": O,
	"P": P,
	"Q": O + [[2.5, 4.5, 4.2, 6.3]],
	"R": P + [[2, 3.5, 4, 6]],
	"S": S,
	"T": [[0, 0, 4, 0], [2, 0, 2, 6]],
	"U": [[0, 0, 0, 5, 1, 6, 3, 6, 4, 5, 4, 0]],
	"V": [[0, 0, 2, 6, 4, 0]],
	"W": [[0, 0, 1, 6, 2, 2.5, 3, 6, 4, 0]],
	"X": [[0, 0, 4, 6], [4, 0, 0, 6]],
	"Y": [[0, 0, 2, 3, 4, 0], [2, 3, 2, 6]],
	"Z": [[0, 0, 4, 0, 0, 6, 4, 6]],
	"0": O + [[1.2, 4.4, 2.8, 1.6]],
	"1": [[1, 1, 2, 0, 2, 6], [1, 6, 3, 6]],
	"2": [[0, 1, 1, 0, 3, 0, 4, 1, 4, 2.5, 0, 6, 4, 6]],
	"3": [[0, 0, 4, 0, 2, 2.5, 3, 2.5, 4, 3.5, 4, 5, 3, 6, 1, 6, 0, 5]],
	"4": [[3, 6, 3, 0, 0, 4, 4, 4]],
	"5": [[4, 0, 0, 0, 0, 2.5, 3, 2.5, 4, 3.5, 4, 5, 3, 6, 1, 6, 0, 5]],
	"6": [[4, 1, 3, 0, 1, 0, 0, 1, 0, 5, 1, 6, 3, 6, 4, 5, 4, 3.5, 3, 2.5, 0, 2.5]],
	"7": [[0, 0, 4, 0, 1.5, 6]],
	"8": [[1, 0, 3, 0, 4, 1, 4, 2, 3, 3, 1, 3, 0, 2, 0, 1, 1, 0], [1, 3, 0, 4, 0, 5, 1, 6, 3, 6, 4, 5, 4, 4, 3, 3]],
	"9": [[0, 5, 1, 6, 3, 6, 4, 5, 4, 1, 3, 0, 1, 0, 0, 1, 0, 2.5, 1, 3.5, 4, 3.5]],
	".": [DOT],
	",": [[2.2, 5.4, 2.2, 6, 1.5, 7]],
	":": [DOT, HIGH_DOT],
	";": [[2.2, 5.4, 2.2, 6, 1.5, 7], HIGH_DOT],
	"!": [[2, 0, 2, 4], DOT],
	"?": [[0.4, 1, 1.4, 0, 2.8, 0, 3.8, 1, 3.8, 2, 2, 3.4, 2, 4.2], DOT],
	"'": [[2, 0, 2, 1.6]],
	"\"": [[1.3, 0, 1.3, 1.6], [2.7, 0, 2.7, 1.6]],
	"-": [[0.8, 3, 3.2, 3]],
	"+": [[0.5, 3, 3.5, 3], [2, 1.5, 2, 4.5]],
	"=": [[0.5, 2.2, 3.5, 2.2], [0.5, 3.8, 3.5, 3.8]],
	"/": [[0.5, 6, 3.5, 0]],
	"\\": [[0.5, 0, 3.5, 6]],
	"(": [[3, 0, 1.5, 1.5, 1.5, 4.5, 3, 6]],
	")": [[1, 0, 2.5, 1.5, 2.5, 4.5, 1, 6]],
	"[": [[3, 0, 1.5, 0, 1.5, 6, 3, 6]],
	"]": [[1, 0, 2.5, 0, 2.5, 6, 1, 6]],
	"<": [[3.5, 0.8, 0.5, 3, 3.5, 5.2]],
	">": [[0.5, 0.8, 3.5, 3, 0.5, 5.2]],
	"%": [[0, 6, 4, 0], [0, 0, 1.2, 0, 1.2, 1.4, 0, 1.4, 0, 0], [2.8, 4.6, 4, 4.6, 4, 6, 2.8, 6, 2.8, 4.6]],
	"#": [[1.2, 0.5, 1.2, 5.5], [2.8, 0.5, 2.8, 5.5], [0.2, 2, 3.8, 2], [0.2, 4, 3.8, 4]],
	"&": [[4, 6, 1, 2, 1, 1, 2, 0, 3, 1, 3, 2, 0, 4.5, 0, 5, 1, 6, 2, 6, 4, 4]],
	"*": [[2, 1, 2, 5], [0.5, 2, 3.5, 4], [3.5, 2, 0.5, 4]],
	"@": [[3, 4, 3, 2, 1.5, 2, 1, 2.5, 1, 3.5, 1.5, 4, 4, 4, 4, 1, 3, 0, 1, 0, 0, 1, 0, 5, 1, 6, 4, 6]],
	"_": [[0, 6.6, 4, 6.6]],
	"|": [[2, 0, 2, 6]],
	"$": S + [[2, -0.6, 2, 6.6]],
	"^": [[0.8, 2, 2, 0, 3.2, 2]],
	"~": [[0.3, 3.4, 1.3, 2.5, 2.7, 3.5, 3.7, 2.6]],
}
const ALIASES := {"{": "(", "}": ")", "`": "'", "’": "'", "‘": "'", "“": "\"", "”": "\"",
	"–": "-", "—": "-", "×": "X", "…": ".", "·": ".", "•": "*"}
# Proportional spacing from each glyph's own width; digits stay tabular for timers.
const GAP := 1.45
const SPACE := 2.7
const TABULAR := 5.45

static var _font: FontFile

static func font() -> FontFile:
	if _font == null:
		_font = _build()
	return _font

static func _stamp(data: PackedByteArray, width: int, origin: Vector2, strokes: Array, scale: float) -> void:
	var half := STROKE * 0.5 * (0.5 + scale * 0.5)
	for stroke: Array in strokes:
		for i in range(0, stroke.size() - 2, 2):
			var a := origin + Vector2(stroke[i], stroke[i + 1]) * UNIT * scale
			var b := origin + Vector2(stroke[i + 2], stroke[i + 3]) * UNIT * scale
			var along := b - a
			var length_squared := maxf(along.length_squared(), 0.0001)
			var reach := half + 1.0
			for y in range(int(minf(a.y, b.y) - reach), int(maxf(a.y, b.y) + reach) + 1):
				for x in range(int(minf(a.x, b.x) - reach), int(maxf(a.x, b.x) + reach) + 1):
					var q := Vector2(x + 0.5, y + 0.5)
					var t := clampf((q - a).dot(along) / length_squared, 0.0, 1.0)
					var coverage := clampf(half + 0.5 - q.distance_to(a + along * t), 0.0, 1.0)
					if coverage > 0.0:
						var index := (y * width + x) * 2 + 1
						data[index] = maxi(data[index], int(coverage * 255.0))

static func _build() -> FontFile:
	# Each entry: character code, strokes, scale, left edge, advance (grid units).
	var entries: Array[Array] = []
	var sources := {}
	for key: String in GLYPHS:
		sources[key] = key
	for key: String in ALIASES:
		sources[key] = ALIASES[key]
	for key: String in sources:
		var strokes: Array = GLYPHS[sources[key]]
		var left := 4.0
		var right := 0.0
		for stroke: Array in strokes:
			for i in range(0, stroke.size(), 2):
				left = minf(left, float(stroke[i]))
				right = maxf(right, float(stroke[i]))
		if key >= "0" and key <= "9":
			entries.append([key.unicode_at(0), strokes, 1.0, -(TABULAR - GAP - 4.0) * 0.5, TABULAR])
			continue
		# Gauge bars ("[||||....]") keep a steady pitch.
		if key == "|":
			entries.append([key.unicode_at(0), strokes, 1.0, 2.0 - (2.4 - GAP) * 0.5, 2.4])
			continue
		entries.append([key.unicode_at(0), strokes, 1.0, left, right - left + GAP])
		if key >= "A" and key <= "Z":
			entries.append([key.to_lower().unicode_at(0), strokes, SMALL, left * SMALL,
				(right - left) * SMALL + GAP * 0.92])
	var rows := ceili(entries.size() / float(COLUMNS))
	var width := COLUMNS * CELL.x
	var height := rows * CELL.y
	var data := PackedByteArray()
	data.resize(width * height * 2)
	for i in range(0, data.size(), 2):
		data[i] = 255
	# Pen origin inside each cell; the baseline sits six grid units below the cap line.
	var inset := Vector2(6.0, 7.0)
	var baseline := inset.y + 6.0 * UNIT
	var result := FontFile.new()
	result.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	result.fixed_size = EM
	result.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	result.allow_system_fallback = false
	result.fallbacks = [ThemeDB.fallback_font]
	result.font_name = "Shift Happens Monoline"
	var size := Vector2i(EM, 0)
	result.set_cache_ascent(0, EM, ASCENT)
	result.set_cache_descent(0, EM, DESCENT)
	result.set_cache_underline_position(0, EM, UNIT)
	result.set_cache_underline_thickness(0, EM, STROKE)
	for i in range(entries.size()):
		var entry: Array = entries[i]
		var cell := Vector2i(i % COLUMNS, i / COLUMNS) * CELL
		var scale := float(entry[2])
		_stamp(data, width, Vector2(cell) + inset + Vector2(0, 6.0 * UNIT * (1.0 - scale)), entry[1], scale)
		var code := int(entry[0])
		result.set_glyph_advance(0, EM, code, Vector2(float(entry[4]) * UNIT, 0))
		result.set_glyph_offset(0, size, code, Vector2(-inset.x + (GAP * 0.5 - float(entry[3])) * UNIT, -baseline))
		result.set_glyph_size(0, size, code, Vector2(CELL))
		result.set_glyph_uv_rect(0, size, code, Rect2(cell, CELL))
		result.set_glyph_texture_idx(0, size, code, 0)
	var space := " ".unicode_at(0)
	result.set_glyph_advance(0, EM, space, Vector2(SPACE * UNIT, 0))
	result.set_glyph_size(0, size, space, Vector2.ZERO)
	result.set_glyph_uv_rect(0, size, space, Rect2())
	result.set_glyph_texture_idx(0, size, space, 0)
	var image := Image.create_from_data(width, height, false, Image.FORMAT_LA8, data)
	image.generate_mipmaps()
	result.set_texture_image(0, size, 0, image)
	return result
