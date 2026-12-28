# Where You Where

A stealth game for an Artificial Intelligence in Game Programming course, in two versions: the final 3D game and the browser prototype it grew from.

![Two hunters sharing a sighting: one checks the last seen tile, the other cuts off the route](where-you-where-3d/docs/8_teamwork_plan.png)

## Where You Where 3D

One dark vault, played from both sides. Built with Godot 4.8 in [where-you-where-3d](where-you-where-3d/).

- **Guard:** hunt four thieves, each thinking with a different search algorithm. You see only a few tiles around you and the tiles your own search reaches.
- **Escape:** steal two cores while two hunters share what they see. One checks your last known position, the other cuts off your route.

BFS, DFS, UCS, Greedy and A* are written by hand and give the same results as the browser version.

| Scanning with A* | Seen by a hunter |
| --- | --- |
| ![A* scan with its route](where-you-where-3d/docs/3_route.png) | ![A hunter chasing the player](where-you-where-3d/docs/7_seen.png) |

To play, install [Godot 4.8](https://godotengine.org/download), then import `where-you-where-3d/project.godot` and press F5. On a Mac with Godot in Applications, double-click `where-you-where-3d/play.command`. Controls, AI details and test results are in the [3D README](where-you-where-3d/README.md).

# Browser version

Recover the lab key, trigger the alarm, and find a route past two AI hunters. The current progress build is **0.8**.

## Run locally

Clone or download this repository and open [index.html](index.html) in a browser. Keep the HTML, CSS, JavaScript, and `assets` folder together. The game runs offline without installation.

| Control | Action |
| --- | --- |
| WASD or arrow keys | Move |
| Hold Shift | Sprint for up to eight steps per run |
| P | Pause or resume |
| R | Restart the main game |

Collect **K** to unlock **E**. The alarm speeds up the purple hunter near the exit and brings in an orange hunter in the lower corridors. Use a corner to break line of sight, or save sprint for a stretch where you might get spotted.

The game opens in **3D facility**. **Follow cam** zooms in and tracks the player, while **Tactical map** shows an overhead grid. All three views share the same run and search overlay. Select **Sound off** to enable ambient audio and gameplay cues.

## How the AI works

Each hunter sees straight along open corridors and keeps its own last sighting. Walls block sight. If the player is visible, the hunter targets the player’s current tile. If the player turns out of view, the hunter heads to the last visible tile. It returns to its patrol waypoints if it reaches that tile without seeing the player again.

The **Hunter algorithm** menu selects the path planner used by both hunters. A* is the default. It combines the cost paid so far with the Manhattan distance to the current target. Floor and grass cost 1 per tile, mud costs 3, and water costs 5.

### Opening-position benchmark

**Algorithm Lab** measures routes from the original hunter’s tile to the player’s. **Inspect search** freezes an active run and previews the current hunter algorithm. Select any comparison row to preview that algorithm on the same snapshot. Scrub, step, or replay the recorded expansion order in either camera. The remaining frontier and final route appear once the replay reaches the end. **Pause & compare** recomputes the comparison from the current positions.

| Algorithm | Steps | Path cost | Expanded tiles |
| --- | ---: | ---: | ---: |
| BFS | 16 | 36 | 72 |
| DFS | 70 | 92 | 120 |
| Uniform-Cost Search | 24 | 26 | 102 |
| Greedy Best-First Search | 16 | 36 | 18 |
| A* | 24 | 26 | 42 |

In this snapshot, A* takes eight extra steps to avoid water and reduces the route cost by ten units.

## Try the sight demo

1. Click **Try sight demo**, move **Down** once, and wait. The hunter reaches the corner, sees you again, and catches you.
2. Reset the demo and move **Down**, **Down**, **Right**. The hunter reaches the same corner and returns to patrol while you stay out of sight.

**Show search** displays the original hunter’s route and both hunters’ sight areas.

## Sandbox

Open **Sandbox** to edit a copy of the facility or start from a blank grid. Select a terrain tool and apply it to any tile, or move the start and goal to walkable tiles. On a keyboard, Tab into the map, use the arrow keys to move, and press Enter or Space to apply the selected tool.

**Run all five algorithms** compares A*, BFS, UCS, Greedy, and DFS on the current map and endpoints. Each row reports expanded tiles, route length, and cost, or **No route**. Select an algorithm to view its expanded tiles, final frontier, and route. Editing the map clears the previous results.

Switching to Sandbox pauses an active game. Switch back to **Game Mode** to resume from the same position. Sandbox edits remain in the browser tab while switching modes.

## Source

- [search.js](search.js) contains the maze, visibility, and the five search algorithms.
- [game.js](game.js) handles movement, hunter decisions, and the comparison panel.
- [scene.js](scene.js) renders the projected 3D facility with Canvas. It consumes the same positions and search results as the tactical map.
- [audio.js](audio.js) synthesizes ambience and mission cues with Web Audio.
- [sandbox.js](sandbox.js) edits an independent grid and runs all five searches against it.
- [index.html](index.html) and [style.css](style.css) define the browser interface.
