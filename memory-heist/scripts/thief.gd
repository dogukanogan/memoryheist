extends RefCounted
## The mind of a stealing shade. No nodes or rendering here, so tests can run it headless.
## "Guard" is whoever hunts it: the player here, the two hunters in tests/teamwork.gd.
## SNEAK: follow this round's search algorithm to a memory, then carry it to a rift. One at a time.
## FLEE:  the guard is in sight, run to a tile the guard cannot reach first.
## SLIP:  part of a flight. With the guard this close it passes through a wall, a few times a round.
## HIDE:  out of sight, wait for a moment, then pick a new objective.

const Level = preload("res://scripts/level.gd")
const SIGHT := 6
const SNEAK_SPEED := 1.3
const FLEE_SPEED := 2.05
const TIRED_SPEED := 1.45
const HIDE_SECONDS := 1.3
const MEMORY_SECONDS := 8.0
const MARK_SECONDS := 2.2
const SLIP_SECONDS := 0.9
const SLIP_RANGE := 3
## A slip has to put the guard at least this many more steps away.
const SLIP_GAIN := 3
## This long without progress and it drops its own search for A*.
const PATIENCE_SECONDS := 30.0

var grid
## Difficulty, set per round by Level.SKILLS: speed, how long it can sprint,
## and how fast it assumes the guard runs when it plans an escape.
var boost := 1.0
var stamina_seconds := 5.0
var guard_pace := 1.9
## Walls it can still pass through this round. Nobody can touch it inside one.
var slips := 0
var slipping := false
var algorithm: String
var tile: int
var next: int
var progress := 0.0
var mode := "sneak"
var path: Array = []
var cores: Array
var exits: Array
## Holding a memory right now, and how many already went through a rift.
var carrying := false
var delivered := 0
## The search behind the current path. Differs from `algorithm` once patience runs out.
var thinking: String
var idle := 0.0
var target := -1
var guard_memory := -1
var memory_age := 99.0
var stamina := 1.0
var marked := 0.0
var hiding := 0.0
var escaped := false
## Sightings since the last objective. After two, the thief routes around the guard's view.
var scares := 0
## What happened during the last advance(): spotted, core, delivered, exit, slip, water, mud.
var events: Array = []


func _init(map, start: int, mind: String) -> void:
	grid = map
	tile = start
	next = start
	algorithm = mind
	thinking = mind
	cores = map.find_all("K")
	exits = map.find_all("X")
	choose_target()


func set_skill(values: Array) -> void:
	boost = values[0]
	stamina_seconds = values[1]
	guard_pace = values[2]
	slips = values[3]


func sees(guard_tile: int) -> bool:
	return grid.visible_cells(tile, SIGHT).has(guard_tile) or guard_tile == next


## A scan caught the thief: slowed and lit up for a moment.
func mark() -> void:
	marked = MARK_SECONDS


func speed() -> float:
	var pace := SNEAK_SPEED
	if mode == "flee":
		pace = lerpf(TIRED_SPEED, FLEE_SPEED, smoothstep(0.0, 0.35, stamina))
	if marked > 0.0:
		pace *= 0.72
	return pace * boost / (1.0 + 0.3 * (grid.terrain_cost(next) - 1))


func world_position() -> Vector3:
	return Level.center(grid, tile).lerp(Level.center(grid, next), progress)


func advance(delta: float, guard_tile: int) -> void:
	events.clear()
	if escaped:
		return
	memory_age += delta
	var fed_up := idle > PATIENCE_SECONDS
	idle += delta
	if not fed_up and idle > PATIENCE_SECONDS and mode == "sneak":
		path.clear()
	marked = maxf(0.0, marked - delta)
	if mode == "flee":
		stamina = maxf(0.0, stamina - delta / stamina_seconds)
	else:
		stamina = minf(1.0, stamina + delta / (stamina_seconds * 1.6))

	if sees(guard_tile):
		var news := mode != "flee"
		if news:
			mode = "flee"
			scares += 1
			events.append("spotted")
		if news or guard_tile != guard_memory:
			path.clear()
		guard_memory = guard_tile
		memory_age = 0.0
		if news and next != tile and not slipping:
			_turn_back_if_wise(guard_tile)

	if mode == "hide":
		hiding -= delta
		if hiding > 0.0:
			return
		mode = "sneak"
		choose_target()

	if slipping:
		progress += delta / SLIP_SECONDS
		if progress < 1.0:
			return
		slipping = false
		tile = next
		progress = 0.0
		path.clear()
		if _arrive():
			return

	var budget := speed() * delta
	while budget > 0.0:
		if next == tile:
			if _try_slip():
				return
			if not _choose_next():
				return
			_enter(next)
		var left := 1.0 - progress
		if budget < left:
			progress += budget
			return
		budget -= left
		tile = next
		progress = 0.0
		if _arrive():
			return


## Looks at the tile behind each neighbouring wall and takes the one farthest from the guard.
func _try_slip() -> bool:
	if slips <= 0 or mode != "flee" or memory_age > 0.4:
		return false
	var from_guard: Dictionary = grid.distances(guard_memory)
	if from_guard[tile] > SLIP_RANGE:
		return false
	var c: Vector2i = grid.cell(tile)
	var best: int = from_guard[tile] + SLIP_GAIN - 1
	var landing := -1
	for direction in grid.DIRECTIONS:
		var behind: Vector2i = c + direction * 2
		if grid.step(tile, direction) != -1 or behind.x < 1 or behind.y < 1 or behind.x >= grid.width - 1 or behind.y >= grid.height - 1:
			continue
		var option: int = grid.at(behind.x, behind.y)
		if not grid.is_wall(option) and from_guard[option] > best:
			best = from_guard[option]
			landing = option
	if landing == -1:
		return false
	slips -= 1
	slipping = true
	next = landing
	progress = 0.0
	events.append("slip")
	return true


func _enter(index: int) -> void:
	match grid.tiles[index]:
		"w": events.append("water")
		"m": events.append("mud")


func _turn_back_if_wise(guard_tile: int) -> void:
	var from_guard: Dictionary = grid.distances(guard_tile)
	if from_guard[next] < from_guard[tile]:
		var swap := tile
		tile = next
		next = swap
		progress = 1.0 - progress


## Returns true when the thief should stop for this frame.
func _arrive() -> bool:
	if not goals().has(tile):
		return false
	scares = 0
	idle = 0.0
	if carrying:
		carrying = false
		delivered += 1
		events.append("delivered")
		if delivered == Level.LOSSES:
			escaped = true
			events.append("exit")
			return true
	else:
		cores.erase(tile)
		carrying = true
		events.append("core")
	if mode == "sneak":
		choose_target()
	return false


func _choose_next() -> bool:
	if path.is_empty():
		if mode == "flee":
			if memory_age > 0.4:
				mode = "hide"
				hiding = HIDE_SECONDS
				return false
			_plan_flight()
		else:
			choose_target()
	if path.is_empty():
		return false
	next = path.pop_front()
	return true


func danger_map() -> Dictionary:
	var danger := {}
	if guard_memory == -1 or memory_age > MEMORY_SECONDS:
		return danger
	var spread: Dictionary = grid.distances(guard_memory)
	for index in spread:
		if spread[index] < 6:
			danger[index] = (6 - spread[index]) * 3
	return danger


func goals() -> Array:
	return exits if carrying else cores


## Picks the objective that looks best to this mind, then plans a route to it.
func choose_target() -> void:
	var previous := target
	var best := INF
	var reach: Dictionary = grid.distances(tile)
	for goal in goals():
		var score := float(grid.manhattan(tile, goal) if algorithm == "greedy" else reach[goal])
		if guard_memory != -1 and memory_age < MEMORY_SECONDS:
			score += maxf(0.0, 24.0 - 3.0 * grid.manhattan(guard_memory, goal))
			if goal == previous:
				score += 5.0
		if score < best:
			best = score
			target = goal
	thinking = "astar" if scares >= 4 or idle > PATIENCE_SECONDS else algorithm
	var danger := danger_map()
	if scares >= 2:
		var detour := danger.duplicate()
		for index in grid.visible_cells(guard_memory, SIGHT):
			detour[index] = grid.BLOCKED
		# Four sightings without progress: drop the habit and take the best detour.
		var plan := _think(thinking, detour)
		if plan.found:
			path = plan.path
			return
	path = _think(thinking, danger).path


## DFS wanders, so that thief tries both neighbour orders and keeps the shorter walk.
func _think(mind: String, danger: Dictionary) -> Dictionary:
	var plan: Dictionary = grid.search(tile, target, mind, danger)
	if mind == "dfs":
		var mirror: Dictionary = grid.search(tile, target, "dfs_mirror", danger)
		if mirror.found and mirror.path.size() < plan.path.size():
			return mirror
	return plan


## Expands only through tiles the thief reaches before the guard does.
func _plan_flight() -> void:
	var from_guard: Dictionary = grid.distances(guard_memory)
	var guard_view: Dictionary = grid.visible_cells(guard_memory, SIGHT)
	var parent := {}
	var steps := {tile: 0}
	var queue := [tile]
	var head := 0
	var best := -INF
	var refuge := -1
	while head < queue.size():
		var current: int = queue[head]
		head += 1
		if current != tile:
			var ways := 0
			for direction in grid.DIRECTIONS:
				if grid.step(current, direction) != -1:
					ways += 1
			var score: float = from_guard[current] - 0.35 * steps[current] + (ways - 2) * 1.2
			if not guard_view.has(current):
				score += 4.0
			if score > best:
				best = score
				refuge = current
		if steps[current] >= 10:
			continue
		for direction in grid.DIRECTIONS:
			var option: int = grid.step(current, direction)
			if option == -1 or steps.has(option):
				continue
			var arrival: float = (steps[current] + 1) / (FLEE_SPEED * boost)
			if from_guard[option] / guard_pace <= arrival + 0.15:
				continue
			steps[option] = steps[current] + 1
			parent[option] = current
			queue.append(option)
	path.clear()
	while refuge != -1 and refuge != tile:
		path.push_front(refuge)
		refuge = parent[refuge]
	if path.is_empty():
		# Cornered. Take whichever neighbour is farthest from the guard.
		var farthest: int = from_guard[tile]
		for direction in grid.DIRECTIONS:
			var option: int = grid.step(tile, direction)
			if option != -1 and option != guard_memory and from_guard[option] >= farthest:
				farthest = from_guard[option]
				path = [option]
