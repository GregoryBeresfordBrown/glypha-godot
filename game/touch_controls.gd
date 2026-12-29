extends Control
## The touch controls during a game: the left half of the screen is a
## thumbstick, the right half flaps. Lengths are in points.

const Stick := preload("res://game/stick.gd")
const Look := preload("res://game/look.gd")

const KNOB := 56.0
const FLAP_DISC := 112.0
# The rules read the keys 30 times a second and have to see the flap let go
# between two flaps. Taps come faster than that, so they wait their turn here.
const MAX_QUEUED_FLAPS := 3

## Touches that start here are not for the game (the pause button).
var keep_out: Rect2 = Rect2()

var _stick: Stick = Stick.new()
var _thumb: int = -1  # the touch that has the stick
var _flap_fingers: Dictionary[int, bool] = {}  # the touches down in the flap half
var _queued_flaps: int = 0
var _flap_held: bool = false  # the flap was held during the last step
var _stick_rest: Vector2 = Vector2.ZERO
var _flap_rest: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_place)
	visibility_changed.connect(let_go)
	_place()


## -1 left, 0 neither, 1 right
func direction() -> int:
	return _stick.direction()


## Asked once a step: is the flap held during this one? Every tap gives one
## step held and one step let go.
func take_flap() -> bool:
	if _flap_held:
		_flap_held = false
	elif _queued_flaps > 0:
		_queued_flaps -= 1
		_flap_held = true
	return _flap_held


## Forgets every touch, as when the controls go away under the fingers.
func let_go() -> void:
	_thumb = -1
	_stick.up()
	_flap_fingers.clear()
	_queued_flaps = 0
	_flap_held = false
	queue_redraw()


# The controls lie over the game's lower corners, under thumbs that hold the
# device by its sides.
func _place() -> void:
	var half: float = size.x / 2.0
	var inset: float = minf(half * 0.4, 130.0)
	var rest_y: float = size.y * 0.8
	_stick_rest = Vector2(inset, rest_y)
	_flap_rest = Vector2(size.x - inset, rest_y)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = make_input_local(event)
		if touch.pressed:
			_touch_down(touch.index, touch.position)
		else:
			_touch_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = make_input_local(event)
		if drag.index == _thumb:
			_stick.moved(drag.position)
			queue_redraw()


func _touch_down(index: int, at: Vector2) -> void:
	if keep_out.has_point(at):
		return
	if at.x < size.x / 2.0:
		# A new touch takes the stick over, so a palm resting on the glass
		# can't keep it from the thumb.
		_thumb = index
		_stick.down(at)
	else:
		# Every touch that lands in the right half is one flap, on the disc or
		# not. Two fingers can drum on it.
		_flap_fingers[index] = true
		if _queued_flaps < MAX_QUEUED_FLAPS:
			_queued_flaps += 1
	queue_redraw()


func _touch_up(index: int) -> void:
	if index == _thumb:
		_thumb = -1
		_stick.up()
	_flap_fingers.erase(index)
	queue_redraw()


func _draw() -> void:
	var base_at: Vector2 = _stick.base if _stick.held else _stick_rest
	var knob_at: Vector2 = _stick.knob if _stick.held else _stick_rest
	_disc(base_at, KNOB / 2.0 + _stick.reach, false)
	_disc(knob_at, KNOB / 2.0, _stick.held)
	_disc(_flap_rest, FLAP_DISC / 2.0, not _flap_fingers.is_empty())

	var font: Font = Look.font()
	var letters: Vector2 = font.get_string_size("FLAP", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20)
	var baseline: float = (font.get_ascent(20) - font.get_descent(20)) / 2.0
	draw_string(font, _flap_rest + Vector2(-letters.x / 2.0, baseline), "FLAP",
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, Color(1.0, 1.0, 1.0, 0.8))


func _disc(at: Vector2, radius: float, lit: bool) -> void:
	draw_circle(at, radius, Color(1.0, 1.0, 1.0, 0.38 if lit else 0.12))
	draw_arc(at, radius, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.35), 1.0, true)
