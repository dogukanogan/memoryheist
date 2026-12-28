extends SceneTree
## Same escapes twice: hunters working alone, then sharing clues.
## The prey is the thief AI, over five algorithms, three entries and twelve start delays.
## Run one half with: -- alone   or   -- together

const Grid = preload("res://scripts/grid.gd")
const Level = preload("res://scripts/level.gd")
const Thief = preload("res://scripts/thief.gd")
const Squad = preload("res://scripts/squad.gd")


var grid := Grid.new(Level.ROWS)
var tuning := []


func _init() -> void:
	var chosen := OS.get_cmdline_user_args()
	# Optional tuning after the label: sight patrol search chase
	if chosen.size() == 5:
		tuning = Array(chosen.slice(1)).map(func(v): return float(v))
	for label in (chosen.slice(0, 1) if not chosen.is_empty() else PackedStringArray(["alone", "together"])):
		var caught := 0
		var total := 0
		var times := []
		var gaps := []
		for algorithm in Grid.ALGORITHMS:
			for start in grid.find_all("T"):
				for delay in 12:
					var result := play(algorithm, start, delay * 1.7, label == "together")
					total += 1
					caught += int(result.caught)
					if result.caught:
						times.append(result.time)
					gaps.append_array(result.gaps)
		times.sort()
		gaps.sort()
		print("%-9s caught %d of %d (%.0f%%), median catch %.1f s, median time to see the prey again %.1f s (%d losses of sight)" % [
			label, caught, total, 100.0 * caught / total, times[times.size() / 2] if times else 0.0,
			gaps[gaps.size() / 2] if gaps else 0.0, gaps.size()])
	quit()


func play(algorithm: String, start: int, delay: float, together: bool) -> Dictionary:
	var prey := Thief.new(grid, start, algorithm)
	var squad := Squad.new(grid, together)
	if tuning:
		squad.sight = int(tuning[0])
		squad.patrol_speed = tuning[1]
		squad.search_speed = tuning[2]
		squad.chase_speed = tuning[3]
	var time := -delay
	var delta := 1.0 / 30.0
	var lost := -1.0
	var gaps := []
	while time < 240.0:
		time += delta
		if time > 0.0:
			# The prey reacts to a hunter it can see, or else the nearest one.
			var near := 0 if grid.manhattan(prey.tile, squad.hunters[0].tile) <= grid.manhattan(prey.tile, squad.hunters[1].tile) else 1
			if not prey.sees(squad.hunters[near].tile) and prey.sees(squad.hunters[1 - near].tile):
				near = 1 - near
			prey.advance(delta, squad.hunters[near].tile)
			if prey.escaped:
				return {"caught": false, "time": time, "gaps": gaps}
			squad.alarm = prey.carried >= Level.CORES_NEEDED
		var was := squad.chasing()
		squad.advance(delta, prey.tile if time > 0.0 else start, prey.mode == "flee", prey.exits if squad.alarm else prey.cores)
		if was and not squad.chasing():
			lost = time
		elif squad.chasing() and lost >= 0.0:
			gaps.append(time - lost)
			lost = -1.0
		for event in squad.events:
			if event[0] == "pulse_hit":
				prey.mark()
		if time > 0.0 and squad.caught(prey.tile, prey.next):
			return {"caught": true, "time": time, "gaps": gaps}
	return {"caught": false, "time": time, "gaps": gaps}
