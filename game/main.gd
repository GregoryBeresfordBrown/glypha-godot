extends Node
## The game around the rules: it starts and ends games, steps the rules thirty
## times a second with what the player holds, and hands the result to the
## picture and the sounds.
##
## The rules (core/rules.gd) know nothing of all this. The picture (a look:
## classic_view.gd or hall_view.gd) and the sounds (sounds.gd) only follow
## them, so either can be replaced without touching how the game plays.

const Rules := preload("res://core/rules.gd")
const View := preload("res://game/view.gd")
const ClassicView := preload("res://game/classic_view.gd")
const HallView := preload("res://game/hall_view.gd")
const Sounds := preload("res://game/sounds.gd")
const TouchControls := preload("res://game/touch_controls.gd")
const Menus := preload("res://game/menus.gd")
const Scores := preload("res://game/scores.gd")

const GAME_SIZE := Vector2(640.0, 460.0)
const SETTINGS := "user://settings.cfg"
# The looks the game has: the original's pictures, and the hall drawn anew.
const LOOKS: Array[String] = ["classic", "hall"]

var _rules: Rules = null
var _paused: bool = false
var _scores: Scores = Scores.new()

# The game's own part of the screen. Nothing of the game is drawn outside it:
# a bird halfway over the edge shows its other half at the other side, not in
# the margin.
var _frame: Control = Control.new()
var _view: View = null
var _look: String = LOOKS[0]
var _sounds: Sounds = Sounds.new()
var _controls: TouchControls = TouchControls.new()
var _menus: Menus = Menus.new()
var _points: float = 1.0  # screen pixels to a point


func _ready() -> void:
	# Everything on the screen is measured in points, so that a thumbstick is
	# the same size under the thumb on any screen.
	_points = maxf(DisplayServer.screen_get_scale(), 1.0)
	get_window().content_scale_factor = _points

	_frame.clip_contents = true
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	add_child(_sounds)
	var over_the_game: CanvasLayer = CanvasLayer.new()
	add_child(over_the_game)
	over_the_game.add_child(_controls)
	over_the_game.add_child(_menus)

	_menus.play_pressed.connect(_new_game)
	_menus.scores_pressed.connect(_show_or_hide_scores)
	_menus.look_pressed.connect(_next_look)
	_menus.pause_pressed.connect(_pause)
	_menus.resume_pressed.connect(_resume)
	_menus.end_pressed.connect(_end_game)

	var settings: ConfigFile = ConfigFile.new()
	if settings.load(SETTINGS) == OK:
		_look = str(settings.get_value("game", "look", _look))
	_set_look(_look)

	get_viewport().size_changed.connect(_place)
	_show_what_fits()
	# Started with "play" after the engine's own arguments, a game begins at once.
	if OS.get_cmdline_user_args().has("play"):
		_new_game()


func _physics_process(_delta: float) -> void:
	if _paused:
		return
	if _playing():
		_rules.step(_held())
		_sounds.play_events(_rules.events)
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
		if _paused:
			_resume()
		else:
			_pause()
	elif key.physical_keycode == KEY_ENTER or key.physical_keycode == KEY_KP_ENTER:
		if _paused:
			_resume()
		elif not _playing():
			_new_game()


func _playing() -> bool:
	return _rules != null and _rules.playing


# What the player holds during the coming step.
func _held() -> int:
	var held: int = 0
	var stick: int = _controls.direction()
	if stick < 0 or Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		held |= Rules.INPUT_LEFT
	if stick > 0 or Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		held |= Rules.INPUT_RIGHT
	# The touch flap is asked every step, held or not: it counts the steps.
	var tapped: bool = _controls.take_flap()
	if tapped or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_UP):
		held |= Rules.INPUT_FLAP
	return held


func _new_game() -> void:
	# A new set of rules for every game: nothing is left over from the last.
	_rules = Rules.new()
	_rules.seed_random(randi())
	_rules.new_game()
	_view.rules = _rules
	_view.hide_scores()
	_sounds.play_events(_rules.events)
	_paused = false
	_show_what_fits()


func _game_over() -> void:
	var place: int = _scores.add(_rules.score, _rules.level_on + 1)
	_view.show_scores(_scores.rows, place)
	_show_what_fits()


func _end_game() -> void:
	_paused = false
	if _playing():
		_rules.playing = false
		_game_over()
	_show_what_fits()


func _show_or_hide_scores() -> void:
	if _view.scores_shown():
		_view.hide_scores()
	else:
		_view.show_scores(_scores.rows, -1)


# The next look, kept for the next time the game is opened.
func _next_look() -> void:
	_set_look(LOOKS[(LOOKS.find(_look) + 1) % LOOKS.size()])
	var settings: ConfigFile = ConfigFile.new()
	settings.set_value("game", "look", _look)
	settings.save(SETTINGS)


# Puts up the picture of a look in place of the one that was there, as it was:
# the same game, the wall as far down.
func _set_look(look: String) -> void:
	_look = look if look in LOOKS else LOOKS[0]
	var was: View = _view
	_view = HallView.new() if _look == "hall" else ClassicView.new()
	_view.rules = _rules
	_frame.add_child(_view)
	if was != null:
		if was.scores_shown():
			_view.show_scores(was.score_rows, was.score_marked)
			_view.wall_open = was.wall_open
		was.queue_free()
	_place()


func _pause() -> void:
	if _playing() and not _paused:
		_paused = true
		_show_what_fits()


func _resume() -> void:
	_paused = false
	_show_what_fits()


# Shows what fits the moment: the menu, the game's controls, or the pause screen.
func _show_what_fits() -> void:
	if _paused:
		_menus.show_paused()
	elif _playing():
		_menus.show_game()
	else:
		_menus.show_menu()
	_controls.keep_out = _menus.pause_button_box()
	_controls.visible = _playing() and not _paused and DisplayServer.is_touchscreen_available()


# The game is as large as fits the screen, in the middle of it.
func _place() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var fit: float = minf(screen.x / GAME_SIZE.x, screen.y / GAME_SIZE.y)
	_frame.size = GAME_SIZE * fit
	_frame.position = (screen - _frame.size) / 2.0
	_view.scale = Vector2(fit, fit)

	if OS.has_feature("mobile"):
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var whole: Vector2i = DisplayServer.window_get_size()
		_menus.safe_left = safe.position.x / _points
		_menus.safe_top = safe.position.y / _points
		_menus.safe_right = (whole.x - safe.end.x) / _points
		_menus.safe_bottom = (whole.y - safe.end.y) / _points
	_menus.place()
