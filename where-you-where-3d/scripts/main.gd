extends Node3D
## Runs both modes. Guard: search algorithms are your eyes. Escape: two hunters use them on you.

const Grid = preload("res://scripts/grid.gd")
const Level = preload("res://scripts/level.gd")
const Rules = preload("res://scripts/rules.gd")
const Thief = preload("res://scripts/thief.gd")
const World = preload("res://scripts/world.gd")
const Actor = preload("res://scripts/actor.gd")
const Hud = preload("res://scripts/hud.gd")
const Squad = preload("res://scripts/squad.gd")
const Sound = preload("res://scripts/sound.gd")

const ENTRIES := [2, 0, 2, 0]
const PROFILE := {
	"greedy": "Greedy goes for whatever looks closest on the map, so it keeps running into corners.",
	"dfs": "DFS commits to a corridor and wanders. Hard to predict, slow to arrive.",
	"bfs": "BFS counts steps and ignores terrain, so it splashes straight through water.",
	"astar": "A* weighs terrain and remembers where it last saw you. It goes around both.",
}
const CROSS_HEIGHT := 0.34
const LESSONS := [
	"1 / 4    Move the mouse. The ring on the floor is your mark.",
	"2 / 4    Click. The lit tiles are where BFS looks for the mark, in order.",
	"3 / 4    Press 3 for Greedy and click again. Same mark, different search.",
	"4 / 4    The pink figure is a thief. Walk with WASD, hold Shift, run into him.",
]
const HUNTER_COLORS := [Color(0.70, 0.36, 1.0), Color(1.0, 0.50, 0.16)]
const HUNTER_STATES := {"patrol": "PATROL", "chase": "CHASE", "search": "LAST SEEN", "cutoff": "CUT OFF"}
const PLAN_DRAIN := 12.0
const RUNNER_WALK := 4.2
const RUNNER_SPRINT := 6.6

enum { TITLE, PLAY, PAUSED, CAUGHT, ESCAPED, COMPLETE }

var grid
var world
var thief
var hud
var sound
var state := TITLE
var round_index := 0
var mode := "guard"
var squad
var teamwork := true
var hunter_algorithm := "astar"
var hunter_models: Array = []
var cores_left: Array = []
var bag := 0
var slowed := 0.0
## Training step, 0 when the real round is on.
var lesson := 0
var trained := false
## Presenter mode: the plan view costs no energy.
var presenter := false
var planning := false
var _plan_blend := 0.0
var _plan_lines: Array = []
var _plan_clock := 0.0
var _turned := 0.0
var _lesson_scans := 0
var _guide_time := 0.0
var time := 0.0
var total_time := 0.0
var energy := Rules.ENERGY_MAX
var algorithm := "bfs"
var guard: CharacterBody3D
var guard_model
var thief_model
var camera: Camera3D
var yaw := 0.0
var pitch := 0.42
var aim_tile := -1
var _marker: MeshInstance3D
var _marker_material: StandardMaterial3D
var _show_clock := 0.0
var _orbit := 0.0
var _shake := 0.0
var _danger := 0.0
var _thief_was_visible := false
var _exhausted := false
var _arrest_side := Vector3.BACK


func _ready() -> void:
	_bind_keys()
	grid = Grid.new(Level.ROWS)
	sound = Sound.new()
	add_child(sound)
	camera = Camera3D.new()
	camera.fov = 58.0
	camera.far = 160.0
	add_child(camera)
	_build_guard()
	_marker_material = World.paint(Color.WHITE, 2.0)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.92
	ring.outer_radius = 1.02
	_marker = World.part(self, ring, Vector3.ZERO, _marker_material)
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hud = Hud.new()
	add_child(hud)
	_load_round()
	show_title()


func _bind_keys() -> void:
	var keys := {
		"forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT], "restart": [KEY_R], "confirm": [KEY_ENTER, KEY_KP_ENTER], "pause": [KEY_ESCAPE, KEY_P],
		"plan": [KEY_TAB], "team": [KEY_T], "menu": [KEY_M], "presenter": [KEY_F1],
		"scan": [KEY_SPACE], "previous": [KEY_Q], "following": [KEY_E],
		"pick_1": [KEY_1], "pick_2": [KEY_2], "pick_3": [KEY_3], "pick_4": [KEY_4], "pick_5": [KEY_5],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in keys[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
	for pair in [["scan", MOUSE_BUTTON_LEFT], ["previous", MOUSE_BUTTON_WHEEL_UP], ["following", MOUSE_BUTTON_WHEEL_DOWN]]:
		var event := InputEventMouseButton.new()
		event.button_index = pair[1]
		InputMap.action_add_event(pair[0], event)


func _build_guard() -> void:
	guard = CharacterBody3D.new()
	guard.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CapsuleShape3D.new()
	shape.radius = 0.55
	shape.height = 1.9
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 1.0
	guard.add_child(collider)
	add_child(guard)


func _load_round() -> void:
	if world:
		world.queue_free()
		guard_model.queue_free()
		if thief_model:
			thief_model.queue_free()
			thief_model = null
		for model in hunter_models:
			model.queue_free()
		hunter_models.clear()
		_plan_lines.clear()
	world = World.new()
	add_child(world)
	world.setup(grid)
	guard_model = Actor.new()
	guard.add_child(guard_model)
	if mode == "guard":
		guard_model.build_guard()
		thief = Thief.new(grid, grid.find_all("T")[ENTRIES[round_index]], Level.THIEVES[round_index])
		thief_model = Actor.new()
		add_child(thief_model)
		thief_model.build_thief()
		thief_model.position = thief.world_position()
		guard.position = Level.center(grid, grid.find_all("G")[0])
	else:
		guard_model.build_thief(true)
		guard.position = Level.center(grid, grid.at(1, 15))
		squad = Squad.new(grid, teamwork)
		squad.algorithm = hunter_algorithm
		for i in 2:
			var model := Actor.new()
			add_child(model)
			model.build_guard(HUNTER_COLORS[i], true)
			model.position = squad.position_of(i)
			hunter_models.append(model)
	cores_left = grid.find_all("K")
	bag = 0
	slowed = 0.0
	planning = false
	_plan_blend = 0.0
	yaw = 0.0
	pitch = 0.42
	energy = Rules.ENERGY_MAX
	time = 0.0
	_exhausted = false
	_thief_was_visible = false


func show_title() -> void:
	state = TITLE
	mode = "guard"
	guard.hide()
	if thief_model:
		thief_model.hide()
	for model in hunter_models:
		model.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_marker.hide()
	hud.panel("ARTIFICIAL INTELLIGENCE IN GAME PROGRAMMING", "WHERE YOU\nWHERE",
		"One dark vault, played from both sides.\n\n1    GUARD.  Hunt a thief. You see only what your search algorithm reaches.\n2    ESCAPE.  Steal two cores while two hunters talk to each other.",
		"Press 1 or 2", Hud.INFO.astar.color)


func start_round() -> void:
	_load_round()
	state = PLAY
	lesson = 0
	guard.show()
	_marker.visible = mode == "guard"
	hud.hide_panel()
	hud.guide("")
	hud.side("")
	if mode == "guard":
		hud.select(algorithm)
		if trained or round_index > 0:
			hud.toast("Thief %d is inside. Protect the cores." % (round_index + 1))
		else:
			_begin_training()
	else:
		yaw = -PI / 4
		pitch = 0.85
		_show_hunter_algorithm()
		hud.guide("Take two cores, then reach a green exit. Stay out of the coloured light.")
		_guide_time = 7.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_place_camera(1.0)


func choose(id: String) -> void:
	if id == (algorithm if mode == "guard" else hunter_algorithm):
		return
	if mode == "escape":
		hunter_algorithm = id
		squad.algorithm = id
		for hunter in squad.hunters:
			hunter.path.clear()
		_show_hunter_algorithm()
		return
	algorithm = id
	hud.select(id)
	sound.play("tick", 0.8 + 0.12 * Hud.ORDER.find(id))


func _unhandled_input(event: InputEvent) -> void:
	if state == PLAY:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			yaw -= event.relative.x * 0.0030
			_turned += absf(event.relative.x) + absf(event.relative.y)
			pitch = clampf(pitch + event.relative.y * 0.0024, 0.24, 1.12)
		elif event.is_action_pressed("scan"):
			scan()
		elif event.is_action_pressed("pause"):
			set_paused(true)
		elif event.is_action_pressed("restart"):
			start_round()
		elif event.is_action_pressed("previous") or event.is_action_pressed("following"):
			var offset := 1 if event.is_action_pressed("following") else -1
			var current := algorithm if mode == "guard" else hunter_algorithm
			choose(Hud.ORDER[posmod(Hud.ORDER.find(current) + offset, 5)])
		elif event.is_action_pressed("team") and mode == "escape":
			teamwork = not teamwork
			start_round()
			hud.toast("Teamwork %s. Same start, same map." % ("on" if teamwork else "off"))
		elif event.is_action_pressed("presenter"):
			presenter = not presenter
			hud.toast("Presenter mode %s" % ("on: plan view is free" if presenter else "off"))
		elif event.is_action_pressed("confirm") and lesson > 0:
			_end_training()
		else:
			for i in 5:
				if event.is_action_pressed("pick_%d" % (i + 1)):
					choose(Hud.ORDER[i])
	elif state == TITLE:
		if event.is_action_pressed("pick_1") or event.is_action_pressed("confirm"):
			play_mode("guard")
		elif event.is_action_pressed("pick_2"):
			play_mode("escape")
	elif event.is_action_pressed("menu"):
		mode = "guard"
		round_index = 0
		total_time = 0.0
		_load_round()
		show_title()
	elif event.is_action_pressed("confirm") or (state == PAUSED and event.is_action_pressed("pause")):
		advance_screen()


func play_mode(which: String) -> void:
	mode = which
	round_index = 0
	total_time = 0.0
	start_round()


func _show_hunter_algorithm() -> void:
	hud.select(hunter_algorithm, "Both hunters plan their routes with %s. Press 1-5 to change it." % Hud.INFO[hunter_algorithm].name)


## A standing thief and four short tasks, before the first real round.
func _begin_training() -> void:
	lesson = 1
	_turned = 0.0
	_lesson_scans = 0
	thief.tile = grid.at(8, 5)
	thief.next = thief.tile
	thief.path.clear()
	thief_model.position = thief.world_position()
	hud.guide(LESSONS[0])


func _next_lesson() -> void:
	lesson += 1
	sound.play("hit", 1.2, -6.0)
	hud.guide(LESSONS[lesson - 1])


func _end_training() -> void:
	trained = true
	start_round()


func _train() -> void:
	if lesson == 1 and _turned > 260.0:
		_next_lesson()
	elif lesson == 2 and _lesson_scans > 0:
		_next_lesson()
		_lesson_scans = 0
	elif lesson == 3 and _lesson_scans > 0 and algorithm == "greedy":
		_next_lesson()
	if lesson == 4:
		thief.marked = 1.0


func advance_screen() -> void:
	match state:
		TITLE, ESCAPED:
			start_round()
		PAUSED:
			set_paused(false)
		CAUGHT:
			if mode == "guard":
				round_index += 1
			start_round()
		COMPLETE:
			round_index = 0
			total_time = 0.0
			start_round()


func set_paused(on: bool) -> void:
	if on and state == PLAY:
		state = PAUSED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.panel("SHIFT ON HOLD", "PAUSED", "Mouse  aim      Click  scan      1-5  algorithm\nWASD  move      Shift  sprint      R  restart the round\nTab  show the AI's plan","Press Enter to continue, M for the menu", Hud.INFO.astar.color)
	elif not on and state == PAUSED:
		state = PLAY
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		hud.hide_panel()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == PLAY and not has_meta("scripted"):
		set_paused(true)


func guard_tile() -> int:
	return Level.tile_at(grid, guard.position)


func scan() -> void:
	if state != PLAY or mode != "guard" or aim_tile == -1:
		return
	var result: Dictionary = grid.search(guard_tile(), aim_tile, algorithm)
	var tiles: Array = Rules.scan_tiles(grid, guard_tile(), aim_tile, algorithm)
	var cost: float = Rules.scan_cost(tiles.size())
	if energy < cost:
		sound.play("denied")
		hud.toast("Not enough energy", Color(1.0, 0.45, 0.36))
		return
	energy -= cost
	sound.play("scan", 0.85 + 0.1 * Hud.ORDER.find(algorithm))
	world.play_scan(tiles, Hud.INFO[algorithm].color, 0.026, func(_tile, order):
		if order % 3 == 0:
			sound.play("tick", 0.7 + order * 0.035, -14.0))
	_lesson_scans += 1
	_show_result(tiles, result)


## After the wave: the route if the search reached the mark within its budget.
func _show_result(tiles: Array, result: Dictionary) -> void:
	var name_: String = Hud.INFO[algorithm].name
	var color: Color = Hud.INFO[algorithm].color
	var points := [Level.center(grid, guard_tile())]
	for tile in result.path:
		points.append(Level.center(grid, tile))
	var place = world
	var goal := aim_tile
	await get_tree().create_timer(tiles.size() * 0.026 + 0.15).timeout
	if state != PLAY or not is_instance_valid(place) or place != world:
		return
	if not result.found or not tiles.has(goal):
		if thief.marked <= 0.0:
			hud.toast("%s used its 25 tiles before reaching the mark" % name_, Color(0.72, 0.80, 0.88))
		return
	# Solid where the floor is in view, faint where a wall hides it.
	var bright := color.lerp(Color.WHITE, 0.55)
	for line in [world.ribbon(points, bright, 0.34, false), world.ribbon(points, Color(bright, 0.16))]:
		var fade: Tween = line.create_tween()
		fade.tween_interval(1.8)
		fade.tween_callback(line.queue_free)
	if thief.marked <= 0.0:
		hud.toast("%s route: %d steps, cost %d" % [name_, result.path.size(), result.cost], color.lerp(Color.WHITE, 0.35))


func _physics_process(delta: float) -> void:
	if state != PLAY:
		return
	time += delta
	var wish := Input.get_vector("left", "right", "forward", "back")
	var direction := Vector3(wish.x, 0, wish.y).rotated(Vector3.UP, yaw)
	# Running dry locks sprint until some energy is back.
	if energy <= 0.5:
		_exhausted = true
	elif energy > 18.0:
		_exhausted = false
	var sprint := Input.is_action_pressed("sprint") and wish.length() > 0.1 and not _exhausted
	energy = clampf(energy + (-Rules.SPRINT_DRAIN if sprint else Rules.ENERGY_REGEN) * delta, 0.0, Rules.ENERGY_MAX)
	planning = Input.is_action_pressed("plan") and (presenter or energy > 1.0)
	if planning and not presenter:
		energy = maxf(0.0, energy - (PLAN_DRAIN + Rules.ENERGY_REGEN) * delta)
	slowed = maxf(0.0, slowed - delta)
	var walk := Rules.WALK_SPEED if mode == "guard" else RUNNER_WALK
	var run := Rules.SPRINT_SPEED if mode == "guard" else RUNNER_SPRINT
	var pace := (run if sprint else walk) * (0.72 if slowed > 0.0 else 1.0) * Rules.terrain_pace(grid.terrain_cost(guard_tile()))
	guard.velocity = guard.velocity.lerp(direction * pace, 1.0 - exp(-delta * 14.0))
	guard.move_and_slide()
	guard.position.y = 0.0
	guard_model.face(guard.velocity if guard.velocity.length() > 0.4 else Vector3.ZERO, delta)
	if guard_model.animate(guard.velocity.length(), delta):
		sound.play("step", randf_range(0.9, 1.1), -13.0)

	var here := guard_tile()
	if mode == "escape":
		_step_escape(delta, here, sprint)
		return
	if lesson > 0:
		time = 0.0
		_train()
	else:
		thief.advance(delta, here)
		_react_to_thief()
	if state != PLAY:
		return
	if lesson == 0 and world.scan_level(thief.tile) > 0.3 and thief.marked <= 0.0:
		thief.mark()
		sound.play("hit")
		world.ripple(thief.world_position(), Hud.INFO[algorithm].color, 7.0)
		hud.toast("Contact", Hud.INFO[algorithm].color)
	var gap: float = guard.position.distance_to(thief.world_position())
	if gap < 1.45 and grid.visible_cells(here, 1).has(thief.tile):
		if lesson == 4:
			sound.play("caught", 1.0, -4.0)
			_end_training()
			hud.toast("Training done. The real thief is inside now.")
		elif lesson == 0:
			_finish(true)


func _step_escape(delta: float, here: int, sprint: bool) -> void:
	squad.advance(delta, here, sprint and guard.velocity.length() > 4.5, cores_left if bag < Level.CORES_NEEDED else grid.find_all("X"))
	for event in squad.events:
		var spot: Vector3 = squad.position_of(event[1])
		match event[0]:
			"seen":
				sound.play("spotted", 1.0, -4.0)
				hud.toast("Hunter %d sees you" % (event[1] + 1), HUNTER_COLORS[event[1]])
			"heard":
				world.ripple(guard.position, Color(1.0, 0.75, 0.4), 11.0)
				hud.toast("Hunter %d heard you running" % (event[1] + 1), HUNTER_COLORS[event[1]])
			"shared":
				sound.play("hit", 0.7, -12.0)
				world.ripple(spot, HUNTER_COLORS[event[1]], 7.0)
				hud.toast("Hunter %d got the message and is cutting you off" % (event[1] + 1), HUNTER_COLORS[event[1]])
			"pulse":
				sound.play_at("scan", spot, 2.0)
				world.play_scan(event[2], HUNTER_COLORS[event[1]], Squad.PULSE_PACE, Callable())
			"pulse_hit":
				slowed = 2.0
				_shake = 0.3
				sound.play("denied")
				hud.toast("The pulse found you", Color(1.0, 0.45, 0.36))
	if cores_left.has(here) and bag < Level.CORES_NEEDED:
		cores_left.erase(here)
		bag += 1
		world.take_core(here)
		guard_model.carry(bag)
		world.ripple(guard.position, Color(1.0, 0.72, 0.3), 14.0)
		sound.play("hit")
		if bag >= Level.CORES_NEEDED:
			squad.alarm = true
			world.open_gates()
			sound.play("stolen")
			hud.toast("Both exits are open. Get out!", Color(0.4, 1.0, 0.65))
		else:
			hud.toast("One core in the bag. One more.")
	elif bag >= Level.CORES_NEEDED and grid.find_all("X").has(here):
		_finish_escape(true)
		return
	for i in 2:
		if guard.position.distance_to(squad.position_of(i)) < 1.35 and grid.visible_cells(here, 1).has(squad.hunters[i].tile):
			_finish_escape(false)
			return


func _finish_escape(won: bool) -> void:
	state = COMPLETE if won else CAUGHT
	_shake = 0.6
	_orbit = yaw
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sound.play("caught" if won else "escaped")
	hud.panel("TEAMWORK %s  /  HUNTERS ON %s" % ["ON" if teamwork else "OFF", Hud.INFO[hunter_algorithm].name.to_upper()],
		"YOU GOT\nOUT" if won else "CAUGHT", "%s, with %d of 2 cores in the bag." % [_clock_text(time), bag],
		"Press Enter to play again, M for the menu", Hud.INFO.ucs.color if won else Color(1.0, 0.42, 0.36))


func _draw_hunters(delta: float) -> void:
	world.torches.clear()
	var text := "[b]Teamwork %s[/b]  [color=#9fb4c8](T)[/color]" % ("ON" if teamwork else "OFF")
	for i in 2:
		var hunter = squad.hunters[i]
		var model = hunter_models[i]
		var spot: Vector3 = squad.position_of(i)
		var travel: Vector3 = spot - model.position
		model.visible = true
		model.position = spot
		model.face(travel, delta)
		if model.animate(minf(travel.length() / maxf(delta, 0.0001), 8.0), delta) and state == PLAY:
			sound.play_at("step", spot, 2.0)
		model.highlight(0.75 * _plan_blend)
		var glow: Color = (Color(1.0, 0.10, 0.12) if hunter.mode == "chase" else HUNTER_COLORS[i]).srgb_to_linear() * 0.55
		for tile in grid.visible_cells(hunter.tile, squad.sight):
			world.torches[tile] = world.torches.get(tile, Color.BLACK) + glow
		text += "\n[color=#%s]Hunter %d[/color]  %s" % [HUNTER_COLORS[i].to_html(false), i + 1, HUNTER_STATES[hunter.mode]]
	hud.side(text)
	var closest := minf(guard.position.distance_to(squad.position_of(0)), guard.position.distance_to(squad.position_of(1)))
	var goal := 1.0 if squad.chasing() else clampf(1.0 - closest / 18.0, 0.0, 0.6)
	_danger = move_toward(_danger, goal if state == PLAY else 0.0, delta * 1.6)


## Hold Tab: rise above the vault and draw what the AI intends to do.
func _draw_plan(delta: float) -> void:
	_plan_blend = move_toward(_plan_blend, 1.0 if planning and state == PLAY else 0.0, delta * 2.6)
	_plan_clock -= delta
	if _plan_clock > 0.0:
		return
	_plan_clock = 0.08
	for line in _plan_lines:
		line.queue_free()
	_plan_lines.clear()
	if _plan_blend <= 0.0:
		return
	if mode == "escape":
		for i in 2:
			var hunter = squad.hunters[i]
			_plan_route(squad.position_of(i), [hunter.next] + hunter.path, HUNTER_COLORS[i])
	elif lesson == 0:
		_plan_route(thief.world_position(), [thief.next] + thief.path, Color(1.0, 0.25, 0.52))


func _plan_route(from: Vector3, tiles: Array, color: Color) -> void:
	var points := [from]
	for tile in tiles:
		points.append(Level.center(grid, tile))
	_plan_lines.append(world.ribbon(points, color, 0.42))
	var end: Vector3 = points.back()
	var square := []
	for corner in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(-1, 0, -1)]:
		square.append(end + corner)
	_plan_lines.append(world.ribbon(square, color, 0.22))


func _react_to_thief() -> void:
	var spot: Vector3 = thief.world_position()
	for event in thief.events:
		match event:
			"water":
				sound.play_at("splash", spot, 2.0)
				world.ripple(spot, Color(0.35, 0.80, 1.0))
			"mud":
				sound.play_at("splash", spot, -8.0, 0.6)
				world.ripple(spot, Color(0.9, 0.6, 0.35), 5.0)
			"spotted":
				if _thief_was_visible:
					sound.play("spotted", 1.0, -4.0)
			"core":
				world.take_core(thief.tile)
				thief_model.carry(thief.carried)
				world.ripple(spot, Color(1.0, 0.25, 0.18), 16.0)
				sound.play("stolen")
				_shake = 0.5
				if thief.carried >= Level.CORES_NEEDED:
					world.open_gates()
					hud.toast("Two cores gone. Both exits are open!", Color(1.0, 0.42, 0.34))
				else:
					hud.toast("Core stolen. One more and the exits open.", Color(1.0, 0.62, 0.34))
			"exit":
				_finish(false)


func _finish(caught: bool) -> void:
	total_time += time
	_shake = 0.7
	_orbit = yaw
	_marker.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var mind: String = Level.THIEVES[round_index]
	var label: String = Hud.INFO[mind].name
	if not caught:
		state = ESCAPED
		sound.play("escaped")
		hud.panel("THIEF %d  /  %s" % [round_index + 1, label.to_upper()], "GOT AWAY", PROFILE[mind],
			"Press Enter to try again, M for the menu", Color(1.0, 0.42, 0.36))
		return
	sound.play("caught")
	_stage_arrest()
	if round_index == Level.THIEVES.size() - 1:
		state = COMPLETE
		hud.panel("ALL FOUR THIEVES CAUGHT", "VAULT\nSECURED", "Time on shift: %s. The last one used A*. %s" % [_clock_text(total_time), PROFILE[mind].split(". ")[1]],
			"Press Enter for a new shift, M for the menu", Hud.INFO.ucs.color)
	else:
		state = CAUGHT
		hud.panel("THIEF %d  /  %s" % [round_index + 1, label.to_upper()], "CAUGHT",
			"%s\n\n%s, with %d of 2 cores in the bag." % [PROFILE[mind], _clock_text(time), thief.carried],
			"Press Enter for the next thief, M for the menu", Hud.INFO.ucs.color)


## Steps the guard back so both figures read clearly in the result shot.
func _stage_arrest() -> void:
	var spot: Vector3 = thief.world_position()
	var best := Vector3.BACK
	var closest := INF
	for direction in Grid.DIRECTIONS:
		if grid.step(thief.tile, direction) == -1:
			continue
		var side := Vector3(direction.x, 0, direction.y)
		var gap := guard.position.distance_to(spot + side * 1.7)
		if gap < closest:
			closest = gap
			best = side
	guard.position = spot + best * 1.7
	guard.velocity = Vector3.ZERO
	_arrest_side = best


func _clock_text(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta)
	var view := {}
	if state == PLAY or state == PAUSED:
		view = _guard_view()
	elif state == TITLE:
		_title_show(delta)
	if state == PAUSED:
		return
	var finished := state == CAUGHT or state == ESCAPED or state == COMPLETE
	world.reveal = move_toward(world.reveal, 0.85 if finished else 0.10 if state == TITLE else 0.42 * _plan_blend, delta * (0.7 if state != PLAY else 1.6))
	world.update_fog(delta, view)
	if mode == "guard":
		_draw_thief(delta, view, finished)
	else:
		_draw_hunters(delta)
		guard_model.animate(guard.velocity.length() if state == PLAY else 0.0, 0.0)
	_draw_plan(delta)
	_guide_time -= delta
	if mode == "escape" and _guide_time <= 0.0:
		hud.guide("")
	_place_camera(delta)
	if state == PLAY:
		if mode == "guard":
			_aim()
		var where: Vector2 = get_viewport().get_visible_rect().size * Vector2(0.5, CROSS_HEIGHT)
		if mode == "escape":
			hud.refresh(delta, energy, 20.0, "Escape     " + _clock_text(time),
				"Reach a green exit" if bag >= Level.CORES_NEEDED else "Cores stolen  %d / 2" % bag, Vector2(-100, -100), _danger)
			sound.tension(_danger, delta)
			return
		var objective := "Cores safe  %d / 3" % (3 - thief.carried)
		if lesson > 0:
			objective = "Training   Enter: skip"
		elif thief.carried >= Level.CORES_NEEDED:
			objective = "Stop the thief at the exits"
		hud.refresh(delta, energy, Rules.scan_cost(Rules.SCAN_TILES), "Thief %d of 4     %s" % [round_index + 1, _clock_text(time)],
			objective, where, _danger)
	sound.tension(_danger if state == PLAY else 0.0, delta)


## Straight sight of a few tiles, plus the corners next to the guard.
func _guard_view() -> Dictionary:
	var here := guard_tile()
	var view: Dictionary = grid.visible_cells(here, Rules.GUARD_SIGHT if mode == "guard" else 5).duplicate()
	for pair in [[0, 1], [1, 2], [2, 3], [3, 0]]:
		var first: int = grid.step(here, Grid.DIRECTIONS[pair[0]])
		var second: int = grid.step(here, Grid.DIRECTIONS[pair[1]])
		var corner := -1
		if first != -1:
			corner = grid.step(first, Grid.DIRECTIONS[pair[1]])
		elif second != -1:
			corner = grid.step(second, Grid.DIRECTIONS[pair[0]])
		if corner != -1:
			view[corner] = true
	return view


func _draw_thief(delta: float, view: Dictionary, finished: bool) -> void:
	if state == TITLE:
		return
	var visible_now: bool = view.has(thief.tile) or thief.marked > 0.0 or finished
	if planning:
		visible_now = true
	thief_model.visible = visible_now
	var spot: Vector3 = thief.world_position()
	var travel: Vector3 = spot - thief_model.position
	thief_model.position = spot
	if state == CAUGHT or state == COMPLETE:
		thief_model.face(-_arrest_side, delta)
		thief_model.surrender(delta)
		guard_model.face(-_arrest_side, delta)
		guard_model.animate(0.0, delta)
		thief_model.highlight(0.0)
		_danger = 0.0
		return
	thief_model.face(travel, delta)
	var speed := 0.0 if finished or delta <= 0.0 else minf(travel.length() / delta, 8.0)
	if thief_model.animate(speed, delta) and state == PLAY:
		sound.play_at("thief_step", spot, -4.0 if thief.mode == "flee" else -12.0)
	thief_model.highlight(maxf(clampf(thief.marked, 0.0, 1.0) * 0.9, 0.7 * _plan_blend))
	var chase: bool = view.has(thief.tile) and state == PLAY
	_danger = move_toward(_danger, 1.0 if chase else 0.45 if thief.marked > 0.0 else 0.0, delta * 1.6)
	_thief_was_visible = visible_now


func _place_camera(delta: float) -> void:
	var goal: Vector3
	var look: Vector3
	var middle := Vector3(grid.width * Level.TILE / 2, 0, grid.height * Level.TILE / 2)
	if state == TITLE:
		_orbit += delta * 0.045
		look = middle + Vector3(-9, 0, 0).rotated(Vector3.UP, _orbit)
		goal = middle + Vector3(0, 33, 39).rotated(Vector3.UP, _orbit)
	elif state == PLAY or state == PAUSED:
		var rise := smoothstep(0.0, 1.0, _plan_blend)
		var tilt := lerpf(pitch, 1.18, rise)
		var back := Vector3(0, sin(tilt), cos(tilt)) * lerpf(10.5, 52.0, rise)
		look = (guard.position + Vector3.UP * 1.6).lerp(middle, rise * 0.75)
		goal = look + back.rotated(Vector3.UP, lerp_angle(yaw, 0.0, rise))
	else:
		_orbit += delta * 0.22
		var subject: Vector3 = thief.world_position() if mode == "guard" else guard.position
		var side := Vector3.LEFT.rotated(Vector3.UP, _orbit)
		look = subject + Vector3.UP * 0.8 + side * 2.6
		goal = subject + Vector3(0, 6.4, 7.6).rotated(Vector3.UP, _orbit) + side * 2.6
	var blend := 1.0 if delta >= 1.0 else 1.0 - exp(-delta * (22.0 if state == PLAY else 2.4))
	camera.position = camera.position.lerp(goal, blend)
	var facing := camera.position.direction_to(look)
	var target := Basis.looking_at(facing)
	camera.basis = camera.basis.orthonormalized().slerp(target, blend) if delta < 1.0 else target
	if _shake > 0.0:
		var t := Time.get_ticks_msec() * 0.001
		camera.h_offset = sin(t * 61.0) * _shake * 0.16
		camera.v_offset = cos(t * 47.0) * _shake * 0.16
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


func _aim() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size * Vector2(0.5, CROSS_HEIGHT)
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	var reach := 60.0
	if ray.y < -0.02:
		reach = minf(reach, -origin.y / ray.y)
	var spot := origin + ray * reach
	aim_tile = _nearest_open(spot)
	_marker.position = Level.center(grid, aim_tile) + Vector3.UP * 0.1
	var color: Color = Hud.INFO[algorithm].color
	_marker_material.albedo_color = color
	_marker_material.emission = color
	_marker.scale = Vector3.ONE * (1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.006))


func _nearest_open(spot: Vector3) -> int:
	var tile := Level.tile_at(grid, spot)
	if not grid.is_wall(tile):
		return tile
	var best := INF
	var result := -1
	var c: Vector2i = grid.cell(tile)
	for y in range(maxi(0, c.y - 2), mini(grid.height, c.y + 3)):
		for x in range(maxi(0, c.x - 2), mini(grid.width, c.x + 3)):
			var index: int = grid.at(x, y)
			if grid.is_wall(index):
				continue
			var gap := Level.center(grid, index).distance_squared_to(Vector3(spot.x, 0, spot.z))
			if gap < best:
				best = gap
				result = index
	return result


## Title background: the five searches take turns lighting the vault.
func _title_show(delta: float) -> void:
	_show_clock -= delta
	if _show_clock > 0.0:
		return
	_show_clock = 2.1
	var open := []
	for index in grid.tiles.length():
		if not grid.is_wall(index):
			open.append(index)
	var id: String = Hud.ORDER[randi() % 5]
	var route: Dictionary = grid.search(open.pick_random(), open.pick_random(), id)
	world.play_scan(route.expanded.slice(0, 80), Hud.INFO[id].color, 0.022, Callable())
