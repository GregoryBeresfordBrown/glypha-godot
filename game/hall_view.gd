extends "res://game/view.gd"
## The picture of the game: a hall four times as fine as the original's
## (tools/draw-hall.py draws it) and in it the rider, the beasts, the eye and
## the hand eight times as fine (tools/draw-sprites.py). The layout and every
## pose are the original's to the pixel.
##
## The rules step thirty times a second; this draws as often as the
## screen shows a picture, each figure on its way from one step to the next.

const Sprites := preload("res://game/hall_sprites.gd")
const Eye := preload("res://game/hall_eye.gd")
const ScoreBoard := preload("res://game/score_board.gd")
const HelpBoard := preload("res://game/help_board.gd")
const TouchControls := preload("res://game/touch_controls.gd")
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
const PERCH := preload("res://assets/hall/perch.png")

# Where each picture goes on the 640 x 460 screen (as in tools/draw-hall.py).
const LEDGE_UPPER_LEFT_AT := Rect2(0.0, 100.0, 170.0, 40.0)
const LEDGE_UPPER_RIGHT_AT := Rect2(470.0, 100.0, 170.0, 40.0)
const LEDGE_MIDDLE_AT := Rect2(223.0, 185.0, 200.0, 40.0)
const OBELISKS_AT := Rect2(150.0, 240.0, 340.0, 220.0)
const LAVA_AT := Rect2(0.0, 446.0, 640.0, 14.0)
# The lava lies left and right of the plate, which stands in it.
const LAVA_SIDES: Array[Vector2] = [Vector2(0.0, 214.0), Vector2(425.0, 640.0)]
const LAVA_REPEAT := 640.0  # the lava's picture repeats every so many pixels
const LAVA_DRIFT := 3.0  # pixels a second: it is thick
const LAVA_SURFACE := 450.6
# The lava lies flat. Now and then a bubble swells on it and pops, or sinks back.
const BUBBLE_EVERY := Vector2(0.4, 1.8)  # seconds from one to the next, least and most
const BUBBLE_SIZE := Vector2(2.2, 5.5)  # how wide across half of it gets
const BUBBLE_SWELL := Vector2(0.5, 1.1)  # seconds it takes
# Where the hand lurks the lava simmers all the time, so that the place can be told.
const SIMMER := Vector2(54.0, 138.0)
const SIMMER_EVERY := Vector2(0.1, 0.45)
const SIMMER_SIZE := Vector2(1.0, 2.4)
const SIMMER_SWELL := Vector2(0.25, 0.5)
const DROP_FALL := 170.0  # how fast what a bubble throws up comes down again
# The hand drips while it is out: from where lava hangs on its picture
# (tools/draw-sprites.py), as places in the hand's own box.
const DRIP_FROM: Array[Vector2] = [Vector2(12.8, 28.8), Vector2(21.8, 32.8), Vector2(26.6, 36.6),
		Vector2(32.6, 47.0)]
const DRIP_EVERY := Vector2(0.07, 0.28)  # seconds from one drop to the next, least and most
const DRIP_FALL := 420.0  # how fast a drop gains speed
const OBELISK_FEET: Array[float] = [171.5, 467.5]  # no bubbles under these
# The perch of a rider who comes back at the top: its picture's box, from the
# rider's left and the hall's top (as in tools/draw-hall.py).
const PERCH_AT := Rect2(-12.0, 0.0, 84.0, 72.0)
const PERCH_LIFTS := 0.45  # seconds it takes to go back up when he has left it

# The flames: where their feet are, and the picture's box around its flame.
const FLAME_FEET: Array[Vector2] = [Vector2(95.0, 341.0), Vector2(543.0, 341.0)]
const FLAME_BOX := Rect2(-16.0, -26.0, 32.0, 32.0)

# Where the numbers end on the plate, and the line they stand on.
const LIVES_END := 244.0
const SCORE_END := 345.0
const LEVEL_END := 405.0
const NUMBERS_LINE := 452.6
const NUMBERS_SIZE := 10

# Points won float up from where they were won, small, and fade.
const POINTS_SIZE := 8
const POINTS_LAST := 0.9  # seconds
const POINTS_RISE := 15.0
const POINTS_APART := 9.0  # between two won at the same place and time

class Points:
	var text: String = ""
	var at: Vector2 = Vector2.ZERO  # the middle of it
	var born: float = 0.0


# A bubble on the lava.
class Bubble:
	var at: float = 0.0  # where along the lava
	var born: float = 0.0
	var swell: float = 0.0  # seconds it grows
	var size: float = 0.0
	var pops: bool = false  # or sinks back
	var drops: PackedVector2Array = PackedVector2Array()  # how what it throws up sets off


var _time: float = 0.0  # seconds, for what moves by itself
var _bubbles: Array[Bubble] = []
var _points: Array[Points] = []
var _next_bubble: float = 0.0
var _next_simmer: float = 0.0
var _drips: Array[Vector3] = []  # each: where it is (x, y) and how fast it falls (z)
var _next_drip: float = 0.0
var _eye: Eye = Eye.new()
var _on_perch: bool = false  # the rider waits at the top
var _perch_left: float = 0.0  # where the perch hangs: the rider's left there
var _perch_free: float = -100.0  # when he left it
# The bubbles' own chance. Never the rules': theirs is part of the game.
var _chance: RandomNumberGenerator = RandomNumberGenerator.new()
var _flames: Node2D = null
var _sprites: Node2D = null
var _front: Node2D = null
var _lava: Node2D = null
var _top: Node2D = null
var _won: Node2D = null


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_flames = add_layer(_draw_flames, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	_sprites = add_layer(_draw_sprites, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	_front = add_layer(_draw_front, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	_lava = add_layer(_draw_lava, CanvasItem.TEXTURE_FILTER_LINEAR)
	_lava.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_top = add_layer(_draw_top, CanvasItem.TEXTURE_FILTER_LINEAR)
	_won = add_layer(_draw_points, CanvasItem.TEXTURE_FILTER_LINEAR)


func _process(delta: float) -> void:
	# The flames and the lava move by themselves, smoothly, between the steps,
	# and the figures glide from where a step left them to where the next did.
	_time += delta
	glide.follow_the_clock()
	_drip(delta)
	if playing():
		_eye.follow(delta, rules, glide)
	_watch_the_perch()
	_sprites.queue_redraw()
	if _time >= _next_bubble:
		_bubbles.append(_new_bubble(BUBBLE_SIZE, BUBBLE_SWELL, _somewhere_on_the_lava(), 0.65))
		_next_bubble = _time + _chance.randf_range(BUBBLE_EVERY.x, BUBBLE_EVERY.y)
	if _time >= _next_simmer:
		_bubbles.append(_new_bubble(SIMMER_SIZE, SIMMER_SWELL, _chance.randf_range(SIMMER.x, SIMMER.y), 0.8))
		_next_simmer = _time + _chance.randf_range(SIMMER_EVERY.x, SIMMER_EVERY.y)
	_bubbles = _bubbles.filter(func(bubble: Bubble) -> bool: return _time - bubble.born < bubble.swell + 0.7)
	_points = _points.filter(func(won: Points) -> bool: return _time - won.born < POINTS_LAST)
	_flames.queue_redraw()
	_lava.queue_redraw()
	_won.queue_redraw()


## Shows the points a step of the rules gave, where they were won.
func show_points(events: Array[Dictionary]) -> void:
	for event: Dictionary in events:
		match event["kind"]:
			Rules.EV_ENEMY_KILLED:
				var egg: Rect2 = glide.whole(rules.enemies[event["enemy"]].dest)
				_win(str(event["points"]), egg.get_center() - Vector2(0.0, 14.0))
			Rules.EV_EGG_CAUGHT:
				_win(str(event["points"]), Vector2(event["left"] + 12.0, event["top"] - 2.0))
			Rules.EV_EYE_KILLED:
				var rider: Rect2 = glide.whole(rules.player.dest)
				_win(str(event["points"]), Vector2(rider.get_center().x, rider.position.y - 4.0))
			Rules.EV_EXTRA_LIFE:
				_win("+1", Vector2(LIVES_END - 4.0, NUMBERS_LINE - 34.0))


func _win(text: String, at: Vector2) -> void:
	var won: Points = Points.new()
	won.text = text
	won.at = Vector2(clampf(at.x, 16.0, SIZE.x - 16.0), maxf(at.y, POINTS_RISE + 10.0))
	won.born = _time
	for other: Points in _points:
		if _time - other.born < 0.3 and absf(other.at.x - won.at.x) < 22.0 and absf(other.at.y - won.at.y) < POINTS_APART:
			won.at.y = other.at.y + POINTS_APART
	_points.append(won)


func _draw_points(on: Node2D) -> void:
	var font: Font = Look.font()
	for won: Points in _points:
		var age: float = (_time - won.born) / POINTS_LAST
		# It rises fast, then slower, and fades in its second half.
		var up: float = (1.0 - (1.0 - age) * (1.0 - age)) * POINTS_RISE
		var seen: float = clampf(2.0 - 2.0 * age, 0.0, 1.0) * 0.9
		var wide: float = font.get_string_size(won.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, POINTS_SIZE).x
		var start: Vector2 = won.at - Vector2(wide / 2.0, up)
		on.draw_string_outline(font, start, won.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, POINTS_SIZE, 2, Color(Look.INK, seen * 0.7))
		on.draw_string(font, start, won.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, POINTS_SIZE, Color(Look.SAND, seen))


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
		for drip: Vector3 in _drips:
			_draw_drip(on, drip)
		_eye.draw(on, rules, glide, _time)
		_draw_perch(on)
		Sprites.draw(on, rules, glide, _time)


# A rider who comes back at the top waits on a perch let down for him. The
# rules know no perch: it is there while he waits and goes up when he leaves.
func _watch_the_perch() -> void:
	var waits: bool = playing() and rules.player.mode == Rules.IDLE and rules.player.at_the_top
	if waits:
		_perch_left = rules.player.dest.left
	elif _on_perch:
		_perch_free = _time
	_on_perch = waits


func _draw_perch(on: Node2D) -> void:
	var gone: float = 0.0 if _on_perch else (_time - _perch_free) / PERCH_LIFTS
	if gone >= 1.0:
		return
	var up: float = gone * gone * PERCH_AT.size.y
	on.draw_texture_rect(PERCH, Rect2(_perch_left + PERCH_AT.position.x, PERCH_AT.position.y - up,
			PERCH_AT.size.x, PERCH_AT.size.y), false)


# Lets lava drip off the hand while it is out, and fall into the lava below.
func _drip(delta: float) -> void:
	var out: bool = playing() and (rules.hand.mode == Rules.OUT_GRABETH or rules.hand.mode == Rules.CLUTCHING)
	if out and _time >= _next_drip:
		var from: Vector2 = glide.box(&"hand", rules.hand.dest).position \
				+ DRIP_FROM[_chance.randi_range(0, DRIP_FROM.size() - 1)]
		if from.y < LAVA_SURFACE:
			_drips.append(Vector3(from.x, from.y, 0.0))
		_next_drip = _time + _chance.randf_range(DRIP_EVERY.x, DRIP_EVERY.y)
	for i: int in _drips.size():
		var drip: Vector3 = _drips[i]
		drip.z += DRIP_FALL * delta
		drip.y += drip.z * delta
		_drips[i] = drip
	_drips = _drips.filter(func(drip: Vector3) -> bool: return drip.y < LAVA_SURFACE)


# A bead of lava with a tail that grows the faster it falls.
func _draw_drip(on: Node2D, drip: Vector3) -> void:
	var tail: float = 2.2 + drip.z * 0.02
	var dark: Color = Color(0.48, 0.11, 0.03)
	on.draw_colored_polygon([Vector2(drip.x - 1.15, drip.y), Vector2(drip.x, drip.y - tail - 0.6),
			Vector2(drip.x + 1.15, drip.y)], dark)
	on.draw_circle(Vector2(drip.x, drip.y), 1.3, dark, true, -1.0, true)
	on.draw_colored_polygon([Vector2(drip.x - 0.75, drip.y), Vector2(drip.x, drip.y - tail),
			Vector2(drip.x + 0.75, drip.y)], Color(1.0, 0.6, 0.14))
	on.draw_circle(Vector2(drip.x, drip.y), 0.9, Color(1.0, 0.74, 0.26), true, -1.0, true)


# What lies over the birds: the scores or the help with what still stands of the wall, and
# the obelisks.
func _draw_front(on: Node2D) -> void:
	if wall_open > 0:
		if help:
			HelpBoard.draw(on, WALL, _eye, _time, TouchControls.wanted())
		elif result.is_empty():
			ScoreBoard.draw(on, WALL, score_rows, classic_rows)
		else:
			ScoreBoard.draw_result(on, WALL, score_rows, score_marked, result, result_age)
		var standing: float = WALL.size.y - wall_open
		if standing > 0.0:
			var fine: float = DOOR.get_width() / WALL.size.x
			on.draw_texture_rect_region(DOOR,
					Rect2(WALL.position.x, WALL.position.y + wall_open, WALL.size.x, standing),
					Rect2(0.0, 0.0, DOOR.get_width(), standing * fine))
	var lit: bool = playing() and rules.flash_obelisks
	on.draw_texture_rect(OBELISKS_LIT if lit else OBELISKS, OBELISKS_AT, false)


# The lava drifts sideways, thick and flat, over the feet of everything.
func _draw_lava(on: Node2D) -> void:
	var fine: float = LAVA.get_width() / LAVA_AT.size.x
	var drift: float = fmod(_time * LAVA_DRIFT, LAVA_REPEAT)
	for side: Vector2 in LAVA_SIDES:
		on.draw_texture_rect_region(LAVA,
				Rect2(side.x, LAVA_AT.position.y, side.y - side.x, LAVA_AT.size.y),
				Rect2((side.x + drift) * fine, 0.0, (side.y - side.x) * fine, LAVA.get_height()))
	for bubble: Bubble in _bubbles:
		_draw_bubble(on, bubble)


func _new_bubble(sizes: Vector2, swells: Vector2, at: float, pops: float) -> Bubble:
	var bubble: Bubble = Bubble.new()
	bubble.at = at
	bubble.born = _time
	bubble.size = _chance.randf_range(sizes.x, sizes.y)
	bubble.swell = _chance.randf_range(swells.x, swells.y)
	bubble.pops = _chance.randf() < pops
	# A bigger bubble throws more, and further.
	for i: int in 2 + int(bubble.size):
		bubble.drops.append(Vector2(_chance.randf_range(-5.0, 5.0), _chance.randf_range(7.0, 11.0)) * bubble.size)
	return bubble


# A place on the lava: left or right of the plate, and not under an obelisk.
func _somewhere_on_the_lava() -> float:
	for attempt: int in 8:
		var side: Vector2 = LAVA_SIDES[_chance.randi_range(0, LAVA_SIDES.size() - 1)]
		var at: float = _chance.randf_range(side.x + 6.0, side.y - 6.0)
		var clear: bool = true
		for foot: float in OBELISK_FEET:
			if absf(at - foot) < 16.0:
				clear = false
		if clear:
			return at
	return 30.0


func _draw_bubble(on: Node2D, bubble: Bubble) -> void:
	var age: float = _time - bubble.born
	if age < bubble.swell:
		# It swells fast, then slower, and glows more the fuller it is.
		var grown: float = age / bubble.swell
		_draw_dome(on, bubble.at, bubble.size * (1.0 - (1.0 - grown) * (1.0 - grown)), grown)
		return
	var after: float = age - bubble.swell
	if not bubble.pops:
		# A gloop: it sinks back.
		_draw_dome(on, bubble.at, bubble.size * maxf(0.0, 1.0 - after / 0.45), 1.0)
		return
	# A pop: what it throws up, and the ring it leaves on the surface.
	var fading: float = maxf(0.0, 1.0 - after / 0.6)
	for drop: Vector2 in bubble.drops:
		var up: float = drop.y * after - 0.5 * DROP_FALL * after * after
		if up > 0.0:
			on.draw_circle(Vector2(bubble.at + drop.x * after, LAVA_SURFACE - up), 0.35 + bubble.size * 0.16,
					Color(1.0, 0.86, 0.42, fading), true, -1.0, true)
	var ring: float = bubble.size * (1.0 + after * 3.5)
	on.draw_line(Vector2(bubble.at - ring, LAVA_SURFACE), Vector2(bubble.at + ring, LAVA_SURFACE),
			Color(1.0, 0.97, 0.78, maxf(0.0, 0.9 - after * 2.4)), 0.9, true)


# Half a bubble standing on the lava, `wide` across half of it.
func _draw_dome(on: Node2D, at: float, wide: float, glow: float) -> void:
	if wide < 0.4:
		return
	var outline: PackedVector2Array = PackedVector2Array()
	for i: int in 13:
		var turn: float = PI + PI * i / 12.0
		outline.append(Vector2(at + cos(turn) * wide, LAVA_SURFACE + sin(turn) * wide * 0.8))
	on.draw_colored_polygon(outline, Color(1.0, 0.5, 0.12).lerp(Color(1.0, 0.86, 0.45), glow))
	on.draw_polyline(outline, Color(1.0, 0.98, 0.82, 0.95), 0.6, true)
	on.draw_circle(Vector2(at - wide * 0.35, LAVA_SURFACE - wide * 0.45), wide * 0.16,
			Color(1.0, 1.0, 0.95, 0.85), true, -1.0, true)


# The numbers on the plate, and the lightning over everything.
func _draw_top(on: Node2D) -> void:
	if playing():
		_number(on, rules.lives_left - 1, LIVES_END)
		_number(on, rules.score, SCORE_END)
		_number(on, rules.level_on + 1, LEVEL_END)
	if playing() and (rules.lightning_count > 0 or rules.new_game_lightning >= 0):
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
