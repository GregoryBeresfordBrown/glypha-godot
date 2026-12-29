extends "res://game/view.gd"
## The game in a hall drawn anew, four times as fine as the original's
## (tools/draw-hall.py draws it). The layout is the original's to the pixel.
##
## What moves is still drawn with the original's pictures: the birds, the
## eggs, the hand and the eye.

const Sprites := preload("res://game/classic_sprites.gd")
const ScoreBoard := preload("res://game/score_board.gd")
const Look := preload("res://game/look.gd")

const HALL := preload("res://assets/hall/hall.png")
const LEDGE_UPPER_LEFT := preload("res://assets/hall/ledge_upper_left.png")
const LEDGE_UPPER_RIGHT := preload("res://assets/hall/ledge_upper_right.png")
const LEDGE_MIDDLE := preload("res://assets/hall/ledge_middle.png")
const DOOR := preload("res://assets/hall/door.png")
const OBELISKS := preload("res://assets/hall/obelisks.png")
const OBELISKS_LIT := preload("res://assets/hall/obelisks_lit.png")
const LAVA := preload("res://assets/hall/lava.png")
const FLAME := preload("res://assets/hall/flame.png")

# Where each picture goes on the 640 x 460 screen (as in tools/draw-hall.py).
const LEDGE_UPPER_LEFT_AT := Rect2(0.0, 100.0, 170.0, 40.0)
const LEDGE_UPPER_RIGHT_AT := Rect2(470.0, 100.0, 170.0, 40.0)
const LEDGE_MIDDLE_AT := Rect2(223.0, 185.0, 200.0, 40.0)
const OBELISKS_AT := Rect2(150.0, 240.0, 340.0, 220.0)
const LAVA_AT := Rect2(0.0, 446.0, 640.0, 14.0)
# The lava lies left and right of the plate, which stands in it.
const LAVA_SIDES: Array[Vector2] = [Vector2(0.0, 214.0), Vector2(425.0, 640.0)]
const LAVA_WAVE := 16.0  # the lava's picture repeats every so many pixels
const LAVA_DRIFT := 5.0  # pixels a second

# The flames: where their feet are, and the picture's box around its flame.
const FLAME_FEET: Array[Vector2] = [Vector2(95.0, 341.0), Vector2(543.0, 341.0)]
const FLAME_BOX := Rect2(-16.0, -26.0, 32.0, 32.0)

# Where the numbers end on the plate, and the line they stand on.
const LIVES_END := 244.0
const SCORE_END := 345.0
const LEVEL_END := 405.0
const NUMBERS_LINE := 452.6
const NUMBERS_SIZE := 10

var _time: float = 0.0  # seconds, for what moves by itself
var _flames: Node2D = null
var _sprites: Node2D = null
var _front: Node2D = null
var _lava: Node2D = null
var _top: Node2D = null


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_flames = add_layer(_draw_flames, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	# The original's pictures are made of few pixels. Keep them square.
	_sprites = add_layer(_draw_sprites, CanvasItem.TEXTURE_FILTER_NEAREST)
	_front = add_layer(_draw_front, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	_lava = add_layer(_draw_lava, CanvasItem.TEXTURE_FILTER_LINEAR)
	_lava.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_top = add_layer(_draw_top, CanvasItem.TEXTURE_FILTER_LINEAR)


func _process(delta: float) -> void:
	# The flames and the lava move by themselves, smoothly, between the steps.
	_time += delta
	_flames.queue_redraw()
	_lava.queue_redraw()


func redraw() -> void:
	queue_redraw()
	_sprites.queue_redraw()
	_front.queue_redraw()
	_top.queue_redraw()


# The hall with its wall, and the ledges that are not there on every level.
func _draw() -> void:
	draw_texture_rect(HALL, Rect2(Vector2.ZERO, SIZE), false)
	if wall_open == 0:
		# Shut, the wall is part of the hall: the birds fly in front of it.
		draw_texture_rect(DOOR, WALL, false)
	if playing():
		if rules.num_ledges > 3:
			draw_texture_rect(LEDGE_UPPER_LEFT, LEDGE_UPPER_LEFT_AT, false)
			draw_texture_rect(LEDGE_UPPER_RIGHT, LEDGE_UPPER_RIGHT_AT, false)
		if rules.num_ledges > 5:
			draw_texture_rect(LEDGE_MIDDLE, LEDGE_MIDDLE_AT, false)


# Two flames that breathe and lean a little, each in its own time.
func _draw_flames(on: Node2D) -> void:
	for i: int in FLAME_FEET.size():
		var t: float = _time + i * 1.7
		var tall: float = 1.0 + 0.09 * sin(t * 8.3) + 0.05 * sin(t * 14.1 + 1.0)
		var wide: float = 1.0 - 0.04 * sin(t * 8.3)
		var lean: float = 0.07 * sin(t * 4.7)
		on.draw_set_transform_matrix(Transform2D(Vector2(wide, 0.0), Vector2(lean, tall), FLAME_FEET[i]))
		on.draw_texture_rect(FLAME, FLAME_BOX, false)
	on.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_sprites(on: Node2D) -> void:
	if playing():
		Sprites.draw(on, rules)


# What lies over the birds: the scores with what still stands of the wall, and
# the obelisks.
func _draw_front(on: Node2D) -> void:
	if wall_open > 0:
		ScoreBoard.draw(on, WALL, score_rows, score_marked)
		var standing: float = WALL.size.y - wall_open
		if standing > 0.0:
			var fine: float = DOOR.get_width() / WALL.size.x
			on.draw_texture_rect_region(DOOR,
					Rect2(WALL.position.x, WALL.position.y + wall_open, WALL.size.x, standing),
					Rect2(0.0, 0.0, DOOR.get_width(), standing * fine))
	var lit: bool = rules != null and rules.flash_obelisks
	on.draw_texture_rect(OBELISKS_LIT if lit else OBELISKS, OBELISKS_AT, false)


# The lava drifts sideways, over the feet of everything.
func _draw_lava(on: Node2D) -> void:
	var fine: float = LAVA.get_width() / LAVA_AT.size.x
	var drift: float = fmod(_time * LAVA_DRIFT, LAVA_WAVE)
	for side: Vector2 in LAVA_SIDES:
		on.draw_texture_rect_region(LAVA,
				Rect2(side.x, LAVA_AT.position.y, side.y - side.x, LAVA_AT.size.y),
				Rect2((side.x + drift) * fine, 0.0, (side.y - side.x) * fine, LAVA.get_height()))


# The numbers on the plate, and the lightning over everything.
func _draw_top(on: Node2D) -> void:
	if playing():
		_number(on, rules.lives_left - 1, LIVES_END)
		_number(on, rules.score, SCORE_END)
		_number(on, rules.level_on + 1, LEVEL_END)
	if rules != null and (rules.lightning_count > 0 or rules.new_game_lightning >= 0):
		_draw_bolt(on, rules.left_lightning_pts)
		_draw_bolt(on, rules.right_lightning_pts)


func _number(on: Node2D, value: int, end: float) -> void:
	var font: Font = Look.font()
	var text: String = str(value)
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, NUMBERS_SIZE).x
	on.draw_string(font, Vector2(end - wide, NUMBERS_LINE), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
			NUMBERS_SIZE, Look.SAND)


# A bolt: a white core in a haze of its own light.
func _draw_bolt(on: Node2D, bolt: Array[Vector2i]) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for point: Vector2i in bolt:
		points.append(Vector2(point))
	on.draw_polyline(points, Color(0.6, 0.75, 1.0, 0.14), 9.0, true)
	on.draw_polyline(points, Color(0.8, 0.9, 1.0, 0.3), 4.5, true)
	on.draw_polyline(points, Color(1.0, 1.0, 0.92), 1.7, true)
