# Where You Where · Team Overview

**Current progress build 0.5**

Where You Where is a browser-based stealth game for our Artificial Intelligence in Game Programming course. You explore a 21 × 13 research facility, collect a key, and reach the exit while avoiding two AI hunters. The AI chooses where each hunter should go based on what it can see and remember. A search algorithm then finds a route to that target.

## How to play

Keep `index.html`, `style.css`, `game.js`, and `search.js` in the same folder and open `index.html` in a browser. The game runs offline.

- Move with **WASD** or the arrow keys. Hold **Shift** to sprint. You have **eight sprint steps** per run.
- Collect **K**, the lab key, to unlock **E**, the exit. Taking the key triggers the alarm and summons the second hunter.
- Reach the exit to win. Sharing a tile with either hunter ends the run.
- Press **P** to pause or resume and **R** to restart the main game.

Floor and grass cost **1** per tile, mud costs **3**, and water costs **5**. Heavy terrain also slows movement. The latest map has a muddy side passage and extra turns on the right, so players can choose where to spend sprint and where to break line of sight.

## What the hunters do

| Hunter | When it appears | Patrol area | Sight range |
| --- | --- | --- | --- |
| **H**, purple primary hunter | At the start | Lab and central passages, then closer to the exit after the alarm | 6 tiles before the alarm, 8 after |
| **R**, orange reinforcement | When the alarm starts | Lower passages | 5 tiles |

Hunters see straight along the four directions of the grid. Walls block their sight. Each hunter has its own last seen location and switches between three states.

- **PATROL** — Move toward the next waypoint. We placed these waypoints by hand to spread the hunters across different escape routes.
- **CHASE** — If the player is visible, target their current tile.
- **LAST SEEN** — If the player disappears around a corner, go to the last tile where they were visible. If the hunter sees them again, it resumes the chase. If it reaches the tile and the player stays hidden, it returns to patrol.

## Where the algorithms are used

**A\*** is the default. The **Hunter algorithm** menu changes the route planner for both hunters. Their current behavior determines the target, and the selected algorithm determines how they get there. The game implements **BFS**, **DFS**, **Uniform-Cost Search**, **Greedy Best-First Search**, and **A\*** in JavaScript.

**Show search** displays the original hunter’s route and both hunters’ sight. **Algorithm comparison** measures routes from the original hunter to the player. **Pause & compare** freezes the current positions. Clicking an algorithm in the table previews its route, while the **Hunter algorithm** menu controls the planner used in play.

### Opening-position comparison

All five runs use the same maze, start, and goal. **Path cost** is the sum of the terrain costs of the tiles entered. **Expanded** counts the tiles whose neighbors were examined, excluding the goal.

| Algorithm | Steps | Path cost | Expanded |
| --- | ---: | ---: | ---: |
| BFS | 16 | 36 | 72 |
| DFS | 70 | 92 | 120 |
| Uniform-Cost Search | 24 | 26 | 102 |
| Greedy Best-First Search | 16 | 36 | 18 |
| A\* | 24 | 26 | 42 |

In this setup, BFS takes a shorter route through water. A* uses the cost so far plus Manhattan distance to the goal. It goes around the water and saves **10 cost units**.

## Two-minute live demo

1. Click **Try sight demo**. Press **Down** once and wait. The hunter goes to the last seen tile, looks down the side corridor, sees you again, and catches you.
2. Click **Try sight demo** again. Press **Down** twice, then **Right** once. The hunter reaches the same corner and returns to patrol while you stay out of sight.

## Planned for the final build

We want the hunters to share a last sighting. One would search nearby corridors while the other covers a junction the player could use to escape. For the final demo, we can run the same escape route with independent patrols and then with coordination to show how sharing information changes the pursuit.
