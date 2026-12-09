extends Node3D
## Desenha os objetos soltos no mundo: a pilha e os que foram soltos no chão.
##
## Desempenho: a pilha usa 1 MultiMesh por categoria (5 chamadas de desenho
## para 5.000 objetos). Para a mira funcionar, cada objeto da pilha tem só um
## StaticBody3D com colisão simples: corpo estático não roda física por quadro.
## Objetos soltos no chão são poucos, então viram nós normais (corpo + malha).

const Rules = preload("res://scripts/rules.gd")
const Shapes = preload("res://scripts/shapes.gd")
const HIDDEN := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)  # escala zero = invisível

var _multimeshes: Array[MultiMesh] = []
var _instance := {}  # id do objeto -> índice dele no MultiMesh da categoria
var _bodies := {}    # id do objeto -> StaticBody3D (pilha ou chão)


func _ready() -> void:
	var ids_by_category := [[], [], [], [], []]
	for id in GameState.objects.size():
		if GameState.objects[id].where == GameState.Where.PILE:
			ids_by_category[GameState.objects[id].category].append(id)

	for category in 5:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Shapes.mesh(category)
		mm.instance_count = ids_by_category[category].size()
		for i in mm.instance_count:
			var id: int = ids_by_category[category][i]
			mm.set_instance_transform(i, GameState.objects[id].transform)
			_instance[id] = i
			_add_body(id)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = Shapes.material(Rules.DIRTY_COLOR)
		add_child(mmi)
		_multimeshes.append(mm)

	GameState.object_picked.connect(_on_object_picked)
	GameState.object_dropped.connect(_on_object_dropped)


func _add_body(id: int) -> StaticBody3D:
	var obj := GameState.objects[id]
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = Shapes.shape(obj.category)
	body.add_child(collision)
	body.transform = obj.transform
	body.set_meta("object_id", id)  # o jogador lê isso ao mirar
	add_child(body)
	_bodies[id] = body
	return body


func _on_object_picked(id: int, from: int) -> void:
	_bodies[id].queue_free()  # no chão, a malha é filha do corpo e vai junto
	_bodies.erase(id)
	if from == GameState.Where.PILE:
		_multimeshes[GameState.objects[id].category].set_instance_transform(_instance[id], HIDDEN)


func _on_object_dropped(id: int) -> void:
	var obj := GameState.objects[id]
	var mesh := MeshInstance3D.new()
	mesh.mesh = Shapes.mesh(obj.category)
	mesh.material_override = Shapes.material(Rules.color_of(obj))
	_add_body(id).add_child(mesh)
