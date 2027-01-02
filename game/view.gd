extends Node2D
## What the picture of the game keeps track of, apart from drawing: the rules
## it shows, its own count of time, and the wall in the middle that sinks to
## show the scores.
##
## The picture itself is a script that extends this one and draws
## (hall_view.gd). It only reads the rules.

const Rules := preload("res://core/rules.gd")
const Glide := preload("res://game/glide.gd")

const SIZE := Vector2(640.0, 460.0)
# The wall in the middle, which sinks to show the scores behind it.
const WALL := Rect2(204.0, 171.0, 231.0, 199.0)
const WALL_SPEED := 3  # rows a step, as in the original

## The game to draw. Null, or not playing: only the hall is drawn.
var rules: Rules = null

var ticks: int = 0  # steps of time, for what only decorates
var wall_open: int = 0  # rows of the wall that have sunk
var score_rows: Array[Dictionary] = []
var score_marked: int = -1
var result: Dictionary = {}  # the game just played, {"score", "level"}, or empty
var result_age: int = 0  # steps it has been shown

## Where things were a step ago, to draw them on their way.
var glide: Glide = Glide.new()

var _wall_goal: int = 0


## One step of time: thirty a second, sixty during a game. Called after the rules' step.
func tick() -> void:
	ticks += 1
	result_age += 1
	glide.step(rules)
	if wall_open < _wall_goal:
		wall_open = mini(wall_open + WALL_SPEED, _wall_goal)
	redraw()


## Sinks the wall to show the scores, best first. `marked` is the row of the
## game just played, or -1. `played` is that game, to show how it ended.
func show_scores(rows: Array[Dictionary], marked: int, played: Dictionary = {}) -> void:
	score_rows = rows
	score_marked = marked
	result = played
	result_age = 0
	_wall_goal = int(WALL.size.y)


## Puts the wall back at once.
func hide_scores() -> void:
	_wall_goal = 0
	wall_open = 0
	result = {}
	redraw()


func scores_shown() -> bool:
	return _wall_goal > 0


func wall_moving() -> bool:
	return wall_open < _wall_goal


func playing() -> bool:
	return rules != null and rules.playing


## Draws everything again. A picture with layers of its own adds them here.
func redraw() -> void:
	queue_redraw()


## A layer over what the picture itself draws, drawn by `draw_it` (which gets the
## layer to draw on). Layers lie in the order they are added.
func add_layer(draw_it: Callable, filter: CanvasItem.TextureFilter) -> Node2D:
	var layer: Node2D = Node2D.new()
	layer.texture_filter = filter
	layer.draw.connect(draw_it.bind(layer))
	add_child(layer)
	return layer
