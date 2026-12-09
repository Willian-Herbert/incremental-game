extends Node
## Grade de máquinas e simulação da linha de produção (autoload "Factory").
##
## Os objetos nas máquinas andam por caminhos fixos, sem física: cada máquina
## guarda uma lista de {id, t}. A simulação só depende de dados (step), então
## roda nos testes sem cena. O objeto está sempre em exatamente um lugar: numa
## lista de máquina, no chão, na mão, na prateleira ou na pilha.

const Rules = preload("res://scripts/rules.gd")

const MACHINE_TYPES := ["conveyor", "washer", "sorter", "arm", "bin"]
const FILTER_COUNT := 5
## Origem fictícia para "o jogador pôs o objeto", que não tem célula de onde vem.
const PLAYER_SOURCE := Vector2i(1 << 30, 1 << 30)
const ITEM_HEIGHT := 0.5

signal machine_added(cell: Vector2i)
signal machine_removed(cell: Vector2i)

## Vector2i da célula -> {type, dir, filter, paid, items: [{id, t}], timer}
var machines := {}
var state: Node

var _cell_size := 1.0
var _blocked: Array = []
var _pile_center := Vector3.ZERO
var _pile_radius := 0.0
var _belt_speed := 0.0
var _washer_time := 0.0
var _washer_capacity := 0
var _arm_interval := 0.0
var _bin_capacity := 0


func _ready() -> void:
	if state == null:
		state = get_node("/root/GameState")
	var cfg: ConfigFile = state.config
	_cell_size = cfg.get_value("grid", "cell_size")
	_blocked = cfg.get_value("grid", "blocked")
	_pile_center = cfg.get_value("pile", "center")
	_pile_radius = cfg.get_value("pile", "radius")
	_belt_speed = cfg.get_value("machines", "belt_speed")
	_washer_time = cfg.get_value("machines", "washer_time")
	_washer_capacity = cfg.get_value("machines", "washer_capacity")
	_arm_interval = cfg.get_value("machines", "arm_interval")
	_bin_capacity = cfg.get_value("machines", "bin_capacity")


func _physics_process(delta: float) -> void:
	step(delta)


func _center_xz(cell: Vector2i) -> Vector2:
	var c := Rules.cell_center(cell, _cell_size)
	return Vector2(c.x, c.z)


## Medido do centro da célula; é o que dá a folga de 0,5 m em volta do monte.
func _distance_to_pile(cell: Vector2i) -> float:
	return _center_xz(cell).distance_to(Vector2(_pile_center.x, _pile_center.z))


func is_cell_free(cell: Vector2i) -> bool:
	var center := _center_xz(cell)
	if not state.zones_unlocked.any(func(zone: String) -> bool: return state.zone_rect(zone).has_point(center)):
		return false
	if _blocked.any(func(rect: Rect2) -> bool: return rect.has_point(center)):
		return false
	if _distance_to_pile(cell) < _pile_radius + 0.5:
		return false
	return not machines.has(cell)


## "" se pode colocar; senão o aviso para mostrar na tela.
func can_place(type: String, cell: Vector2i) -> String:
	if not MACHINE_TYPES.has(type):
		return "Máquina desconhecida."
	if machines.has(cell):
		return "Já existe uma máquina aqui."
	if not is_cell_free(cell):
		return "Não dá para colocar aqui."
	if type == "arm" and _distance_to_pile(cell) > _pile_radius + 1.5:
		return "O braço precisa ficar encostado na pilha."
	return ""


func try_place_machine(_player_id: int, type: String, cell: Vector2i, dir: int) -> bool:
	var problem := can_place(type, cell)
	if problem != "":
		state.message.emit(problem)
		return false
	var paid: int = state.spend(type)
	if paid < 0:
		return false
	machines[cell] = {type = type, dir = posmod(dir, 4), filter = 0, paid = paid, items = [], timer = 0.0}
	machine_added.emit(cell)
	return true


func try_remove_machine(_player_id: int, cell: Vector2i) -> bool:
	if not machines.has(cell):
		return false
	var machine: Dictionary = machines[cell]
	machines.erase(cell)
	state.refund(machine.type, machine.paid)
	var center := Rules.cell_center(cell, _cell_size)
	var count: int = machine.items.size()
	for i in count:
		var id: int = machine.items[i].id
		var angle := TAU * i / count
		var spread := Vector3(cos(angle), 0.0, sin(angle)) * (0.3 if count > 1 else 0.0)
		var obj: Dictionary = state.objects[id]
		var at: Vector3 = center + spread + Vector3.UP * Rules.HALF_HEIGHTS[obj.category]
		state.place_on_floor(id, Transform3D(obj.transform.basis, at))
	machine_removed.emit(cell)
	return true


func cycle_filter(_player_id: int, cell: Vector2i) -> void:
	if machines.has(cell) and machines[cell].type == "sorter":
		machines[cell].filter = (machines[cell].filter + 1) % FILTER_COUNT


## Só lavadora e caixa aceitam do jogador; pega o objeto do topo da mão.
func try_insert_from_player(player_id: int, cell: Vector2i) -> bool:
	if not machines.has(cell) or not ["washer", "bin"].has(machines[cell].type):
		return false
	var stack: Array = state.held_items(player_id)
	if stack.is_empty() or not _accepts(cell, PLAYER_SOURCE):
		return false
	var id: int = stack.pop_back()
	state.objects[id].where = state.Where.MACHINE
	_insert(cell, id)
	state.held_changed.emit(player_id)
	return true


## Se a máquina em `cell` aceita um objeto vindo de `from`.
func _accepts(cell: Vector2i, from: Vector2i) -> bool:
	if not machines.has(cell):
		return false
	var machine: Dictionary = machines[cell]
	var behind: bool = from == cell - Rules.DIRS[machine.dir]
	match machine.type:
		"conveyor":
			return machine.items.is_empty() and from != cell + Rules.DIRS[machine.dir]
		"washer":
			return machine.items.size() < _washer_capacity and (behind or from == PLAYER_SOURCE)
		"sorter":
			return machine.items.is_empty() and behind
		"bin":
			return machine.items.size() < _bin_capacity
	return false


func _insert(cell: Vector2i, id: int) -> void:
	machines[cell].items.append({id = id, t = 0.0})


## Tenta mandar o objeto para `to`; só tira da origem se a próxima aceitou.
func _pass_on(from: Vector2i, to: Vector2i, item: Dictionary) -> bool:
	if not _accepts(to, from):
		return false
	machines[from].items.erase(item)
	_insert(to, item.id)
	return true


func step(delta: float) -> void:
	for cell: Vector2i in machines.keys():
		var machine: Dictionary = machines[cell]
		match machine.type:
			"conveyor", "sorter":
				_step_belt(cell, machine, delta)
			"washer":
				_step_washer(cell, machine, delta)
			"arm":
				_step_arm(cell, machine, delta)


func _step_belt(cell: Vector2i, machine: Dictionary, delta: float) -> void:
	if machine.items.is_empty():
		return
	var item: Dictionary = machine.items[0]
	item.t = minf(item.t + _belt_speed * delta, 1.0)
	if item.t < 1.0:
		return
	var out_dir: int = machine.dir
	if machine.type == "sorter":
		out_dir = Rules.sorter_output(machine.dir, machine.filter, state.objects[item.id].category)
	_pass_on(cell, cell + Rules.DIRS[out_dir], item)


func _step_washer(cell: Vector2i, machine: Dictionary, delta: float) -> void:
	for item: Dictionary in machine.items.duplicate():
		item.t = minf(item.t + delta, _washer_time)
		if item.t < _washer_time:
			continue
		state.objects[item.id].clean = true
		_pass_on(cell, cell + Rules.DIRS[machine.dir], item)


func _step_arm(cell: Vector2i, machine: Dictionary, delta: float) -> void:
	machine.timer = minf(machine.timer + delta, _arm_interval)
	var front: Vector2i = cell + Rules.DIRS[machine.dir]
	# Confere a frente antes de tirar da pilha, para nenhum objeto ficar sem lugar.
	if machine.timer < _arm_interval or not _accepts(front, cell):
		return
	var id: int = state.take_from_pile()
	if id < 0:
		return
	_insert(front, id)
	machine.timer = 0.0


## Posição no mundo de um objeto dentro da máquina, para a vista.
func item_position(cell: Vector2i, item: Dictionary) -> Vector3:
	var machine: Dictionary = machines[cell]
	var center := Rules.cell_center(cell, _cell_size) + Vector3.UP * ITEM_HEIGHT
	if machine.type != "conveyor" and machine.type != "sorter":
		return center
	var dir := Vector2(Rules.DIRS[machine.dir])
	var along: float = (item.t - 0.5) * _cell_size
	return center + Vector3(dir.x, 0.0, dir.y) * along
