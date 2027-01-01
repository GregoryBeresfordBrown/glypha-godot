extends RefCounted
## Where to draw what moves, between two steps of the rules.
##
## The rules move everything thirty times a second, as the original does. A
## screen shows more pictures than that, and a figure that stands still for
## several of them and then jumps looks smeared to an eye that follows it. So
## a look may draw each figure part of the way from where it was a step ago to
## where it is now. That changes nothing in the game: the rules never know.

const Rules := preload("res://core/rules.gd")
const Rect := preload("res://core/rect.gd")

const SCREEN_WIDE := 640.0
# Further than this in one step is not a move: the figure was put elsewhere.
const TOO_FAR := 48.0

## How far along from the step before to the last step, from 0 to 1.
var part: float = 1.0

var _before: Dictionary = {}  # what it is -> [its box, its mode]
var _now: Dictionary = {}
var _stepped_at: int = -1


## Remembers where everything is. Call it after every step of the rules.
func step(rules: Rules) -> void:
	_before = _now
	_now = {}
	_stepped_at = Engine.get_physics_frames()
	if rules == null:
		return
	_keep(&"player", rules.player.dest, rules.player.mode)
	_keep(&"hand", rules.hand.dest, rules.hand.mode)
	_keep(&"eye", rules.eye.dest, rules.eye.mode)
	for i: int in rules.num_enemies:
		_keep(i, rules.enemies[i].dest, rules.enemies[i].mode)


## Sets `part` for the picture being drawn now. When the rules have stopped
## stepping (a pause) everything stays where it is.
func follow_the_clock() -> void:
	if Engine.get_physics_frames() == _stepped_at:
		part = Engine.get_physics_interpolation_fraction()
	else:
		part = 1.0


## The box to draw something in: on the way from its box of a step ago to
## `now`, the box the rules give it. `what` is &"player", &"hand", &"eye" or
## the number of an enemy.
func box(what: Variant, now: Rect) -> Rect2:
	var at: Rect2 = whole(now)
	if not _before.has(what) or not _now.has(what):
		return at
	var was: Array = _before[what]
	var seen: Array = _now[what]
	var from: Rect2 = was[0]
	# Something that changed its kind or its size, or that the rules have moved
	# since, is drawn where it is.
	if was[1] != seen[1] or from.size != at.size or seen[0] != at:
		return at
	var move: Vector2 = at.position - from.position
	# Over the edge of the screen and in at the other side is a short move.
	if move.x > SCREEN_WIDE / 2.0:
		move.x -= SCREEN_WIDE
	elif move.x < -SCREEN_WIDE / 2.0:
		move.x += SCREEN_WIDE
	if absf(move.x) > TOO_FAR or absf(move.y) > TOO_FAR:
		return at
	at.position -= move * (1.0 - part)
	return at


func _keep(what: Variant, dest: Rect, mode: int) -> void:
	_now[what] = [whole(dest), mode]


## A box of the rules as the picture measures it.
static func whole(rect: Rect) -> Rect2:
	return Rect2(rect.left, rect.top, rect.right - rect.left, rect.bottom - rect.top)
