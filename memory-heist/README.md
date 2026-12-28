# Memory Heist

A stealth game set inside a mind whose memories are being stolen. Built with Godot 4.8 for an Artificial Intelligence in Game Programming course.

![The title screen](docs/01_title.png)

Open `project.godot` in Godot 4.8 and press F5. On a Mac with Godot in Applications, double-click `play.command`.

## Two modes

- **1 Remember:** find Deniz's memories in the order they happened (6, 9 and 12 years old) and carry them to the heart one at a time. Two shades hunt you. A touch costs one clarity and sends the memory back. You have three.
- **2 Protect:** four shades come one after another, each thinking with a different search. A shade takes one memory at a time to a rift. Catch it before it delivers two. Each shade is faster and runs longer than the last. The first three can also slip through a wall twice when you get close. You see only a few tiles, plus the tiles your own search reaches.

| Key | Action |
| --- | --- |
| WASD, mouse, Shift | Move, look, sprint |
| 1-5 | Pick BFS, UCS, Greedy, A* or DFS. In Remember this sets the shades' planner |
| Click | Scan (Protect) |
| Tab | See what the AI plans. Costs energy |
| T | Remember: turn the shades' teamwork on or off. Protect: change the shade's search. Both restart the round |
| F1 | Presenter mode: the plan view is free |
| Enter | Skip the intro, the ending or training |
| Esc, R, M | Pause, restart, menu |

## How the AI works

The AI never sees the 3D world. It works on a 25 by 17 grid of tiles in three steps: notice (line of sight, running heard nearby), decide (a finite state machine) and find a path (one of five hand-written searches).

- `scripts/grid.gd`: the map, sight and the five searches
- `scripts/squad.gd`: the two hunting shades. One checks the last sighting, the other cuts off the route
- `scripts/thief.gd`: the stealing shade. Sneak, flee, hide
- `scripts/main.gd`: rules, input and camera
- `scripts/story.gd`: the intro and the ending
- `scripts/world.gd`: walls, floor, memories and fog

All models come from code. `tools/sculpt.py` (needs numpy) turns formulas into the meshes in `models/`. Sounds are synthesised when the game starts.

## Tests

```bash
godot --headless --path . -s tests/run_tests.gd
godot --headless --path . -s tests/keys.gd
godot --headless --path . -s tests/playthrough.gd -- protect
godot --headless --path . -s tests/playthrough.gd -- recall
godot --headless --path . -s tests/teamwork.gd
```

In `teamwork.gd` a simulated player finished 38 of 120 runs against shades that hunt alone and 14 of 120 against shades that share what they see.
