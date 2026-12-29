# Glypha

Glypha III rebuilt in Godot 4: the original's rules, number for number, with everything seen and heard made new.

![A rider on a ledge and two masked birds in the hall](docs/hall.png)

It plays. It has two looks, changed with the Look button: the original's pictures, and a look drawn anew: the hall at four times the size, and the rider, the beasts, the eye and the hand at eight times, in the original's poses. In it the lance has a point at both ends, since the rules let either end win, and the hand is a clawed hand of glowing rock that rises from the lava and drips. The sounds are the ones made for the C++ fork.

## Play

    godot --path .

Arrow keys and space on a keyboard. On a touch screen the left half is a thumbstick and the right half flaps.

For an iPhone or iPad, with Godot's export templates installed:

    tools/ipad.sh [device id]

It reads the signing team and bundle identifier from `local.env` (see the script).

## What is where

- `game/`: the game around the rules. `main.gd` steps the rules, `classic_view.gd` and `hall_view.gd` are the two looks (`view.gd` is what they share), `sounds.gd` turns what happened into sounds, `touch_controls.gd` and `menus.gd` are what the player touches. The picture and the sounds only follow the rules, so each can be replaced.
- `core/rules.gd`: the rules. No drawing, no sound, no input devices, no clock. Give it the keys held, thirty times a second, and read the state and the events back. `core/rect.gd` is its rectangle.
- `reference/original/`: the rules of the original (kainjow/Glypha, see `COMMIT`), untouched.
- `reference/recorder.cpp`: runs the original with no screen and no sound, lets a scripted player play, and writes a checksum of the whole state after every step.
- `tests/traces/`: 36 games recorded that way, 204,376 steps.
- `tests/run_traces.gd`: replays those games through `core/rules.gd` and compares every step.
- `tests/shots.gd`: plays a game by script in the real window and saves pictures of it.
- `tools/draw-hall.py` and `tools/draw-sprites.py`: draw the new look's pictures (`assets/hall/`): the hall, and everything that moves. They are drawn by these scripts and nothing else, so change a script and run it again.

## Test

    godot --headless --path . --script tests/run_traces.gd

It ends with `OK: 36 records, ...` and exit code 0, or says where the first difference is in each record that differs.

To see what differs, write out the state value by value from both sides and compare:

    godot --headless --no-header --path . --script tests/run_traces.gd -- dump hunter-1-level0 100 5
    reference/build/recorder hunter 1 0 5 20000 dump 100 5

## Record again

    reference/record.sh

Builds the recorder (macOS, clang) and writes the games listed in it to `tests/traces/`. The same list gives the same files.

## Rules for changing the rules

Don't, unless the original does it too. `core/rules.gd` keeps the original's order of operations, its whole-number arithmetic and its oddities, because the recorded games only match that way. A renderer must never call `random_int`: the rules' random numbers are part of the game.

## Credits

Glypha III is by John Calhoun (Soft Dorothy Software). The rules here come from his game by way of the C++ port by Kevin Wojniak, which is MIT licensed (`reference/original/LICENSE.md`).
