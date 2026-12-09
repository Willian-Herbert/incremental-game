extends Node3D
## Cria e remove o corpo de cada auxiliar de Factory.

const HELPER_SCENE := preload("res://scenes/helper.tscn")

var _nodes := {}


func _ready() -> void:
	Factory.helper_added.connect(_add)
	Factory.helper_removed.connect(_remove)
	for id: int in Factory.helpers:
		_add(id)


func _add(id: int) -> void:
	var node: CharacterBody3D = HELPER_SCENE.instantiate()
	node.helper_id = id
	node.position = Factory.helpers[id].pos
	add_child(node)
	_nodes[id] = node


func _remove(id: int) -> void:
	if _nodes.has(id):
		_nodes[id].queue_free()
		_nodes.erase(id)
