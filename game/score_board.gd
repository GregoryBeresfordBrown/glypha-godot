extends RefCounted
## The best games, written where the wall was. The same in every look.

const Look := preload("res://game/look.gd")


## Draws the board on `on`, filling `box`.
static func draw(on: CanvasItem, box: Rect2, rows: Array[Dictionary], marked: int) -> void:
	on.draw_rect(box, Look.INK)
	var font: Font = Look.font()
	var left: float = box.position.x
	var top: float = box.position.y
	_text(on, font, "BEST GAMES", Vector2(left + box.size.x / 2.0, top + 19.0), 11, Look.GOLD, 0)
	if rows.is_empty():
		_text(on, font, "None yet", Vector2(left + box.size.x / 2.0, top + 104.0), 11, Look.SAND, 0)
		return
	var faint: Color = Color(Look.SAND, 0.55)
	_text(on, font, "SCORE", Vector2(left + 150.0, top + 37.0), 7, faint, 1)
	_text(on, font, "LEVEL", Vector2(left + 213.0, top + 37.0), 7, faint, 1)
	for i: int in rows.size():
		var baseline: float = top + 53.0 + i * 15.0
		var colour: Color = Look.SAND
		if i == marked:
			on.draw_rect(Rect2(left + 8.0, baseline - 11.0, box.size.x - 16.0, 15.0), Look.GOLD)
			colour = Look.INK
		_text(on, font, str(i + 1), Vector2(left + 30.0, baseline), 11, colour, 1)
		_text(on, font, str(int(rows[i]["score"])), Vector2(left + 150.0, baseline), 11, colour, 1)
		_text(on, font, str(int(rows[i]["level"])), Vector2(left + 213.0, baseline), 11, colour, 1)


# Writes at a baseline. side: 0 centred on the point, 1 ending at it.
static func _text(on: CanvasItem, font: Font, text: String, at: Vector2, font_size: int, colour: Color,
		side: int) -> void:
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var start: Vector2 = at - Vector2(wide / 2.0 if side == 0 else wide, 0.0)
	on.draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, colour)
