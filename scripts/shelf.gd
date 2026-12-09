extends StaticBody3D
## Prateleira de uma categoria: tábuas na cor da categoria e vagas em grade.
##
## Os objetos guardados viram instâncias de um MultiMesh (1 chamada de desenho
## por prateleira, sem física). Ao guardar, uma cópia temporária voa da mão até
## a vaga com um tween; quando chega, a instância da vaga aparece.

const Rules = preload("res://scripts/rules.gd")
const Shapes = preload("res://scripts/shapes.gd")
const SLOT := 0.45   # distância entre vagas (m)
const PLANK := 0.04  # espessura da tábua
const DEPTH := 0.5

## Qual categoria esta prateleira aceita (0 cubo, 1 esfera, 2 cilindro, 3 cone, 4 toro).
@export_range(0, 4) var category := 0

var _multimesh := MultiMesh.new()
var _slot_positions: Array[Vector3] = []
var _snap_time: float


func _ready() -> void:
	add_to_group("shelf")
	var columns: int = GameState.config.get_value("shelf", "columns")
	var rows: int = GameState.config.get_value("shelf", "rows")
	_snap_time = GameState.config.get_value("shelf", "snap_time")
	var width := columns * SLOT
	var height := rows * SLOT + PLANK
	var color: Color = Rules.CATEGORY_COLORS[category]

	_add_box(Vector3(width + 0.1, height, 0.05), Vector3(0, height / 2, -DEPTH / 2), color.darkened(0.4))
	for row in rows + 1:
		_add_box(Vector3(width + 0.1, PLANK, DEPTH), Vector3(0, row * SLOT + PLANK / 2, 0), color)

	var label := Label3D.new()
	label.text = Rules.CATEGORY_NAMES[category].to_upper()
	label.font_size = 96
	label.outline_size = 16
	label.position = Vector3(0, height + 0.3, 0)
	add_child(label)

	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, DEPTH)
	collision.shape = box
	collision.position = Vector3(0, height / 2, 0)
	add_child(collision)

	# Vagas: de baixo para cima, da esquerda para a direita.
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.mesh = Shapes.mesh(category)
	_multimesh.instance_count = columns * rows
	_multimesh.visible_instance_count = 0
	for slot in columns * rows:
		var column := slot % columns
		var row := floori(float(slot) / columns)
		var pos := Vector3((column - (columns - 1) / 2.0) * SLOT, row * SLOT + PLANK + Rules.HALF_HEIGHTS[category], 0)
		_slot_positions.append(pos)
		_multimesh.set_instance_transform(slot, Transform3D(Basis(), pos))
	var instances := MultiMeshInstance3D.new()
	instances.multimesh = _multimesh
	instances.material_override = Shapes.instance_color_material()
	add_child(instances)

	GameState.object_stored.connect(_on_object_stored)


func _add_box(size: Vector3, pos: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = Shapes.material(color)
	mesh.position = pos
	add_child(mesh)


func _on_object_stored(id: int, slot: int, from: Transform3D) -> void:
	var obj := GameState.objects[id]
	if obj.category != category:
		return
	var color := Rules.color_of(obj)
	var flying := MeshInstance3D.new()
	flying.mesh = Shapes.mesh(category)
	flying.material_override = Shapes.material(color)
	add_child(flying)
	flying.global_transform = from
	var target := Transform3D(global_basis, to_global(_slot_positions[slot]))
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(flying, "global_transform", target, _snap_time)
	tween.tween_callback(func():
		_multimesh.set_instance_color(slot, color)
		_multimesh.visible_instance_count = maxi(_multimesh.visible_instance_count, slot + 1)
		flying.queue_free())
