extends RefCounted
## A thumbstick with no place of its own: its base is wherever the thumb comes
## down, and is dragged along when the thumb goes further than the knob
## reaches. So the thumb can't wander out of it, and turning round takes the
## same short move wherever the thumb has got to.
##
## Only the arithmetic is here. Lengths are in points.

var reach: float = 36.0  # how far the knob goes from the base
var dead_zone: float = 8.0  # sideways travel that still means "neither way"
var base: Vector2 = Vector2.ZERO
var knob: Vector2 = Vector2.ZERO
var held: bool = false


func down(at: Vector2) -> void:
	held = true
	base = at
	knob = at


func moved(to: Vector2) -> void:
	knob = to
	var pull: Vector2 = to - base
	var distance: float = pull.length()
	if distance > reach:
		base += pull * ((distance - reach) / distance)


func up() -> void:
	held = false


## -1 left, 0 neither, 1 right
func direction() -> int:
	var sideways: float = knob.x - base.x
	if not held or absf(sideways) <= dead_zone:
		return 0
	return -1 if sideways < 0.0 else 1
