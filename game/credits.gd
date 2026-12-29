extends RichTextLabel
## Who made what, and the licences that ask to be shown with the game: its
## own, and those of the engine it runs on, which the engine hands over
## itself. Written out the first time it is looked at, and scrolled with a
## finger, a wheel or the bar.

const Look := preload("res://game/look.gd")

const WHO := "Glypha III is by John Calhoun, Soft Dorothy Software.\n" \
		+ "The rules come from his game by way of the C++ port by Kevin Wojniak.\n" \
		+ "The footstep is a recording from VSCO 2 Community Edition by Versilian Studios.\n" \
		+ "Built with Godot Engine."

const GAME_COPYRIGHT := "Glypha III: Copyright (c) 2016 softdorothy\n" \
		+ "Glypha, the C++ port: Copyright (c) 2017 Kevin Wojniak"

const MIT := "Permission is hereby granted, free of charge, to any person obtaining a copy " \
		+ "of this software and associated documentation files (the \"Software\"), to deal " \
		+ "in the Software without restriction, including without limitation the rights " \
		+ "to use, copy, modify, merge, publish, distribute, sublicense, and/or sell " \
		+ "copies of the Software, and to permit persons to whom the Software is " \
		+ "furnished to do so, subject to the following conditions:\n\n" \
		+ "The above copyright notice and this permission notice shall be included in all " \
		+ "copies or substantial portions of the Software.\n\n" \
		+ "THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR " \
		+ "IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, " \
		+ "FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE " \
		+ "AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER " \
		+ "LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, " \
		+ "OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE " \
		+ "SOFTWARE."

const BODY_SIZE := 13
const HEADING_SIZE := 17
const TITLE_SIZE := 30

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
	_heading("GLYPHA", TITLE_SIZE)
	_body(WHO)

	_heading("Glypha", HEADING_SIZE)
	_body(GAME_COPYRIGHT)
	_body(MIT)

	_heading("Godot Engine", HEADING_SIZE)
	_body(Engine.get_license_text())

	_heading("Parts of Godot Engine", HEADING_SIZE)
	for component: Dictionary in Engine.get_copyright_info():
		var lines: PackedStringArray = PackedStringArray([str(component["name"])])
		for part: Dictionary in component["parts"]:
			for holder: String in part["copyright"]:
				lines.append("Copyright (c) " + holder)
			lines.append("Licence: " + str(part["license"]))
		_body("\n".join(lines))

	var licences: Dictionary = Engine.get_license_info()
	for licence: String in licences:
		_heading(licence, HEADING_SIZE)
		_body(str(licences[licence]))


func _heading(text: String, letters: int) -> void:
	push_font(Look.font(), letters)
	push_color(Look.GOLD)
	add_text(text + "\n\n")
	pop()
	pop()


func _body(text: String) -> void:
	add_text(text.strip_edges() + "\n\n")
