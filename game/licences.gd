extends RichTextLabel
## The licences that ask to be shown with the game: its own, and those of the
## engine it runs on. Each text once, under the names it goes for. Written out
## the first time it is looked at, and scrolled with a finger, a wheel or the
## bar.

const Look := preload("res://game/look.gd")

# Whose code the game itself is built on, under the MIT licence.
const GAME: PackedStringArray = [
	"Glypha III: © 2016 softdorothy",
	"Glypha, the C++ port: © 2017 Kevin Wojniak",
]

# The engine names everything in its source, for every platform. These are not
# in the iOS build: none of their code is in its library (looked up in
# libgodot.a of 4.8), or it is a picture the game does not show.
const NOT_IN_IT: PackedStringArray = [
	"ANGLE", "Betsy", "Convection Texture Tools Stand-Alone Kernels", "D3D12 Memory Allocator",
	"DirectX Headers", "Godot Engine logo", "Linux AppStream Metadata File",
	"Mesa Wayland protocols", "NVIDIA NVAPI (minimal excerpt)", "OpenXR Loader",
	"ProcessPhoenix", "Swappy", "The Android Open Source Project", "Wayland core protocol",
	"Wayland protocols", "doctest", "glad", "libbacktrace", "libjingle", "mingw-std-threads",
	"volk", "xatlas",
]

# Linked in next to the engine on iOS, and not in its list.
const BESIDE_IT := {"Apache-2.0": ["MoltenVK: © The Brenwill Workshop Ltd."]}

# These ask for no notice at all.
const SILENT: PackedStringArray = ["CC0-1.0", "MIT-0", "Unlicense"]

# Its text may be pointed to instead of printed.
const LINKED := {"MPL-2.0": "https://www.mozilla.org/MPL/2.0/\nThe certificates: https://curl.se/docs/caextract.html"}

const BODY_SIZE := 13
const HEADING_SIZE := 17

var _written: bool = false


func _ready() -> void:
	bbcode_enabled = false
	scroll_active = true
	selection_enabled = false
	focus_mode = Control.FOCUS_NONE
	add_theme_font_override(&"normal_font", Look.text_font())
	add_theme_font_size_override(&"normal_font_size", BODY_SIZE)
	add_theme_color_override(&"default_color", Color(Look.SAND, 0.85))
	visibility_changed.connect(_looked_at)


func _input(event: InputEvent) -> void:
	# A finger moves the text with it.
	if event is InputEventScreenDrag and is_visible_in_tree():
		var drag: InputEventScreenDrag = make_input_local(event)
		get_v_scroll_bar().value -= drag.relative.y


func _looked_at() -> void:
	if not is_visible_in_tree():
		return
	if not _written:
		_written = true
		_write()
	scroll_to_line(0)


func _write() -> void:
	var names: Dictionary = _names_by_licence()
	var texts: Dictionary = Engine.get_license_info()
	for licence: String in names:
		_heading("MIT" if licence == "Expat" else licence, HEADING_SIZE)
		_body("\n".join(names[licence]))
		_body(LINKED.get(licence, str(texts.get(licence, ""))))


# Who is to be named under each licence, the game's own first.
func _names_by_licence() -> Dictionary:
	var names: Dictionary = {"Expat": Array(GAME)}
	for component: Dictionary in Engine.get_copyright_info():
		if component["name"] in NOT_IN_IT:
			continue
		for part: Dictionary in component["parts"]:
			var line: String = "%s: © %s" % [component["name"], ", ".join(PackedStringArray(part["copyright"]))]
			for licence: String in _asked(str(part["license"])):
				var under: Array = names.get_or_add(licence, [])
				if line not in under:
					under.append(line)
	for licence: String in BESIDE_IT:
		names.get_or_add(licence, []).append_array(BESIDE_IT[licence])
	return names


# The licences to show for "A and B" (both) or "A or B" (the lightest).
func _asked(licence: String) -> PackedStringArray:
	var choice: PackedStringArray = licence.split(" or ")
	for each: String in choice:
		if each in SILENT:
			return PackedStringArray()
	if "Expat" in choice:
		return PackedStringArray(["Expat"])
	var asked: PackedStringArray = PackedStringArray()
	for each: String in choice[0].split(" and "):
		if each not in SILENT:
			asked.append(each)
	return asked


func _heading(text: String, letters: int) -> void:
	push_font(Look.font(), letters)
	push_color(Look.GOLD)
	add_text(text + "\n\n")
	pop()
	pop()


func _body(text: String) -> void:
	add_text(text.strip_edges() + "\n\n")
