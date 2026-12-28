extends Node3D
## Builds the inside of the mind from the tile map and keeps its fog of war.

const Level = preload("res://scripts/level.gd")
const Memory = preload("res://scripts/memory.gd")
const T := Level.TILE
const WALL_HEIGHT := 2.3
const REMEMBERED := 0.13

var grid
var sight: PackedFloat32Array
var scan: PackedColorArray
var seen := {}
## Title and result screens light the whole map.
var reveal := 0.0
var memories := {}
var heart: Node3D
## Memories already back in the heart, circling it.
var restored: Array[Node3D] = []
var heart_radius := 1.5
var heart_speed := 0.7
var _heart_light: OmniLight3D
var _heart_turn := 0.0
var _fog: Image
var _fog_texture: ImageTexture
var _materials: Array[ShaderMaterial] = []
var _pending: Array = []
var _ripples: Array = []
var _clock := 0.0
var _alarm := 0.0
var alarm := false
## Tiles lit by the hunters' torches in escape mode.
var torches := {}


func setup(map, recall: bool) -> void:
	grid = map
	sight.resize(grid.tiles.length())
	scan.resize(grid.tiles.length())
	scan.fill(Color.BLACK)
	_fog = Image.create(grid.width, grid.height, false, Image.FORMAT_RGBAH)
	_fog_texture = ImageTexture.create_from_image(_fog)
	_build_environment()
	_build_floor()
	_build_walls()
	for index in grid.find_all("K"):
		_build_memory(index)
	if recall:
		_build_heart()
	else:
		for index in grid.find_all("X"):
			_build_gate(index)


func _shader(path: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(path)
	material.set_shader_parameter("fog_map", _fog_texture)
	material.set_shader_parameter("fog_soft", _fog_texture)
	material.set_shader_parameter("map_size", Vector2(grid.width, grid.height))
	material.set_shader_parameter("tile_size", T)
	_materials.append(material)
	return material


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.022, 0.012, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.52, 0.86)
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.0
	env.ssr_enabled = true
	env.ssr_max_steps = 40
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.72, 0.58, 0.95)
	env.volumetric_fog_length = 70.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-58, 34, 0)
	moon.light_color = Color(0.80, 0.74, 1.0)
	moon.light_energy = 0.85
	moon.light_volumetric_fog_energy = 0.15
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 90.0
	add_child(moon)


func _build_floor() -> void:
	var kinds := Image.create(grid.width, grid.height, false, Image.FORMAT_R8)
	var lookup := {"g": 1, "m": 2, "w": 3}
	for index in grid.tiles.length():
		var c: Vector2i = grid.cell(index)
		kinds.set_pixel(c.x, c.y, Color(lookup.get(grid.tiles[index], 0) / 10.0, 0, 0))
	var size := Vector2(grid.width * T, grid.height * T)
	var plane := PlaneMesh.new()
	plane.size = size
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = plane
	floor_node.position = Vector3(size.x / 2, 0, size.y / 2)
	var material := _shader("res://shaders/floor.gdshader")
	material.set_shader_parameter("tile_map", ImageTexture.create_from_image(kinds))
	floor_node.material_override = material
	add_child(floor_node)


func _build_walls() -> void:
	var walls: Array[int] = grid.find_all("#")
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = Memory.mesh("block")
	many.instance_count = walls.size()
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(T, 6.0, T)
	for i in walls.size():
		var spot := Level.center(grid, walls[i])
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(T * 1.03, WALL_HEIGHT, T * 1.03)), spot + Vector3.UP * WALL_HEIGHT / 2))
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = spot
		body.add_child(collider)
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	var material := _shader("res://shaders/wall.gdshader")
	material.set_shader_parameter("wall_height", WALL_HEIGHT)
	node.material_override = material
	add_child(node)
	add_child(body)


static func paint(color: Color, glow := 0.0, rough := 0.5, metal := 0.2) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	material.metallic = metal
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material


static func part(parent: Node3D, mesh: Mesh, position_: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = position_
	node.material_override = material
	parent.add_child(node)
	return node


static func cylinder(top: float, bottom: float, height: float, sides := 24) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	return mesh


func _beam(parent: Node3D, color: Color, radius: float, height: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/beam.gdshader")
	material.set_shader_parameter("tint", color)
	var tube := cylinder(radius, radius, height)
	tube.cap_top = false
	tube.cap_bottom = false
	part(parent, tube, Vector3.UP * height / 2, material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return material


func _build_memory(index: int) -> void:
	var info := Level.memory_at(grid, index)
	var root := Node3D.new()
	root.position = Level.center(grid, index)
	add_child(root)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.80
	ring.outer_radius = 0.88
	part(root, ring, Vector3.UP * 0.06, paint(info.color, 1.8))
	var item := Node3D.new()
	root.add_child(item)
	var model := Memory.build(info.kind)
	model.position.y = -0.5
	item.add_child(model)
	item.add_child(Memory.bubble(1.75, info.color))
	var beam := _beam(root, info.color * 0.6, 0.42, 13.0)
	var light := OmniLight3D.new()
	light.position = Vector3.UP * 1.7
	light.light_color = info.color
	light.light_energy = 2.2
	light.omni_range = 5.5
	root.add_child(light)
	memories[index] = {"item": item, "beam": beam, "light": light, "color": info.color}


## The heart floats above the walls, so it is visible from most of the maze.
func _build_heart() -> void:
	var root := Node3D.new()
	root.position = Level.center(grid, Level.heart(grid))
	add_child(root)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.12
	ring.outer_radius = 1.24
	part(root, ring, Vector3.UP * 0.06, paint(Color(1.0, 0.86, 0.62), 2.0))
	heart = Node3D.new()
	heart.position.y = 4.3
	root.add_child(heart)
	part(heart, Memory.ball(), Vector3.ZERO, paint(Color(1.0, 0.72, 0.45), 2.2)).scale = Vector3.ONE * 0.62
	heart.add_child(Memory.bubble(1.5, Color(1.0, 0.75, 0.5)))
	_beam(root, Color(1.0, 0.78, 0.5) * 0.35, 1.15, 13.0)
	_heart_light = OmniLight3D.new()
	_heart_light.light_color = Color(1.0, 0.80, 0.58)
	_heart_light.light_energy = 2.5
	_heart_light.omni_range = 9.0
	heart.add_child(_heart_light)


func _build_gate(index: int) -> void:
	var root := Node3D.new()
	root.position = Level.center(grid, index)
	add_child(root)
	var steel := paint(Color(0.22, 0.25, 0.30), 0, 0.35, 0.8)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.95
	ring_mesh.outer_radius = 1.2
	part(root, ring_mesh, Vector3.UP * 0.08, steel)
	var lamp := paint(Color(0.62, 0.30, 1.0), 2.5)
	var disc := part(root, cylinder(0.92, 0.92, 0.05, 32), Vector3.UP * 0.05, lamp)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var beam := _beam(root, Color(0.62, 0.30, 1.0), 0.9, 13.0)
	beam.set_shader_parameter("strength", 0.6)
	var light := OmniLight3D.new()
	light.position = Vector3.UP * 1.2
	light.light_color = Color(0.62, 0.35, 1.0)
	light.omni_range = 5.0
	light.light_energy = 2.0
	root.add_child(light)


func take_memory(index: int, stolen := false) -> void:
	var memory: Dictionary = memories[index]
	memory.item.hide()
	memory.light.light_energy = 0.4
	memory.beam.set_shader_parameter("strength", 0.0)
	if stolen:
		memory.beam.set_shader_parameter("strength", 1.0)
		memory.beam.set_shader_parameter("tint", Color(1.0, 0.12, 0.10))
		memory.light.light_color = Color(1.0, 0.15, 0.1)


func return_memory(index: int) -> void:
	memories[index].item.show()
	light_memory(index)


## Only the memory whose turn it is keeps its beam.
func light_memory(index: int) -> void:
	for key in memories:
		var on: bool = key == index
		memories[key].beam.set_shader_parameter("strength", 2.4 if on else 0.0)
		memories[key].light.light_energy = 2.6 if on else 0.5
		memories[key].item.scale = Vector3.ONE * (1.0 if on else 0.72)


func restore(kind: String) -> void:
	var model := Memory.build(kind)
	model.scale = Vector3.ONE * 0.95
	heart.add_child(model)
	restored.append(model)
	_heart_light.light_energy += 1.2


## Sends a scan across the floor, one tile after another in expansion order.
func play_scan(tiles: Array, color: Color, pace: float, on_tile: Callable) -> void:
	for i in tiles.size():
		_pending.append({"at": _clock + i * pace, "tile": tiles[i], "color": color, "call": on_tile, "order": i})


func scan_level(index: int) -> float:
	var c := scan[index]
	return maxf(c.r, maxf(c.g, c.b))


## A glowing line along a planned route, drawn on top of the floor.
func ribbon(points: Array, color: Color, width := 0.34, through := true) -> MeshInstance3D:
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = through
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_fog = true
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	if points.size() < 2:
		return node
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for i in points.size() - 1:
		var from: Vector3 = points[i] + Vector3.UP * 0.16
		var to: Vector3 = points[i + 1] + Vector3.UP * 0.16
		if from.distance_to(to) < 0.01:
			continue
		var along := from.direction_to(to) * width * 0.5
		var side := along.cross(Vector3.UP)
		for corner in [from - along + side, to + along + side, to + along - side, from - along + side, to + along - side, from - along - side]:
			mesh.surface_add_vertex(corner)
	mesh.surface_end()
	return node


func ripple(at: Vector3, color: Color, size := 9.0) -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(size, size)
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/ripple.gdshader")
	material.set_shader_parameter("tint", color)
	var node := part(self, quad, at + Vector3.UP * 0.12, material)
	_ripples.append({"node": node, "material": material, "age": 0.0})


func update_fog(delta: float, visible_now: Dictionary) -> void:
	_clock += delta
	for entry in _pending.filter(func(e): return e.at <= _clock):
		scan[entry.tile] = entry.color.srgb_to_linear() * 2.6
		seen[entry.tile] = true
		if entry.call.is_valid():
			entry.call.call(entry.tile, entry.order)
	_pending = _pending.filter(func(e): return e.at > _clock)

	for index in visible_now:
		seen[index] = true
	for index in grid.tiles.length():
		if grid.is_wall(index):
			continue
		var goal := maxf(1.0 if visible_now.has(index) else REMEMBERED if seen.has(index) else 0.0, reveal)
		sight[index] = lerpf(sight[index], goal, 1.0 - exp(-delta * (9.0 if goal > sight[index] else 3.0)))
		# The wave front flashes, then the tile holds a steady light and fades.
		var level := scan_level(index)
		if level > 0.004:
			scan[index] *= exp(-delta * (5.0 if level > 1.1 else 0.55 if level > 0.35 else 2.2))
		else:
			scan[index] = Color.BLACK
		var c: Vector2i = grid.cell(index)
		var light := maxf(sight[index], minf(scan_level(index), 1.0) * 0.28)
		var torch: Color = torches.get(index, Color.BLACK)
		_fog.set_pixel(c.x, c.y, Color(scan[index].r + torch.r, scan[index].g + torch.g, scan[index].b + torch.b, light))
	for index in grid.tiles.length():
		if not grid.is_wall(index):
			continue
		var c: Vector2i = grid.cell(index)
		var glow := Color.BLACK
		var light := 0.0
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var n := c + Vector2i(dx, dy)
				if n.x < 0 or n.y < 0 or n.x >= grid.width or n.y >= grid.height or grid.is_wall(grid.at(n.x, n.y)):
					continue
				var near := _fog.get_pixel(n.x, n.y)
				light = maxf(light, near.a)
				if dx == 0 or dy == 0:
					glow = Color(maxf(glow.r, near.r), maxf(glow.g, near.g), maxf(glow.b, near.b))
		_fog.set_pixel(c.x, c.y, Color(glow.r * 0.5, glow.g * 0.5, glow.b * 0.5, light))
	_fog_texture.update(_fog)

	_alarm = move_toward(_alarm, 1.0 if alarm else 0.0, delta * 1.5)
	for material in _materials:
		material.set_shader_parameter("alarm", _alarm)
	for memory in memories.values():
		memory.item.rotate_y(delta * 0.8)
		memory.item.position.y = 1.35 + sin(_clock * 2.0) * 0.09
	_heart_turn += delta * heart_speed
	for i in restored.size():
		var a := _heart_turn + TAU * i / 3.0
		restored[i].position = Vector3(cos(a) * heart_radius, sin(_clock * 1.6 + i) * 0.15 - 0.45, sin(a) * heart_radius)
		restored[i].rotation.y = PI / 2 - a
	for ring in _ripples:
		ring.age += delta / 1.5
		ring.material.set_shader_parameter("age", ring.age)
		if ring.age >= 1.0:
			ring.node.queue_free()
	_ripples = _ripples.filter(func(r): return r.age < 1.0)
