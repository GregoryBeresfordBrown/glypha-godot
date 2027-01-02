extends SceneTree
## Plays the game by script in its real window and saves pictures of it, to
## look at what it draws.
##
##   godot --path <project> --script tests/shots.gd -- <folder> [touch]
##
## With "touch" the script plays through the touch controls and not the keys.
## The sound is off and time runs eight times as fast.

const Rules := preload("res://core/rules.gd")

const SHOTS: Array[int] = [3, 40, 150, 320, 600, 900, 1300, 1800]
const LAST_STEP := 1900
const GIVE_UP_AFTER := 3000

var _main: Node = null
var _folder: String = ""
var _touch: bool = false
var _step: int = -1
var _held: int = 0
var _ending: bool = false


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_folder = args[0] if args.size() > 0 else "."
	_touch = args.has("touch")
	seed(7)
	AudioServer.set_bus_mute(0, true)
	Engine.time_scale = 8.0
	_main = (load("res://game/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	# The script's games stay out of the player's scores.
	for kind: String in ["_scores", "_classic_scores"]:
		var scores: RefCounted = _main.get(kind)
		scores.set("path", "user://scores-of-the-test.json")
		(scores.get("rows") as Array).clear()


func _physics_process(_delta: float) -> bool:
	_step += 1
	if _ending:
		return false
	# The game pauses when its window stops being the one in front, which can
	# happen at any moment on a machine in use, and the keys are let go of
	# with it. The script plays on and holds them again.
	if _main.get("_paused"):
		_main.call("_resume")
		_held = 0
		_show_touch_controls()
	if _step == 0:
		_shoot("menu")
	elif _step == 1:
		_main.call("_new_game")
		_show_touch_controls()
	elif _step in SHOTS:
		_shoot("step%04d" % _step)
	var rules: Rules = _main.get("_rules")
	if rules != null and rules.playing:
		if _step == LAST_STEP:
			rules.lives_left = 1
		if _step < LAST_STEP:
			_hold(_keys(rules, _step))
		elif _step < LAST_STEP + GIVE_UP_AFTER:
			# The last life is not fought for: a walk to the right ends in the lava.
			_hold(Rules.INPUT_RIGHT)
		else:
			push_error("the game did not end")
			quit(1)
	elif _step > 1:
		_hold(0)
		_ending = true
		_end()
	return false


# The game hides its touch controls where there is no touch screen, as here.
func _show_touch_controls() -> void:
	if _touch:
		(_main.get("_controls") as Control).visible = true


# The pictures of the end: the wall half down, then the scores, then the pause screen.
func _end() -> void:
	await create_timer(1.0 * Engine.time_scale).timeout
	_shoot("wall")
	await create_timer(3.0 * Engine.time_scale).timeout
	_shoot("scores")
	await create_timer(0.2 * Engine.time_scale).timeout
	_main.call("_new_game")
	await create_timer(1.0 * Engine.time_scale).timeout
	_main.call("_pause")
	await create_timer(0.2 * Engine.time_scale).timeout
	_shoot("paused")
	await create_timer(0.2 * Engine.time_scale).timeout
	quit(0)


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(name + ".png"))


# A player that goes for the nearest enemy from above, and for eggs.
func _keys(rules: Rules, step: int) -> int:
	var p: Rules.PlayerState = rules.player
	var keys: int = 0
	var best: int = -1
	var best_distance: int = 1 << 30
	var egg: bool = false
	for i: int in rules.num_enemies:
		var e: Rules.EnemyState = rules.enemies[i]
		var is_egg: bool = e.mode == Rules.FALLING or e.mode == Rules.EGG_TIMER
		if not is_egg and not (e.mode == Rules.FLYING or e.mode == Rules.WALKING or e.mode == Rules.SPAWNING):
			continue
		var distance: int = absi(_way_round(p.dest.left, e.dest.left)) + absi(e.dest.top - p.dest.top)
		if distance < best_distance:
			best_distance = distance
			best = i
			egg = is_egg
	var aim_top: int = 200
	if best >= 0:
		var e: Rules.EnemyState = rules.enemies[best]
		var way: int = _way_round(p.dest.left, e.dest.left)
		if way > 6:
			keys |= Rules.INPUT_RIGHT
		elif way < -6:
			keys |= Rules.INPUT_LEFT
		aim_top = e.dest.top - (10 if egg else 28)
	if p.dest.bottom > 400:
		aim_top = mini(aim_top, 300)
	if (p.dest.top > aim_top or p.mode == Rules.IDLE) and step % 2 == 0:
		keys |= Rules.INPUT_FLAP
	return keys


func _way_round(from: int, to: int) -> int:
	var d: int = to - from
	if d > 320:
		d -= 640
	elif d < -320:
		d += 640
	return d


# Presses and lets go what changed, through the keys or through the glass.
func _hold(keys: int) -> void:
	var changed: int = keys ^ _held
	if _touch:
		var size: Vector2 = root.get_visible_rect().size * root.content_scale_factor
		var thumb: Vector2 = Vector2(size.x * 0.2, size.y * 0.7)
		var sideways: int = (1 if keys & Rules.INPUT_RIGHT else 0) - (1 if keys & Rules.INPUT_LEFT else 0)
		if changed & (Rules.INPUT_LEFT | Rules.INPUT_RIGHT):
			if not _held & (Rules.INPUT_LEFT | Rules.INPUT_RIGHT):
				_touch_event(0, thumb, true)
			_drag_event(0, thumb + Vector2(sideways * 60.0, 0.0))
			if sideways == 0:
				_touch_event(0, thumb, false)
		if changed & Rules.INPUT_FLAP:
			_touch_event(1, Vector2(size.x * 0.8, size.y * 0.7), keys & Rules.INPUT_FLAP != 0)
	else:
		for pair: Array in [[Rules.INPUT_LEFT, KEY_LEFT], [Rules.INPUT_RIGHT, KEY_RIGHT], [Rules.INPUT_FLAP, KEY_SPACE]]:
			if changed & int(pair[0]):
				var key: InputEventKey = InputEventKey.new()
				key.physical_keycode = pair[1]
				key.keycode = pair[1]
				key.pressed = keys & int(pair[0]) != 0
				Input.parse_input_event(key)
	_held = keys


func _touch_event(index: int, at: Vector2, pressed: bool) -> void:
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.index = index
	touch.position = at
	touch.pressed = pressed
	Input.parse_input_event(touch)


func _drag_event(index: int, at: Vector2) -> void:
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = index
	drag.position = at
	Input.parse_input_event(drag)
