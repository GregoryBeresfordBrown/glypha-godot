extends RefCounted
## How to play, written where the wall was, as in the original: what its help
## said, in fewer words and with the figures of the game.

const Look := preload("res://game/look.gd")
const Sprites := preload("res://game/hall_sprites.gd")
const Eye := preload("res://game/hall_eye.gd")
const ScoreBoard := preload("res://game/score_board.gd")

const RIDER := Vector2(48.0, 48.0)
const BIRD := Vector2(64.0, 40.0)
const EGG := Vector2(24.0, 24.0)
const HAND := Vector2(56.0, 57.0)
# The pictures of a rider and a bird in the air, facing each other.
const RIDER_RIGHT := 1
const BIRDS_LEFT: Array[int] = [2, 6, 10]  # owl, wolf, jackal
const WORTH: Array[String] = ["500", "1000", "1500"]


## Draws it on `on`, filling `box`. `touch`: played with thumbs, not with keys.
static func draw(on: CanvasItem, box: Rect2, eye: Eye, time: float, touch: bool) -> void:
	on.draw_rect(box, Look.INK)
	var left: float = box.position.x
	var top: float = box.position.y
	var middle: float = left + box.size.x / 2.0
	_line(on, "HOW TO PLAY", Vector2(middle, top + 16.0), 11, Look.GOLD)
	_line(on, "Left thumb steers, right thumb flaps" if touch else "Arrows steer, space flaps",
			Vector2(middle, top + 31.0), 9, Look.SAND)

	# The one thing to know: the higher lance wins.
	for side: int in 2:
		var at: Vector2 = Vector2(left + 12.0 + side * 110.0, top + 38.0)
		var wins: bool = side == 0
		Sprites.still(on, Sprites.PLAYER, RIDER, RIDER_RIGHT, at + Vector2(0.0, 0.0 if wins else 14.0), 0.85)
		Sprites.still(on, Sprites.ENEMY_FLY, BIRD, BIRDS_LEFT[0], at + Vector2(40.0, 15.0 if wins else 0.0), 0.85)
		_line(on, "Higher wins" if wins else "Lower loses", at + Vector2(48.0, 59.0), 9, Look.GOLD if wins else Look.SAND)

	for i: int in BIRDS_LEFT.size():
		var at: Vector2 = Vector2(left + 10.0 + i * 56.0, top + 105.0)
		Sprites.still(on, Sprites.ENEMY_FLY, BIRD, BIRDS_LEFT[i], at, 0.72)
		_line(on, WORTH[i], at + Vector2(23.0, 36.0), 9, Look.GOLD)
	Sprites.still(on, Sprites.EGG, EGG, 0, Vector2(left + 189.0, top + 109.0), 0.8)
	_line(on, "500", Vector2(left + 199.0, top + 141.0), 9, Look.GOLD)

	Sprites.still(on, Sprites.HAND, HAND, 0, Vector2(left + 8.0, top + 154.0), 0.68)
	on.draw_set_transform(Vector2(left + 190.0, top + 160.0), 0.0, Vector2(0.72, 0.72))
	eye.show(on, Vector2.ZERO, time)
	on.draw_set_transform(Vector2.ZERO)
	_line(on, "Catch eggs before they hatch", Vector2(middle, top + 155.0), 9, Look.SAND)
	_line(on, "Eggs that fall far pay more", Vector2(middle, top + 167.0), 9, Look.SAND)
	_line(on, "Beware the hand and the eye", Vector2(middle, top + 179.0), 9, Look.SAND)
	_line(on, "A life every 10,000 points", Vector2(middle, top + 191.0), 9, Look.SAND)


static func _line(on: CanvasItem, text: String, at: Vector2, points: int, colour: Color) -> void:
	ScoreBoard.write(on, Look.font(), text, at, points, colour, 0)
