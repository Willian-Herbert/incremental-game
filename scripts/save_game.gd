extends Node
## Salva e carrega o jogo em user://save.json (autoload "SaveGame", depois de GameState e Factory).
##
## Em execução sem janela (testes e validações) o salvamento fica desligado, para
## nada ler nem sobrescrever o save de quem joga. A variável de ambiente
## OFICINA_SAVE troca o caminho do arquivo, para scripts descartáveis.

const Rules = preload("res://scripts/rules.gd")
const SAVE_VERSION := 1
const INVALID_MESSAGE := "Save inválido: começando um jogo novo."
const KEYS := ["version", "objects", "shelves", "sections", "held", "coins", "pile_count", "purchases", "zones_unlocked", "play_time", "machines", "helpers", "next_helper_id"]
const OBJECT_KEYS := ["category", "rare", "clean", "where", "transform", "slot"]
const HELPER_KEYS := ["pos", "paid"]
const MACHINE_KEYS := ["type", "dir", "filter", "paid", "items", "timer"]

var save_path := "user://save.json"
var enabled := true
var gs: Node
var factory: Node

var _autosave_seconds := 30.0
var _since_save := 0.0


func _ready() -> void:
	if gs == null:
		gs = get_node("/root/GameState")
	if factory == null:
		factory = get_node("/root/Factory")
	var override := OS.get_environment("OFICINA_SAVE")
	if override != "":
		save_path = override
	enabled = DisplayServer.get_name() != "headless"
	_autosave_seconds = gs.config.get_value("save", "autosave_seconds")
	load_or_new()


func _process(delta: float) -> void:
	if not enabled:
		return
	_since_save += delta
	if _since_save >= _autosave_seconds:
		save_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and enabled:
		save_now()


func to_dict(state: Node, fac: Node) -> Dictionary:
	return {
		version = SAVE_VERSION,
		objects = state.objects.duplicate(true),
		shelves = state.shelves.duplicate(true),
		sections = state.sections.duplicate(),
		held = state.held.duplicate(true),
		coins = state.coins,
		pile_count = state.pile_count,
		purchases = state.purchases.duplicate(),
		zones_unlocked = state.zones_unlocked.duplicate(),
		play_time = state.play_time,
		machines = fac.machines.duplicate(true),
		helpers = fac.helpers.duplicate(true),
		next_helper_id = fac.next_helper_id,
	}


## Confere o formato inteiro antes de mexer em qualquer coisa: um save ruim não pode deixar o jogo pela metade.
func _is_valid(data: Dictionary) -> bool:
	for key: String in KEYS:
		if not data.has(key):
			return false
	if not data.version is int and not data.version is float or data.version != SAVE_VERSION:
		return false
	if not (data.objects is Array and data.shelves is Array and data.sections is Array and data.held is Dictionary and data.purchases is Dictionary and data.zones_unlocked is Array and data.machines is Dictionary and data.helpers is Dictionary):
		return false
	if data.shelves.size() != 5 or data.sections.size() != 5 or data.objects.is_empty():
		return false
	for key: String in ["coins", "pile_count", "next_helper_id"]:
		if not data[key] is int:
			return false
	if not data.play_time is float and not data.play_time is int:
		return false
	var count: int = data.objects.size()
	for obj in data.objects:
		if not obj is Dictionary or not _has_keys(obj, OBJECT_KEYS) or not obj.transform is Transform3D or not obj.where is int or obj.where < 0 or obj.where > 5 or not obj.category is int or obj.category < 0 or obj.category > 4:
			return false
	for list in data.shelves:
		if not list is Array:
			return false
		for id in list:
			if not id is int or id < 0 or id >= count:
				return false
	for cell in data.machines:
		var machine = data.machines[cell]
		if not cell is Vector2i or not machine is Dictionary or not _has_keys(machine, MACHINE_KEYS) or not factory.MACHINE_TYPES.has(machine.type) or not machine.items is Array:
			return false
		for item in machine.items:
			if not item is Dictionary or not item.has("id") or not item.id is int or item.id < 0 or item.id >= count:
				return false
	for helper_id in data.helpers:
		var helper = data.helpers[helper_id]
		if not helper_id is int or not helper is Dictionary or not _has_keys(helper, HELPER_KEYS) or not helper.pos is Vector3:
			return false
	for id in data.held:
		if not id is int or not data.held[id] is Array:
			return false
	return true


func _has_keys(dict: Dictionary, keys: Array) -> bool:
	for key: String in keys:
		if not dict.has(key):
			return false
	return true


## false, sem mudar nada, se o save não serve. Quem estava na mão ou com um auxiliar volta ao chão e
## os auxiliares ficam parados: um estado no meio do caminho não tem como ser retomado.
func apply(state: Node, fac: Node, data: Dictionary) -> bool:
	if not _is_valid(data):
		return false
	state.objects.assign(data.objects.duplicate(true))
	state.shelves = data.shelves.duplicate(true)
	state.sections = data.sections.duplicate()
	state.held = {}
	state.coins = data.coins
	state.purchases = data.purchases.duplicate()
	state.zones_unlocked = data.zones_unlocked.duplicate()
	state.play_time = float(data.play_time)
	fac.machines = data.machines.duplicate(true)
	fac.helpers = data.helpers.duplicate(true)
	fac.next_helper_id = data.next_helper_id
	for machine: Dictionary in fac.machines.values():
		for item: Dictionary in machine.items:
			item.erase("reserved_by")
	var carried := {}  # id do objeto -> onde o auxiliar estava
	for helper: Dictionary in fac.helpers.values():
		if helper.get("item", -1) >= 0 and state.objects[helper.item].where == state.Where.HELPER:
			carried[helper.item] = helper.pos
		helper.phase = "idle"
		helper.item = -1
		helper.bin = Vector2i.ZERO
		helper.skipped = {}
	var pile_center: Vector3 = state.config.get_value("pile", "center")
	var pile_radius: float = state.config.get_value("pile", "radius")
	var count := 0
	for id in state.objects.size():
		var obj: Dictionary = state.objects[id]
		if obj.where == state.Where.PILE:
			count += 1
		elif obj.where == state.Where.HAND or obj.where == state.Where.HELPER:
			var spot: Vector3
			if carried.has(id):
				spot = carried[id]
			else:
				var angle: float = id * 2.4
				spot = pile_center + Vector3(cos(angle), 0.0, sin(angle)) * (pile_radius + 1.0)
			spot.y = Rules.HALF_HEIGHTS[obj.category]
			state.place_on_floor(id, Transform3D(obj.transform.basis, spot))
	state.pile_count = count
	state._pile_sorted = false
	return true


func save_now() -> void:
	var text := JSON.stringify(JSON.from_native(to_dict(gs, factory)))
	var temp := save_path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_warning("Não consegui salvar em %s" % save_path)
		return
	file.store_string(text)
	file.close()
	# Gravar num arquivo ao lado e renomear evita deixar um save pela metade se o jogo fechar no meio.
	DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(save_path))
	_since_save = 0.0


func load_or_new() -> void:
	if not enabled or not FileAccess.file_exists(save_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path)) == OK and json.data is Dictionary and apply(gs, factory, JSON.to_native(json.data)):
		return
	if is_inside_tree():
		gs.message.emit.call_deferred(INVALID_MESSAGE)  # o HUD ainda não existe neste ponto
	else:
		gs.message.emit(INVALID_MESSAGE)


func new_game() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	gs.reset()
	factory.reset()
	_since_save = 0.0
	get_tree().reload_current_scene()
