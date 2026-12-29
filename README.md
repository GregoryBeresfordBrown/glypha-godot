# Glypha

Glypha III rebuilt in Godot 4: the original's rules, number for number, with everything seen and heard made new.

So far this holds the rules only. There is no game to play yet.

## What is where

- `core/rules.gd`: the rules. No drawing, no sound, no input devices, no clock. Give it the keys held, thirty times a second, and read the state and the events back. `core/rect.gd` is its rectangle.
- `reference/original/`: the rules of the original (kainjow/Glypha, see `COMMIT`), untouched.
- `reference/recorder.cpp`: runs the original with no screen and no sound, lets a scripted player play, and writes a checksum of the whole state after every step.
- `tests/traces/`: 36 games recorded that way, 204,376 steps.
- `tests/run_traces.gd`: replays those games through `core/rules.gd` and compares every step.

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
