extends Node3D
## Deniz: the person whose mind this is. The same figure plays the intro and walks the maze.
## Built from models/deniz.glb, which tools/sculpt.py generates.

const Model = preload("res://models/deniz.glb")
const FEET := 4.0

var figure: Node3D
var head: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _skin: ShaderMaterial
var _eye: ShaderMaterial
var _lid: ShaderMaterial
var _xray: ShaderMaterial
var _meshes := {}
var _phase := 0.0
var _heading := 0.0
var _blink := 2.0
var _clock := 0.0
## 1 is happy, -1 is sad.
var mood := 1.0
var eyes_open := 1.0
var look := Vector2.ZERO


func _ready() -> void:
	if figure == null:
		build()


func _shader(path: String, values := {}) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(path)
	for key in values:
		material.set_shader_parameter(key, values[key])
	return material


func _cloth(color: Color, extra := {}) -> ShaderMaterial:
	var values := {"tint": color}
	values.merge(extra)
	return _shader("res://shaders/fabric.gdshader", values)


func _put(parent: Node3D, part: String, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _meshes[part]
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


func _joint(at: Vector3, parent: Node3D) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


func build(height := 5.4) -> void:
	var source := Model.instantiate()
	for mesh in source.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(mesh.name)] = mesh.mesh
	source.free()
	_skin = _shader("res://shaders/skin.gdshader")
	_eye = _shader("res://shaders/eye.gdshader")
	_lid = _shader("res://shaders/lid.gdshader")
	var hair := _cloth(Color(0.10, 0.050, 0.028), {"strands": 1.0, "bump": 0.0})
	var blue := _cloth(Color(0.10, 0.17, 0.27), {"weave": 95.0})
	var black := _cloth(Color(0.055, 0.058, 0.075), {"weave": 80.0})
	var white := _cloth(Color(0.86, 0.86, 0.84), {"weave": 110.0, "bump": 0.05})
	var denim := _cloth(Color(0.10, 0.17, 0.31), {"weave": 120.0, "bump": 0.3})
	var rib := _cloth(Color(0.035, 0.037, 0.05), {"weave": 130.0, "bump": 0.35})
	var star := StandardMaterial3D.new()
	star.albedo_color = Color(1.0, 0.72, 0.22)
	star.emission_enabled = true
	star.emission = Color(1.0, 0.62, 0.18)
	star.emission_energy_multiplier = 0.9

	figure = _joint(Vector3.ZERO, self)
	figure.scale = Vector3.ONE * height / 5.4
	var body := _joint(Vector3(0, FEET, 0), figure)
	for pair in [["shirt", white], ["jacket", black], ["hem", rib]]:
		_put(body, pair[0], pair[1])
	head = _joint(Vector3(0, FEET - 1.0, 0), figure)
	var crown := _joint(Vector3(0, 1.0, 0), head)
	_put(crown, "skin", _skin)
	_put(crown, "hair", hair)
	_put(crown, "hood", blue)
	_put(body, "strings", white)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	for side in [-1.0, 1.0]:
		var eye := _joint(Vector3(side * 0.345, 0.06, 0.575), crown)
		var white_ball := MeshInstance3D.new()
		white_ball.mesh = ball
		white_ball.material_override = _eye
		white_ball.scale = Vector3(0.295, 0.325, 0.30)
		eye.add_child(white_ball)
		var lid := MeshInstance3D.new()
		lid.mesh = ball
		lid.material_override = _lid
		lid.scale = Vector3(0.311, 0.341, 0.316)
		eye.add_child(lid)
		var brow := _put(crown, "brow", _cloth(Color(0.075, 0.035, 0.02)), Vector3(side * 0.37, 0.485, 0.85))
		brow.scale.x = side
		_brows.append(brow)
		var arm := _joint(Vector3(side * 0.66, FEET - 1.52, 0), figure)
		_put(arm, "sleeve", black)
		_put(arm, "cuff", rib)
		_put(arm, "hand", _skin_plain())
		_arms.append(arm)
		var leg := _joint(Vector3(side * 0.28, FEET - 2.62, 0), figure)
		_put(leg, "leg", denim)
		_put(leg, "shoe", _cloth(Color(0.62, 0.12, 0.13)))
		_put(leg, "sole", white)
		_legs.append(leg)
	# An original print: one small star, the first memory.
	var badge := MeshInstance3D.new()
	badge.mesh = _star(0.17, 0.075, 0.03)
	badge.material_override = star
	badge.position = Vector3(0, -1.86, 0.475)
	body.add_child(badge)


func _skin_plain() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.93, 0.62, 0.46)
	material.roughness = 0.5
	return material


func _star(outer: float, inner: float, depth: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a := PI / 2 + i * PI / 5
		var b := a + PI / 5
		var ra := outer if i % 2 == 0 else inner
		var rb := inner if i % 2 == 0 else outer
		tool.add_vertex(Vector3(0, 0, depth))
		tool.add_vertex(Vector3(cos(b) * rb, sin(b) * rb, 0))
		tool.add_vertex(Vector3(cos(a) * ra, sin(a) * ra, 0))
	tool.generate_normals()
	return tool.commit()


## Turns the figure into the player: faces -Z, carries a lamp and shows behind walls.
func become_player() -> void:
	figure.rotation.y = PI
	_xray = _shader("res://shaders/xray.gdshader", {"tint": Color(1.0, 0.62, 0.35), "hidden_only": true, "strength": 0.55})
	for mesh in find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = _xray
		mesh.layers = 2
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.9, 0)
	lamp.light_color = Color(1.0, 0.86, 0.68)
	lamp.light_energy = 2.3
	lamp.omni_range = 9.0
	lamp.shadow_enabled = true
	lamp.shadow_caster_mask = 1
	add_child(lamp)


func face(direction: Vector3, delta: float) -> void:
	if direction.length_squared() > 0.001:
		_heading = lerp_angle(_heading, atan2(-direction.x, -direction.z), 1.0 - exp(-delta * 13.0))
		rotation.y = _heading


func _process(delta: float) -> void:
	_clock += delta
	_blink -= delta
	if _blink < -0.16:
		_blink = randf_range(1.8, 4.2)
	var shut := 1.0 - absf(clampf(-_blink / 0.16, 0.0, 1.0) * 2.0 - 1.0) if _blink < 0.0 else 0.0
	_lid.set_shader_parameter("open", clampf(eyes_open - shut, 0.0, 1.0))
	_eye.set_shader_parameter("look", look)
	_skin.set_shader_parameter("smile", mood)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_brows[i].rotation.z = side * lerpf(-0.34, -0.06, (mood + 1.0) / 2.0)
		_brows[i].position.y = 0.475 + 0.025 * mood


## Standing still, for the intro.
func idle() -> void:
	head.rotation = Vector3(sin(_clock * 0.9) * 0.02, sin(_clock * 0.55) * 0.07, sin(_clock * 0.7) * 0.025)
	figure.position.y = sin(_clock * 1.7) * 0.012
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_arms[i].rotation = Vector3(-0.42, side * -0.35, side * 0.20)


## Same contract as the other figures: speed in m/s, returns true on each footfall.
func animate(speed: float, delta: float) -> bool:
	var before := floori(_phase / PI)
	var effort := clampf(speed / 6.5, 0.0, 1.1)
	_phase += delta * (2.0 + speed * 1.75) if speed > 0.2 else 0.0
	var swing := sin(_phase) * effort * 0.95
	var blend := 1.0 - exp(-delta * 18.0)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, swing * side, blend)
		_arms[i].rotation.x = lerpf(_arms[i].rotation.x, -swing * side * 0.9, blend)
		_arms[i].rotation.z = side * 0.16
	figure.position.y = absf(cos(_phase)) * effort * 0.10
	head.rotation.z = sin(_phase) * effort * 0.05
	return speed > 0.2 and floori(_phase / PI) != before
