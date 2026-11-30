# Where You Where

A browser-based stealth game for an Artificial Intelligence in Game Programming course. Recover the lab key, trigger the alarm, and find a route past two AI hunters. The current progress build is **0.5**.

![Where You Where at the moment the alarm opens the exit and brings in the orange hunter](docs/gameplay.png)

## Run locally

Clone or download this repository and open [index.html](index.html) in a browser. Keep the HTML, CSS, and JavaScript files together. The game runs offline without installation.

| Control | Action |
| --- | --- |
| WASD or arrow keys | Move |
| Hold Shift | Sprint for up to eight steps per run |
| P | Pause or resume |
| R | Restart the main game |

Collect **K** to unlock **E**. The alarm speeds up the purple hunter near the exit and brings in an orange hunter in the lower corridors. Use a corner to break line of sight, or save sprint for a stretch where you might get spotted.

## How the AI works

Each hunter sees straight along open corridors and keeps its own last sighting. Walls block sight. If the player is visible, the hunter targets the player’s current tile. If the player turns out of view, the hunter heads to the last visible tile. It returns to its patrol waypoints if it reaches that tile without seeing the player again.

The **Hunter algorithm** menu selects the path planner used by both hunters. A* is the default. It combines the cost paid so far with the Manhattan distance to the current target. Floor and grass cost 1 per tile, mud costs 3, and water costs 5.

### Opening-position benchmark

**Algorithm comparison** measures routes from the original hunter’s tile to the player’s. Select a row to preview its route. **Pause & compare** freezes both hunters and recomputes the comparison from the current positions.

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

## Source

- [search.js](search.js) contains the maze, visibility, and the five search algorithms.
- [game.js](game.js) handles movement, hunter decisions, and the comparison panel.
- [index.html](index.html) and [style.css](style.css) define the browser interface.
