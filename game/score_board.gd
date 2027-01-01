extends RefCounted
## The best games, written where the wall was.

const Look := preload("res://game/look.gd")

const BEST_FEW := 5  # of the list, under a game's result
# When the score is counted up, in steps: as the sinking wall lets it be seen.
const COUNT_FROM := 12.0
const COUNT_LASTS := 40.0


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
		_row(on, font, box, top + 53.0 + i * 15.0, rows, i, i == marked)


## Draws how a game ended: its score, counted up, and under it the best few,
## with the game itself as the last of them when it came further down.
static func draw_result(on: CanvasItem, box: Rect2, rows: Array[Dictionary], marked: int, result: Dictionary,
		age: int) -> void:
	on.draw_rect(box, Look.INK)
	var font: Font = Look.font()
	var middle: float = box.position.x + box.size.x / 2.0
	var top: float = box.position.y
	_text(on, font, "GAME OVER", Vector2(middle, top + 21.0), 11, Look.GOLD, 0)
	var left_to_count: float = 1.0 - clampf((age - COUNT_FROM) / COUNT_LASTS, 0.0, 1.0)
	var counted: int = int(result["score"] * (1.0 - left_to_count * left_to_count))
	_text(on, font, str(counted), Vector2(middle, top + 57.0), 34, Look.SAND, 0)
	var how: String = "Level %d" % result["level"]
	if marked == 0:
		how += "  ·  Your best yet"
	_text(on, font, how, Vector2(middle, top + 76.0), 9, Look.GOLD if marked == 0 else Color(Look.SAND, 0.7), 0)
	var shown: Array = range(mini(rows.size(), BEST_FEW))
	if marked >= BEST_FEW:
		shown.append(marked)
	for i: int in shown.size():
		_row(on, font, box, top + 103.0 + i * 15.0, rows, shown[i], shown[i] == marked)


static func _row(on: CanvasItem, font: Font, box: Rect2, baseline: float, rows: Array[Dictionary], i: int,
		marked: bool) -> void:
	var left: float = box.position.x
	var colour: Color = Look.SAND
	if marked:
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
