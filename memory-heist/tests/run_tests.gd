extends SceneTree
## godot --headless --path . -s tests/run_tests.gd

const Grid = preload("res://scripts/grid.gd")
const Level = preload("res://scripts/level.gd")
const Thief = preload("res://scripts/thief.gd")
const Squad = preload("res://scripts/squad.gd")

var failures := 0
var checks := 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL  ", label)


func ints(values: Array) -> Array:
	return values.map(func(v): return int(v))


func _init() -> void:
	test_golden()
	test_level()
	test_thief()
	test_squad()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func test_golden() -> void:
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/golden.json"))
	check(cases.size() == 205, "golden file has 205 searches")
	for i in cases.size():
		var c: Dictionary = cases[i]
		var r: Dictionary = Grid.new(c.rows).search(int(c.start), int(c.goal), c.algorithm)
		var frontier: Array = r.frontier.keys()
		frontier.sort()
		var label := "golden %d %s" % [i, c.algorithm]
		check(r.found == c.found and r.cost == int(c.cost), label + " result")
		check(Array(r.path) == ints(c.path), label + " path")
		check(Array(r.expanded) == ints(c.expanded), label + " expansion order")
		check(frontier == ints(c.frontier), label + " frontier")


func test_level() -> void:
	var grid := Grid.new(Level.ROWS)
	check(grid.find_all("K").size() == 3, "three memories")
	check(grid.find_all("X").size() == 2, "two rifts")
	for order in Level.MEMORIES.size():
		var spot: int = Level.memory_tile(grid, order)
		check(grid.tiles[spot] == "K", "memory %d lies on a K tile" % order)
		check(Level.memory_at(grid, spot) == Level.MEMORIES[order], "memory %d is found by its tile" % order)
		check(order == 0 or Level.MEMORIES[order].age > Level.MEMORIES[order - 1].age, "memories are in order of age")
	var reach := grid.distances(grid.find_all("G")[0])
	for index in grid.tiles.length():
		if not grid.is_wall(index):
			check(reach.has(index), "tile %s is reachable" % grid.cell(index))
	# Two routes to every objective, so no single tile can be camped.
	for core in grid.find_all("K") + grid.find_all("X"):
		var ways := 0
		for direction in Grid.DIRECTIONS:
			if grid.step(core, direction) != -1:
				ways += 1
		check(ways >= 2, "objective %s has two ways in (has %d)" % [grid.cell(core), ways])


func test_thief() -> void:
	var grid := Grid.new(Level.ROWS)
	var far: int = grid.at(23, 15)
	for algorithm in Grid.ALGORITHMS:
		for start in grid.find_all("T"):
			var thief := Thief.new(grid, start, algorithm)
			var time := 0.0
			var last := start
			while not thief.escaped and time < 240.0:
				thief.advance(1.0 / 60.0, grid.at(12, 8))
				time += 1.0 / 60.0
				check(not grid.is_wall(thief.tile), "thief stays out of walls")
				check(grid.manhattan(last, thief.tile) <= 1, "thief moves one tile at a time")
				last = thief.tile
			check(thief.escaped and thief.delivered == Level.LOSSES, "%s thief from %s beats an idle guard" % [algorithm, grid.cell(start)])
	for i in range(1, Level.SKILLS.size()):
		check(Level.SKILLS[i][0] >= Level.SKILLS[i - 1][0], "round %d is not easier than the one before" % (i + 1))
	for i in Level.SKILLS.size():
		var fast := Thief.new(grid, grid.find_all("T")[0], Level.THIEVES[i])
		fast.set_skill(Level.SKILLS[i])
		for tick in 60 * 240:
			fast.advance(1.0 / 60.0, grid.at(12, 8))
			if fast.escaped:
				break
		check(fast.escaped, "round %d shade beats an idle guard" % (i + 1))
	# Cornered: passes through a wall, lands on open floor, and only as often as allowed.
	var ghost := Thief.new(grid, grid.at(7, 5), "bfs")
	ghost.set_skill([1.0, 5.0, 2.5, 1])
	var slips := 0
	for tick in 60 * 60:
		var hunter: int = grid.at(8, 5)
		for direction in Grid.DIRECTIONS:
			if grid.step(ghost.tile, direction) != -1:
				hunter = grid.step(ghost.tile, direction)
		var from := ghost.tile
		ghost.advance(1.0 / 60.0, hunter)
		slips += int(ghost.events.has("slip"))
		if ghost.events.has("slip"):
			check(grid.manhattan(from, ghost.next) == 2 and not grid.is_wall(ghost.next), "a slip crosses one wall")
		check(not grid.is_wall(ghost.tile), "a slip never ends inside a wall")
	check(slips == 1 and ghost.slips == 0, "one slip allowed, one slip used (%d)" % slips)
	# Sees the guard down a corridor, not through a wall.
	var watcher := Thief.new(grid, grid.at(7, 5), "bfs")
	check(watcher.sees(grid.at(11, 5)), "sees along a corridor")
	check(not watcher.sees(grid.at(23, 5)), "walls block sight")
	watcher.advance(0.01, grid.at(11, 5))
	check(watcher.mode == "flee" and watcher.events.has("spotted"), "flees when it sees the guard")
	var before: int = grid.distances(grid.at(11, 5))[watcher.tile]
	for i in 90:
		watcher.advance(1.0 / 60.0, grid.at(11, 5))
	check(grid.distances(grid.at(11, 5))[watcher.tile] > before, "flight increases distance")
	check(not watcher.sees(grid.at(11, 5)), "flight breaks line of sight")
	for i in 300:
		watcher.advance(1.0 / 60.0, far)
	check(watcher.mode == "sneak", "returns to work after hiding")
	var normal := watcher.speed()
	watcher.mark()
	check(watcher.speed() < normal, "a scan slows the thief")


func test_squad() -> void:
	var grid := Grid.new(Level.ROWS)
	for route in Squad.PATROLS:
		for stop in route:
			check(not grid.is_wall(grid.at(stop.x, stop.y)), "patrol stop %s is open floor" % stop)
	var goals: Array = grid.find_all("K")
	var hidden: int = grid.at(1, 15)
	for together in [false, true]:
		var squad := Squad.new(grid, together)
		squad.hunters[0].tile = grid.at(11, 5)
		squad.hunters[0].next = squad.hunters[0].tile
		var prey: int = grid.at(7, 5)
		squad.advance(0.01, prey, false, goals)
		check(squad.hunters[0].mode == "chase", "hunter in line of sight chases")
		check((squad.hunters[1].clue == prey) == together, "clue is shared only when working together")
		check((squad.hunters[1].mode == "cutoff") == together, "second hunter cuts off only when working together")
		check(squad.events.any(func(e): return e[0] == "shared") == together, "sharing is announced")
		squad.advance(0.01, hidden, false, goals)
		check(squad.hunters[0].mode == "search" and squad.hunters[0].target == prey, "goes to the last sighting, not the real position")
		var pulsed := false
		for i in 60 * 30:
			squad.advance(1.0 / 60.0, hidden, false, [grid.at(7, 13)])
			pulsed = pulsed or squad.events.any(func(e): return e[0] == "pulse")
			for h in squad.hunters:
				check(not grid.is_wall(h.tile) and grid.manhattan(h.tile, h.next) <= 1, "hunter stays on the grid")
		check(pulsed, "searching hunter sends a pulse")
	# Hears running nearby but not walking.
	var quiet := Squad.new(grid, false)
	quiet.hunters[0].tile = grid.at(11, 5)
	quiet.hunters[0].next = quiet.hunters[0].tile
	var near: int = grid.at(12, 8)
	quiet.advance(0.01, near, false, goals)
	check(quiet.hunters[0].clue == -1, "walking is silent")
	quiet.advance(0.01, near, true, goals)
	check(quiet.hunters[0].clue == near, "running is heard")
