extends RefCounted
## The vault map. K = core, X = exit, T = thief entry, G = guard post.
## Terrain: . floor, g grass, m mud, w water.

const TILE := 3.0
const CORES_NEEDED := 2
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
## One thief per round. Its search algorithm shapes how it moves.
const THIEVES := ["greedy", "dfs", "bfs", "astar"]


static func center(grid, index: int) -> Vector3:
	var c: Vector2i = grid.cell(index)
	return Vector3((c.x + 0.5) * TILE, 0.0, (c.y + 0.5) * TILE)


static func tile_at(grid, position: Vector3) -> int:
	return grid.at(clampi(floori(position.x / TILE), 0, grid.width - 1),
		clampi(floori(position.z / TILE), 0, grid.height - 1))
