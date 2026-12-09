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
## Esteira de 0,15 m mais a meia altura do maior objeto (0,17 m).
const BELT_ITEM_HEIGHT := 0.32

signal machine_added(cell: Vector2i)
signal machine_removed(cell: Vector2i)
signal helper_added(id: int)
signal helper_removed(id: int)

const WARNING_INTERVAL := 5.0

## Vector2i da célula -> {type, dir, filter, paid, items: [{id, t}], timer}
var machines := {}
## id -> {pos, phase: "idle" | "to_bin" | "to_shelf", bin: Vector2i, item: int, paid: int,
## skipped: caixa -> segundos que ainda será evitada}.
## O item reservado na caixa leva `reserved_by = id` até o auxiliar pegá-lo.
var helpers := {}
var next_helper_id := 1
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
var _arm_reach := 0.0
var _pile_clearance := 0.0
var _helper_spawn := Vector3.ZERO
var _skip_seconds := 0.0
var _dirty_warning_left := 0.0
var _full_warning_left := 0.0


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
	_arm_reach = cfg.get_value("machines", "arm_reach")
	_pile_clearance = cfg.get_value("machines", "pile_clearance")
	_helper_spawn = cfg.get_value("helpers", "spawn")
	_skip_seconds = cfg.get_value("helpers", "skip_seconds")


func reset() -> void:
	machines = {}
	helpers = {}
	next_helper_id = 1
	_dirty_warning_left = 0.0
	_full_warning_left = 0.0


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
	if _distance_to_pile(cell) < _pile_radius + _pile_clearance:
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
	if type == "arm" and _distance_to_pile(cell) > _pile_radius + _arm_reach:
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
	_release_bin(cell)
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
	_step_helpers(delta)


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
	var height := BELT_ITEM_HEIGHT if machine.type == "conveyor" else ITEM_HEIGHT
	var center := Rules.cell_center(cell, _cell_size) + Vector3.UP * height
	if machine.type != "conveyor" and machine.type != "sorter":
		return center
	var dir := Vector2(Rules.DIRS[machine.dir])
	var along: float = (item.t - 0.5) * _cell_size
	return center + Vector3(dir.x, 0.0, dir.y) * along


func try_buy_helper(_player_id: int) -> bool:
	var paid: int = state.spend("helper")
	if paid < 0:
		return false
	var id := next_helper_id
	next_helper_id += 1
	helpers[id] = {pos = _helper_spawn, phase = "idle", bin = Vector2i.ZERO, item = -1, paid = paid, skipped = {}}
	helper_added.emit(id)
	return true


func try_remove_helper(_player_id: int, helper_id: int) -> bool:
	if not helpers.has(helper_id):
		return false
	var helper: Dictionary = helpers[helper_id]
	helpers.erase(helper_id)
	state.refund("helper", helper.paid)
	if helper.phase == "to_bin":
		_unreserve(helper.bin, helper.item)
	elif helper.phase == "to_shelf":
		var obj: Dictionary = state.objects[helper.item]
		var at: Vector3 = helper.pos + Vector3.UP * Rules.HALF_HEIGHTS[obj.category]
		state.place_on_floor(helper.item, Transform3D(obj.transform.basis, at))
	helper_removed.emit(helper_id)
	return true


func set_helper_position(helper_id: int, pos: Vector3) -> void:
	if helpers.has(helper_id):
		helpers[helper_id].pos = pos


## Para onde o auxiliar deve ir agora: a caixa, a entrada do corredor, ou ficar onde está.
func helper_target(helper_id: int) -> Vector3:
	var helper: Dictionary = helpers[helper_id]
	match helper.phase:
		"to_bin":
			return Rules.cell_center(helper.bin, _cell_size)
		"to_shelf":
			return Rules.corridor_entry(state.objects[helper.item].category)
	return helper.pos


func helper_arrived(helper_id: int) -> void:
	if not helpers.has(helper_id):
		return
	var helper: Dictionary = helpers[helper_id]
	if helper.phase == "to_bin":
		var taken := false
		if machines.has(helper.bin):
			var items: Array = machines[helper.bin].items
			var index: int = items.find_custom(func(it: Dictionary) -> bool: return it.id == helper.item)
			if index >= 0:
				items.remove_at(index)
				state.objects[helper.item].where = state.Where.HELPER
				helper.phase = "to_shelf"
				taken = true
		if not taken:
			helper.phase = "idle"
			helper.item = -1
	elif helper.phase == "to_shelf":
		var id: int = helper.item
		var problem: String = state.store_object(id, Transform3D(Basis(), helper.pos + Vector3.UP))
		if problem != "":
			_drop_near_entry(id)
			state.message.emit(problem)
		helper.phase = "idle"
		helper.item = -1


## O auxiliar não chegou ao alvo: a viagem acaba sem perder o objeto.
func helper_gave_up(helper_id: int) -> void:
	if not helpers.has(helper_id):
		return
	var helper: Dictionary = helpers[helper_id]
	if helper.phase == "to_bin":
		_unreserve(helper.bin, helper.item)
		helper.skipped[helper.bin] = _skip_seconds
	elif helper.phase == "to_shelf":
		_drop_near_entry(helper.item)
		state.message.emit("Auxiliar não chegou ao corredor: objeto largado no chão.")
	else:
		return
	helper.phase = "idle"
	helper.item = -1


func _drop_near_entry(id: int) -> void:
	# Espalha pela id para vários objetos não caírem exatamente no mesmo ponto.
	var category: int = state.objects[id].category
	var angle := id * 2.4
	var at: Vector3 = Rules.corridor_entry(category) + Vector3(cos(angle), 0.0, sin(angle)) * 0.4 + Vector3.UP * Rules.HALF_HEIGHTS[category]
	state.place_on_floor(id, Transform3D(state.objects[id].transform.basis, at))


func _unreserve(cell: Vector2i, id: int) -> void:
	if not machines.has(cell):
		return
	for item: Dictionary in machines[cell].items:
		if item.id == id:
			item.erase("reserved_by")


## Os auxiliares a caminho de uma caixa que sumiu largam a reserva.
func _release_bin(cell: Vector2i) -> void:
	for helper: Dictionary in helpers.values():
		if helper.phase == "to_bin" and helper.bin == cell:
			helper.phase = "idle"
			helper.item = -1


## Quantos objetos da categoria já têm vaga prometida: os que um auxiliar leva ou vai buscar.
func _claimed(category: int) -> int:
	var count := 0
	for helper: Dictionary in helpers.values():
		if helper.phase != "idle" and state.objects[helper.item].category == category:
			count += 1
	return count


func _step_helpers(delta: float) -> void:
	if helpers.is_empty():
		return
	_dirty_warning_left -= delta
	_full_warning_left -= delta
	var jobs: Array = []
	var dirty_waiting := false
	var full_waiting := false
	for cell: Vector2i in machines:
		var machine: Dictionary = machines[cell]
		if machine.type != "bin":
			continue
		for item: Dictionary in machine.items:
			if item.has("reserved_by"):
				continue
			var obj: Dictionary = state.objects[item.id]
			if not obj.clean:
				dirty_waiting = true
			elif not _has_room(obj.category):
				full_waiting = true
			else:
				jobs.append({pos = Rules.cell_center(cell, _cell_size), cell = cell, id = item.id, item = item})
	if dirty_waiting and _dirty_warning_left <= 0.0:
		_dirty_warning_left = WARNING_INTERVAL
		state.message.emit("Caixa com objeto sujo.")
	if full_waiting and _full_warning_left <= 0.0:
		_full_warning_left = WARNING_INTERVAL
		state.message.emit("Corredor cheio.")
	for helper_id: int in helpers.keys():
		var helper: Dictionary = helpers[helper_id]
		for cell: Vector2i in helper.skipped.keys():
			helper.skipped[cell] -= delta
			if helper.skipped[cell] <= 0.0:
				helper.skipped.erase(cell)
		if helper.phase != "idle":
			continue
		# A vaga é conferida na hora de atribuir: cada reserva anterior neste passo já conta.
		var options: Array = jobs.filter(func(job: Dictionary) -> bool: return not helper.skipped.has(job.cell) and _has_room(state.objects[job.id].category))
		var index := Rules.nearest_job(helper.pos, options)
		if index < 0:
			continue
		var job: Dictionary = options[index]
		jobs.erase(job)
		job.item.reserved_by = helper_id
		helper.phase = "to_bin"
		helper.bin = job.cell
		helper.item = job.id


func _has_room(category: int) -> bool:
	return state.shelves[category].size() + _claimed(category) < state.shelf_capacity(category)
