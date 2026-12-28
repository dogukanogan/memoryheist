# Where You Where 3D

The first 3D version, made with Godot 4.8. The final game that grew out of it is [Memory Heist](../memory-heist/).

One dark vault, played from both sides:

- **Guard:** catch four thieves, each thinking with a different search algorithm. You see a few tiles around you plus whatever your own search reaches when you scan. The first round opens with a short training.
- **Escape:** steal two of three cores and reach an exit while two hunters look for you.

## Play

Double-click `play.command`, or run `godot --path .` in this folder.

| Control | Guard | Escape |
| --- | --- | --- |
| WASD / arrows, Shift | Move, sprint | Move, sprint (hunters within five steps hear it) |
| Mouse | Aim the mark | Turn the camera |
| Click or Space | Scan | |
| 1-5, Q / E, wheel | Your scan algorithm | The hunters' route planner |
| Tab (hold) | Show the thief's plan | Show both hunters' plans |
| T | | Teamwork on / off, restarts from the same start |
| F1 | Presenter mode: Tab costs no energy | Same |
| R, Esc, M | Restart, pause, menu (from pause or results) | Same |

A scan lights the first 25 tiles the algorithm expands, in order. If the search reaches the mark within those tiles, its route is drawn on top.

## How the hunters work together

Each hunter patrols, chases what it sees, and checks the last place it saw or heard you. With teamwork on they share that clue. The closer hunter searches around it and sends out a BFS pulse. The other heads for the first tile on your likely route that it can reach before you.

`tests/teamwork.gd` plays the same 180 escapes twice, with the thief AI as the prey:

| | Caught | Median time to catch |
| --- | ---: | ---: |
| Alone | 153 of 180 (85%) | 23.9 s |
| Together | 163 of 180 (91%) | 20.3 s |

## Code

- `scripts/grid.gd`: map, line of sight and the five searches. Godot's built-in pathfinding is not used.
- `scripts/thief.gd`: the thief's decisions (sneak, flee, hide). In flight it searches only tiles it can reach before the guard.
- `scripts/squad.gd`: the two hunters, shared clues and interception.
- `scripts/rules.gd`, `scripts/level.gd`: balance numbers and the map.
- `scripts/main.gd`: rounds, input and camera. `world.gd`, `actor.gd`, `hud.gd`, `sound.gd` handle presentation.

## Tests

```
godot --headless --path . -s tests/run_tests.gd               # searches match search.js, AI behaviour
godot --headless --path . -s tests/keys.gd                    # every key does its job
godot --headless --path . -s tests/playthrough.gd -- guard    # a bot plays training and four rounds
godot --headless --path . -s tests/playthrough.gd -- escape   # a bot plays twenty escapes
godot --headless --path . -s tests/teamwork.gd                # teamwork on and off
godot --headless --path . -s tests/balance.gd                 # guard win rates for three styles
```
