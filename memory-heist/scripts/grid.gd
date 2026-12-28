extends RefCounted
## Tile map plus the five hand-written searches, ported from search.js.
## Expansion order matches the browser version tile for tile (see tests).

const ALGORITHMS := ["astar", "bfs", "ucs", "greedy", "dfs"]
const DIRECTIONS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const BLOCKED := 1000
const COSTS := {"m": 3, "w": 5}

var width: int
var height: int
var tiles: String
# The map never changes, so these answers are kept. Callers must not edit them.
var _sight_cache := {}
var _distance_cache := {}


func _init(rows: Array) -> void:
	width = rows[0].length()
	height = rows.size()
	for row in rows:
		assert(row.length() == width, "Every map row needs the same width")
	tiles = "".join(rows)


func at(x: int, y: int) -> int:
	return y * width + x


func cell(index: int) -> Vector2i:
	return Vector2i(index % width, floori(float(index) / width))


func is_wall(index: int) -> bool:
	return tiles[index] == "#"


func find_all(symbol: String) -> Array[int]:
	var found: Array[int] = []
	for index in tiles.length():
		if tiles[index] == symbol:
			found.append(index)
	return found


func step(index: int, direction: Vector2i) -> int:
	var next := cell(index) + direction
	if next.x < 0 or next.x >= width or next.y < 0 or next.y >= height:
		return -1
	var result := at(next.x, next.y)
	return -1 if is_wall(result) else result


func terrain_cost(index: int) -> int:
	return COSTS.get(tiles[index], 1)


func manhattan(from: int, to: int) -> int:
	var delta := (cell(from) - cell(to)).abs()
	return delta.x + delta.y


## Straight-line sight along the four grid directions. Walls block it.
func visible_cells(origin: int, reach: int) -> Dictionary:
	var key := origin * 100 + reach
	if _sight_cache.has(key):
		return _sight_cache[key]
	var seen := {origin: true}
	for direction in DIRECTIONS:
		var current := origin
		for i in reach:
			current = step(current, direction)
			if current == -1:
				break
			seen[current] = true
	_sight_cache[key] = seen
	return seen


## Step distance from origin to every reachable tile.
func distances(origin: int) -> Dictionary:
	if _distance_cache.has(origin):
		return _distance_cache[origin]
	var result := {origin: 0}
	var queue := [origin]
	var head := 0
	while head < queue.size():
		var current: int = queue[head]
		head += 1
		for direction in DIRECTIONS:
			var next := step(current, direction)
			if next != -1 and not result.has(next):
				result[next] = result[current] + 1
				queue.append(next)
	_distance_cache[origin] = result
	return result


## `danger` adds cost to tiles. Only A* and UCS read costs, so only they react to it.
## "dfs_mirror" is DFS that tries its neighbours in the opposite order.
## Tiles at BLOCKED or above are closed to every algorithm.
func search(start: int, goal: int, algorithm: String, danger := {}) -> Dictionary:
	var parent := {}
	var distance := {start: 0}
	var closed := {}
	var frontier := {start: true}
	var expanded: Array[int] = []
	var weighted := algorithm == "astar" or algorithm == "ucs"
	var ordered := weighted or algorithm == "greedy"
	var heap := []
	var linear := [start]
	var head := 0
	var sequence := 1
	if ordered:
		_push(heap, [0 if algorithm == "ucs" else manhattan(start, goal), 0, start, 0])
	var order := DIRECTIONS.duplicate()
	var deep := algorithm.begins_with("dfs")
	if algorithm == "dfs":
		order.reverse()

	while not frontier.is_empty():
		var current: int
		if ordered:
			var entry: Array = _pop(heap)
			current = entry[2]
			if closed.has(current) or entry[3] != distance[current]:
				continue
		else:
			if deep:
				current = linear.pop_back()
			else:
				current = linear[head]
				head += 1
			if closed.has(current):
				continue
		frontier.erase(current)
		closed[current] = true
		if current == goal:
			var path: Array[int] = []
			var cost := 0
			while current != start:
				path.append(current)
				cost += terrain_cost(current)
				current = parent[current]
			path.reverse()
			return {"found": true, "path": path, "cost": cost, "expanded": expanded, "frontier": frontier}

		expanded.append(current)
		for direction in order:
			var next := step(current, direction)
			if next == -1 or closed.has(next) or danger.get(next, 0) >= BLOCKED:
				continue
			var cost: int = distance[current] + terrain_cost(next) + danger.get(next, 0)
			if distance.has(next) and (not weighted or cost >= distance[next]):
				continue
			parent[next] = current
			distance[next] = cost
			frontier[next] = true
			if ordered:
				var estimate := 0 if algorithm == "ucs" else manhattan(next, goal)
				_push(heap, [(cost if weighted else 0) + estimate, sequence, next, cost])
				sequence += 1
			else:
				linear.append(next)
	return {"found": false, "path": [] as Array[int], "cost": -1, "expanded": expanded, "frontier": frontier}


static func _before(left: Array, right: Array) -> bool:
	return left[0] < right[0] or (left[0] == right[0] and left[1] < right[1])


static func _push(heap: Array, entry: Array) -> void:
	heap.append(entry)
	var index := heap.size() - 1
	while index > 0:
		var parent := (index - 1) >> 1
		if not _before(entry, heap[parent]):
			break
		heap[index] = heap[parent]
		index = parent
	heap[index] = entry


static func _pop(heap: Array) -> Array:
	var first: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return first
	var index := 0
	while 2 * index + 1 < heap.size():
		var child := 2 * index + 1
		if child + 1 < heap.size() and _before(heap[child + 1], heap[child]):
			child += 1
		if not _before(heap[child], last):
			break
		heap[index] = heap[child]
		index = child
	heap[index] = last
	return first
