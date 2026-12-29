class_name GlyphaRect
extends RefCounted
## A rectangle of whole numbers with four free edges, as the original game keeps them.
##
## Ported from GLRect.cpp of Glypha III by John Calhoun, C++ port by Kevin
## Wojniak (kainjow/Glypha, MIT). Only what the rules use is here.
##
## The edges are set one by one all over the rules (the bottom moves without the
## top, and so on), which is why this is not Godot's Rect2i.
##
## In C++ a rectangle is copied when it is assigned. Here a variable only points
## to one, so the rules copy with copy_from() wherever the original assigns.

var top: int = 0
var left: int = 0
var bottom: int = 0
var right: int = 0


func _init(the_left: int = 0, the_top: int = 0, the_width: int = 0, the_height: int = 0) -> void:
	top = the_top
	left = the_left
	bottom = the_top + the_height
	right = the_left + the_width


## The original's set(): all four edges at once.
func set_to(the_left: int, the_top: int, the_right: int, the_bottom: int) -> void:
	left = the_left
	top = the_top
	right = the_right
	bottom = the_bottom


## The original's assignment of one rectangle to another.
func copy_from(other: GlyphaRect) -> void:
	top = other.top
	left = other.left
	bottom = other.bottom
	right = other.right


func width() -> int:
	return right - left


func height() -> int:
	return bottom - top


func offset_by(horizontal: int, vertical: int) -> void:
	left += horizontal
	right += horizontal
	top += vertical
	bottom += vertical


func set_size(new_width: int, new_height: int) -> void:
	right = left + new_width
	bottom = top + new_height


## Moves the rectangle so that its top left corner is at (0, 0).
func zero_corner() -> void:
	right -= left
	bottom -= top
	left = 0
	top = 0


## True when the two rectangles overlap. Touching edges do not count.
func sect(r2: GlyphaRect) -> bool:
	return left < r2.right and right > r2.left and top < r2.bottom and bottom > r2.top


## Shrinks the rectangle. As in the original, the right and bottom edges move in
## by twice the amount, so the result is not centred. The player's hit box is
## made with this, so it stays as it is.
func inset(dh: int, dv: int) -> void:
	left += dh
	right -= dh * 2
	top += dv
	bottom -= dv * 2
