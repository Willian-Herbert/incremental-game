extends Node3D
## Desenha as máquinas de Factory e os objetos que andam nelas.
##
## Cada máquina é um StaticBody3D (para a mira e para o jogador); os objetos nas
## máquinas não têm física: são instâncias de 5 MultiMesh refeitas a cada quadro.

const Rules = preload("res://scripts/rules.gd")
const Shapes = preload("res://scripts/shapes.gd")

## Por categoria; 5000 é a pilha inicial inteira, que nunca cabe mais que isso numa categoria.
const ITEM_CAPACITY := 5000
const CONVEYOR_LAYER := 8  # camada 4 "machines": a esteira baixa não atrapalha o jogador
const SOLID_LAYER := 1

## size: corpo visível; reach: altura da colisão.
const LOOKS := {
	"conveyor": {size = Vector3(0.96, 0.15, 0.96), reach = 0.15, color = Color(0.25, 0.25, 0.28)},
	"washer": {size = Vector3(0.8, 0.8, 0.8), reach = 0.8, color = Color(0.35, 0.75, 0.9)},
	"sorter": {size = Vector3(0.9, 0.35, 0.9), reach = 1.0, color = Color(0.9, 0.55, 0.15)},
	"arm": {size = Vector3(0.7, 0.8, 0.7), reach = 0.8, color = Color(0.85, 0.25, 0.55)},
	"bin": {size = Vector3(0.8, 0.8, 0.8), reach = 0.8, color = Color(0.5, 0.35, 0.2)},
}

static var _box_meshes := {}
static var _arrow_mesh: PrismMesh
static var _post_mesh: CylinderMesh
static var _cube_mesh: BoxMesh

var _bodies := {}
var _cell_size: float
var _multimeshes: Array[MultiMesh] = []
var _counts := [0, 0, 0, 0, 0]


func _ready() -> void:
	_cell_size = GameState.config.get_value("grid", "cell_size")
	for category in 5:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Shapes.mesh(category)
		mm.instance_count = ITEM_CAPACITY
		mm.visible_instance_count = 0
		_multimeshes.append(mm)
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = Shapes.instance_color_material()
		node.custom_aabb = AABB(Vector3(-25, -1, -25), Vector3(50, 6, 50))
		add_child(node)
	Factory.machine_added.connect(_add_machine)
	Factory.machine_removed.connect(_remove_machine)
	for cell: Vector2i in Factory.machines:
		_add_machine(cell)


func _process(_delta: float) -> void:
	_counts.fill(0)
	for cell: Vector2i in Factory.machines:
		var machine: Dictionary = Factory.machines[cell]
		if machine.type == "sorter":
			_show_filter(cell, machine.filter)
		for item: Dictionary in machine.items:
			var category: int = GameState.objects[item.id].category
			var n: int = _counts[category]
			if n >= ITEM_CAPACITY:
				continue
			var mm := _multimeshes[category]
			mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, Factory.item_position(cell, item)))
			mm.set_instance_color(n, Rules.color_of(GameState.objects[item.id]))
			_counts[category] = n + 1
	for category in 5:
		_multimeshes[category].visible_instance_count = _counts[category]


func _add_machine(cell: Vector2i) -> void:
	var machine: Dictionary = Factory.machines[cell]
	var look: Dictionary = LOOKS[machine.type]
	var body := StaticBody3D.new()
	body.collision_layer = CONVEYOR_LAYER if machine.type == "conveyor" else SOLID_LAYER
	body.collision_mask = 0
	body.add_to_group("machine")
	body.set_meta("cell", cell)
	body.position = Rules.cell_center(cell, _cell_size)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(look.size.x, look.reach, look.size.z)
	shape.shape = box
	shape.position.y = look.reach / 2.0
	body.add_child(shape)
	var visual := make_visual(machine.type)
	set_visual_dir(visual, machine.dir)
	body.add_child(visual)
	add_child(body)
	_bodies[cell] = body


func _remove_machine(cell: Vector2i) -> void:
	if _bodies.has(cell):
		_bodies[cell].queue_free()
		_bodies.erase(cell)


func _show_filter(cell: Vector2i, filter: int) -> void:
	var body: Node = _bodies.get(cell)
	if body == null:
		return
	var cube: MeshInstance3D = body.get_node("Visual/FilterCube")
	var material := Shapes.material(Rules.CATEGORY_COLORS[filter])
	if cube.material_override != material:
		cube.material_override = material


## Corpo e seta de um tipo de máquina, sem colisão. Serve também de cópia para a colocação.
static func make_visual(type: String) -> Node3D:
	var look: Dictionary = LOOKS[type]
	var visual := Node3D.new()
	visual.name = "Visual"
	var body := MeshInstance3D.new()
	body.mesh = _box(look.size)
	body.material_override = Shapes.glass_material(look.color) if type == "washer" or type == "bin" else Shapes.material(look.color)
	body.position.y = look.size.y / 2.0
	visual.add_child(body)
	var arrow := MeshInstance3D.new()
	arrow.name = "Arrow"
	arrow.mesh = _get_arrow_mesh()
	arrow.material_override = Shapes.material(Color(0.95, 0.95, 0.95))
	arrow.position.y = look.size.y + 0.02
	visual.add_child(arrow)
	if type == "sorter":
		var post := MeshInstance3D.new()
		post.mesh = _get_post_mesh()
		post.material_override = Shapes.material(look.color)
		post.position.y = look.size.y + 0.3
		visual.add_child(post)
		var cube := MeshInstance3D.new()
		cube.name = "FilterCube"
		cube.mesh = _get_cube_mesh()
		cube.position.y = look.size.y + 0.7
		visual.add_child(cube)
	return visual


static func set_visual_dir(visual: Node3D, dir: int) -> void:
	var arrow: Node3D = visual.get_node("Arrow")
	# O prisma aponta para +Y; deitado, aponta para −Z, e o giro leva até `dir`.
	arrow.basis = Basis(Vector3.UP, Rules.dir_yaw(dir)) * Basis(Vector3.RIGHT, -PI / 2.0)


static func _box(size: Vector3) -> BoxMesh:
	if not _box_meshes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_box_meshes[size] = mesh
	return _box_meshes[size]


static func _get_arrow_mesh() -> PrismMesh:
	if _arrow_mesh == null:
		_arrow_mesh = PrismMesh.new()
		_arrow_mesh.size = Vector3(0.4, 0.45, 0.04)
	return _arrow_mesh


static func _get_post_mesh() -> CylinderMesh:
	if _post_mesh == null:
		_post_mesh = CylinderMesh.new()
		_post_mesh.top_radius = 0.04
		_post_mesh.bottom_radius = 0.04
		_post_mesh.height = 0.6
		_post_mesh.radial_segments = 6
		_post_mesh.rings = 0
	return _post_mesh


static func _get_cube_mesh() -> BoxMesh:
	if _cube_mesh == null:
		_cube_mesh = BoxMesh.new()
		_cube_mesh.size = Vector3.ONE * 0.2
	return _cube_mesh
