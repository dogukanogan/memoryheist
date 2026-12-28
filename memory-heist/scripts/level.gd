extends RefCounted
## The map of the mind. K = memory, G = heart, X = rift, T = where a stealing shade enters.
## Terrain: . floor, g grass, m mud, w water.

const TILE := 3.0
## The shade wins a round when this many memories go through a rift.
const LOSSES := 2
const ROWS := [
	"#########################",
	"#X..#.....www.....#....T#",
	"#.#.#.##.#####.##.#.###.#",
	"#.#...#..#...#..#...#K..#",
	"#.###.#.##.K.##.#.###.#.#",
	"#...#.............#...#.#",
	"###.#.##w###.###m##.#.#.#",
	"#T....#.m.#.....#.......#",
	"#.###.#...#.G.#..ww.##..#",
	"#.#...###.#...#.#ww..#..#",
	"#.#.#......#.##.#..#.#.##",
	"#...#.####......##.#....#",
	"#.###.#..#.####....##.#.#",
	"#.m...#K...#..#.##.m..#.#",
	"#.#.#.####.#.##.#..##.#.#",
	"#T..#....g...g....#....X#",
	"#########################",
]
## In the order they happened. They have to go back in this order.
const MEMORIES := [
	{"kind": "puppy", "tile": Vector2i(11, 4), "name": "The puppy", "age": 6, "color": Color(1.0, 0.68, 0.26)},
	{"kind": "birthday", "tile": Vector2i(7, 13), "name": "The birthday", "age": 9, "color": Color(1.0, 0.40, 0.62)},
	{"kind": "home", "tile": Vector2i(21, 3), "name": "The blue door", "age": 12, "color": Color(0.35, 0.72, 1.0)},
]
## One shade per round when you protect. Its search algorithm shapes how it moves.
const THIEVES := ["greedy", "dfs", "bfs", "astar"]
## Each round is harder: speed, seconds of sprint, the guard speed it plans for,
## and how many walls it may slip through.
## Chosen with tests/balance.gd.
const SKILLS := [[1.1, 6.0, 2.2, 2], [1.2, 8.0, 2.5, 2], [1.2, 8.0, 2.5, 2], [1.25, 9.0, 2.5, 0]]


static func memory_tile(grid, order: int) -> int:
	var c: Vector2i = MEMORIES[order].tile
	return grid.at(c.x, c.y)


static func memory_at(grid, index: int) -> Dictionary:
	for memory in MEMORIES:
		if grid.at(memory.tile.x, memory.tile.y) == index:
			return memory
	return {}


static func heart(grid) -> int:
	return grid.find_all("G")[0]


static func center(grid, index: int) -> Vector3:
	var c: Vector2i = grid.cell(index)
	return Vector3((c.x + 0.5) * TILE, 0.0, (c.y + 0.5) * TILE)


static func tile_at(grid, position: Vector3) -> int:
	return grid.at(clampi(floori(position.x / TILE), 0, grid.width - 1),
		clampi(floori(position.z / TILE), 0, grid.height - 1))
