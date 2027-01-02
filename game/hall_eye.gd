extends RefCounted
## The eye that hunts. Its lids are pictures, numbered as the rules number
## them; what lives in it is moved here: the iris looks at the rider, and the
## snakes that hang from it wave. For some steps before the rules let it
## appear it is seen coming, shut, in the eye cut into the wall, which has its
## lines (tools/draw-sprites.py draws the pictures and writes the shapes).

const Rules := preload("res://core/rules.gd")
const Glide := preload("res://game/glide.gd")

const WHITE := preload("res://assets/hall/eye.png")
const LIDS := preload("res://assets/hall/eye_lids.png")
const IRIS := preload("res://assets/hall/eye_iris.png")
const SNAKE := preload("res://assets/hall/snake.png")
const SHAPES := preload("res://assets/hall/eye_shapes.json")

# As in tools/draw-sprites.py: how fine the pictures are, the room round each
# on its sheet, and their sizes.
const FINE := 8.0
const MARGIN := 4.0
const SIZE := Vector2(48.0, 31.0)
const IRIS_SIZE := Vector2(14.0, 14.0)
const SNAKE_SIZE := Vector2(24.0, 5.2)
const SHUT := 3  # the picture with the lids shut

const WAKES := 90  # steps before it appears that it is seen coming
const LOOKS_AS_FAR_AS := Vector2(9.0, 1.6)  # how far the iris goes from the middle
const TURNS := 7.0  # how fast the iris follows, per second
const NEAR := 30.0  # nearer than this it looks less far aside
const SWING := 2.2  # how far a snake's head swings to a side
const WAVES := 1.0  # waves along a snake
const WAVE_SPEED := 0.75  # waves a second
const LEANS := Vector2(3.2, 1.2)  # how far the heads lean the way the eye looks

var _looks: Vector2 = Vector2.ZERO  # where the iris is, each way from -1 to 1
var _middle: Vector2 = Vector2.ZERO
var _lids: Array[PackedVector2Array] = []
var _snakes: Array[PackedVector2Array] = []


func _init() -> void:
	var shapes: Dictionary = SHAPES.data
	_middle = _point(shapes["middle"])
	for outline: Array in shapes["lids"]:
		_lids.append(_points(outline))
	for line: Array in shapes["snakes"]:
		_snakes.append(_points(line))


## Turns the iris a little further to where the rider is.
func follow(delta: float, rules: Rules, glide: Glide) -> void:
	var to: Vector2 = Vector2.ZERO
	var p: Rules.PlayerState = rules.player
	if rules.eye.mode == Rules.STALKING and (p.mode == Rules.FLYING or p.mode == Rules.WALKING):
		var away: Vector2 = glide.box(&"player", p.dest).get_center() \
				- (glide.box(&"eye", rules.eye.dest).position + _middle)
		to = away.normalized() * minf(away.length() / NEAR, 1.0)
	_looks = _looks.lerp(to, minf(delta * TURNS, 1.0))


func draw(on: CanvasItem, rules: Rules, glide: Glide, time: float) -> void:
	var eye: Rules.EyeState = rules.eye
	var at: Vector2 = glide.box(&"eye", eye.dest).position
	if eye.mode == Rules.STALKING:
		_draw(on, at, eye.src_num, 1.0, time)
	elif eye.frame > 0 and eye.frame <= WAKES:
		# Waiting, and nearly there: eye.frame is the steps it has left.
		_draw(on, at, SHUT, clampf(1.0 - (eye.frame + 1.0 - glide.part) / WAKES, 0.0, 1.0), time)


# `life` is how far it has come out of the wall: 0 not at all, 1 wholly.
## Draws it open at a place, for a picture of it.
func show(on: CanvasItem, at: Vector2, time: float) -> void:
	_draw(on, at, 0, 1.0, time)


func _draw(on: CanvasItem, at: Vector2, picture: int, life: float, time: float) -> void:
	var tint: Color = Color(1.0, 1.0, 1.0, life * life)
	for number: int in _snakes.size():
		_draw_snake(on, at, number, life, time, tint)
	_frame(on, WHITE, picture, at, tint)
	if not _lids[picture].is_empty():
		_draw_iris(on, at, _lids[picture], tint)
		_frame(on, LIDS, picture, at, tint)


func _frame(on: CanvasItem, sheet: Texture2D, number: int, at: Vector2, tint: Color) -> void:
	var cell: Vector2 = SIZE + Vector2(2.0 * MARGIN, 2.0 * MARGIN)
	on.draw_texture_rect_region(sheet, Rect2(at - Vector2(MARGIN, MARGIN), cell),
			Rect2(0.0, number * cell.y * FINE, cell.x * FINE, cell.y * FINE), tint)


# The iris where the eye looks, and only as much of it as the lids leave open.
func _draw_iris(on: CanvasItem, at: Vector2, lids: PackedVector2Array, tint: Color) -> void:
	var cell: Vector2 = IRIS_SIZE + Vector2(2.0 * MARGIN, 2.0 * MARGIN)
	var corner: Vector2 = _middle + _looks * LOOKS_AS_FAR_AS - cell / 2.0
	var picture: PackedVector2Array = [corner, corner + Vector2(cell.x, 0.0), corner + cell,
			corner + Vector2(0.0, cell.y)]
	for seen: PackedVector2Array in Geometry2D.intersect_polygons(picture, lids):
		if seen.size() < 3:
			continue
		var where: PackedVector2Array = PackedVector2Array()
		var of_the_picture: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in seen:
			where.append(at + point)
			of_the_picture.append((point - corner) / cell)
		on.draw_colored_polygon(where, tint, of_the_picture, IRIS)


# A snake's picture lies straight. It is laid along the snake's line, which
# waves from the eye to the head, more the further from the eye.
func _draw_snake(on: CanvasItem, at: Vector2, number: int, life: float, time: float, tint: Color) -> void:
	var rest: PackedVector2Array = _snakes[number]
	var last: int = rest.size() - 1
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in rest.size():
		var along: float = float(i) / last
		var aside: Vector2 = (rest[mini(i + 1, last)] - rest[maxi(i - 1, 0)]).orthogonal().normalized()
		var swing: float = sin(TAU * (WAVES * along - WAVE_SPEED * time) + number * 2.1) * SWING * pow(along, 1.2)
		line.append(at + rest[i] + (aside * swing + _looks * LEANS * along * along) * life)

	# A strip of the picture from point to point, both edges at each point.
	var cell: Vector2 = SNAKE_SIZE + Vector2(2.0 * MARGIN, 2.0 * MARGIN)
	var half_wide: float = SNAKE_SIZE.y / 2.0 + 0.5
	var edges: PackedVector2Array = PackedVector2Array()
	var of_the_picture: PackedVector2Array = PackedVector2Array()
	var corners: PackedInt32Array = PackedInt32Array()
	for i: int in line.size():
		var across: Vector2 = _aside(line, i) * half_wide
		var u: float = (MARGIN + SNAKE_SIZE.x * i / last) / cell.x
		edges.append(line[i] - across)
		edges.append(line[i] + across)
		of_the_picture.append(Vector2(u, (cell.y / 2.0 - half_wide) / cell.y))
		of_the_picture.append(Vector2(u, (cell.y / 2.0 + half_wide) / cell.y))
		if i < last:
			corners.append_array([2 * i, 2 * i + 2, 2 * i + 3, 2 * i, 2 * i + 3, 2 * i + 1])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), corners, edges, [tint], of_the_picture,
			PackedInt32Array(), PackedFloat32Array(), SNAKE.get_rid())


# The way across a line at one of its points, a length of 1.
func _aside(line: PackedVector2Array, i: int) -> Vector2:
	return (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).orthogonal().normalized()


static func _point(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])


static func _points(pairs: Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for pair: Array in pairs:
		out.append(_point(pair))
	return out
