extends RefCounted
## Two hunters for escape mode. No nodes here, so tests can run it headless.
## With `together` on they share every clue and split up: the closer hunter checks the
## last sighting, the other takes a tile on the way to the prey's next objective.
## With it off, each hunter acts only on what it saw or heard itself.

const Level = preload("res://scripts/level.gd")
const Rules = preload("res://scripts/rules.gd")
const HEARING := 5
const PREY_PACE := 1.7
const CLUE_SECONDS := 9.0
const PULSE_PACE := 0.07
const PULSE_HOLD := 0.7
const PULSE_COOLDOWN := 7.0
const PATROLS := [
	[Vector2i(11, 5), Vector2i(5, 3), Vector2i(7, 13)],
	[Vector2i(21, 5), Vector2i(18, 13), Vector2i(13, 9)],
]
const EXIT_PATROLS := [
	[Vector2i(1, 3), Vector2i(5, 5), Vector2i(11, 5)],
	[Vector2i(21, 13), Vector2i(18, 11), Vector2i(17, 15)],
]


class Hunter:
	var tile: int
	var next: int
	var progress := 0.0
	var mode := "patrol"
	var path: Array = []
	var target := -1
	var clue := -1
	var clue_age := 99.0
	var searched := {}
	var waypoint := 0
	var cooldown := 0.0


# Speeds in tiles per second. Chosen with tests/teamwork.gd.
var sight := 5
var patrol_speed := 1.0
var search_speed := 1.4
var chase_speed := 1.7
var grid
var hunters: Array[Hunter] = []
var together := true
var alarm := false
## The planner both hunters use.
var algorithm := "astar"
## Entries: [kind, hunter index, data]. Kinds: seen, heard, shared, pulse, pulse_hit.
var events: Array = []
var pulses: Array = []


func _init(map, share: bool) -> void:
	grid = map
	together = share
	for i in 2:
		var hunter := Hunter.new()
		hunter.tile = _tile(PATROLS[i][0])
		hunter.next = hunter.tile
		hunters.append(hunter)


func _tile(c: Vector2i) -> int:
	return grid.at(c.x, c.y)


func position_of(index: int) -> Vector3:
	var hunter := hunters[index]
	return Level.center(grid, hunter.tile).lerp(Level.center(grid, hunter.next), hunter.progress)


func chasing() -> bool:
	return hunters.any(func(h): return h.mode == "chase")


func caught(prey: int, prey_next := -1) -> bool:
	for hunter in hunters:
		if hunter.tile == prey or (hunter.next == prey and hunter.tile == prey_next):
			return true
	return false


func advance(delta: float, prey: int, loud: bool, objectives: Array) -> void:
	events.clear()
	for i in 2:
		var hunter := hunters[i]
		hunter.clue_age += delta
		hunter.cooldown -= delta
		var sees: bool = grid.visible_cells(hunter.tile, sight).has(prey)
		if sees:
			if hunter.mode != "chase":
				events.append(["seen", i, prey])
			_learn(hunter, prey)
			hunter.mode = "chase"
		else:
			if hunter.mode == "chase":
				hunter.mode = "search"
			if loud and grid.distances(hunter.tile).get(prey, 99) <= HEARING:
				if hunter.clue_age > 1.0:
					events.append(["heard", i, prey])
				_learn(hunter, prey)
	_run_pulses(delta, prey)
	if together:
		_share()
	for i in 2:
		_steer(i, prey, objectives)
		_move(i, delta)


func _learn(hunter: Hunter, prey: int) -> void:
	if hunter.clue != prey:
		hunter.searched.clear()
	hunter.clue = prey
	hunter.clue_age = 0.0


func _share() -> void:
	var fresh := 0 if hunters[0].clue_age <= hunters[1].clue_age else 1
	var source := hunters[fresh]
	var other := hunters[1 - fresh]
	if source.clue == -1 or source.clue_age > CLUE_SECONDS or other.clue_age <= source.clue_age:
		return
	if other.clue_age > 1.5:
		events.append(["shared", 1 - fresh, source.clue])
	if other.clue != source.clue:
		other.searched.clear()
	other.clue = source.clue
	other.clue_age = source.clue_age


func _steer(index: int, prey: int, objectives: Array) -> void:
	var hunter := hunters[index]
	if hunter.mode == "chase":
		_aim(hunter, prey)
		return
	if hunter.clue == -1 or hunter.clue_age > CLUE_SECONDS:
		hunter.mode = "patrol"
		var stops: Array = (EXIT_PATROLS if alarm else PATROLS)[index]
		if hunter.tile == _tile(stops[hunter.waypoint]):
			hunter.waypoint = (hunter.waypoint + 1) % stops.size()
		_aim(hunter, _tile(stops[hunter.waypoint]))
		return
	if together and not _leads(index):
		hunter.mode = "cutoff"
		_aim(hunter, _intercept(hunter, objectives))
		return
	hunter.mode = "search"
	if hunter.tile == hunter.clue:
		hunter.searched[hunter.clue] = true
	if not hunter.searched.has(hunter.clue):
		_aim(hunter, hunter.clue)
		return
	if hunter.cooldown <= 0.0 and hunter.tile == hunter.next:
		_pulse(index, objectives)
	# Walk to the nearest corridor tile around the clue that has not been checked.
	hunter.searched[hunter.tile] = true
	if hunter.searched.has(hunter.target) or hunter.target == -1:
		var from_clue: Dictionary = grid.distances(hunter.clue)
		var reach: Dictionary = grid.distances(hunter.tile)
		var best := 99
		var choice := hunter.clue
		for tile in from_clue:
			if from_clue[tile] <= 5 and from_clue[tile] >= 2 and not hunter.searched.has(tile) and reach[tile] < best:
				best = reach[tile]
				choice = tile
		_aim(hunter, choice)


## The hunter in sight of the prey leads. Otherwise the one closer to the clue does.
func _leads(index: int) -> bool:
	var other := hunters[1 - index]
	if other.mode == "chase":
		return false
	var reach: Dictionary = grid.distances(hunters[index].clue)
	var mine: int = reach[hunters[index].tile]
	var theirs: int = reach[other.tile]
	return mine < theirs or (mine == theirs and index == 0)


## First tile on the prey's cheapest route that this hunter can reach before it.
func _intercept(hunter: Hunter, objectives: Array) -> int:
	var goal := -1
	var route: Array = []
	var cheapest := INF
	for option in objectives:
		var plan: Dictionary = grid.search(hunter.clue, option, "astar")
		if plan.found and plan.cost < cheapest:
			cheapest = plan.cost
			route = plan.path
			goal = option
	if goal == -1:
		return hunter.clue
	var reach: Dictionary = grid.distances(hunter.tile)
	for i in route.size():
		if reach[route[i]] / search_speed <= (i + 1) / PREY_PACE - hunter.clue_age:
			return route[i]
	return goal


func _aim(hunter: Hunter, target: int) -> void:
	if target != hunter.target:
		hunter.target = target
		hunter.path.clear()


func _move(index: int, delta: float) -> void:
	var hunter := hunters[index]
	var pace := chase_speed if hunter.mode == "chase" else patrol_speed if hunter.mode == "patrol" else search_speed
	var budget: float = delta * pace / (1.0 + 0.3 * (grid.terrain_cost(hunter.next) - 1))
	if hunter.next == hunter.tile:
		if hunter.tile == hunter.target:
			return
		if hunter.path.is_empty():
			hunter.path = grid.search(hunter.tile, hunter.target, algorithm).path
			if hunter.path.is_empty():
				return
		hunter.next = hunter.path.pop_front()
	hunter.progress += budget
	if hunter.progress >= 1.0:
		hunter.tile = hunter.next
		hunter.progress = 0.0


func _pulse(index: int, objectives: Array) -> void:
	var hunter := hunters[index]
	hunter.cooldown = PULSE_COOLDOWN
	var far := -1
	var reach: Dictionary = grid.distances(hunter.tile)
	for option in objectives:
		if far == -1 or reach[option] > reach[far]:
			far = option
	if far == -1:
		return
	var tiles: Array = Rules.scan_tiles(grid, hunter.tile, far, "bfs")
	pulses.append({"tiles": tiles, "age": 0.0, "owner": index, "hit": false})
	events.append(["pulse", index, tiles])


func _run_pulses(delta: float, prey: int) -> void:
	for pulse in pulses:
		pulse.age += delta
		if pulse.hit:
			continue
		var order: int = pulse.tiles.find(prey)
		if order != -1 and pulse.age >= order * PULSE_PACE and pulse.age <= order * PULSE_PACE + PULSE_HOLD:
			pulse.hit = true
			_learn(hunters[pulse.owner], prey)
			events.append(["pulse_hit", pulse.owner, prey])
	pulses = pulses.filter(func(p): return p.age < p.tiles.size() * PULSE_PACE + PULSE_HOLD)
