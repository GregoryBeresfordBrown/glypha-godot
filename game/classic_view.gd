extends Node2D
## The game drawn with the original's pictures, the way the original draws it
## (the draw functions of GLGame.cpp), on its 640 x 460 screen.
##
## It only reads the rules. To give the game another look, write another view
## with the same few functions (tick, show_scores, hide_scores, scores_shown,
## wall_moving) and a `rules` to read.
##
## Two things differ from the original on purpose: the torches burn steadily
## where they flickered at random, and the scores behind the wall are in
## letters that can be read.

const Rules := preload("res://core/rules.gd")
const Rect := preload("res://core/rect.gd")
const Look := preload("res://game/look.gd")

# Whole numbers are divided as whole numbers here, on purpose.
@warning_ignore_start("integer_division")

const BACKGROUND := preload("res://assets/classic/background.png")
const TORCHES := preload("res://assets/classic/torches.png")
const PLAYER := preload("res://assets/classic/player.png")
const PLAYER_IDLE := preload("res://assets/classic/playerIdle.png")
const ENEMY_WALK := preload("res://assets/classic/enemyWalk.png")
const ENEMY_FLY := preload("res://assets/classic/enemyFly.png")
const EGG := preload("res://assets/classic/egg.png")
const EYE := preload("res://assets/classic/eye.png")
const HAND := preload("res://assets/classic/hand.png")
const NUMBERS := preload("res://assets/classic/numbers.png")
const OBELISKS := preload("res://assets/classic/obelisks.png")
const PLATFORMS := preload("res://assets/classic/platforms.png")

const SIZE := Vector2(640.0, 460.0)

# The two flames, and the order their four pictures make a flame that
# breathes: low, middle, high, middle. Each is held for FLAME_HOLD steps.
const FLAME_AT: Array[Vector2] = [Vector2(87.0, 325.0), Vector2(535.0, 325.0)]
const FLAME_ORDER: Array[int] = [2, 3, 0, 1]
const FLAME_HOLD := 5

# The wall in the middle, which sinks to show the scores behind it.
const WALL := Rect2(204.0, 171.0, 231.0, 199.0)
const WALL_SPEED := 3  # rows a step, as in the original

# Where the digits go, left to right: lives (2), score (6), level (3).
const DIGIT_AT: Array[int] = [229, 237, 293, 301, 309, 317, 325, 333, 381, 389, 397]
const DIGIT_TOP := 443.0
const NO_DIGIT := 10  # the blank in the digits' picture

const LIGHTNING_YELLOW := Color(1.0, 1.0, 0.0)

## The game to draw. Null, or not playing: only the hall is drawn.
var rules: Rules = null

var _ticks: int = 0  # steps of time, for what only decorates
var _wall_open: int = 0  # rows of the wall that have sunk
var _wall_goal: int = 0
var _score_rows: Array[Dictionary] = []
var _score_marked: int = -1


func _init() -> void:
	# The pictures are made of few pixels. Keep them square.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## One step of time. Call it thirty times a second, after the rules' step.
func tick() -> void:
	_ticks += 1
	if _wall_open < _wall_goal:
		_wall_open = mini(_wall_open + WALL_SPEED, _wall_goal)
	queue_redraw()


## Sinks the wall to show the scores, best first. `marked` is the row of the
## game just played, or -1.
func show_scores(rows: Array[Dictionary], marked: int) -> void:
	_score_rows = rows
	_score_marked = marked
	_wall_goal = int(WALL.size.y)


## Puts the wall back at once.
func hide_scores() -> void:
	_wall_goal = 0
	_wall_open = 0
	queue_redraw()


func scores_shown() -> bool:
	return _wall_goal > 0


func wall_moving() -> bool:
	return _wall_open < _wall_goal


func _draw() -> void:
	draw_texture(BACKGROUND, Vector2.ZERO)
	_draw_torches()
	var playing: bool = rules != null and rules.playing
	if playing:
		_draw_platforms()
		_draw_hand()
		_draw_eye()
		_draw_player()
		_draw_enemies()
	_draw_scores()
	_draw_obelisks()
	if playing:
		_draw_numbers()
	if rules != null:
		_draw_lightning()


func _draw_torches() -> void:
	for i: int in FLAME_AT.size():
		# The second flame is half a breath behind the first.
		var beat: int = _ticks / FLAME_HOLD + i * 2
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


func _draw_hand() -> void:
	if rules.hand.mode == Rules.OUT_GRABETH:
		draw_texture_rect_region(HAND, _box(rules.hand.dest), Rect2(0.0, 0.0, 56.0, 57.0))
	elif rules.hand.mode == Rules.CLUTCHING:
		draw_texture_rect_region(HAND, _box(rules.hand.dest), Rect2(0.0, 57.0, 56.0, 57.0))


func _draw_eye() -> void:
	if rules.eye.mode == Rules.STALKING:
		draw_texture_rect_region(EYE, _box(rules.eye.dest),
				Rect2(0.0, rules.eye.src_num * 31.0, 48.0, 31.0))


func _draw_player() -> void:
	var p: Rules.PlayerState = rules.player
	if rules.even_frame and p.mode == Rules.IDLE:
		# Just placed: it shimmers until a key is pressed.
		draw_texture_rect(PLAYER_IDLE, _box(p.dest), false)
	else:
		draw_texture_rect_region(PLAYER, _box(p.dest), _player_picture(p))
	if p.wrapping:
		draw_texture_rect_region(PLAYER, _box(p.wrap_dest), _player_picture(p))


func _player_picture(p: Rules.PlayerState) -> Rect2:
	var picture: Rect2 = _box(rules.player_rects[p.src_num])
	if p.mode == Rules.BONES:
		picture.size.y = p.frame  # the pile of bones sinks away row by row
	return picture


func _draw_enemies() -> void:
	for i: int in rules.num_enemies:
		var e: Rules.EnemyState = rules.enemies[i]
		match e.mode:
			Rules.SPAWNING:
				# It rises out of the ledge row by row.
				var picture: Rect2 = _enemy_picture(e.src_num)
				picture.size.y = e.frame
				draw_texture_rect_region(ENEMY_WALK, _box(e.dest), picture)
			Rules.FLYING:
				_draw_across_the_edge(ENEMY_FLY, e.dest, _enemy_picture(e.src_num))
			Rules.WALKING:
				draw_texture_rect_region(ENEMY_WALK, _box(e.dest), _enemy_picture(e.src_num))
			Rules.FALLING:
				_draw_across_the_edge(EGG, e.dest, Rect2(0.0, 0.0, 24.0, 24.0))
			Rules.EGG_TIMER:
				# In its last steps the egg sinks away row by row.
				_draw_across_the_edge(EGG, e.dest, Rect2(0.0, 0.0, 24.0, minf(e.frame, 24.0)))


# Pictures 0 to 11 are the walking ones (48 x 48), 12 to 23 the flying ones (64 x 40).
func _enemy_picture(number: int) -> Rect2:
	if number < 12:
		return Rect2(0.0, number * 48.0, 48.0, 48.0)
	return Rect2(0.0, (number - 12) * 40.0, 64.0, 40.0)


# Draws a picture, and once more at the other side when it hangs over an edge
# of the screen.
func _draw_across_the_edge(texture: Texture2D, dest: Rect, picture: Rect2) -> void:
	var box: Rect2 = _box(dest)
	draw_texture_rect_region(texture, box, picture)
	if dest.right > 640:
		box.position.x -= 640.0
		draw_texture_rect_region(texture, box, picture)
	elif dest.left < 0:
		box.position.x += 640.0
		draw_texture_rect_region(texture, box, picture)


# The obelisks and the lava are drawn again over everything that moves, so
# that birds pass behind them. Lit by lightning they come from their own picture.
func _draw_obelisks() -> void:
	if rules != null and rules.flash_obelisks:
		draw_texture_rect_region(OBELISKS, Rect2(161.0, 250.0, 20.0, 209.0), Rect2(0.0, 0.0, 20.0, 209.0))
		draw_texture_rect_region(OBELISKS, Rect2(457.0, 250.0, 20.0, 209.0), Rect2(0.0, 209.0, 20.0, 209.0))
		return
	for left: float in [161.0, 457.0]:
		var outline: PackedVector2Array = PackedVector2Array([
			Vector2(left, 450.0), Vector2(left, 269.0), Vector2(left + 11.0, 250.0),
			Vector2(left + 21.0, 269.0), Vector2(left + 21.0, 450.0),
		])
		var uvs: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in outline:
			uvs.append(point / SIZE)
		draw_colored_polygon(outline, Color.WHITE, uvs, BACKGROUND)
	for lava: Rect2 in [Rect2(0.0, 450.0, 214.0, 10.0), Rect2(425.0, 450.0, 215.0, 10.0)]:
		draw_texture_rect_region(BACKGROUND, lava, lava)


func _draw_numbers() -> void:
	var lives: int = rules.lives_left - 1
	_digit(0, lives / 10, lives < 100)
	_digit(1, lives, false)
	var divisor: int = 100000
	for place: int in 6:
		_digit(2 + place, rules.score / divisor, place < 5 and rules.score < divisor * 10)
		divisor /= 10
	var level: int = rules.level_on + 1
	_digit(8, level / 100, level < 1000)
	_digit(9, level / 10, level < 100)
	_digit(10, level, false)


# One digit of a number. A zero that leads the number is left blank.
func _digit(place: int, value: int, leading: bool) -> void:
	var digit: int = value % 10
	if digit == 0 and leading:
		digit = NO_DIGIT
	draw_texture_rect_region(NUMBERS, Rect2(DIGIT_AT[place], DIGIT_TOP, 8.0, 11.0),
			Rect2(0.0, digit * 11.0, 8.0, 11.0))


func _draw_lightning() -> void:
	if rules.lightning_count <= 0 and rules.new_game_lightning < 0:
		return
	_draw_bolt(rules.left_lightning_pts)
	_draw_bolt(rules.right_lightning_pts)


func _draw_bolt(bolt: Array[Vector2i]) -> void:
	for i: int in bolt.size() - 1:
		draw_line(Vector2(bolt[i]), Vector2(bolt[i + 1]) - Vector2(1.0, 0.0), LIGHTNING_YELLOW, 2.0)


# The scores, and over them what is left of the wall.
func _draw_scores() -> void:
	if _wall_open <= 0:
		return
	draw_rect(WALL, Look.INK)

	var font: Font = Look.font()
	var left: float = WALL.position.x
	var top: float = WALL.position.y
	_text(font, "BEST GAMES", Vector2(left + WALL.size.x / 2.0, top + 19.0), 11, Look.GOLD, 0)
	if _score_rows.is_empty():
		_text(font, "None yet", Vector2(left + WALL.size.x / 2.0, top + 104.0), 11, Look.SAND, 0)
	else:
		var faint: Color = Color(Look.SAND, 0.55)
		_text(font, "SCORE", Vector2(left + 150.0, top + 37.0), 7, faint, 1)
		_text(font, "LEVEL", Vector2(left + 213.0, top + 37.0), 7, faint, 1)
	for i: int in _score_rows.size():
		var baseline: float = top + 53.0 + i * 15.0
		var colour: Color = Look.SAND
		if i == _score_marked:
			draw_rect(Rect2(left + 8.0, baseline - 11.0, WALL.size.x - 16.0, 15.0), Look.GOLD)
			colour = Look.INK
		_text(font, str(i + 1), Vector2(left + 30.0, baseline), 11, colour, 1)
		_text(font, str(int(_score_rows[i]["score"])), Vector2(left + 150.0, baseline), 11, colour, 1)
		_text(font, str(int(_score_rows[i]["level"])), Vector2(left + 213.0, baseline), 11, colour, 1)

	var standing: float = WALL.size.y - _wall_open
	if standing > 0.0:
		draw_texture_rect_region(BACKGROUND,
				Rect2(left, top + _wall_open, WALL.size.x, standing),
				Rect2(left, top, WALL.size.x, standing))


# Writes at a baseline. side: 0 centred on the point, 1 ending at it.
func _text(font: Font, text: String, at: Vector2, font_size: int, colour: Color, side: int) -> void:
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var start: Vector2 = at - Vector2(wide / 2.0 if side == 0 else wide, 0.0)
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, colour)


func _box(rect: Rect) -> Rect2:
	return Rect2(rect.left, rect.top, rect.right - rect.left, rect.bottom - rect.top)
