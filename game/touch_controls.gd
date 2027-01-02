extends Control
## The touch controls during a game: the left half of the screen is a
## thumbstick, the right half flaps. Lengths are in points.

const Stick := preload("res://game/stick.gd")
const Look := preload("res://game/look.gd")

const KNOB := 56.0
const FLAP_DISC := 112.0
# The stick is white and the flap gold: they are told apart without a word.
const STICK_COLOUR := Color(1.0, 1.0, 1.0, 0.65)
const FLAP_COLOUR := Look.GOLD
# The rules read the keys once a step and have to see the flap let go
# between two flaps. Taps come faster than that, so they wait their turn here.
const MAX_QUEUED_FLAPS := 3

## Is the game played with thumbs here? Not on a Mac, though the iPad's game
## that runs there says it has a touch screen (native/mac.m tells it the truth).
static func wanted() -> bool:
	return DisplayServer.is_touchscreen_available() and not OS.has_environment("GLYPHA_ON_MAC")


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


## One flap more: a tap, or a key that went down.
func flap() -> void:
	if _queued_flaps < MAX_QUEUED_FLAPS:
		_queued_flaps += 1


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
	# On iOS a touch that is held is reported as pressed a second time, half a
	# second after it came down. It is the same touch: taking it for a new one
	# put the stick's base under the thumb, which stopped the rider, and gave
	# a held flap a flap more.
	if index == _thumb or _flap_fingers.has(index):
		return
	if at.x < size.x / 2.0:
		# A thumb that is steering keeps the stick: the heel of the hand
		# coming down beside it can't take it. A touch that only rests there,
		# steering nothing, gives the stick up to the next one, so a palm on
		# the glass can't keep it from the thumb either.
		if _thumb == -1 or _stick.direction() == 0:
			_thumb = index
			_stick.down(at)
	else:
		# Every touch that lands in the right half is one flap, on the disc or
		# not. Two fingers can drum on it.
		_flap_fingers[index] = true
		flap()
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
	_disc(base_at, KNOB / 2.0 + _stick.reach, STICK_COLOUR, false)
	_disc(knob_at, KNOB / 2.0, STICK_COLOUR, _stick.held)
	_disc(_flap_rest, FLAP_DISC / 2.0, FLAP_COLOUR, not _flap_fingers.is_empty())


# A disc of glass in a colour, as strong as the colour's own strength; lit
# while a finger is on it.
func _disc(at: Vector2, radius: float, colour: Color, lit: bool) -> void:
	draw_circle(at, radius, Color(colour, colour.a * (0.58 if lit else 0.18)))
	draw_arc(at, radius, 0.0, TAU, 64, Color(colour, colour.a * 0.54), 1.5, true)
