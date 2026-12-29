extends RefCounted
## What the screens share: the lettering and a few colours.

const GOLD := Color(0.86, 0.65, 0.22)
const INK := Color(0.08, 0.07, 0.06)
const SAND := Color(0.93, 0.87, 0.72)

static var _font: SystemFont = null


## Heavy lettering that stays sharp at any size (it is drawn from distances,
## not from a picture of each letter at one size).
static func font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Avenir Next", "Helvetica Neue", "Arial", "sans-serif"])
		_font.font_weight = 800
		_font.multichannel_signed_distance_field = true
	return _font
