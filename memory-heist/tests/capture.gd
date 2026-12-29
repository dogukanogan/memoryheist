extends SceneTree
## Drives the real game and saves screenshots.
## godot --path . -s tests/capture.gd -- <folder> [film|play]

var game
var folder := ""


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	run()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder + "/" + label + ".png")
	print(label, "  fps ", Engine.get_frames_per_second())


## Jumps to a moment of the running scene.
func at(clock: float, label: String) -> void:
	game.story.clock = clock - 0.6
	await wait(0.6)
	await shot(label)


func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.set_meta("scripted", true)
	root.add_child(game)
	await wait(1.5)
	var part: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "all"
	if part != "play":
		await film()
	if part != "film":
		await play()
	quit()


func film() -> void:
	await shot("01_title")
	game.play_mode("recall")
	await at(1.8, "02_intro")
	await at(3.6, "03_forgetting")
	await at(6.9, "04_eye")
	await at(9.2, "05_tunnel")
	game.end_story()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for order in 3:
		game._pick_up(game.Level.memory_tile(game.grid, order))
		game._place_memory()
	await at(2.0, "11_heart")
	await at(5.4, "12_puppy")
	await at(10.8, "13_island")
	await at(14.6, "14_awake")
	await wait(1.6)
	await shot("15_remembers")


func play() -> void:
	game.play_mode("recall")
	game.end_story()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await wait(0.5)
	await shot("06_fall")
	await wait(2.0)
	await shot("07_heart")
	game.player.position = game.Level.center(game.grid, game.grid.at(11, 4))
	game.squad.hunters[0].tile = game.grid.at(8, 5)
	game.squad.hunters[0].next = game.squad.hunters[0].tile
	await wait(0.3)
	game.player.position = game.Level.center(game.grid, game.grid.at(11, 5))
	game.yaw = 1.2
	game.pitch = 0.45
	await wait(0.35)
	await shot("08_seen")
	game.player.position = game.Level.center(game.grid, game.grid.at(13, 7))
	await wait(0.4)
	game.presenter = true
	Input.action_press("plan")
	await wait(0.9)
	await shot("09_teamwork_plan")
	print("modes: ", game.squad.hunters.map(func(h): return h.mode), " clarity ", game.clarity)
	Input.action_release("plan")
	game.presenter = false
	game.trained = true
	game.play_mode("protect")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.thief.tile = game.grid.at(8, 5)
	game.thief.next = game.thief.tile
	game.thief.mark()
	game.yaw = 0.75
	game.pitch = 0.36
	game.choose("astar")
	await wait(0.4)
	game.scan()
	await wait(0.9)
	await shot("10_protect")
	# Let the shade take a memory in view, then follow it to a rift.
	game.start_round()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.thief.tile = game.Level.memory_tile(game.grid, 1)
	game.thief.next = game.thief.tile
	game.thief._arrive()
	game._react_to_thief()
	game.player.position = game.Level.center(game.grid, game.grid.at(7, 15))
	game.yaw = 0.3
	await wait(0.5)
	await shot("16_stolen")
	game.player.position = game.Level.center(game.grid, game.grid.at(12, 8))
	game.thief.tile = game.grid.at(1, 3)
	game.thief.next = game.thief.tile
	game.thief.path.clear()
	game.thief.mode = "sneak"
	game.presenter = true
	Input.action_press("plan")
	await wait(1.0)
	await shot("17_rift")
	Input.action_release("plan")
	game.presenter = false
	await wait(3.0)
	print("delivered ", game.thief.delivered, "  now ", game.thief.mode, " carrying ", game.thief.carrying)
	await shot("18_lost")
	# Run up behind the shade next to a thin wall.
	game.start_round()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for tile in game.grid.tiles.length():
		if game.grid.is_wall(tile):
			continue
		game.thief.tile = tile
		game.thief.next = tile
		game.thief.mode = "flee"
		game.thief.memory_age = 0.0
		var near := -1
		for direction in game.Grid.DIRECTIONS:
			if game.grid.step(tile, direction) != -1:
				near = game.grid.step(tile, direction)
		game.thief.guard_memory = near
		if game.grid.cell(tile).y > 4 and game.thief._try_slip():
			game.player.position = game.Level.center(game.grid, near)
			var way: Vector3 = game.Level.center(game.grid, game.thief.next) - game.player.position
			game.yaw = atan2(-way.x, -way.z)
			break
	game.pitch = 0.6
	await wait(0.45)
	await shot("19_slip")
