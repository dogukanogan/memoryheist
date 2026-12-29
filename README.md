# Memory Heist

A stealth game set inside a mind whose memories are being stolen, made for an Artificial Intelligence in Game Programming course.

![Oğuz on the title screen, with his memories circling him](memory-heist/docs/01_title.png)

Something is stealing Oğuz's memories. You go into his head, find them in the order they happened and carry them back to the heart, while the Forgetting hunts you. Built with Godot 4.8 in [memory-heist](memory-heist/).

- **Remember:** carry three memories to the heart, one at a time. Two shades hunt you and share what they see: one checks your last position, the other cuts off your route.
- **Protect:** four shades come one after another to steal the memories, each thinking with a different search algorithm and each harder than the last. You see only a few tiles around you and the tiles your own search reaches.

BFS, DFS, UCS, Greedy and A* are written by hand. The characters are sculpted from formulas and the sounds are synthesised, so there are no downloaded assets.

| The shades' plan | A shade slips through a wall |
| --- | --- |
| ![Routes of both shades seen from above](memory-heist/docs/09_teamwork_plan.png) | ![A pink shade inside a wall](memory-heist/docs/19_slip.png) |

To play, install [Godot 4.8](https://godotengine.org/download), then import `memory-heist/project.godot` and press F5. On a Mac with Godot in Applications, double-click `memory-heist/play.command`. Controls, AI details and test results are in the [game's README](memory-heist/README.md).

## In this repository

- [memory-heist](memory-heist/): the final game.
- [poster](poster/Memory_Heist_Poster.pdf): the project poster (A0).
- [TEAM_GAME_OVERVIEW.md](TEAM_GAME_OVERVIEW.md): how the game and its AI work, in plain words.
- [where-you-where-3d](where-you-where-3d/): the first 3D version, set in a vault with a guard and a thief.
- [index.html](index.html): the browser prototype the project started from, under the name Where You Where. Its guide is in [docs/BROWSER_PROTOTYPE.md](docs/BROWSER_PROTOTYPE.md).
