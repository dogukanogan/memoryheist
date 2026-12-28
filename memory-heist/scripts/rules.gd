extends RefCounted
## Numbers shared by the game and the balance test.

const ENERGY_MAX := 100.0
const ENERGY_REGEN := 9.0
const SPRINT_DRAIN := 15.0
const WALK_SPEED := 4.9
const SPRINT_SPEED := 7.6
const GUARD_SIGHT := 3
const SCAN_TILES := 25
const SCAN_BASE_COST := 6.0
const SCAN_TILE_COST := 0.8


## The tiles a scan reveals: the first ones the algorithm expands, in order.
static func scan_tiles(grid, from: int, mark: int, algorithm: String) -> Array:
	var result: Dictionary = grid.search(from, mark, algorithm)
	var tiles: Array = result.expanded.slice(0, SCAN_TILES)
	if result.found and tiles.size() < SCAN_TILES:
		tiles.append(mark)
	return tiles


static func scan_cost(count: int) -> float:
	return SCAN_BASE_COST + SCAN_TILE_COST * count


static func terrain_pace(cost: int) -> float:
	return 1.0 / (1.0 + 0.15 * (cost - 1))
