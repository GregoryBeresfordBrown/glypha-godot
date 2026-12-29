extends RefCounted
## Everything that moves, drawn with the pictures of the new look
## (tools/draw-sprites.py draws them): the rider on the bird, the beasts and
## their eggs, the eye, and the hand, which here is a clawed hand of rock
## with the fire still in it, risen from the lava.
##
## Each picture is the original's pose in the original's box, so what is seen
## is what the rules play with. Which picture is shown when is the original's
## (the draw functions of GLGame.cpp), with three liberties: a rider who has
## not moved yet glows softly and does not flicker, the hand trails lava, and
## everything is drawn on its way from the step before to the last one
## (glide.gd).

const Rules := preload("res://core/rules.gd")
const Rect := preload("res://core/rect.gd")
const Glide := preload("res://game/glide.gd")

const PLAYER := preload("res://assets/hall/player.png")
const PLAYER_IDLE := preload("res://assets/hall/player_idle.png")
const ENEMY_WALK := preload("res://assets/hall/enemy_walk.png")
const ENEMY_FLY := preload("res://assets/hall/enemy_fly.png")
const EGG := preload("res://assets/hall/egg.png")
const EYE := preload("res://assets/hall/eye.png")
const HAND := preload("res://assets/hall/hand.png")

# As in tools/draw-sprites.py: how fine the pictures are, and the room round
# every frame on its sheet.
const FINE := 8.0
const MARGIN := 4.0

const SCREEN_WIDE := 640.0
const LAVA_SURFACE := 451.0
const LAVA_DARK := Color(0.05, 0.02, 0.015)


static func draw(on: CanvasItem, rules: Rules, glide: Glide, time: float) -> void:
	_draw_hand(on, rules, glide)
	_draw_eye(on, rules, glide)
	_draw_player(on, rules, glide, time)
	_draw_enemies(on, rules, glide)


# Draws frame `number` of a sheet whose frames are `frame` in size, in the box
# the rules give. Only as many rows as the box is tall are shown; `sunk` says
# that the rest is in the ground, so nothing is drawn under the box.
static func _frame(on: CanvasItem, sheet: Texture2D, frame: Vector2, number: int, box: Rect2,
		sunk: bool = false, tint: Color = Color.WHITE) -> void:
	var rows: float = box.size.y + (MARGIN if sunk else 2.0 * MARGIN)
	var cell: Vector2 = frame + Vector2(2.0 * MARGIN, 2.0 * MARGIN)
	on.draw_texture_rect_region(sheet,
			Rect2(box.position.x - MARGIN, box.position.y - MARGIN, cell.x, rows),
			Rect2(0.0, number * cell.y * FINE, cell.x * FINE, rows * FINE), tint)


# The same, and once more at the other side when the box hangs over an edge
# of the screen.
static func _frame_across_the_edge(on: CanvasItem, sheet: Texture2D, frame: Vector2, number: int, box: Rect2,
		sunk: bool = false) -> void:
	_frame(on, sheet, frame, number, box, sunk)
	if box.end.x > SCREEN_WIDE:
		box.position.x -= SCREEN_WIDE
		_frame(on, sheet, frame, number, box, sunk)
	elif box.position.x < 0.0:
		box.position.x += SCREEN_WIDE
		_frame(on, sheet, frame, number, box, sunk)


static func _draw_hand(on: CanvasItem, rules: Rules, glide: Glide) -> void:
	if rules.hand.mode != Rules.OUT_GRABETH and rules.hand.mode != Rules.CLUTCHING:
		return
	var box: Rect2 = glide.box(&"hand", rules.hand.dest)
	# The arm goes on down into the lava it is made of.
	var from: float = box.end.y - 1.0
	if from < LAVA_SURFACE:
		var lean: float = (LAVA_SURFACE - from) * 0.45
		var left: float = box.position.x + 40.5
		var right: float = box.position.x + 55.0
		var outline: PackedVector2Array = [Vector2(left, from), Vector2(right, from),
				Vector2(right + lean + 3.0, LAVA_SURFACE), Vector2(left + lean - 3.0, LAVA_SURFACE)]
		# The colour the arm's picture has at its lower end, then hotter down to the lava.
		var arm: Color = Color(0.89, 0.43, 0.11)
		var lava: Color = Color(1.0, 0.62, 0.17)
		on.draw_polygon(outline, [arm, arm, lava, lava])
		on.draw_line(outline[0], outline[3], LAVA_DARK, 1.0, true)
		on.draw_line(outline[1], outline[2], LAVA_DARK, 1.0, true)
	_frame(on, HAND, Vector2(56.0, 57.0), 1 if rules.hand.mode == Rules.CLUTCHING else 0, box)


static func _draw_eye(on: CanvasItem, rules: Rules, glide: Glide) -> void:
	if rules.eye.mode == Rules.STALKING:
		_frame(on, EYE, Vector2(48.0, 31.0), rules.eye.src_num, glide.box(&"eye", rules.eye.dest))


static func _draw_player(on: CanvasItem, rules: Rules, glide: Glide, time: float) -> void:
	var p: Rules.PlayerState = rules.player
	var frame: Vector2 = Vector2(48.0, 48.0)
	var box: Rect2 = glide.box(&"player", p.dest)
	# The heap of bones sinks into the ground row by row.
	_frame_across_the_edge(on, PLAYER, frame, p.src_num, box, p.mode == Rules.BONES)
	if p.mode == Rules.IDLE:
		# Just placed: it glows, and breathes, until the first move.
		var glow: float = 0.5 + 0.4 * sin(time * 7.0)
		_frame(on, PLAYER_IDLE, frame, 0, box, false, Color(1.0, 1.0, 1.0, glow))


static func _draw_enemies(on: CanvasItem, rules: Rules, glide: Glide) -> void:
	var walking: Vector2 = Vector2(48.0, 48.0)
	var flying: Vector2 = Vector2(64.0, 40.0)
	var egg: Vector2 = Vector2(24.0, 24.0)
	for i: int in rules.num_enemies:
		var e: Rules.EnemyState = rules.enemies[i]
		match e.mode:
			Rules.SPAWNING:
				# It rises out of the ledge row by row.
				_frame(on, ENEMY_WALK, walking, e.src_num, glide.box(i, e.dest), true)
			Rules.FLYING:
				# Pictures 12 to 23 are the flying ones.
				_frame_across_the_edge(on, ENEMY_FLY, flying, e.src_num - 12, glide.box(i, e.dest))
			Rules.WALKING:
				_frame(on, ENEMY_WALK, walking, e.src_num, glide.box(i, e.dest))
			Rules.FALLING:
				_frame_across_the_edge(on, EGG, egg, 0, glide.box(i, e.dest))
			Rules.EGG_TIMER:
				# In its last steps the egg sinks away row by row.
				var box: Rect2 = glide.box(i, e.dest)
				_frame_across_the_edge(on, EGG, egg, 0, box, box.size.y < egg.y)
