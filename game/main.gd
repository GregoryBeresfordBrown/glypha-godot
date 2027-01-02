extends Node
## The game around the rules: it starts and ends games, steps the rules sixty
## times a second, by halves of a step, with what the player holds, and hands the result to the
## picture and the sounds.
##
## The rules (core/rules.gd) know nothing of all this. The picture
## (hall_view.gd) and the sounds (sounds.gd) only follow them, so either can
## be replaced without touching how the game plays.

const Rules := preload("res://core/rules.gd")
const HallView := preload("res://game/hall_view.gd")
const Sounds := preload("res://game/sounds.gd")
const TouchControls := preload("res://game/touch_controls.gd")
const Menus := preload("res://game/menus.gd")
const Scores := preload("res://game/scores.gd")

const GAME_SIZE := Vector2(640.0, 460.0)
# Some rules are not the original's. Those for coming back and for points are
# left out of a classic game. The last two only make the same game fairer, and always hold.
#
# With this many birds in play, a rider who
# lost a life comes back at the top of the hall, above them.
const TOP_ENTRY_FROM := 5
# And while he waits there, the birds gather in the middle of the hall, so
# that he has the height when he moves.
const BIRDS_GATHER_IN_THE_MIDDLE := true
# No egg hatches while the rider is down or waits to start again.
const EGGS_WAIT_FOR_THE_RIDER := true
# Nor does the eye get nearer to coming.
const EYE_WAITS_FOR_THE_RIDER := true
# A bird out of an egg that was left to hatch pays half, and half again.
const HATCHED_BIRDS_PAY_LESS := true
# Who wins a duel is judged at the moment the two first touch.
const JUDGE_AT_THE_TOUCH := true
# The rules go by halves of a step, sixty a second: a key is felt sooner.
const HALF_STEPS := true

# A key takes longer to come up than a thumb on glass. So a flap key that is
# held flaps on, in steps of the sixty a second: first after this many, then
# again each so many. Not in a classic game: there a press is one flap.
const HELD_FLAPS_FROM := 15
const HELD_FLAPS_EVERY := 10

# On a screen this small (in points, its short side) what is behind the wall is
# too small to read, so the picture comes nearer to it, and the buttons go.
const SMALL_SCREEN := 500.0
const NEARER_TAKES := 0.4  # seconds
const ROUND_THE_WALL := 12.0  # how much of the hall stays in sight above and below it

var _rules: Rules = null
var _paused: bool = false
var _stale: int = 0  # keys held since the rider was struck down: they count again once let go
var _flap_key_steps: int = -1  # how long the flap key has been held, or -1: it is not, or has to be let go first
var _classic: bool = false  # the game being played, or played last, is a classic one
var _scores: Scores = Scores.new("user://scores.json")
var _classic_scores: Scores = Scores.new("user://classic_scores.json")

# The game's own part of the screen. Nothing of the game is drawn outside it:
# a bird halfway over the edge shows its other half at the other side, not in
# the margin.
var _frame: Control = Control.new()
var _view: HallView = HallView.new()
var _sounds: Sounds = Sounds.new()
var _controls: TouchControls = TouchControls.new()
var _menus: Menus = Menus.new()
var _points: float = 1.0  # screen pixels to a point
var _near: float = 0.0  # how far the picture has come to the wall: 0 the whole hall, 1 there


func _ready() -> void:
	# Everything on the screen is measured in points, so that a thumbstick is
	# the same size under the thumb on any screen.
	_points = maxf(DisplayServer.screen_get_scale(), 1.0)
	get_window().content_scale_factor = _points

	_frame.clip_contents = true
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_view)
	add_child(_frame)
	add_child(_sounds)
	var over_the_game: CanvasLayer = CanvasLayer.new()
	add_child(over_the_game)
	over_the_game.add_child(_controls)
	over_the_game.add_child(_menus)

	_menus.play_pressed.connect(_new_game)
	_menus.classic_pressed.connect(_new_game.bind(true))
	_menus.scores_pressed.connect(_show_or_hide_scores)
	_menus.help_pressed.connect(_show_or_hide_help)
	_menus.pause_pressed.connect(_pause)
	_menus.resume_pressed.connect(_resume)
	_menus.end_pressed.connect(_end_game)

	get_viewport().size_changed.connect(_place)
	_place()
	_show_what_fits()
	# Started with "play" after the engine's own arguments, a game begins at once.
	if OS.get_cmdline_user_args().has("play"):
		_new_game()


func _process(delta: float) -> void:
	var goal: float = 1.0 if _reading_near() else 0.0
	if _near == goal:
		return
	_near = move_toward(_near, goal, delta / NEARER_TAKES)
	_place_hall()
	if _near == 0.0:
		_show_what_fits()


func _physics_process(_delta: float) -> void:
	if _paused:
		return
	if _playing():
		_rules.step(_fresh(_held()))
		_sounds.play_events(_rules.events)
		_sounds.follow_the_feet(_rules.player)
		_view.show_points(_rules.events)
		if not _rules.playing:
			_game_over()
	_view.tick()
	_sounds.hold_wall(_view.wall_moving())


func _notification(what: int) -> void:
	# The game does not go on behind the player's back.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_pause()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_ESCAPE:
		if _reading_near():
			_view.close_wall()
		elif _paused:
			_resume()
		else:
			_pause()
	elif key.physical_keycode == KEY_ENTER or key.physical_keycode == KEY_KP_ENTER:
		if _paused:
			_resume()
		elif not _playing():
			_new_game()
	elif key.physical_keycode == KEY_SPACE or key.physical_keycode == KEY_UP:
		# Counted as it goes down: a quick tap can be over before the next step.
		if _playing() and not _paused:
			_controls.flap()
			_flap_key_steps = 0


# With the buttons gone, a tap anywhere leads back to them.
func _unhandled_input(event: InputEvent) -> void:
	var tap: InputEventMouseButton = event as InputEventMouseButton
	if tap != null and tap.pressed and _reading_near():
		_view.close_wall()


func _playing() -> bool:
	return _rules != null and _rules.playing


# A rider who is put back waits, safe, until a key is pressed. A key that was
# held all through his death is not that press: with a thumb still on the
# stick his wait would be over before it began. So what is held while he is
# down does not count until it has been let go.
func _fresh(held: int) -> int:
	var mode: int = _rules.player.mode
	if mode == Rules.IDLE or mode == Rules.FLYING or mode == Rules.WALKING:
		_stale &= held
	else:
		_stale = held
	return held & ~_stale


# What the player holds during the coming step.
func _held() -> int:
	var held: int = 0
	var stick: int = _controls.direction()
	if stick < 0 or Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		held |= Rules.INPUT_LEFT
	if stick > 0 or Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		held |= Rules.INPUT_RIGHT
	_flap_on()
	if _controls.take_flap():
		held |= Rules.INPUT_FLAP
	return held


# Flaps again while the key is held. A rider who is down needs a fresh press.
func _flap_on() -> void:
	var held: bool = Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_UP)
	if not held or _classic or _rules.player.mode not in [Rules.IDLE, Rules.FLYING, Rules.WALKING]:
		_flap_key_steps = -1
	elif _flap_key_steps >= 0:
		_flap_key_steps += 1
		var past: int = _flap_key_steps - HELD_FLAPS_FROM
		if past >= 0 and past % HELD_FLAPS_EVERY == 0:
			_controls.flap()


func _new_game(classic: bool = false) -> void:
	_classic = classic
	_flap_key_steps = -1
	# A new set of rules for every game: nothing is left over from the last.
	_rules = Rules.new()
	_rules.seed_random(randi())
	if not classic:
		_rules.top_entry_from = TOP_ENTRY_FROM
		_rules.birds_gather_in_the_middle = BIRDS_GATHER_IN_THE_MIDDLE
		_rules.eggs_wait_for_the_rider = EGGS_WAIT_FOR_THE_RIDER
		_rules.eye_waits_for_the_rider = EYE_WAITS_FOR_THE_RIDER
		_rules.hatched_birds_pay_less = HATCHED_BIRDS_PAY_LESS
	_rules.judge_at_the_touch = JUDGE_AT_THE_TOUCH
	_rules.half_steps = HALF_STEPS
	_rules.new_game()
	_stale = 0
	_view.rules = _rules
	_view.close_wall()
	_near = 0.0
	_place_hall()
	_sounds.play_events(_rules.events)
	_paused = false
	_show_what_fits()


func _game_over() -> void:
	var kind: Scores = _classic_scores if _classic else _scores
	var place: int = kind.add(_rules.score, _rules.level_on + 1)
	_view.show_result(kind.rows, place, {"score": _rules.score, "level": _rules.level_on + 1, "classic": _classic})
	_show_what_fits()


func _end_game() -> void:
	_paused = false
	if _playing():
		_rules.playing = false
		_game_over()
	_show_what_fits()


func _show_or_hide_scores() -> void:
	# After a game its result is there first, and the whole list behind it.
	if _view.scores_shown():
		_view.close_wall()
	else:
		_view.show_scores(_scores.rows, _classic_scores.rows)
	_show_what_fits()


func _show_or_hide_help() -> void:
	if _view.help_shown():
		_view.close_wall()
	else:
		_view.show_help()
	_show_what_fits()


# Help or the scores are open, on a screen too small to read them from afar.
func _reading_near() -> bool:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	return minf(screen.x, screen.y) < SMALL_SCREEN and (_view.help_shown() or _view.scores_shown())


func _pause() -> void:
	if _playing() and not _paused:
		_paused = true
		_show_what_fits()


func _resume() -> void:
	_paused = false
	_show_what_fits()


# Shows what fits the moment: the menu, the game's controls, or the pause screen.
func _show_what_fits() -> void:
	# Outside a game there is only the hall, which counts in whole steps.
	Engine.physics_ticks_per_second = 60 if HALF_STEPS and _playing() and not _paused else 30
	if _paused:
		_menus.show_paused()
	elif _playing():
		_menus.show_game()
	elif _reading_near():
		_menus.show_nothing()
	else:
		_menus.show_menu()
	_controls.keep_out = _menus.pause_button_box()
	_controls.visible = _playing() and not _paused and TouchControls.wanted()


# The game is as large as fits the screen, in the middle of it, or so near that
# the wall fills the screen's height.
func _place_hall() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var wall: Rect2 = HallView.WALL
	var far: float = minf(screen.x / GAME_SIZE.x, screen.y / GAME_SIZE.y)
	var near: float = minf(screen.x / wall.size.x, screen.y / (wall.size.y + 2.0 * ROUND_THE_WALL))
	var way: float = smoothstep(0.0, 1.0, _near)
	var fit: float = lerpf(far, near, way)
	_frame.size = GAME_SIZE * fit
	_frame.position = screen / 2.0 - (GAME_SIZE / 2.0).lerp(wall.get_center(), way) * fit
	_view.scale = Vector2(fit, fit)


func _place() -> void:
	_place_hall()
	if OS.has_feature("mobile"):
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var whole: Vector2i = DisplayServer.window_get_size()
		_menus.safe_left = safe.position.x / _points
		_menus.safe_top = safe.position.y / _points
		_menus.safe_right = (whole.x - safe.end.x) / _points
		_menus.safe_bottom = (whole.y - safe.end.y) / _points
	_menus.place()
