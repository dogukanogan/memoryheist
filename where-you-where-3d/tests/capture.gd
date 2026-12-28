extends SceneTree
## Drives the real game and saves screenshots: godot --path . -s tests/capture.gd -- <folder>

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


func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.set_meta("scripted", true)
	root.add_child(game)
	await wait(3.0)
	await shot("1_title")
	game.play_mode("guard")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await wait(1.0)
	await shot("2_training")
	game._turned = 999.0
	game.yaw = 0.75
	game.pitch = 0.36
	game.choose("astar")
	await wait(0.4)
	game.scan()
	await wait(1.0)
	await shot("3_route")
	game.lesson = 4
	await wait(1.0)
	await shot("4_lesson4")
	game._end_training()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await wait(2.0)
	Input.action_press("plan")
	await wait(1.2)
	await shot("5_guard_plan")
	Input.action_release("plan")
	game.play_mode("escape")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await wait(1.5)
	await shot("6_escape")
	# Step into the first hunter's view, then slip away.
	game.guard.position = game.Level.center(game.grid, game.grid.at(7, 5))
	game.squad.hunters[0].tile = game.grid.at(10, 5)
	game.squad.hunters[0].next = game.grid.at(10, 5)
	game.yaw = -1.2
	await wait(0.4)
	await shot("7_seen")
	game.guard.position = game.Level.center(game.grid, game.grid.at(5, 7))
	await wait(0.5)
	Input.action_press("plan")
	await wait(1.1)
	await shot("8_teamwork_plan")
	print("modes: ", game.squad.hunters.map(func(h): return h.mode))
	Input.action_release("plan")
	# Stand still in front of a hunter: the round has to end.
	game.guard.position = game.Level.center(game.grid, game.grid.at(8, 5))
	game.squad.hunters[0].tile = game.grid.at(11, 5)
	game.squad.hunters[0].next = game.grid.at(11, 5)
	await wait(4.0)
	await shot("9_escape_caught")
	print("escape state: ", game.state, " (3 = CAUGHT)")
	quit()
