extends RefCounted
## The ten best games of one kind on this device.

const KEPT := 10

## The file they are kept in.
var path: String = ""

## Best first. Each is {"score": int, "level": int}.
var rows: Array[Dictionary] = []


func _init(file: String) -> void:
	path = file
	_load()


## Puts a finished game in its place. Returns the place (0 is the best), or -1
## when it is not among the ten.
func add(score: int, level: int) -> int:
	if score <= 0:
		return -1
	var place: int = rows.size()
	for i: int in rows.size():
		if score > int(rows[i]["score"]):
			place = i
			break
	if place >= KEPT:
		return -1
	rows.insert(place, {"score": score, "level": level})
	if rows.size() > KEPT:
		rows.resize(KEPT)
	_save()
	return place


func _load() -> void:
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Array:
		return
	for row: Variant in parsed:
		if row is Dictionary and rows.size() < KEPT:
			rows.append({"score": int(row.get("score", 0)), "level": int(row.get("level", 0))})


func _save() -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(rows))
