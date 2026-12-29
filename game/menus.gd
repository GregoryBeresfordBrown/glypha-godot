extends Control
## What is on the screen around the game: the buttons before a game, the pause
## button during one, the pause screen, and the credits. Lengths are in points.

const Look := preload("res://game/look.gd")
const Credits := preload("res://game/credits.gd")

signal play_pressed
signal many_birds_pressed
signal scores_pressed
signal pause_pressed
signal resume_pressed
signal end_pressed

const EDGE := 16.0  # how far everything stays from the screen's edge
const PAUSE_SIZE := 44.0
const CREDITS_WIDE := 600.0  # the widest the column of text gets

## Room the device needs for itself at each edge (a notch, the home bar).
var safe_left: float = 0.0
var safe_top: float = 0.0
var safe_right: float = 0.0
var safe_bottom: float = 0.0

var _menu: HBoxContainer = HBoxContainer.new()
var _pause_button: Button = Button.new()
var _pause_screen: ColorRect = ColorRect.new()
var _credits_screen: ColorRect = ColorRect.new()
var _credits_room: MarginContainer = MarginContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_menu.add_theme_constant_override(&"separation", 12)
	_menu.add_child(_button("Play", true, play_pressed.emit))
	_menu.add_child(_button("Scores", false, scores_pressed.emit))
	_menu.add_child(_button("Credits", false, show_credits))
	# For trying things out: a game that starts where the hall is full.
	_menu.add_child(_button("Many birds", false, many_birds_pressed.emit))
	add_child(_menu)

	_pause_button.custom_minimum_size = Vector2(PAUSE_SIZE, PAUSE_SIZE)
	_pause_button.focus_mode = Control.FOCUS_NONE
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		_pause_button.add_theme_stylebox_override(state, _round_box(Color(1.0, 1.0, 1.0, 0.12),
				PAUSE_SIZE / 2.0, Color(1.0, 1.0, 1.0, 0.35)))
	_pause_button.draw.connect(_draw_pause_bars)
	_pause_button.pressed.connect(pause_pressed.emit)
	add_child(_pause_button)

	_pause_screen.color = Color(0.0, 0.0, 0.0, 0.6)
	_pause_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle: CenterContainer = CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var choices: VBoxContainer = VBoxContainer.new()
	choices.add_theme_constant_override(&"separation", 14)
	var paused: Label = Label.new()
	paused.text = "Paused"
	paused.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paused.add_theme_font_override(&"font", Look.font())
	paused.add_theme_font_size_override(&"font_size", 34)
	paused.add_theme_color_override(&"font_color", Color.WHITE)
	choices.add_child(paused)
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0.0, 12.0)
	choices.add_child(gap)
	choices.add_child(_button("Resume", true, resume_pressed.emit))
	choices.add_child(_button("End game", false, end_pressed.emit))
	middle.add_child(choices)
	_pause_screen.add_child(middle)
	add_child(_pause_screen)

	_credits_screen.color = Color(0.03, 0.03, 0.05, 0.96)
	_credits_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_credits_room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	var credits: Credits = Credits.new()
	credits.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(credits)
	var back: Button = _button("Back", true, show_menu)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(back)
	_credits_room.add_child(column)
	_credits_screen.add_child(_credits_room)
	add_child(_credits_screen)

	resized.connect(place)
	show_menu()
	place()


func show_menu() -> void:
	_show(_menu)


func show_game() -> void:
	_show(_pause_button)


func show_paused() -> void:
	_show(_pause_screen)


func show_credits() -> void:
	_show(_credits_screen)


# One of them at a time.
func _show(one: Control) -> void:
	for each: Control in [_menu, _pause_button, _pause_screen, _credits_screen]:
		each.visible = each == one


## Where the pause button is, for the touch controls to keep out of.
func pause_button_box() -> Rect2:
	return Rect2(_pause_button.position, _pause_button.size).grow(8.0)


## Puts everything where the screen's size and safe edges want it.
func place() -> void:
	var menu: Vector2 = _menu.get_combined_minimum_size()
	_menu.size = menu
	_menu.position = Vector2((size.x - menu.x) / 2.0, size.y - safe_bottom - EDGE - menu.y)
	_pause_button.size = Vector2(PAUSE_SIZE, PAUSE_SIZE)
	_pause_button.position = Vector2(size.x - safe_right - EDGE - PAUSE_SIZE, safe_top + EDGE)
	var beside: float = maxf((size.x - CREDITS_WIDE) / 2.0, EDGE)
	_credits_room.add_theme_constant_override(&"margin_left", int(maxf(beside, safe_left + EDGE)))
	_credits_room.add_theme_constant_override(&"margin_right", int(maxf(beside, safe_right + EDGE)))
	_credits_room.add_theme_constant_override(&"margin_top", int(safe_top + EDGE))
	_credits_room.add_theme_constant_override(&"margin_bottom", int(safe_bottom + EDGE))


# A button in the game's own look: gold for the main choice, grey for the other.
func _button(text: String, main: bool, on_press: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(130.0, 50.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override(&"font", Look.font())
	button.add_theme_font_size_override(&"font_size", 20)
	var fill: Color = Look.GOLD if main else Color(0.5, 0.5, 0.5, 0.45)
	var ink: Color = Look.INK if main else Color.WHITE
	button.add_theme_stylebox_override(&"normal", _round_box(fill, 14.0))
	button.add_theme_stylebox_override(&"hover", _round_box(fill.lightened(0.1), 14.0))
	button.add_theme_stylebox_override(&"pressed", _round_box(fill.darkened(0.2), 14.0))
	button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		button.add_theme_color_override(state, ink)
	button.pressed.connect(on_press)
	return button


func _round_box(fill: Color, radius: float, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(int(radius))
	box.anti_aliasing = true
	if border.a > 0.0:
		box.border_color = border
		box.set_border_width_all(1)
	return box


func _draw_pause_bars() -> void:
	var middle: Vector2 = _pause_button.size / 2.0
	for x: float in [-6.5, 2.5]:
		_pause_button.draw_rect(Rect2(middle.x + x, middle.y - 8.0, 4.0, 16.0), Color(1.0, 1.0, 1.0, 0.9))
