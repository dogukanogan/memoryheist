extends SceneTree
## Same runs twice: shades hunting alone, then sharing clues. Three touches end a run.
## The prey plays the Remember mission with the thief's mind: three memories, one at a time,
## each back to the heart. Five algorithms and thirty-six start delays.
## Run one half with: -- alone   or   -- together

const Grid = preload("res://scripts/grid.gd")
const Level = preload("res://scripts/level.gd")
const Thief = preload("res://scripts/thief.gd")
const Squad = preload("res://scripts/squad.gd")


class Runner extends Thief:
	var order := 0
	var holding := false

	func goals() -> Array:
		return [Level.heart(grid) if holding else Level.memory_tile(grid, order)]

	func _arrive() -> bool:
		if tile != goals()[0]:
			return false
		scares = 0
		idle = 0.0
		if holding:
			order += 1
			if order == Level.MEMORIES.size():
				escaped = true
				return true
		holding = not holding
		if mode == "sneak":
			choose_target()
		return false


var grid := Grid.new(Level.ROWS)
var tuning := []


func _init() -> void:
	var chosen := OS.get_cmdline_user_args()
	# Optional tuning after the label: sight patrol search chase
	if chosen.size() == 5:
		tuning = Array(chosen.slice(1)).map(func(v): return float(v))
	for label in (chosen.slice(0, 1) if not chosen.is_empty() else PackedStringArray(["alone", "together"])):
		var won := 0
		var total := 0
		var touches := 0
		var minutes := 0.0
		for algorithm in Grid.ALGORITHMS:
			for delay in 24:
				var result := play(algorithm, delay * 1.3, label == "together")
				total += 1
				won += int(result.won)
				touches += result.touches
				minutes += result.time / 60.0
		print("%-9s finished %d of %d (%.0f%%), %.2f touches a minute, %.0f s a run" % [
			label, won, total, 100.0 * won / total, touches / minutes, minutes * 60.0 / total])
	quit()


func hunters(together: bool) -> Squad:
	var squad := Squad.new(grid, together)
	if tuning:
		squad.sight = int(tuning[0])
		squad.patrol_speed = tuning[1]
		squad.search_speed = tuning[2]
		squad.chase_speed = tuning[3]
	return squad


func play(algorithm: String, delay: float, together: bool) -> Dictionary:
	var start: int = Level.heart(grid)
	var prey := Runner.new(grid, start, algorithm)
	var squad := hunters(together)
	var time := -delay
	var delta := 1.0 / 30.0
	var touches := 0
	while time < 240.0:
		time += delta
		if time > 0.0:
			# The prey reacts to a shade it can see, or else the nearest one.
			var near := 0 if grid.manhattan(prey.tile, squad.hunters[0].tile) <= grid.manhattan(prey.tile, squad.hunters[1].tile) else 1
			if not prey.sees(squad.hunters[near].tile) and prey.sees(squad.hunters[1 - near].tile):
				near = 1 - near
			prey.advance(delta, squad.hunters[near].tile)
			if prey.escaped:
				return {"won": true, "time": time, "touches": touches}
		# Before the start the prey is absent, so the delay only shifts the patrol.
		squad.advance(delta, prey.tile if time > 0.0 else 0, prey.mode == "flee", prey.goals())
		for event in squad.events:
			if event[0] == "pulse_hit":
				prey.mark()
		if time > 0.0 and squad.caught(prey.tile, prey.next):
			touches += 1
			if touches == 3:
				break
			var order: int = prey.order
			prey = Runner.new(grid, start, algorithm)
			prey.order = order
			prey.choose_target()
			squad = hunters(together)
	return {"won": false, "time": time, "touches": touches}
