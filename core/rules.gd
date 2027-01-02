class_name GlyphaRules
extends RefCounted
## The rules of Glypha III and nothing else: no drawing, no sound, no input
## devices, no clock of its own.
##
## The rules come from Glypha III by John Calhoun, by way of the C++ port by
## Kevin Wojniak (kainjow/Glypha, MIT, kept in reference/original). They are
## ported here statement for statement from GLGame.cpp, and proven by
## tests/run_traces.gd, which replays recorded games of the original and
## compares the whole state and the sounds after every step.
##
## How to use it:
##   var rules := GlyphaRules.new()
##   rules.seed_random(some_number)
##   rules.new_game()
##   rules.step(keys)    # thirty times a second (sixty with half_steps), keys = INPUT_LEFT | INPUT_FLAP ...
## After a step, draw from the state (player, enemies, hand, eye, the lightning
## points, score, lives_left, level_on, num_ledges and platform_rects) and read
## `events` for what happened in that step.
##
## The code keeps the original's order of operations, its whole-number
## arithmetic and its oddities on purpose: the records only match that way.
## Oddities are marked "As in the original". Do not tidy the logic.
##
## Positions: h and v are in sixteenths of a pixel, the dest rectangles are in
## pixels on a 640 x 460 screen. Velocities are in sixteenths of a pixel a step.

const Rect := preload("res://core/rect.gd")

# All arithmetic here is on whole numbers, as in the original, and `/` between
# two of them cuts off toward zero as C's does. That is wanted, not a mistake.
@warning_ignore_start("integer_division")

# ---- What the player holds during a step (the argument of step()) ----

const INPUT_LEFT := 1
const INPUT_RIGHT := 2
const INPUT_FLAP := 4

# ---- Numbers from the original (the #defines at the top of GLGame.cpp) ----

# Modes. The player and the enemies share the first ones.
const IDLE := -1  # player: just placed, standing until a key or 320 steps. enemy: waiting its turn to appear
const FLYING := 0  # enemy and player
const WALKING := 1  # enemy and player
const SINKING := 2  # player: in the lava
const SPAWNING := 3  # enemy: rising out of a ledge
const FALLING := 4  # enemy: a falling egg. player: struck down, falling
const EGG_TIMER := 5  # enemy: an egg at rest, counting down to hatch
const DEAD_AND_GONE := 6  # enemy
const BONES := 7  # player: a pile of bones on a ledge
const LURKING := 10  # hand: under the lava
const OUT_GRABETH := 11  # hand: reaching
const CLUTCHING := 12  # hand: holding the player
const WAITING := 15  # eye: not there yet
const STALKING := 16  # eye: about

const FLAP_IMPULSE := 48
const GLIDE_IMPULSE := 12
const AIR_RESISTANCE := 2
const MAX_H_VELOCITY := 192
const MAX_V_VELOCITY := 512
const NUM_LIGHTNING_STRIKES := 5

const LAVA_HEIGHT := 456
const ROOF_HEIGHT := 2
const GRAVITY := 4

const INIT_NUM_LIVES := 5
# Where a rider comes back at the top (see top_entry_from): left of the eye's
# home or right of it, never over it.
const TOP_ENTRIES: Array[int] = [200, 392]
# The height the birds gather at meanwhile (see birds_gather_in_the_middle):
# the one of the original's four patrol heights that lies over the middle ledges.
const GATHER_ALT := 245 * 16
# After a bounce a bird and the rider are still touching for a moment. For so
# many steps that is the same touch (see judge_at_the_touch).
const SAME_TOUCH := 10
const DONT_FLAP_VEL := 8

const LIGHTNING_DELAY := 1.0 / 25.0
const UPDATE_FREQ := 1.0 / 30.0

# Kinds of enemy. An egg of an egg wave holds one less than what will hatch,
# so -1 is an owl's egg.
const OWL := 0
const WOLF := 1
const JACKAL := 2

const ENEMY_IMPULSE := 8

const OWL_MAX_H_VEL := 96
const OWL_MAX_V_VEL := 320
const OWL_HEIGHT_SMELL := 96
const OWL_FLAP_IMPULSE := 32

const WOLF_MAX_H_VEL := 128
const WOLF_MAX_V_VEL := 400
const WOLF_HEIGHT_SMELL := 160
const WOLF_FLAP_IMPULSE := 48

const JACKAL_MAX_H_VEL := 192
const JACKAL_MAX_V_VEL := 512
const JACKAL_HEIGHT_SMELL := 240
const JACKAL_FLAP_IMPULSE := 72

const NUM_LIGHTNING_PTS := 8
const MAX_ENEMIES := 8

# ---- The original's sounds (the enum in GLSounds.h), for classic_sounds() ----

const NO_SOUND := -1
const SOUND_BIRD := 0
const SOUND_BONUS := 1
const SOUND_BOOM1 := 2
const SOUND_BOOM2 := 3
const SOUND_SPLASH := 4
const SOUND_FLAP := 5
const SOUND_GRATE := 6
const SOUND_LIGHTNING := 7
const SOUND_MUSIC := 8
const SOUND_SCREECH := 9
const SOUND_SPAWN := 10
const SOUND_WALK := 11
const SOUND_FLAP2 := 12
const SOUND_SCRAPE2 := 13

# ---- Events ----
#
# Each event in `events` is a Dictionary. "kind" is one of the names below, the
# other keys are the details listed with it. "enemy" is an index into
# `enemies`, "enemy_kind" is OWL, WOLF or JACKAL, "ledge" is an index into
# `platform_rects`. Speeds are the velocity just before the impact, in
# sixteenths of a pixel a step.
#
# These stand where the original plays a sound (its sound is in brackets):

## Lightning strikes a point. h, v: the point. count: how many more bolts follow. [lightning]
const EV_LIGHTNING := &"lightning"
## The last life is gone. score, level. [music]
const EV_GAME_OVER := &"game_over"
## The player walks at full speed (every other step while walking). h_vel. [walk]
const EV_PLAYER_STEP := &"player_step"
## The player's feet slide. h_vel. braking: false while speeding up or turning
## with the key held, true while slowing down with the key let go. [screech]
const EV_PLAYER_SKID := &"player_skid"
## The player touches down on a ledge and walks. ledge, v_vel. [grate]
const EV_PLAYER_LANDED := &"player_landed"
## The player bumps into a ledge. ledge. face: &"side", &"top" or &"bottom" of
## the ledge. speed: h_vel for the side, v_vel otherwise. [grate]
const EV_PLAYER_HIT_LEDGE := &"player_hit_ledge"
## The player bumps into the roof. v_vel. [grate]
const EV_PLAYER_HIT_ROOF := &"player_hit_roof"
## The player goes into the lava. falling: true when struck down before
## [splash], false when flown in alive [bird].
const EV_PLAYER_HIT_LAVA := &"player_hit_lava"
## The struck down player lands on a ledge as a pile of bones. ledge. [boom1]
const EV_PLAYER_BONES := &"player_bones"
## The player flaps. [flap]
const EV_PLAYER_FLAP := &"player_flap"
## The player loses a joust or meets the open eye. by: &"enemy" or &"eye".
## enemy: which one, -1 for the eye. [boom2]
const EV_PLAYER_KILLED := &"player_killed"
## The player wins a joust: the enemy becomes a falling egg. enemy, enemy_kind, points. [boom2]
const EV_ENEMY_KILLED := &"enemy_killed"
## Player and enemy meet level and bounce off each other. enemy. [screech]
const EV_JOUST_DRAW := &"joust_draw"
## The player catches an egg. enemy, points. left, top: where the egg was. [bonus]
const EV_EGG_CAUGHT := &"egg_caught"
## The player kills the eye (by touching it while it blinks). points. [bonus]
const EV_EYE_KILLED := &"eye_killed"
## An enemy starts to rise out of a ledge. enemy, enemy_kind. hatched: true when it
## comes out of an egg. [spawn]
const EV_ENEMY_SPAWN := &"enemy_spawn"
## An enemy or an egg goes into the lava. enemy, enemy_kind. egg: true for an egg.
## left, top: where it went in. [splash]
const EV_ENEMY_HIT_LAVA := &"enemy_hit_lava"
## An enemy flaps. enemy. [flap2, once a step however many enemies flap]
const EV_ENEMY_FLAP := &"enemy_flap"
## An enemy or an egg bumps into a ledge or the roof. enemy. egg: true for a
## falling egg. ledge: -1 for the roof. face: &"side", &"top", &"bottom" or
## &"roof". speed: as for the player.
## [scrape2, once a step however many enemies scrape]
const EV_ENEMY_SCRAPE := &"enemy_scrape"

# These have no sound in the original:

## The player is put on a ledge to start a life. location: 0 to 5, or 6 and 7
## for the two places at the top of the hall (see top_entry_from). initial:
## true at the start of a game.
const EV_PLAYER_PLACED := &"player_placed"
## A life is lost (the player sank or the bones are gone). lives_left.
const EV_LIFE_LOST := &"life_lost"
## The score passed a multiple of 10,000. lives_left.
const EV_EXTRA_LIFE := &"extra_life"
## The last enemy of the level is gone: the next level starts in 30 steps. level.
const EV_LEVEL_CLEARED := &"level_cleared"
## The next level begins. level, num_ledges.
const EV_LEVEL_STARTED := &"level_started"
## The eye appears.
const EV_EYE_APPEARED := &"eye_appeared"
## The hand gets hold of the player (once, when it closes).
const EV_HAND_CLUTCHED := &"hand_clutched"

# ---- The state ----


class PlayerState:
	extends RefCounted
	var dest: Rect = Rect.new()  # where the player is, in pixels
	var was_dest: Rect = Rect.new()  # where it was a step ago
	var wrap_dest: Rect = Rect.new()  # its second image at the other side of the screen
	var h: int = 0
	var v: int = 0
	var was_h: int = 0
	var was_v: int = 0
	var h_vel: int = 0
	var v_vel: int = 0
	var src_num: int = 0  # which picture: 0 to 3 flying, 4 to 7 walking, 8 and 9 falling, 10 bones
	var mode: int = 0
	var frame: int = 0  # a countdown: steps left idle, or rows of the bones still showing
	var facing_right: bool = false
	var flapping: bool = false
	var walking: bool = false
	var wrapping: bool = false  # true while wrap_dest is to be drawn too
	var clutched: bool = false
	var at_the_top: bool = false  # placed at the top of the hall, not on a ledge (see top_entry_from)


class HandState:
	extends RefCounted
	var dest: Rect = Rect.new()
	var mode: int = 0


class EyeState:
	extends RefCounted
	var dest: Rect = Rect.new()
	var mode: int = 0
	var opening: int = 0  # +1 or -1: the way the eyelid moves
	var src_num: int = 0  # which picture: 0 open, up to 3 shut
	var frame: int = 0
	var killed: bool = false
	var entering: bool = false


class EnemyState:
	extends RefCounted
	var dest: Rect = Rect.new()
	var was_dest: Rect = Rect.new()
	var h: int = 0
	var v: int = 0
	var was_h: int = 0
	var was_v: int = 0
	var h_vel: int = 0
	var v_vel: int = 0
	var src_num: int = 0  # which picture: 0 to 11 walking, 12 to 23 flying
	var mode: int = 0
	var kind: int = 0
	var frame: int = 0  # a countdown or a count, by mode
	var height_smell: int = 0  # how far up or down it notices the player
	var target_alt: int = 0  # the height it patrols at
	var flap_impulse: int = 0
	var passes: int = 0  # the original's `pass`: times it crossed the screen edge
	var max_h_vel: int = 0
	var max_v_vel: int = 0
	var facing_right: bool = false
	var hatched: int = 0  # times it came out of an egg that was left (see hatched_birds_pay_less)
	var touched_ledge: bool = false  # an egg: since it fell (see falling_eggs_pay_more)
	var got_clear: bool = false  # an egg: of the rider, since it fell


## What happened in the last step (or in new_game()), in order. See the EV_ names.
var events: Array[Dictionary] = []

## Seconds of game time. Only the lightning looks at it.
var now: float = 0.0
var playing: bool = false
var even_frame: bool = true
var flap_key_down: bool = false
var held_keys: int = 0

var lightning_count: int = 0  # bolts still to come at lightning_point
var last_lightning_strike: float = 0.0
var lightning_point: Vector2i = Vector2i.ZERO
var new_game_lightning: int = -1  # counts down from 6 as each ledge is struck at a level's start
var last_new_game_lightning: float = 0.0
var flash_obelisks: bool = false  # the obelisks are lit up
## The two bolts, from the tips of the obelisks to the point struck: x is h, y
## is v. To be drawn while lightning_count > 0 or new_game_lightning >= 0.
var left_lightning_pts: Array[Vector2i] = []
var right_lightning_pts: Array[Vector2i] = []

## Ours, not the original's. With this many birds in play or more (out, or
## about to come out), a rider who comes back after a death does so at the top
## of the hall, above them, and not on a ledge under them. 0: never, as in the
## original.
var top_entry_from: int = 0
## Ours, not the original's. While a rider waits at the top (top_entry_from)
## the birds in the air make for the middle of the hall and gather there, so
## that he has the height when he moves. They stay until they have crossed
## the screen often enough to pick a new height, as ever. false: each keeps
## the height it patrols at, as in the original.
var birds_gather_in_the_middle: bool = false
## Ours, not the original's. The original moves the rider, holds him against
## where the birds were before their own move, and only then moves them. Who is
## the higher is then off by what a bird moves in a step, and by how deep into
## each other the two are when the step ends. With this the rider and the birds
## move together, and the higher is the one who was it at the moment they first
## touched. false: as in the original.
var judge_at_the_touch: bool = false
## Ours, not the original's. From the moment the rider is struck down until he
## moves again no egg gets nearer to hatching; then each goes on where it was.
## So eggs are no danger to a rider who comes back, and top_entry_from does not
## count them. false: eggs hatch all the time, as in the original.
var eggs_wait_for_the_rider: bool = false
## Ours, not the original's. The time until the eye comes stands still as well
## from the moment the rider is struck down until he moves again, so that it
## only counts what he plays. false: it runs all the time, as in the original.
var eye_waits_for_the_rider: bool = false
## Ours, not the original's. A bird out of an egg that was left to hatch pays
## half of what it would, and half again each time it hatches, so that letting
## eggs hatch is no way to win points. The eggs an egg wave starts with are
## nobody's doing: their first hatching costs nothing. false: a bird always
## pays the same, as in the original.
var hatched_birds_pay_less: bool = false
## Ours, not the original's. An egg caught as it falls, before it touches a
## ledge, pays double. It has to have got clear of the rider first: one that
## drops into his lap as he strikes the bird takes no skill. false: an egg
## always pays 500, as in the original.
var falling_eggs_pay_more: bool = false
## Ours, not the original's. Who strikes a bird takes over its speed, often
## upward, and the egg his, often downward; and as both fall equally fast he
## never gets to it. With this the egg is not thrown down, goes half as fast
## sideways, and falls at half the pace, so that it can be caught anywhere and
## not only under the roof. false: as in the original.
var eggs_fall_slowly: bool = false
## Ours, not the original's. step() is then called sixty times a second, and each call
## is half a step. The rider's keys, his speed and every move and touch go by
## halves. What the birds decide, and everything that counts steps, still goes
## by whole ones, so the game is no faster. false: as in the original.
var half_steps: bool = false:
	set(on):
		half_steps = on
		_second_half = false
var num_ledges: int = 0  # the first num_ledges of platform_rects are there this level
var level_on: int = 0  # 0 for the first level
var lives_left: int = 0
var score: int = 0
var count_down_timer: int = 0  # steps until the next level, 0 when none is due

var player: PlayerState = PlayerState.new()
var hand: HandState = HandState.new()
var eye: EyeState = EyeState.new()

var num_enemies: int = 0  # the first num_enemies of `enemies` are in play
var num_enemies_this_level: int = 0
var dead_enemies: int = 0
var num_owls: int = 0
var spawned_enemies: int = 0
var enemies: Array[EnemyState] = []
var do_enemy_flap_sound: bool = false
var do_enemy_scrape_sound: bool = false

## The player's pictures on the original sheet: only their sizes matter here.
var player_rects: Array[Rect] = []
## The six ledges, in pixels. The side ones reach past the screen edge, so that
## what is half way across the edge still meets them.
var platform_rects: Array[Rect] = []
## The strip on top of each ledge where the player can stand.
var touch_down_rects: Array[Rect] = []
## Where enemies rise out of the ledges.
var enemy_init_rects: Array[Rect] = []
## Where the hand can reach.
var grab_zone: Rect = Rect.new()

var _random_state: int = 0
var _classic_sounds: PackedInt32Array = PackedInt32Array()
# For judge_at_the_touch: where the rider and the birds were when the step
# began, and for how many steps a bounce off each bird still counts as the
# same touch.
var _rider_was: Rect = Rect.new()
var _birds_were: Array[Rect] = []
var _bounced: PackedInt32Array = PackedInt32Array()
# For half_steps.
var _second_half: bool = false
var _flap_shown: bool = false  # the wings are still down from the half before


# The original's constructor: the tables, and what a new game does not set.
func _init() -> void:
	var player_heights: PackedInt32Array = [37, 37, 37, 37, 48, 48, 48, 48, 37, 37, 22]
	var player_tops: PackedInt32Array = [0, 37, 74, 111, 148, 196, 244, 292, 340, 377, 414]
	for i: int in 11:
		var r := Rect.new()
		r.set_size(48, player_heights[i])
		r.offset_by(0, player_tops[i])
		player_rects.append(r)

	for i: int in 6:
		platform_rects.append(Rect.new())
	platform_rects[0].set_to(206, 424, 433, 438)   #_______________
	platform_rects[1].set_to(-256, 284, 149, 298)  #
	platform_rects[2].set_to(490, 284, 896, 298)   #--3--     --4--
	platform_rects[3].set_to(-256, 105, 149, 119)  #     --5--
	platform_rects[4].set_to(490, 105, 896, 119)   #--1--     --2--
	platform_rects[5].set_to(233, 190, 407, 204)   #_____--0--_____

	for i: int in 6:
		var r := Rect.new()
		r.copy_from(platform_rects[i])
		r.left += 23
		r.right -= 23
		r.bottom = r.top
		r.top = r.bottom - 11
		touch_down_rects.append(r)

	grab_zone.set_to(0, 0, 96, 108)
	grab_zone.offset_by(48, 352)

	for i: int in 5:
		var r := Rect.new()
		r.set_to(0, 0, 48, 1)
		enemy_init_rects.append(r)
	enemy_init_rects[0].offset_by(72, 284)
	enemy_init_rects[1].offset_by(520, 284)
	enemy_init_rects[2].offset_by(72, 105)
	enemy_init_rects[3].offset_by(520, 105)
	enemy_init_rects[4].offset_by(296, 190)

	for i: int in MAX_ENEMIES:
		enemies.append(EnemyState.new())
		_birds_were.append(Rect.new())
		_bounced.append(0)
	for i: int in NUM_LIGHTNING_PTS:
		left_lightning_pts.append(Vector2i.ZERO)
		right_lightning_pts.append(Vector2i.ZERO)


# ---- What the shell calls ----


## Sets the state of the game's random numbers.
func seed_random(random_seed: int) -> void:
	_random_state = random_seed & 0xFFFFFFFF


## A number from 0 to end - 1. The generator is the one of
## reference/recorder.cpp, bit for bit, so that recorded games can be replayed.
## It is for the rules alone (the lightning's shape included): a call from
## anywhere else changes how the game goes on.
func random_int(end: int) -> int:
	_random_state = (_random_state * 1664525 + 1013904223) & 0xFFFFFFFF
	return (_random_state >> 16) % end


## The original's newGame(), without the wall, the cursor, the about screen and
## the callbacks. As in the original, it does not wipe everything: the eye, the
## lightning and the enemies beyond those in play carry over from a game before.
## For a clean start make a new GlyphaRules.
func new_game() -> void:
	events.clear()
	_classic_sounds.clear()

	count_down_timer = 0
	num_ledges = 3
	level_on = 0
	lives_left = INIT_NUM_LIVES
	score = 0
	playing = true
	num_owls = 4

	_init_hand_location()
	hand.mode = LURKING

	set_up_level()
	generate_enemies()
	reset_player(true)


## Starts a game at a later level (0 is the first), the way
## reference/recorder.cpp does. Set lives_left afterwards if need be.
func start_at_level(level: int) -> void:
	new_game()
	if level > 0:
		level_on = level
		set_up_level()
		generate_enemies()
		reset_player(true)


## One step of 1/30 s with the given keys held: the original's update(), and
## the clock moved on after it as the original's run() does.
func step(keys: int) -> void:
	events.clear()
	_classic_sounds.clear()
	held_keys = keys
	_update()
	if _step_ends():
		now += UPDATE_FREQ
	if half_steps:
		_second_half = not _second_half


## The original's sounds of the last step, as ids of GLSounds.h and in the
## original's order. The enemies' flaps and scrapes come as one flap2 and one
## scrape2 a step, as the original plays them.
func classic_sounds() -> PackedInt32Array:
	return _classic_sounds.duplicate()


# ---- For the test and for debugging ----


## The whole state as whole numbers, in the order of walk() in
## reference/recorder.cpp. True and false count as 1 and 0.
func state_values() -> PackedInt32Array:
	var a := PackedInt32Array()
	a.append(int(playing))
	a.append(int(even_frame))
	a.append(int(flap_key_down))
	a.append(num_ledges)
	a.append(level_on)
	a.append(lives_left)
	a.append(score)
	a.append(count_down_timer)
	a.append(num_enemies)
	a.append(num_enemies_this_level)
	a.append(dead_enemies)
	a.append(num_owls)
	a.append(spawned_enemies)
	a.append(lightning_count)
	a.append(new_game_lightning)
	a.append(int(flash_obelisks))

	var p: PlayerState = player
	_put_rect(a, p.dest)
	_put_rect(a, p.was_dest)
	_put_rect(a, p.wrap_dest)
	a.append(p.h)
	a.append(p.v)
	a.append(p.was_h)
	a.append(p.was_v)
	a.append(p.h_vel)
	a.append(p.v_vel)
	a.append(p.src_num)
	a.append(p.mode)
	a.append(p.frame)
	a.append(int(p.facing_right))
	a.append(int(p.flapping))
	a.append(int(p.walking))
	a.append(int(p.wrapping))
	a.append(int(p.clutched))

	_put_rect(a, hand.dest)
	a.append(hand.mode)

	_put_rect(a, eye.dest)
	a.append(eye.mode)
	a.append(eye.opening)
	a.append(eye.src_num)
	a.append(eye.frame)
	a.append(int(eye.killed))
	a.append(int(eye.entering))

	for e: EnemyState in enemies:
		_put_rect(a, e.dest)
		_put_rect(a, e.was_dest)
		a.append(e.h)
		a.append(e.v)
		a.append(e.was_h)
		a.append(e.was_v)
		a.append(e.h_vel)
		a.append(e.v_vel)
		a.append(e.src_num)
		a.append(e.mode)
		a.append(e.kind)
		a.append(e.frame)
		a.append(e.height_smell)
		a.append(e.target_alt)
		a.append(e.flap_impulse)
		a.append(e.passes)
		a.append(e.max_h_vel)
		a.append(e.max_v_vel)
		a.append(int(e.facing_right))

	for i: int in NUM_LIGHTNING_PTS:
		a.append(left_lightning_pts[i].x)
		a.append(left_lightning_pts[i].y)
		a.append(right_lightning_pts[i].x)
		a.append(right_lightning_pts[i].y)
	return a


## The recorder's names for state_values(), in the same order.
static func state_names() -> PackedStringArray:
	var names := PackedStringArray([
		"playing", "evenFrame", "flapKeyDown", "numLedges", "levelOn", "livesLeft", "score",
		"countDownTimer", "numEnemies", "numEnemiesThisLevel", "deadEnemies", "numOwls",
		"spawnedEnemies", "lightningCount", "newGameLightning", "flashObelisks",
	])
	_name_rect(names, "player.dest")
	_name_rect(names, "player.wasDest")
	_name_rect(names, "player.wrap")
	for field: String in [
		"h", "v", "wasH", "wasV", "hVel", "vVel", "srcNum", "mode", "frame", "facingRight",
		"flapping", "walking", "wrapping", "clutched",
	]:
		names.append("player." + field)
	_name_rect(names, "hand.dest")
	names.append("hand.mode")
	_name_rect(names, "eye.dest")
	for field: String in ["mode", "opening", "srcNum", "frame", "killed", "entering"]:
		names.append("eye." + field)
	for i: int in MAX_ENEMIES:
		var n: String = "enemy%d." % i
		_name_rect(names, n + "dest")
		_name_rect(names, n + "wasDest")
		for field: String in [
			"h", "v", "wasH", "wasV", "hVel", "vVel", "srcNum", "mode", "kind", "frame",
			"heightSmell", "targetAlt", "flapImpulse", "pass", "maxHVel", "maxVVel", "facingRight",
		]:
			names.append(n + field)
	for i: int in NUM_LIGHTNING_PTS:
		var n: String = "lightning%d." % i
		names.append(n + "left.h")
		names.append(n + "left.v")
		names.append(n + "right.h")
		names.append(n + "right.v")
	return names


## The state by name, in the recorder's order, to compare with the recorder's dump.
func named_values() -> Dictionary[String, int]:
	var names: PackedStringArray = state_names()
	var values: PackedInt32Array = state_values()
	assert(names.size() == values.size())
	var named: Dictionary[String, int] = {}
	for i: int in names.size():
		named[names[i]] = values[i]
	return named


## The recorder's checksum of the whole state.
func checksum() -> int:
	var sum: int = 2166136261
	for value: int in state_values():
		sum = ((sum * 16777619) & 0xFFFFFFFF) ^ (value & 0xFFFFFFFF)
	return sum


static func _put_rect(a: PackedInt32Array, r: Rect) -> void:
	a.append(r.left)
	a.append(r.top)
	a.append(r.right)
	a.append(r.bottom)


static func _name_rect(names: PackedStringArray, name: String) -> void:
	names.append(name + ".left")
	names.append(name + ".top")
	names.append(name + ".right")
	names.append(name + ".bottom")


# ---- Helpers the original did not need ----


## C's `x >> n` for a whole number of either sign (it rounds down). GDScript
## refuses to shift a negative number, and the original does it all the time.
static func asr(x: int, n: int) -> int:
	return x >> n if x >= 0 else -((-x + (1 << n) - 1) >> n)


# Whether a whole step begins, or ends, with this call of step(). Without
# half_steps every call does both.
func _step_begins() -> bool:
	return not _second_half


func _step_ends() -> bool:
	return _second_half or not half_steps


# The part of a step's move, or of an even change of speed, that is made in
# this call. The two halves of it are always the whole.
func _share(whole: int) -> int:
	if not half_steps:
		return whole
	return whole - asr(whole, 1) if _second_half else asr(whole, 1)


# Notes one thing that happened. `sound` is the original's sound at this place,
# or NO_SOUND.
func _emit(sound: int, kind: StringName, details: Dictionary = {}) -> void:
	assert(not details.has("kind"), "a detail may not be called kind")
	var event: Dictionary = {"kind": kind}
	event.merge(details)
	events.append(event)
	if sound != NO_SOUND:
		_classic_sounds.append(sound)


# ---- The rules, in the order of GLGame.cpp ----


func _update() -> void:
	if playing:
		if judge_at_the_touch:
			_note_where_all_are()
		_move_player()
		_move_enemies()
		if judge_at_the_touch:
			_check_touches()
		if _step_ends():
			_handle_hand()
			_handle_eye()
		elif hand.mode == CLUTCHING:
			_hold_on()
		_get_player_input()
		if _step_ends():
			_handle_count_down_timer()
	if _step_ends():
		_handle_lightning()
		even_frame = not even_frame


func _handle_lightning() -> void:
	if lightning_count > 0 and (now - last_lightning_strike) >= LIGHTNING_DELAY:
		_generate_lightning(lightning_point.x, lightning_point.y)
		last_lightning_strike = now
		lightning_count -= 1
	if lightning_count <= 0:
		flash_obelisks = false

	if new_game_lightning >= 0:
		if (now - last_new_game_lightning) >= LIGHTNING_DELAY:
			last_new_game_lightning = now
			match new_game_lightning:
				6:
					_generate_lightning(320, 429)  # platform 0
				5:
					_generate_lightning(95, 289)  # platform 1
				4:
					_generate_lightning(95, 110)  # platform 3
				3:
					_generate_lightning(320, 195)  # platform 5
				2:
					_generate_lightning(545, 110)  # platform 4
				1:
					_generate_lightning(545, 289)  # platform 2
			new_game_lightning -= 1
			if new_game_lightning == -1:
				_do_lightning(player.dest.left + 24, player.dest.bottom - 24, NUM_LIGHTNING_STRIKES)


func _do_lightning(h: int, v: int, count: int) -> void:
	flash_obelisks = true
	_emit(SOUND_LIGHTNING, EV_LIGHTNING, {"h": h, "v": v, "count": count})
	lightning_count = count
	lightning_point = Vector2i(h, v)
	_generate_lightning(lightning_point.x, lightning_point.y)
	last_lightning_strike = now


func _generate_lightning(h: int, v: int) -> void:
	const LEFT_OBELISK_H := 172
	const LEFT_OBELISK_V := 250
	const RIGHT_OBELISK_H := 468
	const RIGHT_OBELISK_V := 250
	const WANDER := 16

	# The h and v distances between the obelisks and the target point.
	var left_delta_h: int = h - LEFT_OBELISK_H
	var right_delta_h: int = h - RIGHT_OBELISK_H
	var left_delta_v: int = v - LEFT_OBELISK_V
	var right_delta_v: int = v - RIGHT_OBELISK_V

	# An even spread of points between the obelisk tips and the target point.
	for i: int in NUM_LIGHTNING_PTS:
		left_lightning_pts[i] = Vector2i(
			(left_delta_h * i) / (NUM_LIGHTNING_PTS - 1) + LEFT_OBELISK_H,
			(left_delta_v * i) / (NUM_LIGHTNING_PTS - 1) + LEFT_OBELISK_V)
		right_lightning_pts[i] = Vector2i(
			(right_delta_h * i) / (NUM_LIGHTNING_PTS - 1) + RIGHT_OBELISK_H,
			(right_delta_v * i) / (NUM_LIGHTNING_PTS - 1) + RIGHT_OBELISK_V)

	# The points are scattered up and down, but not the first or the last.
	var scatter: int = WANDER * 2 + 1
	for i: int in range(1, NUM_LIGHTNING_PTS - 1):
		left_lightning_pts[i].y += random_int(scatter) - WANDER
		right_lightning_pts[i].y += random_int(scatter) - WANDER


func _end_game() -> void:
	playing = false
	_emit(SOUND_MUSIC, EV_GAME_OVER, {"score": score, "level": level_on})


func set_up_level() -> void:
	_kill_off_eye()

	match level_on % 5:
		0:
			num_ledges = 5
		1:
			num_ledges = 6
		2:
			num_ledges = 5
		3:
			num_ledges = 3
		4:
			num_ledges = 6

	new_game_lightning = 6
	last_new_game_lightning = 0.0


func reset_player(initial_place: bool) -> void:
	var p: PlayerState = player
	var location: int

	p.src_num = 5
	p.frame = 320

	p.at_the_top = not initial_place and top_entry_from > 0 and _birds_in_play() >= top_entry_from
	if initial_place:
		location = 0
	elif p.at_the_top:
		location = 6 + random_int(TOP_ENTRIES.size())
	else:
		location = random_int(num_ledges)

	match location:
		0:
			p.h = 296 * 16  # bottom center
			p.v = 377 * 16
		1:
			p.h = 102 * 16
			p.v = 237 * 16
		2:
			p.h = 489 * 16
			p.v = 237 * 16
		3:
			p.h = 102 * 16
			p.v = 58 * 16
		4:
			p.h = 489 * 16
			p.v = 58 * 16
		5:
			p.h = 296 * 16
			p.v = 143 * 16
		_:
			# No ledge is under him here. He waits as on a ledge, and when he
			# moves, the walking rider finds nothing under his feet and flies.
			p.h = TOP_ENTRIES[location - 6] * 16
			p.v = 0

	p.dest.copy_from(player_rects[p.src_num])
	p.dest.zero_corner()
	p.dest.offset_by(asr(p.h, 4), asr(p.v, 4))
	p.was_dest.copy_from(p.dest)

	p.h_vel = 0
	p.v_vel = 0
	p.facing_right = true
	p.flapping = false
	p.wrapping = false
	p.clutched = false
	p.mode = IDLE
	_emit(NO_SOUND, EV_PLAYER_PLACED, {"location": location, "initial": initial_place})

	if lightning_count == 0:
		_do_lightning(p.dest.left + 24, p.dest.bottom - 24, NUM_LIGHTNING_STRIKES)


# The birds a rider who comes back will have around him: those that are out,
# those waiting their turn to appear (he waits longer than they do), and the
# eggs, which hatch, unless they wait for him.
func _birds_in_play() -> int:
	var in_play: int = 0
	for i: int in num_enemies:
		var mode: int = enemies[i].mode
		var is_egg: bool = mode == FALLING or mode == EGG_TIMER
		if mode != DEAD_AND_GONE and not (is_egg and eggs_wait_for_the_rider):
			in_play += 1
	return in_play


# Struck down, or put back and not yet moving.
func _rider_is_away() -> bool:
	return player.mode != FLYING and player.mode != WALKING


func _off_a_mortal() -> void:
	lives_left -= 1
	_emit(NO_SOUND, EV_LIFE_LOST, {"lives_left": lives_left})

	if lives_left > 0:
		reset_player(false)
	else:
		_end_game()


func _move_player() -> void:
	match player.mode:
		IDLE:
			_handle_player_idle()
		FLYING:
			_handle_player_flying()
		WALKING:
			_handle_player_walking()
		SINKING:
			_handle_player_sinking()
		FALLING:
			_handle_player_falling()
		BONES:
			_handle_player_bones()

	_check_player_wrap_around()

	player.was_h = player.h
	player.was_v = player.v
	player.was_dest.copy_from(player.dest)


func _handle_player_idle() -> void:
	if not _step_ends():
		return
	player.frame -= 1
	if player.frame == 0:
		player.mode = WALKING
	_set_and_check_player_dest()


func _handle_player_walking() -> void:
	var p: PlayerState = player
	var desired_h_vel: int

	if not _step_begins():
		pass  # his stride goes by whole steps
	elif p.walking:
		if even_frame:
			if p.facing_right:
				if p.src_num == 4:
					desired_h_vel = 208
				else:
					desired_h_vel = 128
			else:
				if p.src_num == 7:
					desired_h_vel = -208
				else:
					desired_h_vel = -128

			if p.h_vel < desired_h_vel:
				p.h_vel += 80
				if p.h_vel > desired_h_vel:
					p.h_vel = desired_h_vel
					_emit(SOUND_WALK, EV_PLAYER_STEP, {"h_vel": p.h_vel})
				else:
					_emit(SOUND_SCREECH, EV_PLAYER_SKID, {"h_vel": p.h_vel, "braking": false})
			else:
				p.h_vel -= 80
				if p.h_vel < desired_h_vel:
					p.h_vel = desired_h_vel
					_emit(SOUND_WALK, EV_PLAYER_STEP, {"h_vel": p.h_vel})
				else:
					_emit(SOUND_SCREECH, EV_PLAYER_SKID, {"h_vel": p.h_vel, "braking": false})
	else:
		p.h_vel -= p.h_vel / 4
		if p.h_vel < 4 and p.h_vel > -4:
			p.h_vel = 0
		else:
			_emit(SOUND_SCREECH, EV_PLAYER_SKID, {"h_vel": p.h_vel, "braking": true})

	if p.v_vel > MAX_V_VELOCITY:
		p.v_vel = MAX_V_VELOCITY
	elif p.v_vel < -MAX_V_VELOCITY:
		p.v_vel = -MAX_V_VELOCITY

	p.h += _share(p.h_vel)
	p.v += _share(p.v_vel)

	if not _step_begins():
		if p.src_num < 4 or p.src_num > 7:
			p.src_num = 5 if p.facing_right else 6
	elif p.walking:
		if even_frame:
			if p.facing_right:
				p.src_num = 9 - p.src_num
			else:
				p.src_num = 13 - p.src_num
	else:
		if p.facing_right:
			p.src_num = 5
		else:
			p.src_num = 6

	_set_and_check_player_dest()

	_check_touch_down_collision()
	_keep_player_on_platform()
	_check_player_enemy_collision()


func _handle_player_flying() -> void:
	var p: PlayerState = player

	if p.h_vel > 0:
		p.h_vel -= _share(AIR_RESISTANCE)
		if p.h_vel < 0:
			p.h_vel = 0
	elif p.h_vel < 0:
		p.h_vel += _share(AIR_RESISTANCE)
		if p.h_vel > 0:
			p.h_vel = 0

	p.v_vel += _share(GRAVITY)

	if p.v_vel > MAX_V_VELOCITY:
		p.v_vel = MAX_V_VELOCITY
	elif p.v_vel < -MAX_V_VELOCITY:
		p.v_vel = -MAX_V_VELOCITY

	p.h += _share(p.h_vel)
	p.v += _share(p.v_vel)

	if p.facing_right:
		p.src_num = 1
		if p.v_vel < -DONT_FLAP_VEL:
			if p.flapping:
				p.src_num = 0
			else:
				p.src_num = 1
		elif p.v_vel > DONT_FLAP_VEL:
			if p.flapping:
				p.src_num = 1
			else:
				p.src_num = 0
		elif p.flapping:
			p.src_num = 0
	else:
		p.src_num = 2
		if p.v_vel < -DONT_FLAP_VEL:
			if p.flapping:
				p.src_num = 3
			else:
				p.src_num = 2
		elif p.v_vel > DONT_FLAP_VEL:
			if p.flapping:
				p.src_num = 2
			else:
				p.src_num = 3
		elif p.flapping:
			p.src_num = 3

	_set_and_check_player_dest()

	_check_lava_roof_collision()
	_check_player_enemy_collision()
	_check_platform_collision()
	_check_touch_down_collision()


func _handle_player_sinking() -> void:
	player.h_vel = 0
	player.v_vel = 16
	if player.dest.top > LAVA_HEIGHT:
		_off_a_mortal()

	# As in the original, this goes on after the life is lost: a player just put
	# back on a ledge has a v_vel of 0 by then, so it stays where it was put.
	player.v += _share(player.v_vel)

	_set_and_check_player_dest()


func _check_touch_down_collision() -> void:
	var p: PlayerState = player
	var test_rect := Rect.new()
	var offset: int
	var sected := false

	for i: int in num_ledges:
		test_rect.copy_from(touch_down_rects[i])
		if p.mode == WALKING:
			test_rect.offset_by(0, 11)

		if p.dest.sect(test_rect):
			if p.mode == FLYING:
				var impact: int = p.v_vel
				p.mode = WALKING
				if p.facing_right:
					p.src_num = 5
				else:
					p.src_num = 6
				if p.v_vel > 0:
					p.v_vel = 0
				p.dest.bottom += 11
				p.was_dest.bottom += 11
				offset = p.dest.bottom - test_rect.bottom - 1
				p.dest.bottom -= offset
				p.dest.top -= offset
				p.v = p.dest.top * 16
				_emit(SOUND_GRATE, EV_PLAYER_LANDED, {"ledge": i, "v_vel": impact})
			sected = true

	if not sected:
		if p.mode == WALKING:
			p.mode = FLYING
			p.dest.bottom -= 11
			p.was_dest.bottom -= 11


func _handle_player_falling() -> void:
	var p: PlayerState = player

	if p.h_vel > 0:
		p.h_vel -= _share(AIR_RESISTANCE)
		if p.h_vel < 0:
			p.h_vel = 0
	elif p.h_vel < 0:
		p.h_vel += _share(AIR_RESISTANCE)
		if p.h_vel > 0:
			p.h_vel = 0

	p.v_vel += _share(GRAVITY)

	if p.v_vel > MAX_V_VELOCITY:
		p.v_vel = MAX_V_VELOCITY
	elif p.v_vel < -MAX_V_VELOCITY:
		p.v_vel = -MAX_V_VELOCITY

	p.h += _share(p.h_vel)
	p.v += _share(p.v_vel)

	_set_and_check_player_dest()

	_check_lava_roof_collision()
	_check_platform_collision()


func _handle_player_bones() -> void:
	if even_frame and _step_ends():
		player.frame -= 1
		if player.frame == 0:
			_off_a_mortal()
		else:
			player.dest.top = player.dest.bottom - player.frame


func _keep_player_on_platform() -> void:
	var p: PlayerState = player

	for i: int in num_ledges:
		if p.dest.sect(platform_rects[i]) and p.v_vel > 0:
			var offset: int = p.dest.bottom - platform_rects[i].top - 1
			p.dest.top -= offset
			p.dest.bottom -= offset
			p.v = p.dest.top * 16

	if p.v_vel > 0:
		p.v_vel = 0


func _check_lava_roof_collision() -> void:
	var p: PlayerState = player
	var offset: int

	if p.dest.bottom > LAVA_HEIGHT:
		if p.mode == FALLING:
			_emit(SOUND_SPLASH, EV_PLAYER_HIT_LAVA, {"falling": true})
		else:
			_emit(SOUND_BIRD, EV_PLAYER_HIT_LAVA, {"falling": false})
		p.mode = SINKING
	elif p.dest.top < ROOF_HEIGHT:
		offset = ROOF_HEIGHT - p.dest.top
		p.dest.top += offset
		p.dest.bottom += offset
		p.v = p.dest.top * 16
		_emit(SOUND_GRATE, EV_PLAYER_HIT_ROOF, {"v_vel": p.v_vel})
		p.v_vel = p.v_vel / -2


func _set_and_check_player_dest() -> void:
	var p: PlayerState = player
	var was_tall: int = p.dest.bottom - p.dest.top
	var was_wide: int = p.dest.right - p.dest.left

	p.dest.left = asr(p.h, 4)
	p.dest.right = p.dest.left + was_wide
	p.dest.top = asr(p.v, 4)
	p.dest.bottom = p.dest.top + was_tall

	if p.dest.left > 640:
		p.dest.offset_by(-640, 0)
		p.h = p.dest.left * 16
		p.was_dest.offset_by(-640, 0)
	elif p.dest.right < 0:
		p.dest.offset_by(640, 0)
		p.h = p.dest.left * 16
		p.was_dest.offset_by(640, 0)


func _check_platform_collision() -> void:
	var p: PlayerState = player
	var h_rect := Rect.new()
	var v_rect := Rect.new()
	var offset: int

	for i: int in num_ledges:
		var ledge: Rect = platform_rects[i]
		if p.dest.sect(ledge):
			h_rect.left = p.dest.left
			h_rect.right = p.dest.right
			h_rect.top = p.was_dest.top
			h_rect.bottom = p.was_dest.bottom

			if h_rect.sect(ledge):
				var impact: int = p.h_vel
				if p.h > p.was_h:  # heading right
					offset = p.dest.right - ledge.left
					p.dest.left -= offset
					p.dest.right -= offset
					p.h = p.dest.left * 16
					if p.h_vel > 0:
						p.h_vel = -asr(p.h_vel, 1)
					else:
						p.h_vel = asr(p.h_vel, 1)
				elif p.h < p.was_h:  # heading left
					offset = ledge.right - p.dest.left
					p.dest.left += offset
					p.dest.right += offset
					p.h = p.dest.left * 16
					if p.h_vel < 0:
						p.h_vel = -asr(p.h_vel, 1)
					else:
						p.h_vel = asr(p.h_vel, 1)
				_emit(SOUND_GRATE, EV_PLAYER_HIT_LEDGE, {"ledge": i, "face": &"side", "speed": impact})
			else:
				v_rect.left = p.was_dest.left
				v_rect.right = p.was_dest.right
				v_rect.top = p.dest.top
				v_rect.bottom = p.dest.bottom

				if v_rect.sect(ledge):
					if p.was_v < p.v:  # heading down
						offset = p.dest.bottom - ledge.top
						p.dest.top -= offset
						p.dest.bottom -= offset
						p.v = p.dest.top * 16
						if p.v_vel > DONT_FLAP_VEL:
							_emit(SOUND_GRATE, EV_PLAYER_HIT_LEDGE, {"ledge": i, "face": &"top", "speed": p.v_vel})
						if p.mode == FALLING:
							if (p.dest.right - 16) > ledge.right:
								p.h_vel = 16
								if p.v_vel > 0:
									p.v_vel = -asr(p.v_vel, 1)
								else:
									p.v_vel = asr(p.v_vel, 1)
							elif (p.dest.left + 16) < ledge.left:
								p.h_vel = -16
								if p.v_vel > 0:
									p.v_vel = -asr(p.v_vel, 1)
								else:
									p.v_vel = asr(p.v_vel, 1)
							else:
								_emit(SOUND_BOOM1, EV_PLAYER_BONES, {"ledge": i})
								p.v_vel = 0
								p.mode = BONES
								p.frame = 22
								p.dest.top = p.dest.bottom - 22
								p.v = p.dest.top * 16
								p.src_num = 10
						else:
							if p.v_vel > 0:
								p.v_vel = -asr(p.v_vel, 1)
							else:
								p.v_vel = asr(p.v_vel, 1)
					elif p.was_v > p.v:  # heading up
						offset = ledge.bottom - p.dest.top
						p.dest.top += offset
						p.dest.bottom += offset
						p.v = p.dest.top * 16
						_emit(SOUND_GRATE, EV_PLAYER_HIT_LEDGE, {"ledge": i, "face": &"bottom", "speed": p.v_vel})
						if p.v_vel < 0:
							p.v_vel = -asr(p.v_vel, 1)
						else:
							p.v_vel = asr(p.v_vel, 1)


func _get_player_input() -> void:
	var p: PlayerState = player
	var the_keys: int = held_keys

	# Wings that go down stay down for a whole step: half a one is not seen.
	p.flapping = half_steps and _flap_shown
	_flap_shown = false
	p.walking = false

	if the_keys & INPUT_FLAP:
		if p.mode == IDLE:
			p.mode = WALKING
			p.frame = 0
		elif p.mode == FLYING or p.mode == WALKING:
			if not flap_key_down:
				p.v_vel -= FLAP_IMPULSE
				flap_key_down = true
				_emit(SOUND_FLAP, EV_PLAYER_FLAP)
				p.flapping = true
				_flap_shown = true
	else:
		flap_key_down = false

	if (the_keys & INPUT_RIGHT) and p.h_vel < MAX_H_VELOCITY:
		if p.mode == IDLE:
			p.mode = WALKING
			p.frame = 0
		elif p.mode == FLYING or p.mode == WALKING:
			if not p.facing_right:
				p.facing_right = true
				if p.clutched:
					p.dest.left += 18
					p.dest.right += 18
					p.h = p.dest.left * 16
					p.was_h = p.h
					p.was_dest.copy_from(p.dest)
			else:
				if p.mode == FLYING:
					p.h_vel += _share(GLIDE_IMPULSE)
				else:
					p.walking = true
	elif (the_keys & INPUT_LEFT) and p.h_vel > -MAX_H_VELOCITY:
		if p.mode == IDLE:
			p.mode = WALKING
			p.frame = 0
		elif p.mode == FLYING or p.mode == WALKING:
			if p.facing_right:
				p.facing_right = false
				if p.clutched:
					p.dest.left -= 18
					p.dest.right -= 18
					p.h = p.dest.left * 16
					p.was_h = p.h
					p.was_dest.copy_from(p.dest)
			else:
				if p.mode == FLYING:
					p.h_vel -= _share(GLIDE_IMPULSE)
				else:
					p.walking = true


func _add_to_score(value: int) -> void:
	var old_digit: int = score / 10000
	score += value
	var new_digit: int = score / 10000
	lives_left += new_digit - old_digit
	if new_digit != old_digit:
		_emit(NO_SOUND, EV_EXTRA_LIFE, {"lives_left": lives_left})


func _init_hand_location() -> void:
	hand.dest.set_to(0, 0, 56, 57)
	hand.dest.offset_by(48, 460)


func _handle_hand() -> void:
	var p: PlayerState = player
	var h_diff: int
	var v_diff: int
	var pull: int
	var speed: int

	match hand.mode:
		LURKING:
			if p.mode == FLYING and p.dest.sect(grab_zone):
				hand.mode = OUT_GRABETH
				_init_hand_location()

		OUT_GRABETH, CLUTCHING:
			if p.dest.sect(grab_zone):
				h_diff = hand.dest.left - p.dest.left
				v_diff = hand.dest.top - p.dest.top

				if p.facing_right:
					h_diff -= 3
				else:
					h_diff -= 21
				v_diff -= 29

				speed = (level_on >> 3) + 1
				if h_diff < 0:
					hand.dest.left += speed
					hand.dest.right += speed
				elif h_diff > 0:
					hand.dest.left -= speed
					hand.dest.right -= speed
				if v_diff < 0:
					hand.dest.top += speed
					hand.dest.bottom += speed
				elif v_diff > 0:
					hand.dest.top -= speed
					hand.dest.bottom -= speed

				if h_diff < 0:
					h_diff = -h_diff
				if v_diff < 0:
					v_diff = -v_diff
				if h_diff < 8 and v_diff < 8:
					if hand.mode != CLUTCHING:
						_emit(NO_SOUND, EV_HAND_CLUTCHED)
					hand.mode = CLUTCHING
					p.clutched = true
					p.h_vel = asr(p.h_vel, 3)
					p.v_vel = asr(p.v_vel, 3)
					pull = level_on * 4
					if pull > 48:
						pull = 48
					p.v_vel += pull
					_hold_on()
				else:
					p.clutched = false
					hand.mode = OUT_GRABETH
			else:
				hand.dest.top += 1
				hand.dest.bottom += 1
				if hand.dest.top > 460:
					hand.mode = LURKING
				else:
					hand.mode = OUT_GRABETH
				p.clutched = false


# Puts the hand around the player's feet.
func _hold_on() -> void:
	hand.dest.top = player.dest.top + 29
	hand.dest.bottom = hand.dest.top + 57
	if player.facing_right:
		hand.dest.left = player.dest.left + 3
	else:
		hand.dest.left = player.dest.left + 21
	# As in the original: 58 wide here, 56 everywhere else.
	hand.dest.right = hand.dest.left + 58


func _check_player_wrap_around() -> void:
	var p: PlayerState = player

	if p.dest.right > 640:
		p.wrapping = true
		p.wrap_dest.copy_from(p.dest)
		p.wrap_dest.left -= 640
		p.wrap_dest.right -= 640
	elif p.dest.left < 0:
		p.wrapping = true
		p.wrap_dest.copy_from(p.dest)
		p.wrap_dest.left += 640
		p.wrap_dest.right += 640
	else:
		p.wrapping = false


func _handle_count_down_timer() -> void:
	if count_down_timer == 0:
		return
	else:
		count_down_timer -= 1
		if count_down_timer == 0:
			count_down_timer = 0
			level_on += 1
			set_up_level()
			generate_enemies()
			_emit(NO_SOUND, EV_LEVEL_STARTED, {"level": level_on, "num_ledges": num_ledges})


func _move_enemies() -> void:
	do_enemy_flap_sound = false
	do_enemy_scrape_sound = false

	for i: int in num_enemies:
		var e: EnemyState = enemies[i]
		match e.mode:
			IDLE:
				if _step_ends():
					_handle_idle_enemies(i)
			FLYING:
				_handle_flying_enemies(i)
			WALKING:
				_handle_walking_enemy(i)
			SPAWNING:
				if _step_ends():
					_handle_spawning_enemy(i)
			FALLING:
				_handle_falling_enemy(i)
			EGG_TIMER:
				if _step_ends() and not (eggs_wait_for_the_rider and _rider_is_away()):
					_handle_egg_enemy(i)

		e.was_dest.copy_from(e.dest)
		e.was_h = e.h
		e.was_v = e.v

	# The original plays one flap and one scrape a step for all the enemies.
	if do_enemy_flap_sound:
		_classic_sounds.append(SOUND_FLAP2)
	if do_enemy_scrape_sound:
		_classic_sounds.append(SOUND_SCRAPE2)
	if dead_enemies >= num_enemies_this_level and count_down_timer == 0:
		count_down_timer = 30
		_emit(NO_SOUND, EV_LEVEL_CLEARED, {"level": level_on})


func generate_enemies() -> void:
	if (level_on % 5) == 4:  # Egg Wave
		num_enemies = MAX_ENEMIES
		num_enemies_this_level = num_enemies
	else:
		num_enemies = ((level_on / 5) + 2) * 2
		if num_enemies > MAX_ENEMIES:
			num_enemies = MAX_ENEMIES
		num_enemies_this_level = num_enemies * 2

	dead_enemies = 0

	num_owls = 4 - ((level_on + 2) / 5)
	if num_owls < 0:
		num_owls = 0

	spawned_enemies = 0

	for i: int in num_enemies:
		_init_enemy(i, false)


# Puts the_rect on one of the ledges an enemy can rise from, and says which way
# it would face. (What it says is thrown away by _set_enemy_attributes, but the
# random number it takes counts.)
func _set_enemy_initial_location(the_rect: Rect) -> bool:
	var where: int
	var possibilities: int
	var facing: bool

	possibilities = num_ledges - 1
	where = random_int(possibilities)
	the_rect.copy_from(enemy_init_rects[where])

	match where:
		0, 2:
			facing = true
		3:
			if random_int(2) == 0:
				facing = true
			else:
				facing = false
		_:
			facing = false

	if (level_on % 5) == 4:  # Egg Wave
		the_rect.left += 12 + random_int(48) - 24
		the_rect.right = the_rect.left + 24
		the_rect.top = the_rect.bottom - 24

	return facing


func _init_enemy(i: int, reincarnated: bool) -> void:
	var e: EnemyState = enemies[i]
	var facing: bool

	if spawned_enemies < num_enemies_this_level:
		facing = _set_enemy_initial_location(e.dest)
		e.was_dest.copy_from(e.dest)
		e.h = e.dest.left * 16
		e.v = e.dest.top * 16
		e.was_h = e.h
		e.was_v = e.v
		e.target_alt = e.v - (40 * 16)
		e.h_vel = 0
		e.v_vel = 0
		e.passes = 0
		if (level_on % 5) == 4:  # Egg Wave
			e.mode = EGG_TIMER
			e.hatched = -1
		else:
			e.mode = IDLE
			e.hatched = 0
		if i < num_owls:
			e.kind = OWL
		elif i > (num_owls + 6):
			e.kind = JACKAL
		else:
			e.kind = WOLF
		e.facing_right = facing
		_set_enemy_attributes(i)

		if reincarnated:
			e.frame = random_int(48) + 8 + (num_owls * 32)
		else:
			e.frame = random_int(48) + 32 + (64 * i) + (num_owls * 32)

		if (level_on % 5) == 4:  # Egg Wave
			e.kind -= 1

		spawned_enemies += 1


func _set_enemy_attributes(i: int) -> void:
	var e: EnemyState = enemies[i]
	var h: int

	h = asr(e.dest.left + e.dest.right, 1)
	if h < 320:
		e.facing_right = true
	else:
		e.facing_right = false

	# An egg of an egg wave has kind -1 to 1 here: for -1 nothing is set.
	match e.kind:
		OWL:
			if e.facing_right:
				e.src_num = 0
			else:
				e.src_num = 2
			e.max_h_vel = OWL_MAX_H_VEL
			e.max_v_vel = OWL_MAX_V_VEL
			e.height_smell = OWL_HEIGHT_SMELL
			e.flap_impulse = OWL_FLAP_IMPULSE
		WOLF:
			if e.facing_right:
				e.src_num = 4
			else:
				e.src_num = 6
			e.max_h_vel = WOLF_MAX_H_VEL
			e.max_v_vel = WOLF_MAX_V_VEL
			e.height_smell = WOLF_HEIGHT_SMELL
			e.flap_impulse = WOLF_FLAP_IMPULSE
		JACKAL:
			if e.facing_right:
				e.src_num = 8
			else:
				e.src_num = 10
			e.max_h_vel = JACKAL_MAX_H_VEL
			e.max_v_vel = JACKAL_MAX_V_VEL
			e.height_smell = JACKAL_HEIGHT_SMELL
			e.flap_impulse = JACKAL_FLAP_IMPULSE


func _assign_new_altitude() -> int:
	var which: int
	var altitude: int = 0

	which = random_int(4)
	match which:
		0:
			altitude = 65 * 16
		1:
			altitude = 150 * 16
		2:
			altitude = 245 * 16
		3:
			altitude = 384 * 16

	return altitude


# `who` is the enemy (the original calls it h), i the ledge.
func _check_enemy_platform_hit(who: int) -> void:
	var e: EnemyState = enemies[who]
	var h_rect := Rect.new()
	var v_rect := Rect.new()
	var offset: int

	for i: int in num_ledges:
		var ledge: Rect = platform_rects[i]
		if e.dest.sect(ledge):
			e.touched_ledge = true
			h_rect.left = e.dest.left
			h_rect.right = e.dest.right
			h_rect.top = e.was_dest.top
			h_rect.bottom = e.was_dest.bottom

			if h_rect.sect(ledge):
				var impact: int = e.h_vel
				if e.h > e.was_h:  # moving to right
					offset = e.dest.right - ledge.left
					e.dest.left -= offset
					e.dest.right -= offset
					e.h = e.dest.left * 16
					e.was_h = e.h
					if e.h_vel > 0:
						e.h_vel = -asr(e.h_vel, 1)
					else:
						e.h_vel = asr(e.h_vel, 1)
				if e.h < e.was_h:  # moving to left
					offset = ledge.right - e.dest.left
					e.dest.left += offset
					e.dest.right += offset
					e.h = e.dest.left * 16
					e.was_h = e.h
					if e.h_vel < 0:
						e.h_vel = -asr(e.h_vel, 1)
					else:
						e.h_vel = asr(e.h_vel, 1)
				# As in the original, this is also reached by an enemy that went
				# into the lava a moment ago and was put back inside its ledge
				# to wait: it scrapes without moving.
				do_enemy_scrape_sound = true
				_emit(NO_SOUND, EV_ENEMY_SCRAPE, {"enemy": who, "egg": e.mode == FALLING, "ledge": i, "face": &"side", "speed": impact})
				e.facing_right = not e.facing_right
			else:
				v_rect.left = e.was_dest.left
				v_rect.right = e.was_dest.right
				v_rect.top = e.dest.top
				v_rect.bottom = e.dest.bottom

				if v_rect.sect(ledge):
					if e.mode == FALLING:
						# As in the original: the egg's friction on the ledge is
						# taken from the enemy with the ledge's number (i), not
						# from the egg itself (who).
						var other: EnemyState = enemies[i]
						other.h_vel -= asr(other.h_vel, 3)
						if other.h_vel < 8 and other.h_vel > -8:
							if other.h_vel > 0:
								other.h_vel -= 1
							elif other.h_vel < 0:
								other.h_vel += 1

					if e.v > e.was_v:  # heading down
						offset = e.dest.bottom - ledge.top
						e.dest.top -= offset
						e.dest.bottom -= offset
						e.v = e.dest.top * 16
						e.was_v = e.v
						if e.v_vel > DONT_FLAP_VEL:
							do_enemy_scrape_sound = true
							_emit(NO_SOUND, EV_ENEMY_SCRAPE, {"enemy": who, "egg": e.mode == FALLING, "ledge": i, "face": &"top", "speed": e.v_vel})
						if e.v_vel > 0:
							e.v_vel = -asr(e.v_vel, 1)
						else:
							e.v_vel = asr(e.v_vel, 1)
						if e.v_vel < 8 and e.v_vel > -8 and e.h_vel == 0 and e.mode == FALLING:
							if (e.dest.right - 8) > ledge.right and e.h_vel == 0:
								# The egg has come to rest half off the edge.
								e.h_vel = 32
							elif (e.dest.left + 8) < ledge.left and e.h_vel == 0:
								e.h_vel = -32
							else:
								e.mode = EGG_TIMER
								e.frame = (num_owls * 96) + 128
								e.v_vel = 0
					if e.v < e.was_v:  # heading up
						offset = e.dest.top - ledge.bottom
						e.dest.top -= offset
						e.dest.bottom -= offset
						e.v = e.dest.top * 16
						e.was_v = e.v
						do_enemy_scrape_sound = true
						_emit(NO_SOUND, EV_ENEMY_SCRAPE, {"enemy": who, "egg": e.mode == FALLING, "ledge": i, "face": &"bottom", "speed": e.v_vel})
						if e.v_vel < 0:
							e.v_vel = -asr(e.v_vel, 2)
						else:
							e.v_vel = asr(e.v_vel, 2)
						if e.v_vel < 8 and e.v_vel > -8 and e.h_vel == 0 and e.mode == FALLING:
							e.mode = EGG_TIMER
							e.frame = (num_owls * 96) + 128
							e.v_vel = 0


func _check_enemy_roof_collision(i: int) -> void:
	var e: EnemyState = enemies[i]
	var offset: int

	if e.dest.top < (ROOF_HEIGHT - 2):
		offset = ROOF_HEIGHT - e.dest.top
		e.dest.top += offset
		e.dest.bottom += offset
		e.v = e.dest.top * 16
		do_enemy_scrape_sound = true
		_emit(NO_SOUND, EV_ENEMY_SCRAPE, {"enemy": i, "egg": e.mode == FALLING, "ledge": -1, "face": &"roof", "speed": e.v_vel})
		e.v_vel = -asr(e.v_vel, 2)
	elif e.dest.top > LAVA_HEIGHT:
		var was_egg: bool = e.mode == FALLING
		e.mode = DEAD_AND_GONE
		dead_enemies += 1

		_emit(SOUND_SPLASH, EV_ENEMY_HIT_LAVA, {
			"enemy": i, "enemy_kind": e.kind, "egg": was_egg, "left": e.dest.left, "top": e.dest.top,
		})
		_init_enemy(i, true)


func _handle_idle_enemies(i: int) -> void:
	var e: EnemyState = enemies[i]

	e.frame -= 1
	if e.frame <= 0:
		e.mode = SPAWNING
		e.was_h = e.h
		e.was_v = e.v
		e.h_vel = 0
		e.v_vel = 0
		e.frame = 0
		_set_enemy_attributes(i)
		_emit(SOUND_SPAWN, EV_ENEMY_SPAWN, {"enemy": i, "enemy_kind": e.kind, "hatched": false})


func _handle_flying_enemies(i: int) -> void:
	var e: EnemyState = enemies[i]
	var dist: int
	var should_flap: bool

	if not _step_begins():
		_fly_on(i)
		return

	e.v_vel += GRAVITY

	dist = player.dest.top - e.dest.top
	if dist < 0:
		dist = -dist

	if dist < e.height_smell and (player.mode == FLYING or player.mode == WALKING):
		# The enemy goes for the player.
		if player.dest.left < e.dest.left:
			dist = e.dest.left - player.dest.left
			if dist < 320:  # closest route is to the left
				e.facing_right = false
			else:  # closest route is to the right
				e.facing_right = true
		elif player.dest.left > e.dest.left:
			dist = player.dest.left - e.dest.left
			if dist < 320:  # closest route is to the right
				e.facing_right = true
			else:  # closest route is to the left
				e.facing_right = false
		# It aims for a point 16 pixels above the player.
		if (e.v + 16) > player.v and even_frame:
			should_flap = true
		else:
			should_flap = false
	else:
		if birds_gather_in_the_middle and player.mode == IDLE and player.at_the_top:
			e.target_alt = GATHER_ALT
			e.passes = 0
		if e.v > e.target_alt and even_frame:
			should_flap = true
		else:
			should_flap = false

	if should_flap:
		e.v_vel -= e.flap_impulse
		do_enemy_flap_sound = true
		_emit(NO_SOUND, EV_ENEMY_FLAP, {"enemy": i})

	if e.facing_right:
		e.h_vel += ENEMY_IMPULSE
		if e.h_vel > e.max_h_vel:
			e.h_vel = e.max_h_vel

		match e.kind:
			OWL:
				e.src_num = 12 if should_flap else 13
			WOLF:
				e.src_num = 16 if should_flap else 17
			JACKAL:
				e.src_num = 20 if should_flap else 21
	else:
		e.h_vel -= ENEMY_IMPULSE
		if e.h_vel < -e.max_h_vel:
			e.h_vel = -e.max_h_vel

		match e.kind:
			OWL:
				e.src_num = 14 if should_flap else 15
			WOLF:
				e.src_num = 18 if should_flap else 19
			JACKAL:
				e.src_num = 22 if should_flap else 23

	_fly_on(i)


# The rest of a flying enemy's step, once it has decided: its move.
func _fly_on(i: int) -> void:
	var e: EnemyState = enemies[i]

	e.h += _share(e.h_vel)
	e.dest.left = asr(e.h, 4)
	e.dest.right = e.dest.left + 64

	e.v += _share(e.v_vel)
	e.dest.top = asr(e.v, 4)
	e.dest.bottom = e.dest.top + 40

	if e.dest.left > 640:
		e.dest.offset_by(-640, 0)
		e.h = e.dest.left * 16
		e.was_dest.offset_by(-640, 0)
		e.passes += 1
		if e.passes > 2:  # after two screen passes the enemy patrols a new altitude
			e.target_alt = _assign_new_altitude()
			e.passes = 0
	elif e.dest.right < 0:
		e.dest.offset_by(640, 0)
		e.h = e.dest.left * 16
		e.was_dest.offset_by(640, 0)
		e.passes += 1
		if e.passes > 2:
			e.target_alt = _assign_new_altitude()
			e.passes = 0

	if _step_ends():
		e.v_vel -= asr(e.v_vel, 4)  # friction

	if e.v_vel > e.max_v_vel:
		e.v_vel = e.max_v_vel
	elif e.v_vel < -e.max_v_vel:
		e.v_vel = -e.max_v_vel

	_check_enemy_roof_collision(i)
	_check_enemy_platform_hit(i)


func _handle_walking_enemy(i: int) -> void:
	var e: EnemyState = enemies[i]

	if e.facing_right:
		e.dest.left += _share(6)
		e.dest.right += _share(6)
		e.h_vel = 6 * 16
		if not _step_ends():
			return
		match e.kind:
			OWL:
				e.src_num = 1 - e.src_num
			WOLF:
				e.src_num = 9 - e.src_num
			JACKAL:
				e.src_num = 17 - e.src_num
	else:
		e.dest.left -= _share(6)
		e.dest.right -= _share(6)
		e.h_vel = -(6 * 16)
		if not _step_ends():
			return
		match e.kind:
			OWL:
				e.src_num = 5 - e.src_num
			WOLF:
				e.src_num = 13 - e.src_num
			JACKAL:
				e.src_num = 21 - e.src_num

	e.frame += 1
	if e.frame >= 8:
		e.mode = FLYING
		e.frame = 0
		match e.kind:
			OWL:
				e.src_num = 12 if e.facing_right else 14
			WOLF:
				e.src_num = 16 if e.facing_right else 18
			JACKAL:
				e.src_num = 20 if e.facing_right else 22

		e.dest.left -= 8
		e.dest.right += 8
		e.dest.bottom = e.dest.top + 40
		e.h = e.dest.left * 16
		e.v = e.dest.top * 16


func _handle_spawning_enemy(i: int) -> void:
	var e: EnemyState = enemies[i]

	e.frame += 1
	if e.frame >= 48:
		e.mode = WALKING
		e.frame = 0

		match e.kind:
			OWL:
				e.src_num = 0 if e.facing_right else 2
			WOLF:
				e.src_num = 4 if e.facing_right else 6
			JACKAL:
				e.src_num = 8 if e.facing_right else 10
	else:
		e.dest.top = e.dest.bottom - e.frame


func _handle_falling_enemy(i: int) -> void:
	var e: EnemyState = enemies[i]

	if not player.dest.sect(e.dest) and not (player.wrapping and player.wrap_dest.sect(e.dest)):
		e.got_clear = true

	e.v_vel += _share(GRAVITY / 2 if eggs_fall_slowly else GRAVITY)

	if e.v_vel > e.max_v_vel:
		e.v_vel = e.max_v_vel
	elif e.v_vel < -e.max_v_vel:
		e.v_vel = -e.max_v_vel

	if even_frame and _step_begins():
		e.h_vel -= asr(e.h_vel, 5)
		if e.h_vel < 32 and e.h_vel > -32:
			if e.h_vel > 0:
				e.h_vel -= 1
			elif e.h_vel < 0:
				e.h_vel += 1

	e.h += _share(e.h_vel)
	e.dest.left = asr(e.h, 4)
	e.dest.right = e.dest.left + 24

	e.v += _share(e.v_vel)
	e.dest.top = asr(e.v, 4)
	e.dest.bottom = e.dest.top + 24

	if e.dest.left > 640:
		e.dest.offset_by(-640, 0)
		e.h = e.dest.left * 16
		e.was_dest.offset_by(-640, 0)
	elif e.dest.right < 0:
		e.dest.offset_by(640, 0)
		e.h = e.dest.left * 16
		e.was_dest.offset_by(640, 0)

	_check_enemy_roof_collision(i)
	_check_enemy_platform_hit(i)


func _handle_egg_enemy(i: int) -> void:
	var e: EnemyState = enemies[i]
	var center: int

	e.frame -= 1
	if e.frame < 24:
		e.dest.top = e.dest.bottom - e.frame
		if e.frame == 0:  # a sphinx is born!
			e.frame = 0
			_emit(SOUND_SPAWN, EV_ENEMY_SPAWN, {"enemy": i, "enemy_kind": mini(e.kind + 1, JACKAL), "hatched": true})
			center = asr(e.dest.left + e.dest.right, 1)
			e.dest.left = center - 24
			e.dest.right = center + 24
			e.was_dest.copy_from(e.dest)
			e.h = e.dest.left * 16
			e.v = e.dest.top * 16
			e.was_h = e.h
			e.was_v = e.v
			e.h_vel = 0
			e.v_vel = 0
			e.mode = SPAWNING
			e.hatched += 1
			e.kind += 1
			if e.kind > JACKAL:
				e.kind = JACKAL
			_set_enemy_attributes(i)


# `diff` says by how much the player is the higher, in pixels.
func _resolve_enemy_player_hit(i: int, diff: int) -> void:
	var e: EnemyState = enemies[i]
	var p: PlayerState = player
	var was_vel: int
	var h: int
	var v: int

	if e.mode == FALLING or e.mode == EGG_TIMER:
		dead_enemies += 1

		var in_the_air: bool = e.mode == FALLING and e.got_clear and not e.touched_ledge
		var worth: int = 1000 if falling_eggs_pay_more and in_the_air else 500
		e.mode = DEAD_AND_GONE
		_add_to_score(worth)
		_emit(SOUND_BONUS, EV_EGG_CAUGHT, {"enemy": i, "points": worth, "left": e.dest.left, "top": e.dest.top})
		_init_enemy(i, true)
	else:
		if diff < -2:  # player is bested
			if lightning_count == 0:
				_do_lightning(p.dest.left + 24, p.dest.bottom - 24, 6)

			p.mode = FALLING
			if p.facing_right:
				p.src_num = 8
			else:
				p.src_num = 9
			p.dest.bottom = p.dest.top + 37
			_emit(SOUND_BOOM2, EV_PLAYER_KILLED, {"by": &"enemy", "enemy": i})
		elif diff > 2:  # enemy killed
			if e.mode == SPAWNING and e.frame < 16:
				return

			h = asr(e.dest.left + e.dest.right, 1)
			if e.mode == SPAWNING:
				v = e.dest.bottom - 2
			else:
				v = asr(e.dest.top + e.dest.bottom, 1)
			e.dest.left = h - 12
			e.dest.right = h + 12
			if e.mode == SPAWNING:
				e.dest.top = v - 24
			else:
				e.dest.top = v - 12
			e.dest.bottom = e.dest.top + 24
			e.h = e.dest.left * 16
			e.v = e.dest.top * 16
			e.mode = FALLING
			e.touched_ledge = false
			e.got_clear = false
			e.was_dest.copy_from(e.dest)
			e.was_h = e.h
			e.was_v = e.v

			var points: int = 0
			match e.kind:
				OWL:
					points = 500
				WOLF:
					points = 1000
				JACKAL:
					points = 1500
			if hatched_birds_pay_less and e.hatched > 0:
				# In fifties, and never nothing.
				points = maxi((points >> mini(e.hatched, 10)) / 50 * 50, 50)
			_add_to_score(points)
			_emit(SOUND_BOOM2, EV_ENEMY_KILLED, {"enemy": i, "enemy_kind": e.kind, "points": points})
		else:  # neither player nor enemy killed
			if e.h_vel > 0:
				e.facing_right = true
			else:
				e.facing_right = false
			_emit(SOUND_SCREECH, EV_JOUST_DRAW, {"enemy": i})

		was_vel = p.h_vel
		p.h_vel = e.h_vel
		e.h_vel = was_vel
		was_vel = p.v_vel
		p.v_vel = e.v_vel
		e.v_vel = was_vel
		if eggs_fall_slowly and e.mode == FALLING:
			e.h_vel /= 2
			e.v_vel = mini(e.v_vel, 0)


func _player_is_higher_by(i: int) -> int:
	return (enemies[i].dest.top + 25) - (player.dest.top + 19)


func _check_player_enemy_collision() -> void:
	if judge_at_the_touch:
		return  # _check_touches() does it, once the birds have moved too
	var play_test := Rect.new()
	var wrap_test := Rect.new()

	play_test.copy_from(player.dest)
	play_test.inset(8, 8)
	if player.wrapping:
		wrap_test.copy_from(player.wrap_dest)
	wrap_test.inset(8, 8)

	for i: int in num_enemies:
		var e: EnemyState = enemies[i]
		if e.mode != IDLE and e.mode != DEAD_AND_GONE:
			if play_test.sect(e.dest):
				_resolve_enemy_player_hit(i, _player_is_higher_by(i))
			elif player.wrapping:
				if wrap_test.sect(e.dest):
					_resolve_enemy_player_hit(i, _player_is_higher_by(i))


# ---- Ours: judge_at_the_touch ----


func _note_where_all_are() -> void:
	_rider_was.copy_from(player.dest)
	for i: int in num_enemies:
		_birds_were[i].copy_from(enemies[i].dest)


# The place of _check_player_enemy_collision() when judge_at_the_touch is on.
func _check_touches() -> void:
	for i: int in num_enemies:
		var e: EnemyState = enemies[i]
		_bounced[i] = maxi(_bounced[i] - 1, 0)
		if player.mode != FLYING and player.mode != WALKING:
			continue  # he may be struck down by the bird before this one
		if e.mode == IDLE or e.mode == DEAD_AND_GONE:
			continue
		var touched: float = _first_touch(i, 0)
		if touched < 0.0 and player.wrapping:
			touched = _first_touch(i, player.wrap_dest.left - player.dest.left)
		if touched < 0.0:
			_bounced[i] = 0  # they are apart: the next touch is a new one
		elif _bounced[i] == 0:
			# How high each was then, on its way from the one place to the other.
			var to_go: float = 1.0 - touched
			var rider_top: float = player.dest.top - to_go * _move_between(_rider_was, player.dest).y
			var bird_top: float = e.dest.top - to_go * _move_between(_birds_were[i], e.dest).y
			var before: int = events.size()
			_resolve_enemy_player_hit(i, roundi((bird_top + 25.0) - (rider_top + 19.0)))
			if events.size() > before and events[before]["kind"] == EV_JOUST_DRAW:
				_bounced[i] = SAME_TOUCH * (2 if half_steps else 1)


# When in this step the rider, seen `aside` pixels beside where he is, and a
# bird first overlap: 0.0 at its start, 1.0 at its end, -1.0 if they don't.
# Both move in a straight line from where they were to where they are.
func _first_touch(i: int, aside: int) -> float:
	var bird: Rect = enemies[i].dest
	var box := Rect.new()
	box.copy_from(player.dest)
	box.inset(8, 8)
	box.offset_by(aside, 0)
	var rider_move: Vector2i = _move_between(_rider_was, player.dest)
	var bird_move: Vector2i = _move_between(_birds_were[i], bird)
	# The bird seen from the rider: where it was, and its way to where it is.
	var way: Vector2i = bird_move - rider_move
	var starts: float = 0.0
	var ends: float = 1.0
	# Along each axis: how far the bird has to go to touch him, and to be past.
	for axis: int in 2:
		var now_to_touch: int = box.left - bird.right if axis == 0 else box.top - bird.bottom
		var now_to_leave: int = box.right - bird.left if axis == 0 else box.bottom - bird.top
		var along: int = way[axis]
		if along == 0:
			if now_to_touch >= 0 or now_to_leave <= 0:
				return -1.0
			continue
		var one: float = 1.0 + float(now_to_touch) / along
		var other: float = 1.0 + float(now_to_leave) / along
		starts = maxf(starts, minf(one, other))
		ends = minf(ends, maxf(one, other))
	return starts if starts < ends else -1.0


# How far something moved in this step. What was put elsewhere, or became
# something of another size, did not move there: it is where it is.
static func _move_between(was: Rect, is_now: Rect) -> Vector2i:
	if was.width() != is_now.width() or was.height() != is_now.height():
		return Vector2i.ZERO
	var move := Vector2i(is_now.left - was.left, is_now.top - was.top)
	if move.x > 320:  # over the edge and in at the other side
		move.x -= 640
	elif move.x < -320:
		move.x += 640
	return move if absi(move.x) <= 48 and absi(move.y) <= 48 else Vector2i.ZERO


func _init_eye() -> void:
	eye.dest.set_to(0, 0, 48, 31)
	eye.dest.offset_by(296, 97)
	eye.mode = WAITING
	eye.frame = (num_owls + 2) * 720
	eye.src_num = 0
	eye.opening = 1
	eye.killed = false
	eye.entering = false


func _kill_off_eye() -> void:
	if eye.mode == STALKING:
		eye.killed = true
		eye.opening = 1
		eye.entering = false
		if eye.src_num == 0:
			eye.src_num = 1
	else:
		_init_eye()


func _handle_eye() -> void:
	var p: PlayerState = player
	var diff_h: int = 0
	var diff_v: int = 0
	var speed: int

	if eye.mode == STALKING:  # eye is about
		speed = (level_on >> 4) + 1
		if speed > 3:
			speed = 3

		if eye.killed or eye.entering:
			speed = 0
		elif p.mode != FLYING and p.mode != WALKING:
			diff_h = eye.dest.left - 296
			diff_v = eye.dest.bottom - 128
		else:
			diff_h = eye.dest.left - p.dest.left
			diff_v = eye.dest.bottom - p.dest.bottom

		if diff_h > 0:
			if diff_h < speed:
				eye.dest.left -= diff_h
			else:
				eye.dest.left -= speed
			eye.dest.right = eye.dest.left + 48
		elif diff_h < 0:
			if -diff_h < speed:
				eye.dest.left -= diff_h
			else:
				eye.dest.left += speed
			eye.dest.right = eye.dest.left + 48
		if diff_v > 0:
			if diff_v < speed:
				eye.dest.bottom -= diff_v
			else:
				eye.dest.bottom -= speed
			eye.dest.top = eye.dest.bottom - 31
		elif diff_v < 0:
			if -diff_v < speed:
				eye.dest.bottom -= diff_v
			else:
				eye.dest.bottom += speed
			eye.dest.top = eye.dest.bottom - 31

		eye.frame += 1

		if eye.src_num != 0:
			if eye.frame > 3:  # eye-closing frame holds for 3 frames
				eye.frame = 0
				eye.src_num += eye.opening
				if eye.src_num > 3:
					eye.src_num = 3
					eye.opening = -1
					if eye.killed:
						_init_eye()
				elif eye.src_num <= 0:
					eye.src_num = 0
					eye.opening = 1
					eye.frame = 0
					eye.entering = false
		elif eye.frame > 256:
			eye.src_num = 1
			eye.opening = 1
			eye.frame = 0

		diff_h = eye.dest.left - p.dest.left
		diff_v = eye.dest.bottom - p.dest.bottom
		if diff_h < 0:
			diff_h = -diff_h
		if diff_v < 0:
			diff_v = -diff_v

		# Close enough to call it a kill.
		if diff_h < 16 and diff_v < 16 and not eye.entering and not eye.killed:
			if eye.src_num == 0:  # if eye open, player is killed
				if lightning_count == 0:
					_do_lightning(p.dest.left + 24, p.dest.bottom - 24, 6)
				p.mode = FALLING
				if p.facing_right:
					p.src_num = 8
				else:
					p.src_num = 9
				p.dest.bottom = p.dest.top + 37
				_emit(SOUND_BOOM2, EV_PLAYER_KILLED, {"by": &"eye", "enemy": -1})
			else:  # wow, player killed the eye
				if lightning_count == 0:
					_do_lightning(eye.dest.left + 24, eye.dest.top + 16, 15)
				_add_to_score(2000)
				_emit(SOUND_BONUS, EV_EYE_KILLED, {"points": 2000})

				_kill_off_eye()
	elif eye.frame > 0 and not (eye_waits_for_the_rider and _rider_is_away()):
		eye.frame -= 1
		if eye.frame == 0:  # eye appears
			eye.mode = STALKING
			if lightning_count == 0:
				_do_lightning(eye.dest.left + 24, eye.dest.top + 16, 6)
			eye.src_num = 3
			eye.opening = 1
			eye.entering = true
			_emit(NO_SOUND, EV_EYE_APPEARED)
