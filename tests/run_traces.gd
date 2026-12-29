extends SceneTree
## Proves core/rules.gd against the original game.
##
## tests/traces/ holds games of the original, recorded by reference/recorder.cpp:
## for every step the keys held, a checksum of the whole state after the step,
## and the sounds the step played. This replays each of them through the core
## and compares both at every step.
##
## Run all records:
##   godot --headless --path <project> --script tests/run_traces.gd
## It ends with one summary line, and with exit code 0 when everything matched
## and 1 when anything differed.
##
## Write out the state value by value for some steps of one record, in the
## recorder's dump format:
##   godot --headless --no-header --path <project> --script tests/run_traces.gd -- dump <record> <from> <count>
## and compare with the original's (the command is printed first, on stderr):
##   reference/build/recorder <policy> <seed> <level> <lives> <steps> dump <from> <count>

# Loaded by path: the class names only exist after the editor has imported the project.
const Rules := preload("res://core/rules.gd")
const TRACES_DIR := "res://tests/traces"


# One recorded game.
class Trace:
	extends RefCounted
	var name: String = ""
	var policy: String = ""
	var random_seed: int = 0
	var level: int = 0
	var lives: int = 0
	var steps: PackedStringArray = PackedStringArray()  # "<keys> <checksum> [sounds...]"
	var error: String = ""  # why the file could not be used, if so


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var code: int
	if args.is_empty():
		code = _run_all()
	elif args.size() == 4 and args[0] == "dump":
		code = _dump(args[1], int(args[2]), int(args[3]))
	else:
		printerr("usage: godot --headless --path <project> --script tests/run_traces.gd [-- dump <record> <from> <count>]")
		code = 2
	quit(code)


# Replays every record. Returns the exit code.
func _run_all() -> int:
	var started: int = Time.get_ticks_msec()
	var names: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(TRACES_DIR):
		if file.ends_with(".trace"):
			names.append(file)
	names.sort()

	var steps: int = 0
	var differing: int = 0
	for file: String in names:
		var trace: Trace = _load(TRACES_DIR.path_join(file))
		if trace.error != "":
			print("%s: %s" % [trace.name, trace.error])
			differing += 1
			continue
		var matched: int = _replay(trace)
		steps += matched
		if matched < trace.steps.size():
			differing += 1

	var seconds: float = (Time.get_ticks_msec() - started) / 1000.0
	if names.is_empty():
		print("FAILED: no records in %s" % TRACES_DIR)
		return 1
	if differing > 0:
		print("FAILED: %d of %d records differ (%d steps matched, %.1f s)" % [differing, names.size(), steps, seconds])
		return 1
	print("OK: %d records, %d steps, every checksum and every sound matches (%.1f s)" % [names.size(), steps, seconds])
	return 0


# Replays one record up to its first difference, which it prints. Returns how
# many steps matched.
func _replay(trace: Trace) -> int:
	var rules: Rules = _start(trace)
	for step: int in trace.steps.size():
		var parts: PackedStringArray = trace.steps[step].split(" ")
		var expected_sounds: PackedInt32Array = PackedInt32Array()
		for i: int in range(2, parts.size()):
			expected_sounds.append(int(parts[i]))

		rules.step(int(parts[0]))

		var got_sum: String = "%08x" % rules.checksum()
		var got_sounds: PackedInt32Array = rules.classic_sounds()
		if got_sum != parts[1] or got_sounds != expected_sounds:
			print("%s: differs at step %d (keys %s): expected %s sounds %s, got %s sounds %s" % [
				trace.name, step, parts[0], parts[1], expected_sounds, got_sum, got_sounds,
			])
			return step
	return trace.steps.size()


# Writes the state after each of the steps from `from` on, as the recorder's dump does.
func _dump(record: String, from: int, count: int) -> int:
	var path: String = record
	if not path.ends_with(".trace"):
		path += ".trace"
	if not FileAccess.file_exists(path):
		path = TRACES_DIR.path_join(path.get_file())
	var trace: Trace = _load(path)
	if trace.error != "":
		printerr("%s: %s" % [path, trace.error])
		return 2

	printerr("compare with: reference/build/recorder %s %d %d %d %d dump %d %d" % [
		trace.policy, trace.random_seed, trace.level, trace.lives, trace.steps.size(), from, count,
	])
	print("# glypha trace 1")
	print("# policy %s seed %d level %d lives %d" % [trace.policy, trace.random_seed, trace.level, trace.lives])

	var rules: Rules = _start(trace)
	var names: PackedStringArray = Rules.state_names()
	for step: int in mini(from + count, trace.steps.size()):
		var keys: int = int(trace.steps[step].get_slice(" ", 0))
		rules.step(keys)
		if step >= from:
			var lines: PackedStringArray = PackedStringArray(["step %d keys %d" % [step, keys]])
			var values: PackedInt32Array = rules.state_values()
			for i: int in names.size():
				lines.append("  %s %d" % [names[i], values[i]])
			print("\n".join(lines))
	return 0


# A game started the way the recorder started the record's.
func _start(trace: Trace) -> Rules:
	var rules: Rules = Rules.new()
	rules.seed_random(trace.random_seed)
	rules.start_at_level(trace.level)
	rules.lives_left = trace.lives
	return rules


# Reads a record: two header lines, then one line a step.
func _load(path: String) -> Trace:
	var trace: Trace = Trace.new()
	trace.name = path.get_file().get_basename()
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		trace.error = "cannot be read"
		return trace
	var lines: PackedStringArray = file.get_as_text().split("\n", false)
	# "# policy P seed S level L lives N"
	var header: PackedStringArray = lines[1].split(" ") if lines.size() > 1 else PackedStringArray()
	if lines.size() < 3 or lines[0] != "# glypha trace 1" or header.size() != 9 or header[1] != "policy":
		trace.error = "is not a record (no header, or no steps)"
		return trace
	trace.policy = header[2]
	trace.random_seed = int(header[4])
	trace.level = int(header[6])
	trace.lives = int(header[8])
	trace.steps = lines.slice(2)
	return trace
