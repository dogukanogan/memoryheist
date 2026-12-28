# Memory Heist · Team Overview

Memory Heist is our final game for Artificial Intelligence in Game Programming. Something is stealing Deniz's memories. You go into his mind and take them back. It is made with Godot 4.8 and lives in [memory-heist](memory-heist/).

## The two modes

**Remember.** Three memories have to go back to the heart in the order they happened: the puppy (age 6), the birthday (9) and the house with the blue door (12). You carry one at a time. Two shades hunt you. If one touches you, the memory slips back to its place and you lose one of three clarity points.

**Protect.** Four shades come one after another. Each takes a memory to a rift, then comes back for the next. Catch it before it delivers two. The map is dark: you see three tiles around you, and clicking lights the first 25 tiles your chosen search looks at.

## Whose algorithm is it?

The cards at the bottom of the screen mean different things in each mode.

| | Cards 1-5 | Top right |
| --- | --- | --- |
| Remember | The planner both hunting shades use | What each shade is doing, and whether teamwork is on |
| Protect | Your own scan | The shade's search, what it is doing and its wall slips left |

In Protect the shades use Greedy, DFS, BFS and A*, in that order. **T** gives the current shade a different one.

## How a shade thinks

The AI does not see the 3D world. It works on a 25 × 17 grid, in three steps:

1. **Notice.** It sees along straight corridors and walls block its view. Hunting shades also hear running within five steps.
2. **Decide.** A finite state machine picks the goal.
3. **Find a path.** A search algorithm picks the way there.

| Hunting shade (Remember) | What it does |
| --- | --- |
| PATROL | Walks its waypoints |
| CHASE | Sees you and follows |
| LAST SEEN | Goes to where you were last noticed, then sends out a BFS pulse and checks nearby corridors |
| CUT OFF | Got a message from the other shade and heads for a tile on your likely route |

| Stealing shade (Protect) | What it does |
| --- | --- |
| Sneak | Goes for a memory, then carries it to a rift |
| Flee | Saw you. Runs to a tile it can reach before you, and may slip through a wall |
| Hide | Waits a moment, then goes back to work |

## The five searches

All five are our own code in `memory-heist/scripts/grid.gd`. Godot's built-in pathfinding is not used. Floor and grass cost 1, mud 3, water 5.

| Search | How it picks the next tile | In the game |
| --- | --- | --- |
| BFS | Fewest steps from the start | Shortest route in tiles, walks through water |
| DFS | Follows one corridor to its end | Wanders a lot |
| UCS | Lowest cost so far | Cheapest route, looks at many tiles |
| Greedy | Looks closest to the goal | Fast, but walls fool it |
| A* | Cost so far plus estimated distance | Cheapest route with fewer tiles checked |

## Teamwork

With teamwork on, a shade that notices you tells the other. One follows, the other works out your likely route with A* and gets in front of you. With teamwork off, each acts only on what it noticed itself. **T** switches it in Remember and restarts the run.

We simulated 120 runs each way. The simulated player finished 38 runs against shades working alone and 14 against shades that share.

## Two-minute demo

1. Press **1** and watch the intro, or skip it with Enter. Press **F1** so the plan view is free.
2. Let a shade see you, turn a corner and hold **Tab**. One route goes to where you were, the other in front of you.
3. Press **T** to turn teamwork off and do the same again.
4. Press **Esc**, then **M**, then **2**. Skip the training with Enter, hold **Tab** to see the shade's route, and press **T** to give it another algorithm.

## Technology

| What | Used for |
| --- | --- |
| Godot 4.8 | 3D, light, collisions, input and sound playback |
| GDScript | All game rules and AI |
| Shaders | Fog of war, the walls, the scan light, eyes and the shades |
| Python and numpy | Sculpting the characters from formulas, before the game runs |
| JavaScript | The first browser prototype, and the reference results the searches are tested against |
