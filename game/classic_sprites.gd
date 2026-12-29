extends RefCounted
## Everything that moves, drawn with the original's pictures the way the
## original draws it (the draw functions of GLGame.cpp): the hand, the eye,
## the player, the enemies and their eggs.
##
## Draw them on a layer whose texture filter is "nearest": the pictures are
## made of few pixels and have to stay square.

const Rules := preload("res://core/rules.gd")
const Rect := preload("res://core/rect.gd")

const PLAYER := preload("res://assets/classic/player.png")
const PLAYER_IDLE := preload("res://assets/classic/playerIdle.png")
const ENEMY_WALK := preload("res://assets/classic/enemyWalk.png")
const ENEMY_FLY := preload("res://assets/classic/enemyFly.png")
const EGG := preload("res://assets/classic/egg.png")
const EYE := preload("res://assets/classic/eye.png")
const HAND := preload("res://assets/classic/hand.png")


static func draw(on: CanvasItem, rules: Rules) -> void:
	_draw_hand(on, rules)
	_draw_eye(on, rules)
	_draw_player(on, rules)
	_draw_enemies(on, rules)


static func box(rect: Rect) -> Rect2:
	return Rect2(rect.left, rect.top, rect.right - rect.left, rect.bottom - rect.top)


static func _draw_hand(on: CanvasItem, rules: Rules) -> void:
	if rules.hand.mode == Rules.OUT_GRABETH:
		on.draw_texture_rect_region(HAND, box(rules.hand.dest), Rect2(0.0, 0.0, 56.0, 57.0))
	elif rules.hand.mode == Rules.CLUTCHING:
		on.draw_texture_rect_region(HAND, box(rules.hand.dest), Rect2(0.0, 57.0, 56.0, 57.0))


static func _draw_eye(on: CanvasItem, rules: Rules) -> void:
	if rules.eye.mode == Rules.STALKING:
		on.draw_texture_rect_region(EYE, box(rules.eye.dest), Rect2(0.0, rules.eye.src_num * 31.0, 48.0, 31.0))


static func _draw_player(on: CanvasItem, rules: Rules) -> void:
	var p: Rules.PlayerState = rules.player
	if rules.even_frame and p.mode == Rules.IDLE:
		# Just placed: it shimmers until a key is pressed.
		on.draw_texture_rect(PLAYER_IDLE, box(p.dest), false)
	else:
		on.draw_texture_rect_region(PLAYER, box(p.dest), _player_picture(rules))
	if p.wrapping:
		on.draw_texture_rect_region(PLAYER, box(p.wrap_dest), _player_picture(rules))


static func _player_picture(rules: Rules) -> Rect2:
	var p: Rules.PlayerState = rules.player
	var picture: Rect2 = box(rules.player_rects[p.src_num])
	if p.mode == Rules.BONES:
		picture.size.y = p.frame  # the pile of bones sinks away row by row
	return picture


static func _draw_enemies(on: CanvasItem, rules: Rules) -> void:
	for i: int in rules.num_enemies:
		var e: Rules.EnemyState = rules.enemies[i]
		match e.mode:
			Rules.SPAWNING:
				# It rises out of the ledge row by row.
				var picture: Rect2 = _enemy_picture(e.src_num)
				picture.size.y = e.frame
				on.draw_texture_rect_region(ENEMY_WALK, box(e.dest), picture)
			Rules.FLYING:
				_draw_across_the_edge(on, ENEMY_FLY, e.dest, _enemy_picture(e.src_num))
			Rules.WALKING:
				on.draw_texture_rect_region(ENEMY_WALK, box(e.dest), _enemy_picture(e.src_num))
			Rules.FALLING:
				_draw_across_the_edge(on, EGG, e.dest, Rect2(0.0, 0.0, 24.0, 24.0))
			Rules.EGG_TIMER:
				# In its last steps the egg sinks away row by row.
				_draw_across_the_edge(on, EGG, e.dest, Rect2(0.0, 0.0, 24.0, minf(e.frame, 24.0)))


# Pictures 0 to 11 are the walking ones (48 x 48), 12 to 23 the flying ones (64 x 40).
static func _enemy_picture(number: int) -> Rect2:
	if number < 12:
		return Rect2(0.0, number * 48.0, 48.0, 48.0)
	return Rect2(0.0, (number - 12) * 40.0, 64.0, 40.0)


# Draws a picture, and once more at the other side when it hangs over an edge
# of the screen.
static func _draw_across_the_edge(on: CanvasItem, texture: Texture2D, dest: Rect, picture: Rect2) -> void:
	var where: Rect2 = box(dest)
	on.draw_texture_rect_region(texture, where, picture)
	if dest.right > 640:
		where.position.x -= 640.0
		on.draw_texture_rect_region(texture, where, picture)
	elif dest.left < 0:
		where.position.x += 640.0
		on.draw_texture_rect_region(texture, where, picture)
