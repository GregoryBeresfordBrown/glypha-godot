extends "res://game/view.gd"
## The game drawn with the original's pictures, the way the original draws it
## (the draw functions of GLGame.cpp), on its 640 x 460 screen.
##
## Two things differ from the original on purpose: the torches burn steadily
## where they flickered at random, and the scores behind the wall are in
## letters that can be read.

const Sprites := preload("res://game/classic_sprites.gd")
const ScoreBoard := preload("res://game/score_board.gd")

# Whole numbers are divided as whole numbers here, on purpose.
@warning_ignore_start("integer_division")

const BACKGROUND := preload("res://assets/classic/background.png")
const TORCHES := preload("res://assets/classic/torches.png")
const NUMBERS := preload("res://assets/classic/numbers.png")
const OBELISKS := preload("res://assets/classic/obelisks.png")
const PLATFORMS := preload("res://assets/classic/platforms.png")

# The two flames, and the order their four pictures make a flame that
# breathes: low, middle, high, middle. Each is held for FLAME_HOLD steps.
const FLAME_AT: Array[Vector2] = [Vector2(87.0, 325.0), Vector2(535.0, 325.0)]
const FLAME_ORDER: Array[int] = [2, 3, 0, 1]
const FLAME_HOLD := 5

# Where the digits go, left to right: lives (2), score (6), level (3).
const DIGIT_AT: Array[int] = [229, 237, 293, 301, 309, 317, 325, 333, 381, 389, 397]
const DIGIT_TOP := 443.0
const NO_DIGIT := 10  # the blank in the digits' picture

const LIGHTNING_YELLOW := Color(1.0, 1.0, 0.0)

var _board: Node2D = null
var _front: Node2D = null


func _init() -> void:
	# The pictures are made of few pixels. Keep them square.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The scores' letters are not made of pixels, so they get a layer of their own.
	_board = add_layer(_draw_board, CanvasItem.TEXTURE_FILTER_LINEAR)
	_front = add_layer(_draw_front, CanvasItem.TEXTURE_FILTER_NEAREST)


func redraw() -> void:
	queue_redraw()
	_board.queue_redraw()
	_front.queue_redraw()


# The hall, and everything that moves in it.
func _draw() -> void:
	draw_texture(BACKGROUND, Vector2.ZERO)
	_draw_torches()
	if playing():
		_draw_platforms()
		Sprites.draw(self, rules)


func _draw_board(on: Node2D) -> void:
	if wall_open > 0:
		ScoreBoard.draw(on, WALL, score_rows, score_marked)


# What lies over the birds and the scores: what still stands of the wall, the
# obelisks, the numbers, the lightning.
func _draw_front(on: Node2D) -> void:
	if wall_open > 0:
		var standing: float = WALL.size.y - wall_open
		if standing > 0.0:
			on.draw_texture_rect_region(BACKGROUND,
					Rect2(WALL.position.x, WALL.position.y + wall_open, WALL.size.x, standing),
					Rect2(WALL.position, Vector2(WALL.size.x, standing)))
	_draw_obelisks(on)
	if playing():
		_draw_numbers(on)
	if rules != null:
		_draw_lightning(on)


func _draw_torches() -> void:
	for i: int in FLAME_AT.size():
		# The second flame is half a breath behind the first.
		var beat: int = ticks / FLAME_HOLD + i * 2
		var picture: int = FLAME_ORDER[beat % FLAME_ORDER.size()]
		draw_texture_rect_region(TORCHES, Rect2(FLAME_AT[i], Vector2(16.0, 16.0)),
				Rect2(0.0, picture * 16.0, 16.0, 16.0))


# The upper ledges are not there on every level. The picture holds each of
# them twice: there and gone.
func _draw_platforms() -> void:
	var sides: bool = rules.num_ledges > 3
	_platform(Vector2(0.0, 105.0), 2 if sides else 3)
	_platform(Vector2(449.0, 105.0), 4 if sides else 5)
	_platform(Vector2(233.0, 190.0), 0 if rules.num_ledges > 5 else 1)


func _platform(at: Vector2, picture: int) -> void:
	draw_texture_rect_region(PLATFORMS, Rect2(at, Vector2(191.0, 32.0)),
			Rect2(0.0, picture * 32.0, 191.0, 32.0))


# The obelisks and the lava are drawn again over everything that moves, so
# that birds pass behind them. Lit by lightning they come from their own picture.
func _draw_obelisks(on: Node2D) -> void:
	if rules != null and rules.flash_obelisks:
		on.draw_texture_rect_region(OBELISKS, Rect2(161.0, 250.0, 20.0, 209.0), Rect2(0.0, 0.0, 20.0, 209.0))
		on.draw_texture_rect_region(OBELISKS, Rect2(457.0, 250.0, 20.0, 209.0), Rect2(0.0, 209.0, 20.0, 209.0))
		return
	for left: float in [161.0, 457.0]:
		var outline: PackedVector2Array = PackedVector2Array([
			Vector2(left, 450.0), Vector2(left, 269.0), Vector2(left + 11.0, 250.0),
			Vector2(left + 21.0, 269.0), Vector2(left + 21.0, 450.0),
		])
		var uvs: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in outline:
			uvs.append(point / SIZE)
		on.draw_colored_polygon(outline, Color.WHITE, uvs, BACKGROUND)
	for lava: Rect2 in [Rect2(0.0, 450.0, 214.0, 10.0), Rect2(425.0, 450.0, 215.0, 10.0)]:
		on.draw_texture_rect_region(BACKGROUND, lava, lava)


func _draw_numbers(on: Node2D) -> void:
	var lives: int = rules.lives_left - 1
	_digit(on, 0, lives / 10, lives < 100)
	_digit(on, 1, lives, false)
	var divisor: int = 100000
	for place: int in 6:
		_digit(on, 2 + place, rules.score / divisor, place < 5 and rules.score < divisor * 10)
		divisor /= 10
	var level: int = rules.level_on + 1
	_digit(on, 8, level / 100, level < 1000)
	_digit(on, 9, level / 10, level < 100)
	_digit(on, 10, level, false)


# One digit of a number. A zero that leads the number is left blank.
func _digit(on: Node2D, place: int, value: int, leading: bool) -> void:
	var digit: int = value % 10
	if digit == 0 and leading:
		digit = NO_DIGIT
	on.draw_texture_rect_region(NUMBERS, Rect2(DIGIT_AT[place], DIGIT_TOP, 8.0, 11.0),
			Rect2(0.0, digit * 11.0, 8.0, 11.0))


func _draw_lightning(on: Node2D) -> void:
	if rules.lightning_count <= 0 and rules.new_game_lightning < 0:
		return
	for bolt: Array[Vector2i] in [rules.left_lightning_pts, rules.right_lightning_pts] as Array[Array]:
		for i: int in bolt.size() - 1:
			on.draw_line(Vector2(bolt[i]), Vector2(bolt[i + 1]) - Vector2(1.0, 0.0), LIGHTNING_YELLOW, 2.0)
