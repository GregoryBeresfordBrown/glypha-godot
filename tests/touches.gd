extends SceneTree
## The touch controls, fed the touches of a hand: what they tell the game.
##
##     godot --path . --script tests/touches.gd
##
## Each check is a case that went wrong on a real device once.

const Controls := preload("res://game/touch_controls.gd")

var _controls: Controls = null
var _scale: float = 1.0
var _failed: int = 0


func _initialize() -> void:
	_controls = Controls.new()
	root.add_child(_controls)
	await process_frame
	_scale = root.content_scale_factor
	var screen: Vector2 = root.get_visible_rect().size
	var left: Vector2 = Vector2(screen.x * 0.2, screen.y * 0.8)
	var right: Vector2 = Vector2(screen.x * 0.8, screen.y * 0.8)

	# iOS reports a held touch as pressed again after half a second.
	_press(0, left)
	_drag(0, left + Vector2(-60.0, 0.0))
	_press(0, left + Vector2(-60.0, 0.0))
	await process_frame
	_check("a thumb pressed twice goes on steering", _controls.direction() == -1)
	_release(0)

	_press(1, right)
	_press(1, right)
	await process_frame
	var flaps: int = 0
	for step: int in 8:
		if _controls.take_flap():
			flaps += 1
	_check("a flap finger pressed twice is one flap", flaps == 1)
	_release(1)

	# The heel of the hand comes down beside a thumb that steers.
	_press(0, left)
	_drag(0, left + Vector2(-60.0, 0.0))
	_press(2, left + Vector2(-90.0, 60.0))
	await process_frame
	_check("a steering thumb keeps the stick", _controls.direction() == -1)
	_release(2)
	_release(0)

	# A palm lies on the glass, then the thumb comes down and steers.
	_press(3, left + Vector2(-40.0, 80.0))
	_press(0, left)
	_drag(0, left + Vector2(50.0, 0.0))
	await process_frame
	_check("a resting palm gives the stick to the thumb", _controls.direction() == 1)
	_release(0)
	await process_frame
	_check("a thumb let go steers nothing", _controls.direction() == 0)

	print("OK" if _failed == 0 else "FAILED: %d" % _failed)
	quit(1 if _failed > 0 else 0)


func _check(what: String, right: bool) -> void:
	if not right:
		_failed += 1
	print("%s: %s" % ["ok" if right else "WRONG", what])


func _press(index: int, at: Vector2) -> void:
	_touch(index, at, true)


func _release(index: int) -> void:
	_touch(index, Vector2.ZERO, false)


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.index = index
	touch.position = at * _scale
	touch.pressed = pressed
	Input.parse_input_event(touch)


func _drag(index: int, to: Vector2) -> void:
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = index
	drag.position = to * _scale
	Input.parse_input_event(drag)
