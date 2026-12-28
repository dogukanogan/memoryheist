extends Node3D
## A stylised figure made from simple shapes, animated in code.

const World = preload("res://scripts/world.gd")

var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _torso: Node3D
var _head: Node3D
var _tail: Array[MeshInstance3D] = []
var _loot: Array[MeshInstance3D] = []
var _xray: ShaderMaterial
var _phase := 0.0
var _heading := 0.0


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	return mesh


func _ball(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _limb(at: Vector3, radius: float, length: float, material: Material, end: Material, end_size: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	World.part(pivot, _capsule(radius, length), Vector3.DOWN * length * 0.45, material)
	World.part(pivot, _box(end_size), Vector3(0, -length * 0.92, -end_size.z * 0.18), end)
	return pivot


func build_guard(accent := Color(0.25, 0.92, 1.0), hunter := false) -> void:
	var coat := World.paint(Color(0.10, 0.20, 0.36), 0, 0.55, 0.1)
	var armor := World.paint(Color(0.72, 0.78, 0.86), 0, 0.28, 0.55)
	var dark := World.paint(Color(0.05, 0.06, 0.09), 0, 0.4, 0.4)
	var cyan := World.paint(accent, 3.2)
	_common(coat, dark, 0.13)
	World.part(_torso, _capsule(0.33, 0.95), Vector3.UP * 0.35, coat)
	World.part(_torso, _box(Vector3(0.62, 0.42, 0.50)), Vector3(0, 0.50, 0), armor)
	World.part(_torso, _box(Vector3(0.10, 0.20, 0.03)), Vector3(0, 0.52, -0.26), cyan)
	World.part(_torso, _box(Vector3(0.40, 0.50, 0.20)), Vector3(0, 0.42, 0.32), dark)
	World.part(_torso, _box(Vector3(0.06, 0.40, 0.02)), Vector3(-0.10, 0.42, 0.43), cyan)
	World.part(_torso, _box(Vector3(0.06, 0.40, 0.02)), Vector3(0.10, 0.42, 0.43), cyan)
	World.part(_torso, _box(Vector3(0.70, 0.10, 0.56)), Vector3(0, 0.06, 0), dark)
	for side in [-1.0, 1.0]:
		World.part(_torso, _ball(0.19), Vector3(side * 0.40, 0.66, 0), armor)
	World.part(_head, _ball(0.27), Vector3.ZERO, armor)
	World.part(_head, _box(Vector3(0.42, 0.11, 0.18)), Vector3(0, 0.01, -0.19), cyan)
	World.part(_head, World.cylinder(0.24, 0.31, 0.12), Vector3(0, 0.21, 0), coat)
	World.part(_head, _box(Vector3(0.40, 0.03, 0.22)), Vector3(0, 0.16, -0.30), dark)
	if hunter:
		_add_xray(accent)
		return
	_add_lamp()
	_add_xray(Color(0.15, 0.75, 1.0))
	_xray.set_shader_parameter("hidden_only", true)
	highlight(0.8)


func _add_lamp() -> void:
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.7, 0)
	lamp.light_color = Color(0.62, 0.90, 1.0)
	lamp.light_energy = 2.6
	lamp.omni_range = 9.0
	lamp.shadow_enabled = true
	# The guard's own body should not block the light it carries.
	lamp.shadow_caster_mask = 1
	add_child(lamp)
	for mesh in find_children("*", "MeshInstance3D", true, false):
		mesh.layers = 2


func build_thief(player := false) -> void:
	var cloth := World.paint(Color(0.13, 0.07, 0.17), 0, 0.8, 0.0)
	var hood := World.paint(Color(0.24, 0.10, 0.30), 0, 0.75, 0.0)
	var scarf := World.paint(Color(1.0, 0.16, 0.45), 1.5)
	var bag := World.paint(Color(0.32, 0.20, 0.14), 0, 0.8, 0.0)
	_common(cloth, hood, 0.10)
	World.part(_torso, _capsule(0.26, 0.90), Vector3.UP * 0.32, cloth)
	World.part(_torso, _capsule(0.24, 0.56), Vector3(0, 0.38, 0.28), bag)
	World.part(_torso, World.cylinder(0.25, 0.30, 0.16), Vector3.UP * 0.74, scarf)
	World.part(_head, _ball(0.26), Vector3.ZERO, hood)
	World.part(_head, World.cylinder(0.0, 0.22, 0.34), Vector3(0, 0.16, 0.10), hood)
	World.part(_head, _box(Vector3(0.30, 0.07, 0.10)), Vector3(0, 0.0, -0.21), scarf)
	for i in 5:
		_tail.append(World.part(_torso, _box(Vector3(0.15 - i * 0.015, 0.05, 0.19)), Vector3(0, 0.72, 0.30 + i * 0.17), scarf))
	for i in 2:
		var gem := _ball(0.15)
		gem.radial_segments = 6
		gem.rings = 1
		var node := World.part(_torso, gem, Vector3(-0.12 + 0.24 * i, 0.72, 0.36), World.paint(Color(1.0, 0.7, 0.22), 3.0))
		node.visible = false
		_loot.append(node)
	var rim := OmniLight3D.new()
	rim.position = Vector3(0, 1.6, 0.8)
	rim.light_color = Color(1.0, 0.25, 0.55)
	rim.light_energy = 1.4
	rim.omni_range = 4.0
	add_child(rim)
	if player:
		_add_lamp()
	_add_xray(Color(1.0, 0.2, 0.5))
	if player:
		_xray.set_shader_parameter("hidden_only", true)
		highlight(0.8)


func _add_xray(tint: Color) -> void:
	_xray = ShaderMaterial.new()
	_xray.shader = load("res://shaders/xray.gdshader")
	_xray.set_shader_parameter("tint", tint)
	for mesh in find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = _xray


func _common(cloth: Material, boots: Material, thickness: float) -> void:
	_torso = Node3D.new()
	_torso.position.y = 0.82
	add_child(_torso)
	_head = Node3D.new()
	_head.position.y = 1.03
	_torso.add_child(_head)
	for side in [-1.0, 1.0]:
		var leg := _limb(Vector3(side * 0.17, 0.84, 0), thickness, 0.80, cloth, boots, Vector3(0.20, 0.14, 0.34))
		add_child(leg)
		_legs.append(leg)
		var arm := _limb(Vector3(side * 0.42, 0.62, 0), thickness * 0.85, 0.66, cloth, boots, Vector3(0.16, 0.16, 0.16))
		_torso.add_child(arm)
		_arms.append(arm)


func carry(count: int) -> void:
	for i in _loot.size():
		_loot[i].visible = i < count


func highlight(strength: float) -> void:
	_xray.set_shader_parameter("strength", strength)


## Hands up, knees bent.
func surrender(delta: float) -> void:
	var blend := 1.0 - exp(-delta * 7.0)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_arms[i].rotation.x = lerpf(_arms[i].rotation.x, 0.0, blend)
		_arms[i].rotation.z = lerpf(_arms[i].rotation.z, side * -2.75, blend)
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, 0.0, blend)
	_torso.rotation.x = lerpf(_torso.rotation.x, 0.08, blend)


func face(direction: Vector3, delta: float) -> void:
	if direction.length_squared() > 0.001:
		_heading = lerp_angle(_heading, atan2(-direction.x, -direction.z), 1.0 - exp(-delta * 13.0))
		rotation.y = _heading


## `speed` is in metres per second. Returns true on each footfall.
func animate(speed: float, delta: float) -> bool:
	var before := floori(_phase / PI)
	var effort := clampf(speed / 6.5, 0.0, 1.2)
	_phase += delta * (2.0 + speed * 1.75) if speed > 0.2 else 0.0
	var swing := sin(_phase) * effort * 0.95
	var blend := 1.0 - exp(-delta * 18.0)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, swing * side, blend)
		_arms[i].rotation.x = lerpf(_arms[i].rotation.x, -swing * side * 0.9 + 0.12, blend)
		_arms[i].rotation.z = side * -0.10
	var idle := sin(Time.get_ticks_msec() * 0.0022) * 0.015
	_torso.position.y = 0.82 + absf(cos(_phase)) * effort * 0.09 + idle
	_torso.rotation.x = lerpf(_torso.rotation.x, -effort * 0.24, blend)
	for i in _tail.size():
		var wave := Time.get_ticks_msec() * 0.009 - i * 0.8
		_tail[i].position.y = 0.72 - i * 0.07 * (1.0 - effort) + sin(wave) * 0.03 * i
		_tail[i].position.x = sin(wave * 0.8) * 0.03 * i
	return speed > 0.2 and floori(_phase / PI) != before
