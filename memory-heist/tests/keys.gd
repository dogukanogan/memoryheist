extends SceneTree
## Presses the real keys and checks each one does its job.
## godot --headless --path . -s tests/keys.gd

var game
var failures := 0


func _initialize() -> void:
	run()


func press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await create_timer(0.05).timeout


func hold(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func check(ok: bool, label: String) -> void:
	print(("ok    " if ok else "FAIL  ") + label)
	failures += int(not ok)


func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.set_meta("scripted", true)
	root.add_child(game)
	await create_timer(0.3).timeout
	await press(KEY_2)
	check(game.state == game.PLAY and game.mode == "protect" and game.lesson == 1, "2 starts protect mode with training")
	await press(KEY_4)
	check(game.algorithm == "astar", "4 picks A*")
	await press(KEY_ENTER)
	check(game.lesson == 0 and game.state == game.PLAY, "Enter skips training")
	await press(KEY_T)
	check(game.thief.algorithm == "astar" and game.algorithm == "astar" and game.time < 0.5, "T changes the shade's search, not the scan")
	game.minds = game.Level.THIEVES.duplicate()
	# Hold Tab for longer than one look and count how often the view switches.
	var charge: float = game.energy
	var switches := 0
	var was := false
	hold(KEY_TAB, true)
	for i in 150:
		await physics_frame
		switches += int(game.planning != was)
		was = game.planning
	check(switches == 2 and not game.planning and game.looks == game.LOOKS - 1, "holding Tab gives one look that ends by itself, without flicker")
	check(game.energy >= charge, "Tab costs no energy")
	hold(KEY_TAB, false)
	await create_timer(0.05).timeout
	await press(KEY_TAB)
	check(game.looks == 0, "a second press uses the last look")
	hold(KEY_TAB, true)
	await create_timer(0.1).timeout
	check(not game.planning, "Tab shows nothing once the looks are used up")
	hold(KEY_TAB, false)
	await create_timer(0.05).timeout
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var before: float = game.energy
	Input.parse_input_event(click)
	await create_timer(0.05).timeout
	check(game.energy < before, "click scans")
	await press(KEY_ESCAPE)
	check(game.state == game.PAUSED, "Esc pauses")
	await press(KEY_ESCAPE)
	check(game.state == game.PLAY, "Esc resumes")
	await press(KEY_ESCAPE)
	await press(KEY_M)
	check(game.state == game.TITLE, "M returns to the menu")
	await press(KEY_1)
	check(game.state == game.STORY and game.story.scene == "intro", "1 starts the intro")
	await press(KEY_ENTER)
	check(game.state == game.PLAY and game.mode == "recall", "Enter skips to remember mode")
	await press(KEY_T)
	check(not game.teamwork and not game.squad.together and game.time < 0.5, "T turns teamwork off and restarts")
	await press(KEY_1)
	check(game.squad.algorithm == "bfs", "1 switches the shades to BFS")
	await press(KEY_F1)
	check(game.presenter, "F1 turns presenter mode on")
	hold(KEY_TAB, true)
	await create_timer(0.1).timeout
	check(game.planning and game.looks == game.LOOKS, "Tab is unlimited in presenter mode")
	hold(KEY_TAB, false)
	await press(KEY_R)
	check(game.state == game.PLAY and game.time < 0.5, "R restarts")
	await press(KEY_ESCAPE)
	await press(KEY_M)
	check(game.state == game.TITLE and game.story.scene == "title", "M leaves remember mode")
	quit(1 if failures else 0)
