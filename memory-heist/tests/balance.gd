extends SceneTree
## Plays many rounds with a scripted guard to check balance.
## Limit it to one guard style to run several at once: -- scanner
## The bot scans toward noises and objectives, and runs at anything it sees.

const Grid = preload("res://scripts/grid.gd")
const Level = preload("res://scripts/level.gd")
const Thief = preload("res://scripts/thief.gd")
const Rules = preload("res://scripts/rules.gd")


var tuning := []


func _init() -> void:
	var chosen := OS.get_cmdline_user_args()
	# Optional tuning after the style: boost stamina pace slips, or only slips
	if chosen.size() == 5 or chosen.size() == 2:
		tuning = Array(chosen.slice(1)).map(func(v): return float(v))
		chosen = chosen.slice(0, 1)
	for skill in (chosen if not chosen.is_empty() else PackedStringArray(["camper", "chaser", "scanner"])):
		for algorithm in Level.THIEVES:
			var wins := 0
			var times := []
			var total := 0
			for start in Grid.new(Level.ROWS).find_all("T"):
				for seed_value in 20:
					seed(seed_value * 31 + start)
					var result := play(algorithm, start, skill)
					total += 1
					if result.caught:
						wins += 1
					times.append(result.time)
			times.sort()
			print("%-8s vs %-7s guard wins %3d%%  median %5.1fs  range %4.1f-%5.1f" % [skill, algorithm,
				roundi(100.0 * wins / total), times[times.size() / 2], times[0], times[-1]])
	quit()


func play(algorithm: String, start: int, skill: String) -> Dictionary:
	var grid := Grid.new(Level.ROWS)
	var thief := Thief.new(grid, start, algorithm)
	thief.set_skill(tuning if tuning.size() == 4 else Level.SKILLS[Level.THIEVES.find(algorithm)])
	if tuning.size() == 1:
		thief.slips = int(tuning[0])
	var guard: int = grid.find_all("G")[0]
	var next := guard
	var progress := 0.0
	var energy := Rules.ENERGY_MAX
	var goal: int = grid.find_all("K").pick_random()
	var known := false
	var time := 0.0
	var cooldown := randf() * 2.0
	var post := goal
	while time < 300.0:
		var delta := 1.0 / 30.0
		time += delta
		cooldown -= delta
		thief.advance(delta, guard)
		if thief.escaped:
			return {"caught": false, "time": time}
		if not thief.slipping and (guard == thief.tile or (next == thief.tile and guard == thief.next)):
			return {"caught": true, "time": time}
		known = grid.visible_cells(guard, Rules.GUARD_SIGHT).has(thief.tile) or thief.marked > 0.0
		if known:
			goal = thief.tile
		elif skill != "camper" and (thief.events.has("water") or thief.events.has("core") or thief.events.has("delivered")):
			goal = thief.tile
		elif guard == goal and skill != "camper":
			var places: Array = thief.goals()
			goal = places.pick_random()
		elif skill == "camper" and guard == goal:
			goal = post
		if skill == "scanner" and cooldown <= 0.0 and not known and energy > 35.0:
			cooldown = 1.8
			var spots: Array = thief.goals()
			var mind: String = ["bfs", "greedy", "astar"].pick_random()
			var scan := Rules.scan_tiles(grid, guard, spots.pick_random(), mind)
			energy -= Rules.scan_cost(scan.size())
			if scan.has(thief.tile):
				thief.mark()
				goal = thief.tile
		var sprint := known and energy > 1.0
		energy = clampf(energy + (-Rules.SPRINT_DRAIN if sprint else Rules.ENERGY_REGEN) * delta, 0.0, Rules.ENERGY_MAX)
		var pace := (Rules.SPRINT_SPEED if sprint else Rules.WALK_SPEED) / Level.TILE
		progress += pace * delta * Rules.terrain_pace(grid.terrain_cost(next))
		if progress >= 1.0:
			progress = 0.0
			guard = next
			var path: Array = grid.search(guard, goal, "astar").path
			if not path.is_empty():
				next = path[0]
	return {"caught": false, "time": time}
