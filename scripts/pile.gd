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

const OBJECTS_LAYER := 2
const NAVIGATION_BLOCKER_LAYER := 4  # bit da camada 3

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

	for id in GameState.objects.size():
		if GameState.objects[id].where == GameState.Where.FLOOR:
			_on_object_dropped(id)

	_add_navigation_blocker()
	GameState.object_picked.connect(_on_object_picked)
	GameState.object_dropped.connect(_on_object_dropped)
	GameState.object_returned.connect(_on_object_returned)


## Os corpos dos objetos não impedem a navegação dos auxiliares (a pilha é um monte, não um
## obstáculo por objeto); este cilindro invisível faz o desvio do monte inteiro.
func _add_navigation_blocker() -> void:
	var blocker := StaticBody3D.new()
	blocker.collision_layer = NAVIGATION_BLOCKER_LAYER
	blocker.collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = GameState.config.get_value("pile", "radius")
	shape.height = GameState.config.get_value("pile", "height")
	var collision := CollisionShape3D.new()
	collision.shape = shape
	blocker.add_child(collision)
	var center: Vector3 = GameState.config.get_value("pile", "center")
	blocker.position = center + Vector3.UP * shape.height / 2.0
	add_child(blocker)


func _add_body(id: int) -> StaticBody3D:
	var obj := GameState.objects[id]
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = Shapes.shape(obj.category)
	body.add_child(collision)
	body.transform = obj.transform
	body.collision_layer = OBJECTS_LAYER
	body.set_meta("object_id", id)  # o jogador lê isso ao mirar
	add_child(body)
	_bodies[id] = body
	return body


func _on_object_picked(id: int, from: int) -> void:
	_bodies[id].queue_free()  # no chão, a malha é filha do corpo e vai junto
	_bodies.erase(id)
	if from == GameState.Where.PILE:
		_multimeshes[GameState.objects[id].category].set_instance_transform(_instance[id], HIDDEN)


func _on_object_returned(id: int) -> void:
	_multimeshes[GameState.objects[id].category].set_instance_transform(_instance[id], GameState.objects[id].transform)
	_add_body(id)


func _on_object_dropped(id: int) -> void:
	var obj := GameState.objects[id]
	var mesh := MeshInstance3D.new()
	mesh.mesh = Shapes.mesh(obj.category)
	mesh.material_override = Shapes.material(Rules.color_of(obj))
	_add_body(id).add_child(mesh)
