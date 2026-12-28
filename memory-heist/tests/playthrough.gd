extends SceneTree
## A bot plays the real game through its inputs.
## godot --headless --path . -s tests/playthrough.gd -- protect   training, then all four shades
## godot --headless --path . -s tests/playthrough.gd -- recall [alone|together]    ten runs, by default half with teamwork

const LIMIT := 1500.0
const RUNS := 10

var game
var which := "protect"
var side := ""
var clock := 0.0
var rounds := 0
var stuck := 0.0
var last := Vector3.ZERO
var saw_training := false
var saw_ending := false
var wins := {true: 0, false: 0}
var left := []
var shared := 0
var seen := 0
var step := -1
var ended := false


func _initialize() -> void:
	var chosen := OS.get_cmdline_user_args()
	if not chosen.is_empty():
		which = chosen[0]
	if chosen.size() > 1:
		side = chosen[1]
	Engine.time_scale = 12.0
	Engine.physics_ticks_per_second = 720
	Engine.max_physics_steps_per_frame = 60
	game = load("res://main.tscn").instantiate()
	game.set_meta("scripted", true)
	root.add_child(game)
	physics_frame.connect(drive)


func finish(ok: bool, note: String) -> void:
	ended = true
	print(("PASS  " if ok else "FAIL  ") + note)
	quit(0 if ok else 1)


func drive() -> void:
	if ended or not game.is_node_ready():
		return
	clock += 1.0 / 60.0
	if clock > LIMIT:
		finish(false, "ran out of time")
		return
	if game.state == game.TITLE:
		game.teamwork = side != "alone"
		game.play_mode(which)
		return
	if game.state == game.STORY:
		saw_ending = saw_ending or game.story.scene == "ending"
		return
	if game.state != game.PLAY:
		between_rounds()
		return
	if which == "recall":
		for event in game.squad.events:
			shared += int(event[0] == "shared")
			seen += int(event[0] == "seen")
	var here: int = game.player_tile()
	if game.grid.is_wall(here):
		finish(false, "player inside a wall")
		return
	if game.lesson > 0:
		saw_training = true
		if game.lesson == 1:
			game._turned = 999.0
		elif game.lesson == 2 and game._lesson_scans == 0:
			game.energy = 100.0
			game.scan()
		elif game.lesson == 3 and game._lesson_scans == 0:
			game.choose("greedy")
			game.energy = 100.0
			game.scan()
	if which == "protect":
		walk(here, game.thief.tile, game.thief.world_position(), {})
	else:
		recall(here)
	if game.lesson > 0 and game.lesson < 4:
		stuck = 0.0
		return
	stuck = stuck + 1.0 / 60.0 if game.player.position.distance_to(last) < 0.004 else 0.0
	last = game.player.position
	if stuck > 6.0:
		finish(false, "player stuck at %s" % game.grid.cell(here))


func between_rounds() -> void:
	rounds += 1
	stuck = 0.0
	step = -1
	if which == "protect":
		print("round %d %s after %.0f s" % [game.round_index + 1, "escaped" if game.state == game.ESCAPED else "caught", game.time])
		if game.state == game.COMPLETE:
			finish(saw_training, "training and four shades done")
			return
	else:
		print("run %d  %.0f s  clarity %d" % [rounds, game.time, game.clarity])
		if game.state == game.COMPLETE:
			wins[game.teamwork] += 1
			left.append(game.clarity)
		if rounds == RUNS:
			finish(wins[true] + wins[false] > 0 and saw_ending, "finished %d of %d runs (%d with teamwork, %d without), clarity left %s, seen %d times, %d messages" % [
				wins[true] + wins[false], RUNS, wins[true], wins[false], left, seen, shared])
			return
		game.teamwork = rounds % 2 == 0 if side == "" else side == "together"
		game.hunter_algorithm = ["astar", "bfs", "ucs", "greedy", "dfs"][(rounds / 2) % 5]
	game.advance_screen()


func walk(here: int, goal: int, fallback: Vector3, danger: Dictionary) -> void:
	var route: Array = game.grid.search(here, goal, "astar", danger).path
	var spot: Vector3 = fallback
	if not route.is_empty() and (route.size() > 1 or which == "recall"):
		# Hold a chosen step until it is reached, so the bot does not dither on a border.
		if step == -1 or here == step or game.grid.manhattan(here, step) != 1:
			step = route[0]
		spot = game.Level.center(game.grid, step)
	var heading: Vector3 = spot - game.player.position
	game.yaw = atan2(-heading.x, -heading.z)
	Input.action_press("forward")
	if which == "protect" and route.size() < 9 or which == "recall" and game.squad.chasing():
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")


func recall(here: int) -> void:
	var goals: Array = [game.Level.heart(game.grid) if game.carrying else game.Level.memory_tile(game.grid, game.placed)]
	var danger := {}
	for hunter in game.squad.hunters:
		var spread: Dictionary = game.grid.distances(hunter.tile)
		for tile in spread:
			if spread[tile] < 8:
				danger[tile] = danger.get(tile, 0) + (8 - spread[tile]) * 6
	var best := INF
	var goal := here
	for option in goals:
		var plan: Dictionary = game.grid.search(here, option, "astar", danger)
		var cost: float = plan.cost
		for tile in plan.path:
			cost += danger.get(tile, 0)
		if cost < best:
			best = cost
			goal = option
	walk(here, goal, game.Level.center(game.grid, goal), danger)
