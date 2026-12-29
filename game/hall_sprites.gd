extends RefCounted
## Everything that moves, drawn with the pictures of the new look
## (tools/draw-sprites.py draws them): the rider on the bird, the beasts and
## their eggs, the eye, and the hand, which here is a clawed hand of rock
## with the fire still in it, risen from the lava.
##
## Each picture is the original's pose in the original's box, so what is seen
## is what the rules play with. Which picture is shown when is the original's
## (the draw functions of GLGame.cpp), with four liberties: a rider who has
## not moved yet glows softly and does not flicker, the hand trails lava, the
## eye is seen coming in the eye cut into the wall, and everything is drawn
## on its way from the step before to the last one (glide.gd).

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
const HAND_ARM := preload("res://assets/hall/hand_arm.png")

# As in tools/draw-sprites.py: how fine the pictures are, and the room round
# every frame on its sheet.
const FINE := 8.0
const MARGIN := 4.0

const SCREEN_WIDE := 640.0
# The rest of the hand's arm, below what the hand's own picture shows: where
# it lies in the hand's box (ARM_REST in tools/draw-sprites.py).
const ARM_REST := Rect2(30.0, 44.0, 60.0, 80.0)
# The eye comes out of the eye cut into the wall, which has its lines and is
# where the rules make it appear. For this many steps before it does, it can
# be seen coming there, shut.
const EYE_WAKES := 90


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
	# The arm goes on down into the lava it is made of, however high the hand is.
	_frame(on, HAND_ARM, ARM_REST.size, 0, Rect2(box.position + ARM_REST.position, ARM_REST.size))
	_frame(on, HAND, Vector2(56.0, 57.0), 1 if rules.hand.mode == Rules.CLUTCHING else 0, box)


static func _draw_eye(on: CanvasItem, rules: Rules, glide: Glide) -> void:
	var eye: Rules.EyeState = rules.eye
	var frame: Vector2 = Vector2(48.0, 31.0)
	var box: Rect2 = glide.box(&"eye", eye.dest)
	if eye.mode == Rules.STALKING:
		_frame(on, EYE, frame, eye.src_num, box)
	elif eye.frame > 0 and eye.frame <= EYE_WAKES:
		# Waiting, and nearly there: eye.frame is the steps it has left.
		var woken: float = clampf(1.0 - (eye.frame + 1.0 - glide.part) / EYE_WAKES, 0.0, 1.0)
		_frame(on, EYE, frame, 3, box, false, Color(1.0, 1.0, 1.0, woken * woken))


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
