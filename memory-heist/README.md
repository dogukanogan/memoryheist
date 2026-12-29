# Memory Heist

A stealth game set inside a mind whose memories are being stolen. Built with Godot 4.8 for an Artificial Intelligence in Game Programming course.

![The title screen](docs/01_title.png)

Open `project.godot` in Godot 4.8 and press F5. On a Mac with Godot in Applications, double-click `play.command`.

## Two modes

**1 Remember.** Find Oğuz's memories in the order they happened (6, 9 and 12 years old) and carry them to the heart, one at a time. Two shades hunt you. A touch costs one clarity and sends the memory back. You have three.

**2 Protect.** Four shades come one after another. Each takes one memory at a time to a rift. Catch it before it delivers two. You see three tiles around you, plus the first 25 tiles your search reaches when you scan. The mode opens with a short training.

| Key | Remember | Protect |
| --- | --- | --- |
| WASD or arrows, Shift | Move, sprint (shades nearby hear it) | Move, sprint |
| Mouse | Look | Look and aim the mark |
| Click or Space | | Scan |
| 1-5, Q / E, wheel | The search both shades use | The search your scan uses |
| Tab (hold) | Look at both shades' plans. Two looks a run, two seconds each | Look at the shade's plan. Two looks a round, two seconds each |
| T | Teamwork on or off, restarts the run | Change the shade's search, restarts the round |
| F1 | Presenter mode: Tab is unlimited | Same |
| Enter | Skip the intro or the ending | Skip the training |
| Esc or P, R, M | Pause, restart, menu (from pause or results) | Same |

## How the AI works

The AI never sees the 3D world. It works on a 25 by 17 grid of tiles in three steps: notice, decide, find a path. Deciding is a finite state machine. Finding a path is one of five hand-written searches: BFS, DFS, UCS, Greedy or A*.

### The hunting shades

Each patrols, chases what it sees and checks the last place it noticed you. It sees four tiles along open corridors and hears running within five steps. With teamwork on, both share every clue. One follows it and sends out a BFS pulse. The other heads for the first tile on your likely route that it can reach before you.

In `tests/teamwork.gd` a simulated player finished 38 of 120 runs against shades that hunt alone and 14 of 120 against shades that share what they see.

![Both shades' plans seen from above](docs/09_teamwork_plan.png)

### The stealing shade

It sneaks to a memory, carries it to a rift, flees when it sees you and hides before going back to work. In flight it only picks tiles it can reach before you. If you get within three steps, it may slip through a wall to a corridor farther from you. After 30 seconds without progress, or four sightings, it switches to A* until it reaches its goal.

| Round | Search | Speed | Sprint | Wall slips | Win rate |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Greedy | +10% | 6 s | 2 | 67% |
| 2 | DFS | +20% | 8 s | 2 | 70% |
| 3 | BFS | +20% | 8 s | 2 | 55% |
| 4 | A* | +25% | 9 s | 0 | 42% |

The win rate is for a simulated player that scans and chases, from `tests/balance.gd`. Speed is compared with the base values in `scripts/thief.gd`.

![A shade slipping through a wall](docs/19_slip.png)

### Hearing them

Sounds come from where the shade is, heard from where Oğuz stands and the way the camera looks. The closer it is, the louder. Behind you it sounds muffled. Headphones help a lot.

## Code

- `scripts/grid.gd`: the map, line of sight and the five searches. Godot's built-in pathfinding is not used
- `scripts/squad.gd`: the two hunting shades, shared clues and interception
- `scripts/thief.gd`: the stealing shade
- `scripts/level.gd`, `scripts/rules.gd`: the map, memories, difficulty and balance numbers
- `scripts/main.gd`: rounds, input and camera
- `scripts/story.gd`: the title, the intro and the ending
- `scripts/world.gd`: walls, floor, the heart and fog of war
- `scripts/oguz.gd`, `scripts/shade.gd`, `scripts/memory.gd`: the characters and the memories
- `scripts/hud.gd`, `scripts/sound.gd`: the interface and the sound
- `shaders/`: everything that glows, ripples or fades
- `tools/sculpt.py`: turns formulas into the meshes in `models/` (needs numpy)

There are no downloaded models or sounds. Sounds are synthesised when the game starts.

## Tests

```bash
godot --headless --path . -s tests/run_tests.gd               # searches match the browser version, AI rules
godot --headless --path . -s tests/keys.gd                    # every key does its job
godot --headless --path . -s tests/playthrough.gd -- protect  # a bot plays the training and four rounds
godot --headless --path . -s tests/playthrough.gd -- recall   # a bot plays ten Remember runs
godot --headless --path . -s tests/teamwork.gd                # teamwork off and on
godot --headless --path . -s tests/balance.gd                 # win rates for three play styles
```
