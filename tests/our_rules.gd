extends SceneTree
## The rules that are ours, not the original's (core/rules.gd): where a rider
## comes back after a death when many birds are in play (top_entry_from), and
## where the birds go while he waits there (birds_gather_in_the_middle), who wins a
## duel (judge_at_the_touch), the finer clock (half_steps),
## and the eggs that wait (eggs_wait_for_the_rider).
##
##     godot --headless --path . --script tests/our_rules.gd
##
## With all off the rules are the original's, which tests/run_traces.gd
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

	# Where the birds go while he waits at the top: five of them, set to
	# patrol right under him.
	_check("the rule off: the birds stay up under him", _highest_bird_after_a_wait(false) < 120)
	_check("gathering: none is left in the upper half of the hall", _highest_bird_after_a_wait(true) > 200)

	# A bird that shoots up past the rider, lower when they touch and higher
	# when the step ends; and one that drops past him.
	_check("the rule off: the bird wins that shot up after the touch", _duel(false, 10, 0, -400, 0) == Rules.EV_PLAYER_KILLED)
	_check("at the touch: the rider wins, who was the higher then", _duel(true, 10, 0, -400, 0) == Rules.EV_ENEMY_KILLED)
	_check("the rule off: the rider wins when the bird drops after it", _duel(false, -16, 0, 400, 0) == Rules.EV_ENEMY_KILLED)
	_check("at the touch: the bird wins, who was the higher then", _duel(true, -16, 0, 400, 0) == Rules.EV_PLAYER_KILLED)
	_check("at the touch: level is a bounce", _duel(true, -6, 0, 0, 0) == Rules.EV_JOUST_DRAW)
	_check("a bounce is not judged again at once", _duel(true, -6, 0, 0, 6) == Rules.EV_JOUST_DRAW)
	_check("across the edge of the screen too", _duel(true, 10, 616, -400, 0) == Rules.EV_ENEMY_KILLED)

	# Eggs, while the rider is down and until he moves again.
	rules = _hall_with(4, 5)
	rules.eggs_wait_for_the_rider = true
	rules.enemies[6].mode = Rules.EGG_TIMER
	rules.enemies[7].mode = Rules.FALLING
	rules.reset_player(false)
	_check("eggs that wait are not counted: four birds and two eggs, on a ledge", not rules.player.at_the_top)
	for half: bool in [false, true]:
		for waits: bool in [false, true]:
			rules = _hall_with(0, 0)
			rules.half_steps = half
			rules.eggs_wait_for_the_rider = waits
			var egg: Rules.EnemyState = rules.enemies[0]
			egg.mode = Rules.EGG_TIMER
			egg.frame = 200
			egg.dest.set_to(100, 260, 124, 284)
			var calls: int = 2 if half else 1
			var name: String = "%s steps, the rule %s: " % ["half" if half else "whole", "on" if waits else "off"]
			rules.player.mode = Rules.BONES
			rules.player.frame = 20
			while rules.player.mode == Rules.BONES:
				rules.step(0)
			for step: int in 50 * calls:
				rules.step(0)
			if waits:
				_check(name + "an egg's time stands still while he is down and waits", egg.frame == 200)
			else:
				_check(name + "an egg's time runs on", egg.frame < 150)
			rules.step(Rules.INPUT_LEFT)
			var left: int = egg.frame
			for step: int in 10 * calls:
				rules.step(0)
			_check(name + "and it runs once he moves", absi(left - egg.frame - 10) <= 1)

	# The eye, while the rider is down and until he moves again.
	for waits: bool in [false, true]:
		rules = _hall_with(0, 0)
		rules.eye_waits_for_the_rider = waits
		rules.reset_player(false)
		rules.eye.frame = 100
		for step: int in 50:
			rules.step(0)
		_check("the eye's time %s while he waits" % ("stands still" if waits else "runs on"),
				rules.eye.frame == (100 if waits else 50))
		rules.step(Rules.INPUT_LEFT)
		var eye_left: int = rules.eye.frame
		for step: int in 10:
			rules.step(0)
		_check("and runs once he moves", eye_left - rules.eye.frame == 10)

	# What a bird pays that came out of an egg that was left.
	_check("a bird that never hatched pays in full", _pays(true, 0) == 1500)
	_check("nor does the first hatching of an egg wave cost", _pays(true, -1) == 1500)
	_check("hatched once it pays half", _pays(true, 1) == 750)
	_check("and less each time, but never nothing", _pays(true, 2) == 350 and _pays(true, 9) == 50)
	_check("the rule off: it always pays the same", _pays(false, 3) == 1500)
	rules = _hall_with(0, 0)
	rules.enemies[0].mode = Rules.EGG_TIMER
	rules.enemies[0].frame = 2
	for step: int in 3:
		rules.step(0)
	_check("hatching is counted", rules.enemies[0].mode == Rules.SPAWNING and rules.enemies[0].hatched == 1)

	# What an egg pays.
	_check("an egg caught as it falls pays double", _egg_pays(true, Rules.FALLING, true, false) == 1000)
	_check("not one that drops into his lap", _egg_pays(true, Rules.FALLING, false, false) == 500)
	_check("nor one that has touched a ledge", _egg_pays(true, Rules.FALLING, true, true) == 500)
	_check("nor one at rest", _egg_pays(true, Rules.EGG_TIMER, true, false) == 500)
	_check("the rule off: all pay the same", _egg_pays(false, Rules.FALLING, true, false) == 500)
	rules = _hall_with(1, 0)
	rules._resolve_enemy_player_hit(0, 10)
	var fell: Rules.EnemyState = rules.enemies[0]
	rules.player.dest.set_to(fell.dest.left - 10, fell.dest.top - 10, fell.dest.left + 38, fell.dest.top + 27)
	rules._handle_falling_enemy(0)
	_check("an egg on the rider is not clear of him", not fell.got_clear)
	rules.player.dest.offset_by(0, -100)
	rules._handle_falling_enemy(0)
	_check("away from him it is", fell.got_clear and not fell.touched_ledge)
	for step: int in 200:
		rules._handle_falling_enemy(0)
		if fell.mode != Rules.FALLING:
			break
	_check("and a ledge ends its fall", fell.touched_ledge or rules.dead_enemies == 1)

	# How an egg falls, out of a bird struck by a rider who comes down fast.
	var fast: Rules.EnemyState = _egg_after_a_blow(false, 0)
	_check("the rule off: the egg has the rider's speed", fast.v_vel == 200 and fast.h_vel == 100)
	var slow: Rules.EnemyState = _egg_after_a_blow(true, 0)
	_check("falling slowly: it is not thrown down, and half as fast aside", slow.v_vel == 0 and slow.h_vel == 50)
	_check("and it falls at half the pace", _egg_after_a_blow(true, 10).v_vel == 20
			and _egg_after_a_blow(false, 10).v_vel == 240)

	# The same flight by whole steps and by halves.
	var whole: Rect2i = _flight(false)
	var halves: Rect2i = _flight(true)
	_check("half steps: a flight goes as far as by whole ones", absi(whole.position.x - halves.position.x) <= 6
			and absi(whole.position.y - halves.position.y) <= 8)
	_check("half steps: and is as fast at its end", absi(whole.size.x - halves.size.x) <= 12
			and absi(whole.size.y - halves.size.y) <= 12)

	print("OK" if _failed == 0 else "FAILED: %d" % _failed)
	quit(1 if _failed > 0 else 0)


# What the best bird pays that hatched so many times.
func _pays(less: bool, hatched: int) -> int:
	var rules: Rules = _hall_with(1, 0)
	rules.hatched_birds_pay_less = less
	rules.enemies[0].kind = Rules.JACKAL
	rules.enemies[0].hatched = hatched
	rules._resolve_enemy_player_hit(0, 10)
	return rules.score


# What an egg pays in such a state.
func _egg_pays(more: bool, mode: int, got_clear: bool, touched_ledge: bool) -> int:
	var rules: Rules = _hall_with(1, 0)
	rules.falling_eggs_pay_more = more
	rules.enemies[0].mode = mode
	rules.enemies[0].got_clear = got_clear
	rules.enemies[0].touched_ledge = touched_ledge
	rules._resolve_enemy_player_hit(0, 0)
	return rules.score


# The egg so many steps after the blow.
func _egg_after_a_blow(slowly: bool, steps: int) -> Rules.EnemyState:
	var rules: Rules = _hall_with(1, 0)
	rules.eggs_fall_slowly = slowly
	rules.player.v_vel = 200
	rules.player.h_vel = 100
	var egg: Rules.EnemyState = rules.enemies[0]
	egg.max_v_vel = Rules.JACKAL_MAX_V_VEL
	egg.dest.offset_by(200, -290)  # in the open, over no ledge
	rules._resolve_enemy_player_hit(0, 10)
	for step: int in steps:
		rules._handle_falling_enemy(0)
	return egg


# A rider flaps off to the right for a second and a half. Says where he is then,
# and as the size how fast he goes.
func _flight(half_steps: bool) -> Rect2i:
	var rules: Rules = Rules.new()
	rules.seed_random(3)
	rules.half_steps = half_steps
	rules.new_game()
	for step: int in 45:
		var keys: int = Rules.INPUT_FLAP if step % 10 == 0 else 0
		if step > 15:
			keys |= Rules.INPUT_RIGHT
		for part: int in (2 if half_steps else 1):
			# The first key only wakes him: it is let go at once.
			rules.step(0 if step == 0 and part == 1 else keys)
	return Rect2i(rules.player.dest.left, rules.player.dest.top, rules.player.h_vel, rules.player.v_vel)


# A bird flies at a rider in the air from the right, `below` pixels lower by its
# box and with the upward or downward speed given. Says how their first touch
# ended, or the last thing that came of it if `after` more steps are looked at.
func _duel(at_the_touch: bool, below: int, left: int, bird_v_vel: int, after: int) -> StringName:
	var rules: Rules = _hall_with(1, 0)
	rules.judge_at_the_touch = at_the_touch
	var p: Rules.PlayerState = rules.player
	var x: int = left if left > 0 else 200
	p.mode = Rules.FLYING
	p.dest.set_to(x, 320, x + 48, 357)
	p.was_dest.copy_from(p.dest)
	p.h = x * 16
	p.v = 320 * 16
	p.was_h = p.h
	p.was_v = p.v
	p.h_vel = 0
	var e: Rules.EnemyState = rules.enemies[0]
	var bird_left: int = (x + 48 - 16 + 1) % 640
	e.dest.set_to(bird_left, 320 + below, bird_left + 64, 360 + below)
	e.was_dest.copy_from(e.dest)
	e.h = e.dest.left * 16
	e.v = e.dest.top * 16
	e.h_vel = -96
	e.facing_right = false
	e.v_vel = bird_v_vel
	var last: StringName = &""
	var left_to_see: int = after
	for step: int in 12:
		rules.step(0)
		for event: Dictionary in rules.events:
			if event["kind"] in [Rules.EV_ENEMY_KILLED, Rules.EV_PLAYER_KILLED, Rules.EV_JOUST_DRAW]:
				last = event["kind"]
		if last != &"":
			if left_to_see == 0:
				return last
			left_to_see -= 1
	return last


# A rider waits at the top for 200 steps over five birds that patrol right
# under him. Says where the top of the highest bird is then.
func _highest_bird_after_a_wait(gather: bool) -> int:
	var rules: Rules = _hall_with(5, 5)
	rules.birds_gather_in_the_middle = gather
	for i: int in 5:
		var e: Rules.EnemyState = rules.enemies[i]
		e.dest.set_to(40 + i * 110, 70, 104 + i * 110, 110)
		e.h = e.dest.left * 16
		e.v = e.dest.top * 16
		e.target_alt = 65 * 16
	rules.reset_player(false)
	for step: int in 200:
		rules.step(0)
	var highest: int = 460
	for i: int in 5:
		if rules.enemies[i].mode == Rules.FLYING:
			highest = mini(highest, rules.enemies[i].dest.top)
	return highest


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
