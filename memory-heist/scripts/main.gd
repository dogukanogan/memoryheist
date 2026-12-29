extends Node3D
## Runs the game. Remember: carry three memories to the heart while two shades hunt you.
## Protect: a shade steals memories, and search algorithms are your eyes.

const Grid = preload("res://scripts/grid.gd")
const Level = preload("res://scripts/level.gd")
const Rules = preload("res://scripts/rules.gd")
const Thief = preload("res://scripts/thief.gd")
const World = preload("res://scripts/world.gd")
const Shade = preload("res://scripts/shade.gd")
const Oguz = preload("res://scripts/oguz.gd")
const Memory = preload("res://scripts/memory.gd")
const Story = preload("res://scripts/story.gd")
const Hud = preload("res://scripts/hud.gd")
const Squad = preload("res://scripts/squad.gd")
const Sound = preload("res://scripts/sound.gd")

const GAME_NAME := "MEMORY\nHEIST"
const ENTRIES := [2, 0, 2, 0]
const PROFILE := {
	"greedy": "Greedy goes for whatever looks closest on the map, so it keeps running into corners.",
	"dfs": "DFS commits to a corridor and wanders. Hard to predict, slow to arrive.",
	"bfs": "BFS counts steps and ignores terrain, so it splashes straight through water.",
	"ucs": "UCS always takes the cheapest ground. It goes around water and mud, even when that is longer.",
	"astar": "A* weighs terrain and remembers where it last saw you. It goes around both.",
}
const CROSS_HEIGHT := 0.34
const LESSONS := [
	"1 / 4    Move the mouse. The ring on the floor is your mark.",
	"2 / 4    Click. The lit tiles are where BFS looks for the mark, in order.",
	"3 / 4    Press 3 for Greedy and click again. Same mark, different search.",
	"4 / 4    The pink figure is a shade. Walk with WASD, hold Shift, run into it.",
]
const HUNTER_COLORS := [Color(0.62, 0.34, 1.0), Color(0.10, 0.88, 0.72)]
const CLARITY := 3
const HUNTER_STATES := {"patrol": "PATROL", "chase": "CHASE", "search": "LAST SEEN", "cutoff": "CUT OFF"}
## Tab: how many looks at the plan a round allows, and how long each one lasts.
const LOOKS := 2
const LOOK_SECONDS := 2.0
const RECALL_WALK := 4.2
const RECALL_SPRINT := 6.6

enum { TITLE, PLAY, PAUSED, CAUGHT, ESCAPED, COMPLETE, STORY }

var grid
var world
var thief
var hud
var sound
var state := TITLE
var round_index := 0
var mode := "protect"
var squad
var teamwork := true
var hunter_algorithm := "astar"
var hunter_models: Array = []
var story
## How many memories are back in the heart. The next one in order is the goal.
var placed := 0
var carrying := false
## Touches left before everything is forgotten.
var clarity := CLARITY
var _held: Node3D
## The search each protect round's shade thinks with. T changes the current one.
var minds: Array = Level.THIEVES.duplicate()
## The fall into the maze after the intro.
var _falling := false
var slowed := 0.0
## Training step, 0 when the real round is on.
var lesson := 0
var trained := false
## Presenter mode: looks at the plan are unlimited.
var presenter := false
var planning := false
var looks := LOOKS
var _look_left := 0.0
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
var player: CharacterBody3D
var player_model
var shade_model
var camera: Camera3D
var yaw := 0.0
var pitch := 0.42
var aim_tile := -1
var _marker: MeshInstance3D
var _marker_material: StandardMaterial3D
var _orbit := 0.0
var _shake := 0.0
var _danger := 0.0
var _thief_was_visible := false
var _exhausted := false
var _arrest_side := Vector3.BACK


func _ready() -> void:
	_bind_keys()
	# Godot adds "(DEBUG)" to the title when a project runs from the editor build. Set it plainly.
	DisplayServer.window_set_title("Memory Heist")
	grid = Grid.new(Level.ROWS)
	sound = Sound.new()
	add_child(sound)
	camera = Camera3D.new()
	camera.fov = 58.0
	camera.far = 200.0
	camera.near = 0.05
	add_child(camera)
	_build_player()
	_marker_material = World.paint(Color.WHITE, 2.0)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.92
	ring.outer_radius = 1.02
	_marker = World.part(self, ring, Vector3.ZERO, _marker_material)
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hud = Hud.new()
	add_child(hud)
	story = Story.new()
	add_child(story)
	story.setup(hud, sound)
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


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CapsuleShape3D.new()
	shape.radius = 0.55
	shape.height = 1.9
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 1.0
	player.add_child(collider)
	add_child(player)


func _load_round() -> void:
	if world:
		world.queue_free()
		player_model.queue_free()
		if shade_model:
			shade_model.queue_free()
			shade_model = null
		for model in hunter_models:
			model.queue_free()
		hunter_models.clear()
		_plan_lines.clear()
	world = World.new()
	add_child(world)
	world.setup(grid, mode == "recall")
	player_model = Oguz.new()
	player_model.build(2.2)
	player_model.become_player()
	player.add_child(player_model)
	player.position = Level.center(grid, Level.heart(grid))
	player.velocity = Vector3.ZERO
	if mode == "protect":
		thief = Thief.new(grid, grid.find_all("T")[ENTRIES[round_index]], minds[round_index])
		thief.set_skill(Level.SKILLS[round_index])
		shade_model = Shade.new()
		add_child(shade_model)
		shade_model.build(Color(1.0, 0.22, 0.52))
		shade_model.position = thief.world_position()
	else:
		for i in 2:
			var model := Shade.new()
			add_child(model)
			model.build(HUNTER_COLORS[i])
			hunter_models.append(model)
		_send_hunters()
		world.light_memory(Level.memory_tile(grid, 0))
	placed = 0
	carrying = false
	clarity = CLARITY
	_held = null
	_falling = false
	slowed = 0.0
	planning = false
	looks = LOOKS
	_look_left = 0.0
	_plan_blend = 0.0
	yaw = 0.0
	pitch = 0.42
	energy = Rules.ENERGY_MAX
	time = 0.0
	_exhausted = false
	_thief_was_visible = false


func _send_hunters() -> void:
	squad = Squad.new(grid, teamwork)
	squad.algorithm = hunter_algorithm
	for i in 2:
		hunter_models[i].position = squad.position_of(i)


func show_title() -> void:
	state = TITLE
	story.begin("title")
	hud.caption("")
	hud.fade(Color.BLACK, 0.0)
	mode = "protect"
	player.hide()
	if shade_model:
		shade_model.hide()
	for model in hunter_models:
		model.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_marker.hide()
	hud.panel("ARTIFICIAL INTELLIGENCE IN GAME PROGRAMMING", GAME_NAME,
		"Something is stealing Oğuz's memories. Go into his mind and take them back.\n\n1    REMEMBER.  Bring three stolen memories back to the heart while the Forgetting hunts you.\n2    PROTECT.  Shades come to steal them. You see only what your search algorithm reaches.",
		"Press 1 or 2", Color(1.0, 0.68, 0.45))


## The way into his head. Enter skips it.
func play_intro() -> void:
	_load_round()
	player.hide()
	for model in hunter_models:
		model.hide()
	_marker.hide()
	state = STORY
	hud.cinema()
	hud.side("")
	hud.guide("")
	story.begin("intro")


func end_story() -> void:
	var was: String = story.scene
	hud.caption("")
	if was == "ending":
		state = COMPLETE
		story.begin("after")
		hud.fade(Color.WHITE, 0.0)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.panel("TEAMWORK %s  /  THE FORGETTING USED %s" % ["ON" if teamwork else "OFF", Hud.INFO[hunter_algorithm].name.to_upper()],
			"HE\nREMEMBERS", "Three memories back in %s, with %d of %d clarity left." % [_clock_text(time), clarity, CLARITY],
			"Press Enter to play again, M for the menu", Color(1.0, 0.68, 0.45))
		return
	start_round()
	hud.fade(Color.WHITE, 0.0)
	_plan_blend = 1.0
	_falling = true
	_place_camera(1.0)


func start_round() -> void:
	_load_round()
	state = PLAY
	story.begin("")
	hud.caption("")
	hud.fade(Color.BLACK, 0.0)
	camera.fov = 58.0
	lesson = 0
	player.show()
	_marker.visible = mode == "protect"
	hud.hide_panel()
	hud.guide("")
	hud.side("")
	if mode == "protect":
		_show_own_algorithm()
		if trained or round_index > 0:
			hud.toast("Shade %d is inside. Protect his memories." % (round_index + 1))
		else:
			_begin_training()
	else:
		yaw = -PI / 4
		pitch = 0.55
		_show_hunter_algorithm()
		hud.guide("Follow the beam, bring the memory back to the heart.")
		_guide_time = 7.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_place_camera(1.0)


func choose(id: String) -> void:
	if id == (algorithm if mode == "protect" else hunter_algorithm):
		return
	if mode == "recall":
		hunter_algorithm = id
		squad.algorithm = id
		for hunter in squad.hunters:
			hunter.path.clear()
		_show_hunter_algorithm()
		return
	algorithm = id
	_show_own_algorithm()
	sound.play("tick", 0.8 + 0.12 * Hud.ORDER.find(id))


func _unhandled_input(event: InputEvent) -> void:
	if state == STORY:
		if event.is_action_pressed("confirm") or event.is_action_pressed("scan") or event.is_action_pressed("pause"):
			end_story()
	elif state == PLAY:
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
			var current := algorithm if mode == "protect" else hunter_algorithm
			choose(Hud.ORDER[posmod(Hud.ORDER.find(current) + offset, 5)])
		elif event.is_action_pressed("team") and mode == "recall":
			teamwork = not teamwork
			start_round()
			hud.toast("Teamwork %s. Same start, same map." % ("on" if teamwork else "off"))
		elif event.is_action_pressed("team") and lesson == 0:
			minds[round_index] = Hud.ORDER[(Hud.ORDER.find(minds[round_index]) + 1) % 5]
			trained = true
			start_round()
			hud.toast("The shade now thinks with %s." % Hud.INFO[minds[round_index]].name, Hud.INFO[minds[round_index]].color)
		elif event.is_action_pressed("presenter"):
			presenter = not presenter
			hud.toast("Presenter mode %s" % ("on: Tab is unlimited" if presenter else "off"))
		elif event.is_action_pressed("confirm") and lesson > 0:
			_end_training()
		else:
			for i in 5:
				if event.is_action_pressed("pick_%d" % (i + 1)):
					choose(Hud.ORDER[i])
	elif state == TITLE:
		if event.is_action_pressed("pick_1") or event.is_action_pressed("confirm"):
			play_mode("recall")
		elif event.is_action_pressed("pick_2"):
			play_mode("protect")
	elif event.is_action_pressed("menu"):
		mode = "protect"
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
	if mode == "recall":
		play_intro()
	else:
		start_round()


func _show_own_algorithm() -> void:
	hud.select(algorithm, "Your scan uses %s.  %s" % [Hud.INFO[algorithm].name, Hud.INFO[algorithm].tip])


## What the shade is up to. Its search is its own, not the one picked for scanning.
func _show_shade() -> void:
	if lesson > 0:
		hud.side("")
		return
	var info: Dictionary = Hud.INFO[thief.thinking]
	var plan := "Looking for a memory"
	if thief.carrying:
		plan = "Carrying it to a rift"
	if thief.mode == "flee":
		plan = "Slipping through a wall" if thief.slipping else "Running from you"
	elif thief.mode == "hide":
		plan = "Hiding"
	hud.side("[b]The shade[/b]\nThinks with [color=#%s]%s[/color]  [color=#9fb4c8](T)[/color]\n%s\n[color=#9fb4c8]Wall slips left: %d[/color]" % [info.color.to_html(false), info.name, plan, thief.slips])


func _show_hunter_algorithm() -> void:
	hud.select(hunter_algorithm, "Both shades plan their routes with %s. Press 1-5 to change it." % Hud.INFO[hunter_algorithm].name)


## A standing shade and four short tasks, before the first real round.
func _begin_training() -> void:
	lesson = 1
	_turned = 0.0
	_lesson_scans = 0
	thief.tile = grid.at(8, 5)
	thief.next = thief.tile
	thief.path.clear()
	shade_model.position = thief.world_position()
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
			if mode == "protect":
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
		hud.panel("DEEP BREATH", "PAUSED", "Mouse  aim      Click  scan      1-5  algorithm\nWASD  move      Shift  sprint      R  restart the round\nTab  a short look at the AI's plan, %d a round" % LOOKS,"Press Enter to continue, M for the menu", Hud.INFO.astar.color)
	elif not on and state == PAUSED:
		state = PLAY
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		hud.hide_panel()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == PLAY and not has_meta("scripted"):
		set_paused(true)


func player_tile() -> int:
	return Level.tile_at(grid, player.position)


func scan() -> void:
	if state != PLAY or mode != "protect" or aim_tile == -1:
		return
	var result: Dictionary = grid.search(player_tile(), aim_tile, algorithm)
	var tiles: Array = Rules.scan_tiles(grid, player_tile(), aim_tile, algorithm)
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
	var points := [Level.center(grid, player_tile())]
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
	_look(delta)
	slowed = maxf(0.0, slowed - delta)
	var walk := Rules.WALK_SPEED if mode == "protect" else RECALL_WALK
	var run := Rules.SPRINT_SPEED if mode == "protect" else RECALL_SPRINT
	var pace := (run if sprint else walk) * (0.72 if slowed > 0.0 else 1.0) * Rules.terrain_pace(grid.terrain_cost(player_tile()))
	player.velocity = player.velocity.lerp(direction * pace, 1.0 - exp(-delta * 14.0))
	player.move_and_slide()
	player.position.y = 0.0
	player_model.face(player.velocity if player.velocity.length() > 0.4 else Vector3.ZERO, delta)
	if player_model.animate(player.velocity.length(), delta):
		sound.step(-7.0 if sprint else -10.0)

	var here := player_tile()
	if mode == "recall":
		_step_recall(delta, here, sprint)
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
	var gap: float = player.position.distance_to(thief.world_position())
	if gap < 1.45 and not thief.slipping and grid.visible_cells(here, 1).has(thief.tile):
		if lesson == 4:
			sound.play("caught", 1.0, -4.0)
			_end_training()
			hud.toast("Training done. A real shade is inside now.")
		elif lesson == 0:
			_finish(true)


## A look starts with a fresh press of Tab and ends on release or when its time is up.
func _look(delta: float) -> void:
	_look_left = maxf(0.0, _look_left - delta) if Input.is_action_pressed("plan") else 0.0
	if Input.is_action_just_pressed("plan") and not presenter:
		if looks > 0:
			looks -= 1
			_look_left = LOOK_SECONDS
			hud.toast("Last look" if looks == 0 else "%d look left" % looks if looks == 1 else "%d looks left" % looks)
		else:
			sound.play("denied")
			hud.toast("No looks left this round", Color(1.0, 0.45, 0.36))
	planning = Input.is_action_pressed("plan") and (presenter or _look_left > 0.0)


func _step_recall(delta: float, here: int, sprint: bool) -> void:
	var goal: int = Level.heart(grid) if carrying else Level.memory_tile(grid, placed)
	squad.advance(delta, here, sprint and player.velocity.length() > 4.5, [goal])
	for event in squad.events:
		var spot: Vector3 = squad.position_of(event[1])
		match event[0]:
			"seen":
				sound.play("spotted", 1.0, -4.0)
				hud.toast("Shade %d sees you" % (event[1] + 1), HUNTER_COLORS[event[1]])
			"heard":
				world.ripple(player.position, Color(1.0, 0.75, 0.4), 11.0)
				hud.toast("Shade %d heard you running" % (event[1] + 1), HUNTER_COLORS[event[1]])
			"shared":
				sound.play("hit", 0.7, -12.0)
				world.ripple(spot, HUNTER_COLORS[event[1]], 7.0)
				hud.toast("Shade %d got the message and is cutting you off" % (event[1] + 1), HUNTER_COLORS[event[1]])
			"pulse":
				sound.play_at("scan", spot, 2.0)
				world.play_scan(event[2], HUNTER_COLORS[event[1]], Squad.PULSE_PACE, Callable())
			"pulse_hit":
				slowed = 2.0
				_shake = 0.3
				sound.play("denied")
				hud.toast("The pulse found you", Color(1.0, 0.45, 0.36))
	if here == goal:
		if carrying:
			_place_memory()
			if state != PLAY:
				return
		else:
			_pick_up(here)
	for i in 2:
		if player.position.distance_to(squad.position_of(i)) < 1.35 and grid.visible_cells(here, 1).has(squad.hunters[i].tile):
			_touched()
			return


func _pick_up(here: int) -> void:
	var memory: Dictionary = Level.MEMORIES[placed]
	carrying = true
	world.take_memory(here)
	_held = Memory.build(memory.kind)
	_held.scale = Vector3.ONE * 0.75
	_held.position.y = 2.75
	_held.add_child(Memory.bubble(1.6, memory.color))
	_held.get_child(-1).position.y = 0.5
	player_model.add_child(_held)
	world.ripple(player.position, memory.color, 14.0)
	sound.play("place")
	hud.toast("%s. He was %d. Take it to the heart." % [memory.name, memory.age], memory.color.lerp(Color.WHITE, 0.4))


func _place_memory() -> void:
	var memory: Dictionary = Level.MEMORIES[placed]
	carrying = false
	_held.queue_free()
	_held = null
	world.restore(memory.kind)
	world.ripple(player.position, memory.color, 12.0)
	sound.play("place", 1.0 + 0.122 * (placed + 1))
	placed += 1
	if placed == Level.MEMORIES.size():
		state = STORY
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.side("")
		hud.guide("")
		hud.cinema()
		story.begin("ending", world)
		return
	world.light_memory(Level.memory_tile(grid, placed))
	hud.toast("%d of 3 are back. The next beam is lit." % placed, memory.color.lerp(Color.WHITE, 0.4))


## A shade got him. The memory slips back and Oğuz wakes at the heart, a little less clear.
func _touched() -> void:
	clarity -= 1
	_shake = 0.6
	sound.play("escaped")
	if clarity <= 0:
		state = CAUGHT
		_orbit = yaw
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.panel("TEAMWORK %s  /  THE FORGETTING USED %s" % ["ON" if teamwork else "OFF", Hud.INFO[hunter_algorithm].name.to_upper()],
			"FORGOTTEN", "%d of 3 memories made it back, in %s." % [placed, _clock_text(time)],
			"Press Enter to try again, M for the menu", Color(0.72, 0.50, 1.0))
		return
	if carrying:
		carrying = false
		_held.queue_free()
		_held = null
		world.return_memory(Level.memory_tile(grid, placed))
	player.position = Level.center(grid, Level.heart(grid))
	player.velocity = Vector3.ZERO
	_send_hunters()
	hud.fade(Color(0.10, 0.03, 0.20), 1.0)
	create_tween().tween_method(func(amount: float): hud.fade(Color(0.10, 0.03, 0.20), amount), 1.0, 0.0, 0.9)
	hud.toast("The Forgetting touched you. Clarity %d of %d." % [clarity, CLARITY], Color(0.80, 0.62, 1.0))


func _draw_hunters(delta: float) -> void:
	world.torches.clear()
	var text := "[b]Teamwork %s[/b]  [color=#9fb4c8](T)[/color]" % ("ON" if teamwork else "OFF")
	for i in 2:
		var hunter = squad.hunters[i]
		var model = hunter_models[i]
		var spot: Vector3 = squad.position_of(i)
		var travel: Vector3 = spot - model.position
		model.visible = state != STORY
		model.position = spot
		model.face(travel, delta)
		if model.animate(minf(travel.length() / maxf(delta, 0.0001), 8.0), delta) and state == PLAY:
			sound.play_at("rasp", spot, 2.0, 1.12 if i == 0 else 0.84)
		model.highlight(0.0 if _falling else 0.75 * _plan_blend)
		var glow: Color = (Color(1.0, 0.10, 0.12) if hunter.mode == "chase" else HUNTER_COLORS[i]).srgb_to_linear() * 0.55
		for tile in grid.visible_cells(hunter.tile, squad.sight):
			world.torches[tile] = world.torches.get(tile, Color.BLACK) + glow
		text += "\n[color=#%s]Shade %d[/color]  %s" % [HUNTER_COLORS[i].to_html(false), i + 1, HUNTER_STATES[hunter.mode]]
	hud.side(text)
	var closest := minf(player.position.distance_to(squad.position_of(0)), player.position.distance_to(squad.position_of(1)))
	var goal := 1.0 if squad.chasing() else clampf(1.0 - closest / 18.0, 0.0, 0.6)
	_danger = move_toward(_danger, goal if state == PLAY else 0.0, delta * 1.6)


## Hold Tab: rise above the maze and draw what the AI intends to do.
func _draw_plan(delta: float) -> void:
	_plan_blend = move_toward(_plan_blend, 1.0 if planning and state == PLAY else 0.0, delta * (0.5 if _falling else 2.6))
	_falling = _falling and _plan_blend > 0.0
	_plan_clock -= delta
	if _plan_clock > 0.0:
		return
	_plan_clock = 0.08
	for line in _plan_lines:
		line.queue_free()
	_plan_lines.clear()
	if _plan_blend <= 0.0 or _falling:
		return
	if mode == "recall":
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
			"slip":
				sound.play("dive", 1.7)
				for side in [thief.tile, thief.next]:
					world.ripple(Level.center(grid, side), Color(1.0, 0.25, 0.55), 8.0)
				_shake = 0.25
				hud.toast("It slipped through the wall! %s" % ("It can do that once more." if thief.slips == 1 else "That was its last one." if thief.slips == 0 else ""), Color(1.0, 0.50, 0.72))
			"spotted":
				if _thief_was_visible:
					sound.play("spotted", 1.0, -4.0)
			"core":
				world.take_memory(thief.tile, true)
				var memory := Level.memory_at(grid, thief.tile)
				shade_model.carry([memory.kind])
				world.alarm = true
				world.ripple(spot, Color(1.0, 0.25, 0.18), 16.0)
				sound.play("stolen")
				_shake = 0.5
				hud.toast("It took %s! Stop it before it reaches a rift." % memory.name.to_lower(), Color(1.0, 0.62, 0.34))
			"delivered":
				shade_model.carry([])
				world.alarm = false
				world.ripple(spot, Color(0.62, 0.30, 1.0), 16.0)
				if thief.delivered < Level.LOSSES:
					sound.play("forget")
					hud.toast("One memory is lost. If it takes another, the round is over.", Color(1.0, 0.42, 0.34))
			"exit":
				_finish(false)


func _finish(caught: bool) -> void:
	total_time += time
	_shake = 0.7
	_orbit = yaw
	_marker.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var mind: String = minds[round_index]
	var label: String = Hud.INFO[mind].name
	if not caught:
		state = ESCAPED
		sound.play("escaped")
		hud.panel("SHADE %d  /  %s" % [round_index + 1, label.to_upper()], "GOT AWAY", "Two memories went through the rifts.\n\nHow it was thinking: " + PROFILE[mind],
			"Press Enter to try again, M for the menu", Color(1.0, 0.42, 0.36))
		return
	sound.play("caught")
	_stage_arrest()
	if round_index == Level.THIEVES.size() - 1:
		state = COMPLETE
		hud.panel("ALL FOUR SHADES CAUGHT", "MEMORIES\nSAFE", "Total time: %s. The last one used %s. %s" % [_clock_text(total_time), label, PROFILE[mind].split(". ")[1]],
			"Press Enter to play again, M for the menu", Hud.INFO.ucs.color)
	else:
		state = CAUGHT
		hud.panel("SHADE %d  /  %s" % [round_index + 1, label.to_upper()], "CAUGHT",
			"Caught in %s, %d of 3 memories safe.\n\nHow it was thinking: %s" % [_clock_text(time), 3 - thief.delivered, PROFILE[mind]],
			"Press Enter for the next shade, M for the menu", Hud.INFO.ucs.color)


## Steps Oğuz back so both figures read clearly in the result shot.
func _stage_arrest() -> void:
	var spot: Vector3 = thief.world_position()
	var best := Vector3.BACK
	var closest := INF
	for direction in Grid.DIRECTIONS:
		if grid.step(thief.tile, direction) == -1:
			continue
		var side := Vector3(direction.x, 0, direction.y)
		var gap := player.position.distance_to(spot + side * 1.7)
		if gap < closest:
			closest = gap
			best = side
	player.position = spot + best * 1.7
	player.velocity = Vector3.ZERO
	_arrest_side = best


func _looks_text() -> String:
	return "unlimited" if presenter else str(looks)


func _clock_text(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta)
	var view := {}
	if state == PLAY or state == PAUSED:
		view = _player_view()
	if state == PAUSED:
		return
	var film: bool = state == TITLE or state == STORY or (state == COMPLETE and mode == "recall")
	sound.music(1.0 if film else 0.0, delta)
	var finished := state == CAUGHT or state == ESCAPED or state == COMPLETE
	world.reveal = move_toward(world.reveal, 0.85 if finished or state == STORY else 0.42 * _plan_blend, delta * (0.7 if state != PLAY else 1.6))
	world.update_fog(delta, view)
	sound.listen(player.position, camera.global_basis)
	if mode == "protect":
		_draw_thief(delta, view, finished)
	else:
		_draw_hunters(delta)
		if state != PLAY:
			player_model.animate(0.0, delta)
		if _held:
			_held.rotation.y += delta
			_held.position.y = 2.75 + sin(Time.get_ticks_msec() * 0.003) * 0.08
	_draw_plan(delta)
	_guide_time -= delta
	if mode == "recall" and _guide_time <= 0.0:
		hud.guide("")
	if film:
		if story.advance(delta, camera):
			end_story()
	else:
		_place_camera(delta)
	if state == PLAY:
		if mode == "protect":
			_aim()
		var where: Vector2 = get_viewport().get_visible_rect().size * Vector2(0.5, CROSS_HEIGHT)
		if mode == "recall":
			hud.refresh(delta, energy, 20.0, "Remembered %d of 3     Clarity %d of %d     Tab looks %s     %s" % [placed, clarity, CLARITY, _looks_text(), _clock_text(time)],
				"Carry it to the heart" if carrying else "Find:  " + Level.MEMORIES[placed].name, Vector2(-100, -100), _danger)
			sound.tension(_danger, delta)
			return
		var objective := "Memories safe  %d / 3" % (3 - thief.delivered - int(thief.carrying))
		if lesson > 0:
			objective = "Training   Enter: skip"
		elif thief.carrying:
			objective = "Stop it before a rift!"
		_show_shade()
		hud.refresh(delta, energy, Rules.scan_cost(Rules.SCAN_TILES), "Shade %d of 4     Tab looks %s     %s" % [round_index + 1, _looks_text(), _clock_text(time)],
			objective, where, _danger)
	sound.tension(_danger if state == PLAY else 0.0, delta)


## Straight sight of a few tiles, plus the corners next to the player.
func _player_view() -> Dictionary:
	var here := player_tile()
	var view: Dictionary = grid.visible_cells(here, Rules.GUARD_SIGHT if mode == "protect" else 5).duplicate()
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
	if planning or thief.slipping:
		visible_now = true
	shade_model.visible = visible_now
	var spot: Vector3 = thief.world_position()
	var travel: Vector3 = spot - shade_model.position
	shade_model.position = spot
	if state == CAUGHT or state == COMPLETE:
		shade_model.face(-_arrest_side, delta)
		shade_model.dissolve(delta)
		player_model.face(-_arrest_side, delta)
		player_model.animate(0.0, delta)
		shade_model.highlight(0.0)
		_danger = 0.0
		return
	shade_model.face(travel, delta)
	var speed := 0.0 if finished or delta <= 0.0 else minf(travel.length() / delta, 8.0)
	if shade_model.animate(speed, delta) and state == PLAY:
		sound.play_at("whisper", spot, 4.0 if thief.mode == "flee" else -2.0)
	shade_model.slip(thief.slipping, delta)
	shade_model.highlight(maxf(1.0 if thief.slipping else clampf(thief.marked, 0.0, 1.0) * 0.9, 0.7 * _plan_blend))
	var chase: bool = view.has(thief.tile) and state == PLAY
	_danger = move_toward(_danger, 1.0 if chase else 0.45 if thief.marked > 0.0 else 0.0, delta * 1.6)
	_thief_was_visible = visible_now


func _place_camera(delta: float) -> void:
	var goal: Vector3
	var look: Vector3
	var middle := Vector3(grid.width * Level.TILE / 2, 0, grid.height * Level.TILE / 2)
	if state == PLAY or state == PAUSED:
		var rise := smoothstep(0.0, 1.0, _plan_blend)
		var tilt := lerpf(pitch, 1.18, rise)
		var back := Vector3(0, sin(tilt), cos(tilt)) * lerpf(9.5, 52.0, rise)
		look = (player.position + Vector3.UP * 1.6).lerp(middle, rise * 0.75)
		goal = look + back.rotated(Vector3.UP, lerp_angle(yaw, 0.0, rise))
	else:
		_orbit += delta * 0.22
		var subject: Vector3 = thief.world_position() if mode == "protect" else player.position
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
