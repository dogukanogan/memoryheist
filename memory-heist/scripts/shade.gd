extends Node3D
## The Forgetting: a hooded wisp. The same figure hunts in one mode and steals in the other.

const Model = preload("res://models/shade.glb")
const Memory = preload("res://scripts/memory.gd")

var _body: MeshInstance3D
var _skin: ShaderMaterial
var _xray: ShaderMaterial
var _eyes: Node3D
var _loot: Array[Node3D] = []
var _heading := 0.0
var _phase := 0.0
var _clock := randf() * 9.0
var _gone := 0.0


func build(tint: Color) -> void:
	var source := Model.instantiate()
	_body = MeshInstance3D.new()
	_body.mesh = source.find_children("*", "MeshInstance3D", true, false)[0].mesh
	source.free()
	_skin = ShaderMaterial.new()
	_skin.shader = load("res://shaders/shade.gdshader")
	_skin.set_shader_parameter("tint", tint)
	_xray = ShaderMaterial.new()
	_xray.shader = load("res://shaders/xray.gdshader")
	_xray.set_shader_parameter("tint", tint)
	_body.material_override = _skin
	_body.material_overlay = _xray
	_body.rotation.y = PI
	add_child(_body)
	_eyes = Node3D.new()
	_body.add_child(_eyes)
	var glow := Memory.paint(tint.lerp(Color.WHITE, 0.55), 5.0)
	for side in [-1.0, 1.0]:
		Memory.add(_eyes, Memory.ball(), Vector3(side * 0.13, 1.53, 0.30), Vector3(0.10, 0.17, 0.07), glow, Vector3(0, 0, side * 0.25))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.4, -0.9)
	light.light_color = tint
	light.light_energy = 1.3
	light.omni_range = 4.5
	add_child(light)


## Shows what the shade has taken, by memory kind.
func carry(kinds: Array) -> void:
	for node in _loot:
		node.queue_free()
	_loot.clear()
	for i in kinds.size():
		var item: Node3D = Memory.build(kinds[i])
		item.scale = Vector3.ONE * 0.42
		item.position = Vector3(-0.4 + 0.8 * i, 2.5, 0)
		add_child(item)
		_loot.append(item)


func highlight(strength: float) -> void:
	_xray.set_shader_parameter("strength", strength)


## Half dissolved while it passes through a wall.
func slip(on: bool, delta: float) -> void:
	_gone = move_toward(_gone, 0.38 if on else 0.0, delta * 3.0)
	_skin.set_shader_parameter("gone", _gone)


## Caught: it comes apart into light.
func dissolve(delta: float) -> void:
	_gone = minf(1.0, _gone + delta * 0.55)
	_skin.set_shader_parameter("gone", _gone)
	_eyes.scale = Vector3.ONE * maxf(0.01, 1.0 - _gone * 2.0)


func face(direction: Vector3, delta: float) -> void:
	if direction.length_squared() > 0.001:
		_heading = lerp_angle(_heading, atan2(-direction.x, -direction.z), 1.0 - exp(-delta * 11.0))
		rotation.y = _heading


## `speed` is in metres per second. Returns true once per breath while it moves.
func animate(speed: float, delta: float) -> bool:
	var before := floori(_phase)
	_clock += delta
	_phase += delta * speed * 0.55
	_body.position.y = 0.12 + sin(_clock * 2.3) * 0.09
	_body.rotation.x = lerpf(_body.rotation.x, clampf(speed / 6.0, 0.0, 1.0) * 0.30, 1.0 - exp(-delta * 8.0))
	_body.rotation.z = sin(_clock * 1.6) * 0.05
	return speed > 0.2 and floori(_phase) != before
