extends Node3D
## The film around the game: the title shot, the way into Deniz's head and the ending.
## One clock drives each scene, so a scene can be skipped or tested at any moment.

const Level = preload("res://scripts/level.gd")
const Memory = preload("res://scripts/memory.gd")
const Deniz = preload("res://scripts/deniz.gd")

const STAGE := Vector3(0, 300, 0)
const TUNNEL := Vector3(0, 300, 400)
const ISLAND := Vector3(400, 300, 0)
const TUNNEL_LENGTH := 260.0
const INTRO_END := 11.6
const ENDING_END := 15.4

var scene := ""
var clock := 0.0
var hero: Deniz
var _bubbles: Array = []
var _backdrop: ShaderMaterial
var _tunnel: ShaderMaterial
var _pieces: Array[Node3D] = []
var _child: Deniz
var _sparks: Array[MeshInstance3D] = []
var _key: SpotLight3D
var _world
var _sound
var _hud
var _cues := {}


func setup(hud, sound) -> void:
	_hud = hud
	_sound = sound
	_build_stage()
	_build_tunnel()
	_build_island()


func _sky(at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Memory.ball()
	node.scale = Vector3.ONE * 120.0
	node.position = at
	node.material_override = _backdrop
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _light(at: Vector3, aim: Vector3, color: Color, energy: float, shadow := false) -> SpotLight3D:
	var light := SpotLight3D.new()
	add_child(light)
	light.look_at_from_position(at, aim)
	light.light_color = color
	light.light_energy = energy
	light.spot_range = 40.0
	light.spot_angle = 38.0
	light.spot_attenuation = 0.4
	light.light_volumetric_fog_energy = 0.0
	light.shadow_enabled = shadow
	light.shadow_bias = 0.05
	return light


func _build_stage() -> void:
	_backdrop = ShaderMaterial.new()
	_backdrop.shader = load("res://shaders/backdrop.gdshader")
	_sky(STAGE)
	hero = Deniz.new()
	hero.position = STAGE
	add_child(hero)
	var face := STAGE + Vector3(0, 3.8, 0)
	_key = _light(face + Vector3(-5, 5, 9), face, Color(1.0, 0.88, 0.76), 3.2, true)
	_light(face + Vector3(7, 4, -7), face, Color(0.45, 0.55, 1.0), 6.0)
	_light(face + Vector3(-7, 1, -6), face, Color(1.0, 0.35, 0.60), 4.0)
	for memory in Level.MEMORIES:
		var root := Node3D.new()
		add_child(root)
		var model := Memory.build(memory.kind)
		model.scale = Vector3.ONE * 0.62
		model.position.y = -0.32
		root.add_child(model)
		var shell := Memory.bubble(1.15, memory.color)
		root.add_child(shell)
		_bubbles.append({"root": root, "model": model, "shell": shell})


func _build_tunnel() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 5.0
	tube.bottom_radius = 5.0
	tube.height = TUNNEL_LENGTH
	tube.radial_segments = 48
	tube.cap_top = false
	tube.cap_bottom = false
	_tunnel = ShaderMaterial.new()
	_tunnel.shader = load("res://shaders/tunnel.gdshader")
	var node := MeshInstance3D.new()
	node.mesh = tube
	node.material_override = _tunnel
	node.rotation.x = PI / 2
	node.position = TUNNEL
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## The three memories put back together: one small island.
func _build_island() -> void:
	_sky(ISLAND)
	_light(ISLAND + Vector3(-7, 9, 9), ISLAND, Color(1.0, 0.80, 0.58), 4.2, true)
	_light(ISLAND + Vector3(8, 5, -8), ISLAND, Color(0.65, 0.50, 1.0), 5.0)
	var ground := Node3D.new()
	Memory.add(ground, Memory.ball(), Vector3(0, -1.10, 0), Vector3(8.6, 2.3, 6.8), Memory.paint(Color(0.16, 0.40, 0.17), 0.0, 0.95))
	Memory.add(ground, Memory.tube(0.44, 0.10), Vector3(0, -2.6, 0), Vector3(8.3, 3.0, 6.5), Memory.paint(Color(0.30, 0.17, 0.14), 0.0, 0.95))
	for i in 5:
		Memory.add(ground, Memory.tube(), Vector3(-1.05 + 0.10 * sin(i * 2.0), 0.03 - 0.012 * i, 0.55 + i * 0.42), Vector3(0.55, 0.05, 0.34), Memory.paint(Color(0.72, 0.66, 0.60)))
	var home := Memory.build("home")
	home.scale = Vector3.ONE * 2.7
	home.position = Vector3(-1.05, -0.06, -0.95)
	var party := Node3D.new()
	Memory.add(party, Memory.tube(), Vector3(0, 0.62, 0), Vector3(1.35, 0.07, 1.35), Memory.paint(Color(0.55, 0.32, 0.18)))
	Memory.add(party, Memory.tube(), Vector3(0, 0.30, 0), Vector3(0.18, 0.60, 0.18), Memory.paint(Color(0.42, 0.24, 0.14)))
	var cake := Memory.build("birthday")
	cake.scale = Vector3.ONE * 0.85
	cake.position.y = 0.65
	party.add_child(cake)
	var glow := OmniLight3D.new()
	glow.position.y = 1.8
	glow.light_color = Color(1.0, 0.70, 0.40)
	glow.light_energy = 1.6
	glow.omni_range = 4.0
	party.add_child(glow)
	party.position = Vector3(1.75, 0.0, 0.35)
	var puppy := Memory.build("puppy")
	puppy.scale = Vector3.ONE * 0.95
	puppy.position = Vector3(-0.25, 0.0, 1.55)
	puppy.rotation.y = 0.45
	_child = Deniz.new()
	_child.build(1.75)
	_child.position = Vector3(0.62, 0.0, 1.35)
	_child.rotation.y = 0.15
	for node in [ground, puppy, party, home, _child]:
		add_child(node)
		node.set_meta("rest", ISLAND + node.position)
		node.set_meta("size", node.scale)
		node.position = node.get_meta("rest")
		_pieces.append(node)
	for i in 40:
		var spark := Memory.add(self, Memory.ball(), ISLAND, Vector3.ONE * 0.05, Memory.paint(Level.MEMORIES[i % 3].color.lerp(Color.WHITE, 0.3), 3.0))
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sparks.append(spark)


## Scenes: title, intro, ending, after. Empty stops everything.
func begin(which: String, world = null) -> void:
	scene = which
	clock = 0.0
	_cues.clear()
	_world = world
	visible = which != ""
	set_process(visible)
	hero.eyes_open = 1.0
	hero.look = Vector2.ZERO
	hero.mood = 1.0 if which in ["intro", "after"] else -0.5
	_backdrop.set_shader_parameter("joy", 1.0 if which == "after" else 0.0)
	_tunnel.set_shader_parameter("travel", 0.0)
	for bubble in _bubbles:
		bubble.root.visible = which in ["title", "intro", "after"]
		bubble.model.scale = Vector3.ONE * 0.62
		bubble.shell.material_override.set_shader_parameter("life", 1.0)
		bubble.shell.material_override.set_shader_parameter("fade", 1.0)
		bubble.root.scale = Vector3.ONE
	for piece in _pieces:
		piece.visible = false
	for spark in _sparks:
		spark.visible = false


## True the first time the clock passes `at`.
func _cue(at: float) -> bool:
	if clock < at or _cues.has(at):
		return false
	_cues[at] = true
	return true


func _ramp(from: float, to: float) -> float:
	return smoothstep(0.0, 1.0, clampf((clock - from) / (to - from), 0.0, 1.0))


func _aim(camera: Camera3D, at: Vector3, look: Vector3, fov: float, roll := 0.0) -> void:
	camera.fov = fov
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	camera.position = at
	camera.basis = Basis.looking_at(at.direction_to(look)).rotated(at.direction_to(look), roll)


func _orbit(radius: float, height: float, pace: float) -> void:
	for i in 3:
		var a := clock * pace + TAU * i / 3.0
		_bubbles[i].root.position = STAGE + Vector3(cos(a) * radius, height + sin(clock * 1.3 + i * 2.0) * 0.16, sin(a) * radius * 0.75 + 0.35)
		_bubbles[i].root.rotation.y = sin(clock * 0.6 + i) * 0.5


## Moves the scene along and places the camera. Returns true when the scene is over.
func advance(delta: float, camera: Camera3D) -> bool:
	clock += delta
	hero.idle()
	match scene:
		"title": _title(camera)
		"after": _after(camera)
		"intro": return _intro(camera)
		"ending": return _ending(camera)
	return false


func _title(camera: Camera3D) -> void:
	_orbit(2.35, 4.35, 0.32)
	hero.mood = -0.5
	hero.look = Vector2(sin(clock * 0.5) * 0.16, 0.02)
	# Forgotten memories flicker instead of glowing.
	for i in 3:
		var life := 0.25 + 0.55 * pow(maxf(0.0, sin(clock * 0.7 + i * 2.1)), 2.0)
		_bubbles[i].shell.material_override.set_shader_parameter("life", life)
	_aim(camera, STAGE + Vector3(-2.3 + sin(clock * 0.2) * 0.25, 3.9, 11.8), STAGE + Vector3(-2.45, 3.45, 0), 32.0)


func _after(camera: Camera3D) -> void:
	_orbit(2.35, 4.35, 0.5)
	_aim(camera, STAGE + Vector3(-2.3 + sin(clock * 0.2) * 0.25, 3.9, 11.8), STAGE + Vector3(-2.45, 3.45, 0), 32.0)


func _intro(camera: Camera3D) -> bool:
	if clock < 7.6:
		_orbit(2.0, 4.45, 0.75)
		if _cue(0.2):
			_hud.caption("This is Deniz.")
		if _cue(2.5):
			_hud.caption("Lately, something has been stealing his memories.")
		if _cue(5.4):
			_hud.caption("Someone has to go in and steal them back.")
		for i in 3:
			var out := 2.9 + i * 0.75
			var shell: ShaderMaterial = _bubbles[i].shell.material_override
			shell.set_shader_parameter("life", 1.0 - _ramp(out - 0.5, out))
			shell.set_shader_parameter("fade", 1.0 - _ramp(out, out + 0.5))
			_bubbles[i].model.scale = Vector3.ONE * 0.62 * maxf(0.01, 1.0 - _ramp(out - 0.1, out + 0.35))
			_bubbles[i].root.scale = Vector3.ONE * (1.0 + 0.5 * _ramp(out, out + 0.5))
			_bubbles[i].root.visible = clock < out + 0.5
			if _cue(out):
				_sound.play("forget", 1.0 - i * 0.12)
		hero.mood = lerpf(1.0, -1.0, _ramp(2.9, 4.8))
		hero.look = Vector2(0.20 * sin(clock * 1.7) * (1.0 - _ramp(4.6, 5.4)), 0.0)
		# Push in until one pupil fills the frame.
		if clock > 5.4:
			hero.head.rotation = hero.head.rotation.lerp(Vector3.ZERO, _ramp(5.4, 6.2))
			hero.figure.position.y *= 1.0 - _ramp(5.4, 6.2)
		var eye := STAGE + Vector3(0.345, 4.06, 0.0)
		var near_ := pow(_ramp(5.2, 7.6), 1.6)
		var gap := lerpf(9.6 - 1.4 * _ramp(0.0, 4.5), 0.99, 1.0 - pow(1.0 - near_, 2.2))
		var middle := (STAGE + Vector3(0, 3.75, 0)).lerp(eye, _ramp(5.0, 6.6))
		_aim(camera, middle + Vector3(0, 0, gap), middle, 32.0, 0.15 * _ramp(6.4, 7.6))
		_hud.fade(Color.BLACK, maxf(1.0 - _ramp(0.0, 0.7), _ramp(7.25, 7.55)))
		if _cue(6.3):
			_sound.play("dive")
		return false
	if _cue(7.6):
		_hud.caption("")
	var t := clampf((clock - 7.6) / (INTRO_END - 7.6), 0.0, 1.0)
	_tunnel.set_shader_parameter("travel", smoothstep(0.35, 1.0, t))
	var z := TUNNEL.z + TUNNEL_LENGTH * (0.48 - 0.90 * pow(t, 1.7))
	var sway := Vector3(sin(clock * 1.9) * 1.1, cos(clock * 1.4) * 0.9, 0) * (1.0 - t)
	var at := Vector3(TUNNEL.x, TUNNEL.y, z) + sway
	_aim(camera, at, Vector3(TUNNEL.x, TUNNEL.y, z - 14.0), lerpf(62.0, 100.0, t * t), t * 2.6)
	if t < 0.5:
		_hud.fade(Color.BLACK, 1.0 - _ramp(7.6, 8.2))
	else:
		_hud.fade(Color(1.0, 0.95, 0.88), _ramp(INTRO_END - 0.9, INTRO_END))
	return clock >= INTRO_END


## The heart gathers the memories, they build the island, Deniz wakes.
func _ending(camera: Camera3D) -> bool:
	var white := Color(1.0, 0.95, 0.88)
	if clock < 3.0:
		var pull := _ramp(0.6, 2.9)
		_world.heart_radius = lerpf(1.5, 0.05, pull)
		_world.heart_speed = lerpf(0.7, 11.0, pull)
		_world.heart.scale = Vector3.ONE * (1.0 + 0.7 * pull)
		var core: Vector3 = _world.heart.global_position
		_aim(camera, core + Vector3(0, 2.2 - pull, 8.5 - 3.0 * pull).rotated(Vector3.UP, clock * 0.35), core, 50.0)
		_hud.fade(white, _ramp(2.4, 3.0))
		if _cue(0.1):
			_hud.caption("All three. In the right order.")
		if _cue(1.0):
			_sound.play("dive", 1.3)
		return false
	if clock < 11.6:
		_backdrop.set_shader_parameter("joy", 1.0)
		var starts := [3.0, 4.2, 5.9, 7.6, 9.2]
		var lines := ["", "Six. The puppy followed him all the way home.", "Nine. Nine candles, one breath.", "Twelve. The house with the blue door.", "All of it, still here."]
		for i in 5:
			if _cue(starts[i]):
				_hud.caption(lines[i])
				if i > 0:
					_sound.play("place", [1.0, 1.0, 1.122, 1.26, 1.498][i])
			var age: float = clock - starts[i]
			var piece := _pieces[i]
			piece.visible = age > 0.0
			if age > 0.0:
				var settle := 1.0 if i == 0 else 1.0 - exp(-age * 5.5) * cos(age * 11.0)
				piece.scale = piece.get_meta("size") * maxf(0.01, settle)
				piece.position = piece.get_meta("rest") + Vector3.UP * (0.0 if i == 0 else 2.6 * exp(-age * 5.0))
		_child.mood = 1.0
		_child.idle()
		for i in _sparks.size():
			var start: float = starts[1 + i % 4]
			var age: float = clock - start
			_sparks[i].visible = age > 0.0 and age < 2.6
			if _sparks[i].visible:
				var a := i * 2.4 + age * 1.6
				var center: Vector3 = _pieces[1 + i % 4].get_meta("rest")
				_sparks[i].position = center + Vector3(cos(a) * (0.5 + age * 0.45), 0.2 + age * (0.7 + 0.03 * i), sin(a) * (0.5 + age * 0.45))
				_sparks[i].scale = Vector3.ONE * 0.06 * (1.0 - age / 2.6)
		var turn := lerpf(-0.55, 0.38, _ramp(3.0, 11.6))
		var away := lerpf(11.5, 9.2, _ramp(3.0, 9.0))
		_aim(camera, ISLAND + Vector3(sin(turn) * away, 3.4, cos(turn) * away), ISLAND + Vector3(0, 0.75, 0), 36.0)
		_hud.fade(white, maxf(1.0 - _ramp(3.0, 3.8), _ramp(11.0, 11.6)))
		return false
	if _cue(11.6):
		_hud.caption("")
		_sound.play("caught")
		for bubble in _bubbles:
			bubble.root.show()
	_orbit(2.1, 4.45, 0.6)
	hero.eyes_open = _ramp(12.5, 13.1)
	hero.mood = lerpf(-0.5, 1.0, _ramp(12.9, 13.9))
	_aim(camera, STAGE + Vector3(0.2, 4.0, 7.6 - 0.8 * _ramp(11.6, 15.0)), STAGE + Vector3(0, 3.85, 0), 32.0)
	_hud.fade(white, 1.0 - _ramp(11.6, 12.5))
	if _cue(13.2):
		_hud.caption("He remembers where he was.")
	return clock >= ENDING_END
