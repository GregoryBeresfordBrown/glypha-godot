extends SceneTree
## Tries our own rules (core/rules.gd) the way a player would if he had the
## patience: a scripted player plays many games from a late wave under each
## set of rules, and this says how a life goes after a comeback.
##
##     godot --headless --path . --script tools/try_rules.gd -- [games] [level]
##
## The player is the "hunter" of reference/recorder.cpp: it goes for the
## nearest bird from above, and for eggs. It is no good at the game, so the
## numbers only mean something next to each other.

const Rules := preload("res://core/rules.gd")

# How many steps the player waits after it is put back before it moves.
const WAITS: Array[int] = [0, 150]
# Each: what it is called, top_entry_from, birds_gather_in_the_middle,
# eggs_wait_for_the_rider.
const RULES: Array = [
	["the original: on a ledge", 0, false, false],
	["at the top", 5, false, false],
	["at the top, birds gather", 5, true, false],
	["and the eggs wait", 5, true, true],
]
const SOON := 150  # a life that ends within so many steps of the first move was lost on the way back in
const MOST_STEPS := 40000  # a game is given up after this many

var _chance: int = 0


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var games: int = int(args[0]) if args.size() > 0 else 200
	var level: int = int(args[1]) if args.size() > 1 else 10
	print("%d games from wave %d for each line. A life after a comeback:" % [games, level + 1])
	print("%-28s %-9s %9s %10s %10s %7s" % ["rules", "it waits", "comebacks", "lost soon", "lasts", "kills"])
	for rules: Array in RULES:
		for waits: int in WAITS:
			_try(rules, waits, games, level)
	quit(0)


func _try(what: Array, waits: int, games: int, level: int) -> void:
	var lives: Array[int] = []  # how many steps each life after a comeback lasted, from its first move
	var kills: int = 0
	for game: int in games:
		var rules: Rules = Rules.new()
		rules.seed_random(1000 + game)
		rules.top_entry_from = what[1]
		rules.birds_gather_in_the_middle = what[2]
		rules.eggs_wait_for_the_rider = what[3]
		rules.start_at_level(level)
		_chance = 77 + game
		var idle_for: int = 0
		var moved_at: int = -1  # the step this life's first move was made, once it is a life after a comeback
		var came_back: bool = false
		var step: int = 0
		while rules.playing and step < MOST_STEPS:
			var mode: int = rules.player.mode
			var keys: int = 0
			if mode == Rules.IDLE:
				# Put back: it waits its time out, then moves.
				idle_for += 1
				if idle_for > waits:
					keys = _hunter(rules, step)
			elif mode == Rules.FLYING or mode == Rules.WALKING:
				if idle_for > 0 and came_back:
					moved_at = step
				idle_for = 0
				keys = _hunter(rules, step)
			# Struck down, it lets go of every key: a key held when the rider is
			# put back would end his wait at once.
			rules.step(keys)
			for event: Dictionary in rules.events:
				if event["kind"] == Rules.EV_LIFE_LOST:
					if moved_at >= 0:
						lives.append(step - moved_at)
					moved_at = -1
					came_back = true
				elif event["kind"] == Rules.EV_ENEMY_KILLED and moved_at >= 0:
					kills += 1
			step += 1
	lives.sort()
	var soon: int = 0
	for life: int in lives:
		if life <= SOON:
			soon += 1
	var n: int = maxi(1, lives.size())
	print("%-28s %-9s %9d %9.0f%% %8.1f s %7.2f" % [what[0], "%.0f s" % (waits / 30.0), lives.size(),
			100.0 * soon / n, lives[lives.size() / 2] / 30.0 if lives.size() > 0 else 0.0, float(kills) / n])


# The player's own random numbers, apart from the game's.
func _roll(end: int) -> int:
	_chance = (_chance * 22695477 + 1) & 0xFFFFFFFF
	return (_chance >> 16) % end


# The shortest way round from one place to another on a screen that wraps at 640.
func _way_round(from: int, to: int) -> int:
	var d: int = to - from
	if d > 320:
		d -= 640
	elif d < -320:
		d += 640
	return d


func _hunter(rules: Rules, step: int) -> int:
	var p: Rules.PlayerState = rules.player
	var keys: int = 0
	var best: int = -1
	var best_distance: int = 1 << 30
	var egg: bool = false
	for i: int in rules.num_enemies:
		var e: Rules.EnemyState = rules.enemies[i]
		var alive: bool = e.mode == Rules.FLYING or e.mode == Rules.WALKING or e.mode == Rules.SPAWNING
		var is_egg: bool = e.mode == Rules.FALLING or e.mode == Rules.EGG_TIMER
		if not alive and not is_egg:
			continue
		var distance: int = absi(_way_round(p.dest.left, e.dest.left)) + absi(e.dest.top - p.dest.top)
		if is_egg:
			distance /= 2  # an egg first: it hatches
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
		aim_top = e.dest.top - 10 if egg else e.dest.top - 28
	if p.dest.bottom > 400:
		aim_top = mini(aim_top, 300)  # away from the lava
	# A flap needs the key let go in between: every other step at the most.
	if (p.dest.top > aim_top or p.mode == Rules.IDLE) and step % 2 == 0:
		keys |= Rules.INPUT_FLAP
	return keys
