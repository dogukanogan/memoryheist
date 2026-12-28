extends RefCounted
## The three memories, built from sculpted meshes and simple shapes. Each stands about one unit tall.

const Model = preload("res://models/memories.glb")
static var _meshes := {}


static func mesh(name_: String) -> Mesh:
	if _meshes.is_empty():
		var source := Model.instantiate()
		for node in source.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(node.name)] = node.mesh
		source.free()
	return _meshes[name_]


static func paint(color: Color, glow := 0.0, rough := 0.55) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material


static func add(parent: Node3D, shape: Mesh, at: Vector3, size: Vector3, material: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.position = at
	node.scale = size
	node.rotation = turn
	node.material_override = material
	parent.add_child(node)
	return node


static func ball() -> SphereMesh:
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	return shape


static func tube(top := 0.5, bottom := 0.5) -> CylinderMesh:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = 1.0
	shape.radial_segments = 40
	return shape


static func build(kind: String) -> Node3D:
	var root := Node3D.new()
	match kind:
		"puppy": _puppy(root)
		"birthday": _birthday(root)
		"home": _home(root)
	return root


static func _puppy(root: Node3D) -> void:
	var cream := paint(Color(0.95, 0.80, 0.58), 0.12)
	var brown := paint(Color(0.42, 0.22, 0.10), 0.08)
	var dark := paint(Color(0.03, 0.02, 0.02), 0.0, 0.1)
	add(root, mesh("dog"), Vector3.ZERO, Vector3.ONE, cream)
	add(root, mesh("dog_ears"), Vector3.ZERO, Vector3.ONE, brown)
	for side in [-1.0, 1.0]:
		add(root, ball(), Vector3(side * 0.10, 0.97, 0.605), Vector3(0.07, 0.085, 0.05), dark)
		add(root, ball(), Vector3(side * 0.10 + 0.012, 0.985, 0.632), Vector3.ONE * 0.02, paint(Color.WHITE, 1.0))
	add(root, ball(), Vector3(0, 0.89, 0.765), Vector3(0.085, 0.06, 0.06), dark)
	add(root, tube(), Vector3(0, 0.70, 0.31), Vector3(0.36, 0.05, 0.34), paint(Color(0.85, 0.10, 0.14), 0.2), Vector3(0.35, 0, 0))


static func _birthday(root: Node3D) -> void:
	var cream := paint(Color(1.0, 0.90, 0.82), 0.10)
	var pink := paint(Color(1.0, 0.42, 0.58), 0.15)
	add(root, tube(), Vector3(0, 0.03, 0), Vector3(1.10, 0.05, 1.10), paint(Color(0.75, 0.80, 0.90), 0.05, 0.2))
	add(root, tube(), Vector3(0, 0.21, 0), Vector3(0.92, 0.32, 0.92), cream)
	add(root, tube(), Vector3(0, 0.37, 0), Vector3(0.96, 0.07, 0.96), pink)
	add(root, tube(), Vector3(0, 0.51, 0), Vector3(0.58, 0.24, 0.58), cream)
	add(root, tube(), Vector3(0, 0.63, 0), Vector3(0.62, 0.06, 0.62), pink)
	for i in 12:
		var a := TAU * i / 12.0
		add(root, ball(), Vector3(cos(a) * 0.47, 0.33 - 0.05 * (i % 2), sin(a) * 0.47), Vector3(0.10, 0.17, 0.10), pink)
	for i in 9:
		var a := TAU * i / 8.0
		var spot := Vector3(cos(a), 0, sin(a)) * (0.0 if i == 8 else 0.21)
		add(root, tube(), spot + Vector3.UP * 0.74, Vector3(0.035, 0.18, 0.035), paint([Color(0.4, 0.7, 1.0), Color(1.0, 0.85, 0.4), Color(0.6, 1.0, 0.7)][i % 3], 0.3))
		add(root, ball(), spot + Vector3.UP * 0.87, Vector3(0.045, 0.085, 0.045), paint(Color(1.0, 0.62, 0.20), 3.5))


static func _home(root: Node3D) -> void:
	var block := mesh("block")
	var wall := paint(Color(0.94, 0.88, 0.78), 0.08)
	var roof := paint(Color(0.72, 0.25, 0.18), 0.10)
	var glass := paint(Color(1.0, 0.78, 0.38), 1.6)
	var blue := paint(Color(0.12, 0.38, 0.78), 0.25)
	add(root, block, Vector3(0, 0.30, 0), Vector3(0.95, 0.60, 0.75), wall)
	var gable := PrismMesh.new()
	add(root, gable, Vector3(0, 0.75, 0), Vector3(0.95, 0.36, 0.70), wall)
	for side in [-1.0, 1.0]:
		add(root, block, Vector3(side * 0.29, 0.77, 0), Vector3(0.76, 0.09, 0.95), roof, Vector3(0, 0, side * -0.65))
		add(root, block, Vector3(side * 0.30, 0.34, 0.375), Vector3(0.20, 0.22, 0.05), glass)
		add(root, block, Vector3(side * 0.30, 0.21, 0.40), Vector3(0.26, 0.05, 0.08), blue)
	add(root, block, Vector3(0, 0.22, 0.375), Vector3(0.21, 0.42, 0.06), blue)
	add(root, ball(), Vector3(0.07, 0.21, 0.415), Vector3.ONE * 0.03, glass)
	add(root, tube(), Vector3(0, 0.71, 0.355), Vector3(0.18, 0.04, 0.18), glass, Vector3(PI / 2, 0, 0))
	add(root, block, Vector3(0.27, 1.0, -0.15), Vector3(0.15, 0.34, 0.15), roof)


## A soap-bubble shell. `life` 1 is a vivid memory, 0 is a forgotten one.
static func bubble(size: float, color: Color) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/bubble.gdshader")
	material.set_shader_parameter("tint", color)
	var node := MeshInstance3D.new()
	node.mesh = ball()
	node.scale = Vector3.ONE * size
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
