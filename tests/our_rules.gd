extends SceneTree
## The rules that are ours, not the original's (core/rules.gd): where a rider
## comes back after a death when many birds are in play (top_entry_from), and
## where the birds rise (birds_rise_in_the_middle).
##
##     godot --headless --path . --script tests/our_rules.gd
##
## With both off the rules are the original's, which tests/run_traces.gd
## proves.

const Rules := preload("res://core/rules.gd")

var _failed: int = 0


func _init() -> void:
	var rules: Rules = _hall_with(5, 0)
	rules.reset_player(false)
	_check("the rule off: he comes back on a ledge, whatever is out", not rules.player.at_the_top
			and rules.player.dest.top > 0)

	rules = _hall_with(4, 5)
	rules.reset_player(false)
	_check("four birds in play, the rule from five: on a ledge", not rules.player.at_the_top)

	rules = _hall_with(3, 5)
	rules.enemies[6].mode = Rules.IDLE
	rules.enemies[7].mode = Rules.EGG_TIMER
	rules.reset_player(false)
	_check("three out, one to come and an egg make five: at the top", rules.player.at_the_top)

	rules = _hall_with(5, 5)
	rules.reset_player(false)
	var p: Rules.PlayerState = rules.player
	_check("five birds in play: at the top of the hall", p.at_the_top and p.dest.top == 0
			and Rules.TOP_ENTRIES.has(p.dest.left))
	var highest: int = 460
	for i: int in rules.num_enemies:
		if rules.enemies[i].mode == Rules.FLYING:
			highest = mini(highest, rules.enemies[i].dest.top)
	_check("no bird is above him there", p.dest.top <= highest)

	for step: int in 100:
		rules.step(0)
	_check("he waits there as on a ledge", p.mode == Rules.IDLE and p.dest.top == 0)
	# The key is read after the rider has moved, as on a ledge: one step on.
	rules.step(Rules.INPUT_LEFT)
	rules.step(Rules.INPUT_LEFT)
	_check("the first key has him flying", p.mode == Rules.FLYING)
	for step: int in 5:
		rules.step(Rules.INPUT_LEFT)
	_check("and he comes down, to the left", p.dest.top > 0 and p.h_vel < 0)

	rules = _hall_with(5, 5)
	rules.reset_player(false)
	for step: int in 321:
		rules.step(0)
	_check("left alone he flies off by himself after 320 steps", rules.player.mode == Rules.FLYING)

	rules = _hall_with(8, 5)
	rules.reset_player(true)
	_check("a game starts on the bottom ledge as ever", not rules.player.at_the_top
			and rules.player.dest.left == 296)

	# Where the birds rise. Wave 11 has the four side ledges, wave 12 the
	# middle ledge too, wave 15 is an egg wave.
	_check("the rule off: birds rise from the upper ledges too", _rises(10, false).has(105))
	_check("in the middle: never from the upper ledges", _rises(10, true) == [284])
	_check("and from the middle ledge when there is one", _rises(11, true) == [190, 284])
	_check("the eggs of an egg wave lie where they always did", _rises(14, true) == _rises(14, false))

	print("OK" if _failed == 0 else "FAILED: %d" % _failed)
	quit(1 if _failed > 0 else 0)


# The heights of the ledges that the birds of a level rise from, over many
# tries, lowest number (highest ledge) first.
func _rises(level: int, in_the_middle: bool) -> Array[int]:
	var rules: Rules = Rules.new()
	rules.seed_random(11)
	rules.start_at_level(level)
	rules.birds_rise_in_the_middle = in_the_middle
	var ledges: Array[int] = []
	for i: int in 400:
		rules.spawned_enemies = 0
		rules.call("_init_enemy", i % rules.num_enemies, false)
		var ledge: int = rules.enemies[i % rules.num_enemies].dest.top
		if not ledges.has(ledge):
			ledges.append(ledge)
	ledges.sort()
	return ledges


# A game at wave 11 with so many birds flying low and the rest gone for good.
func _hall_with(birds: int, top_entry_from: int) -> Rules:
	var rules: Rules = Rules.new()
	rules.seed_random(7)
	rules.start_at_level(10)
	rules.top_entry_from = top_entry_from
	for i: int in rules.num_enemies:
		var e: Rules.EnemyState = rules.enemies[i]
		e.mode = Rules.FLYING if i < birds else Rules.DEAD_AND_GONE
		e.dest.set_to(40 + i * 60, 300, 104 + i * 60, 340)
		e.h = e.dest.left * 16
		e.v = e.dest.top * 16
	return rules


func _check(what: String, right: bool) -> void:
	if not right:
		_failed += 1
	print("%s: %s" % ["ok" if right else "WRONG", what])
