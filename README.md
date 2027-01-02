# Glypha

Glypha III rebuilt in Godot 4: the original's rules, number for number, with everything seen and heard made new.

![A rider on a ledge and two masked birds in the hall](docs/hall.png)

It plays. Everything is drawn anew: the hall at four times the original's size, and the rider, the beasts, the eye and the hand at eight times, in the original's poses. The lance has a point at both ends, since the rules let either end win, and the hand is a clawed hand of glowing rock that rises from the lava and drips. The sounds are new too, built from noise and sine waves.

Some rules are ours. In the original a rider who lost a life comes back on a ledge, under whatever is in the air by then, and late in the game that is rarely survived. Here, with five birds or more in play, he comes back at the top of the hall, on a perch let down for him, above them all. And while he waits there the birds gather in the middle of the hall, so that he has the height when he moves. The third is about who wins a duel. The original holds the rider against where a bird was before its own move, which gives about one duel in twelve to another than the higher at the moment they touched. Here it is judged at that moment. The fourth is the clock: the original takes thirty steps a second, and here each is taken in two halves, so that a flap or a turn is felt sooner. The speeds, and what the birds decide, stay as they were. The fifth is for the eggs: from the moment the rider is struck down until he moves again their time stands still, so none hatches, and they do not count as birds in play. The time until the eye comes stands still with them (`eye_waits_for_the_rider`). The sixth is about points: a bird out of an egg that was left to hatch pays half, and half again each time, so that letting eggs hatch is no way to win (`hatched_birds_pay_less`). And an egg caught as it falls pays double, once it has got clear of the rider (`falling_eggs_pay_more`). For that it is not thrown down by the blow, and falls at half the pace (`eggs_fall_slowly`): in the original the two swap speeds, so the rider goes up, the egg goes down, and he never gets to it. **Classic** on the menu starts a game with only the duels and the clock of these, which make the same game fairer, and has a list of best games of its own. Each is one value in the rules (`top_entry_from`, `birds_gather_in_the_middle`, `judge_at_the_touch`, `half_steps` and `eggs_wait_for_the_rider`, off for the original's way) that the game sets in `game/main.gd`.

A scripted player that is no good at the game (`tools/try_rules.gd`, 300 games from wave 11 for each line) lost this share of its lives within five seconds of coming back:

| Rules | It moves at once | It waits 5 s first |
|---|---|---|
| The original: on a ledge | 54% | 60% |
| At the top | 33% | 43% |
| At the top, and the birds gather | 30% | 32% |

## Play

    godot --path .

Arrow keys and space on a keyboard. On a touch screen the left half is a thumbstick and the right half flaps.

For an iPhone or iPad, with Godot's export templates installed:

    tools/ipad.sh [device id]

It reads the signing team and bundle identifier from `local.env` (see the script).

## What is where

- `game/`: the game around the rules. `main.gd` steps the rules, `hall_view.gd` draws them (`hall_sprites.gd` the figures, `hall_eye.gd` the eye, `glide.gd` their way from one step to the next), `sounds.gd` turns what happened into sounds, `touch_controls.gd` and `menus.gd` are what the player touches. The picture and the sounds only follow the rules, so each can be replaced.
- `core/rules.gd`: the rules. No drawing, no sound, no input devices, no clock. Give it the keys held, thirty times a second (sixty with `half_steps`), and read the state and the events back. `core/rect.gd` is its rectangle.
- `reference/original/`: the rules of the original (kainjow/Glypha, see `COMMIT`), untouched.
- `reference/recorder.cpp`: runs the original with no screen and no sound, lets a scripted player play, and writes a checksum of the whole state after every step.
- `tests/traces/`: 36 games recorded that way, 204,376 steps.
- `tests/run_traces.gd`: replays those games through `core/rules.gd` and compares every step.
- `tests/our_rules.gd`: checks the rules that are ours (above).
- `tests/shots.gd`: plays a game by script in the real window and saves pictures of it.
- `tests/touches.gd`: feeds the touch controls the touches of a hand and checks what they tell the game.
- `tools/try_rules.gd`: a scripted player plays many games under each set of rules and says how a life goes after a comeback. Our own rules are judged by its numbers.
- `tools/draw-hall.py` and `tools/draw-sprites.py`: draw the pictures (`assets/hall/`): the hall, and everything that moves. They are drawn by these scripts and nothing else, so change a script and run it again.

## Test

    godot --headless --path . --script tests/run_traces.gd

It ends with `OK: 36 records, ...` and exit code 0, or says where the first difference is in each record that differs. The records are played with our own rules off; `tests/our_rules.gd` checks those.

To see what differs, write out the state value by value from both sides and compare:

    godot --headless --no-header --path . --script tests/run_traces.gd -- dump hunter-1-level0 100 5
    reference/build/recorder hunter 1 0 5 20000 dump 100 5

## Record again

    reference/record.sh

Builds the recorder (macOS, clang) and writes the games listed in it to `tests/traces/`. The same list gives the same files.

## Credits

Glypha III is by John Calhoun (Soft Dorothy Software). The rules here come from his game by way of the C++ port by Kevin Wojniak, which is MIT licensed (`reference/original/LICENSE.md`). This version is MIT licensed as well (`LICENSE`).
