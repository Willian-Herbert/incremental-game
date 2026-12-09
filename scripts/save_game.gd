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
const HELPER_KEYS := ["pos", "paid", "phase", "item"]
const HELPER_PHASES := ["idle", "to_bin", "to_shelf"]
const MACHINE_KEYS := ["type", "dir", "filter", "paid", "items", "timer"]
const SAVE_FAILED_MESSAGE := "Não foi possível salvar."
## Depois de uma falha, tenta de novo em vez de a cada quadro.
const RETRY_SECONDS := 5.0

var save_path := "user://save.json"
var enabled := true
var gs: Node
var factory: Node

var _autosave_seconds := 30.0
var _since_save := 0.0
var _overridden := false
var _thread: Thread
var _failing := false


func _ready() -> void:
	if gs == null:
		gs = get_node("/root/GameState")
	if factory == null:
		factory = get_node("/root/Factory")
	var override := OS.get_environment("OFICINA_SAVE")
	if override != "":
		save_path = override
		_overridden = true
		# Scripts descartáveis nunca gravam no registro de tempos de quem joga.
		gs.timings_path = override.get_basename() + ".timings.csv"
	enabled = DisplayServer.get_name() != "headless"
	_autosave_seconds = gs.config.get_value("save", "autosave_seconds")
	load_or_new()


func _process(delta: float) -> void:
	if not enabled:
		return
	if _thread != null and not _thread.is_alive():
		_finish_thread()
	_since_save += delta
	if _since_save >= _autosave_seconds:
		save_async()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and enabled:
		save_now()


func _exit_tree() -> void:
	_wait_thread()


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


func _is_int(value) -> bool:
	return value is int


func _is_number(value) -> bool:
	return value is int or value is float


func _is_id(value, count: int) -> bool:
	return value is int and value >= 0 and value < count


## Confere tudo que apply e o resto do jogo vão ler, antes de mexer em qualquer coisa:
## um save ruim não pode deixar o jogo pela metade nem gerar erro de script.
func _is_valid(data: Dictionary) -> bool:
	for key: String in KEYS:
		if not data.has(key):
			return false
	if not _is_number(data.version) or data.version != SAVE_VERSION:
		return false
	if not (data.objects is Array and data.shelves is Array and data.sections is Array and data.held is Dictionary and data.purchases is Dictionary and data.zones_unlocked is Array and data.machines is Dictionary and data.helpers is Dictionary):
		return false
	if data.shelves.size() != 5 or data.sections.size() != 5 or data.objects.is_empty():
		return false
	for key: String in ["coins", "pile_count", "next_helper_id"]:
		if not data[key] is int:
			return false
	if data.next_helper_id < 1 or not _is_number(data.play_time):
		return false
	var count: int = data.objects.size()
	for obj in data.objects:
		if not obj is Dictionary or not _has_keys(obj, OBJECT_KEYS):
			return false
		if not (_is_int(obj.category) and obj.category >= 0 and obj.category <= 4 and obj.rare is bool and obj.clean is bool and obj.transform is Transform3D and _is_int(obj.slot)):
			return false
		if not _is_int(obj.where) or obj.where < 0 or obj.where >= gs.Where.size():
			return false
	for list in data.shelves:
		if not list is Array:
			return false
		for id in list:
			if not _is_id(id, count):
				return false
	var max_sections: int = gs.config.get_value("shelf", "max_sections")
	for n in data.sections:
		if not _is_int(n) or n < 1 or n > max_sections:
			return false
	for item in data.purchases:
		if not item is String or not _is_int(data.purchases[item]):
			return false
	for zone in data.zones_unlocked:
		if not zone is String or not gs.config.has_section_key("zones", zone):
			return false
	for player_id in data.held:
		if not _is_int(player_id) or not data.held[player_id] is Array:
			return false
		for id in data.held[player_id]:
			if not _is_id(id, count):
				return false
	for cell in data.machines:
		var machine = data.machines[cell]
		if not cell is Vector2i or not machine is Dictionary or not _has_keys(machine, MACHINE_KEYS):
			return false
		if not (machine.type is String and factory.MACHINE_TYPES.has(machine.type) and _is_int(machine.dir) and machine.dir >= 0 and machine.dir <= 3):
			return false
		if not (_is_int(machine.filter) and machine.filter >= 0 and machine.filter < factory.FILTER_COUNT and _is_int(machine.paid) and _is_number(machine.timer) and machine.items is Array):
			return false
		for item in machine.items:
			if not item is Dictionary or not item.has("t") or not _is_number(item.t) or not item.has("id") or not _is_id(item.id, count):
				return false
	for helper_id in data.helpers:
		var helper = data.helpers[helper_id]
		if not _is_int(helper_id) or not helper is Dictionary or not _has_keys(helper, HELPER_KEYS):
			return false
		if not (helper.pos is Vector3 and _is_int(helper.paid) and helper.phase is String and HELPER_PHASES.has(helper.phase)):
			return false
		if not _is_int(helper.item) or helper.item < -1 or helper.item >= count or (helper.has("bin") and not helper.bin is Vector2i):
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
		if helper.item >= 0 and state.objects[helper.item].where == state.Where.HELPER:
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


## Cópia independente do estado (nenhuma referência compartilhada); depois dela o resto pode rodar em outra thread.
func save_async() -> bool:
	if _thread != null:
		if _thread.is_alive():
			return false
		_finish_thread()
	var snapshot := to_dict(gs, factory)
	_thread = Thread.new()
	_thread.start(_write.bind(snapshot, save_path))
	return true


## Fecha o jogo ou apaga o save com tudo gravado antes: espera o salvamento em andamento.
func save_now() -> bool:
	_wait_thread()
	return _report(_write(to_dict(gs, factory), save_path))


func _wait_thread() -> void:
	if _thread != null:
		_finish_thread()


func _finish_thread() -> void:
	_report(_thread.wait_to_finish())
	_thread = null


func _report(ok: bool) -> bool:
	if ok:
		_since_save = 0.0
	else:
		_since_save = maxf(_autosave_seconds - RETRY_SECONDS, 0.0)
		if not _failing:
			gs.message.emit(SAVE_FAILED_MESSAGE)
	_failing = not ok
	return ok


## Roda também fora da thread principal: só usa o dicionário recebido.
func _write(data: Dictionary, path: String) -> bool:
	var text := JSON.stringify(JSON.from_native(data))
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_string(text)
	file.close()
	if not stored:
		return false
	# Gravar num arquivo ao lado e renomear evita deixar um save pela metade se o jogo fechar no meio.
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path)) == OK


func load_or_new() -> void:
	if not enabled or not FileAccess.file_exists(save_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path)) == OK and json.data is Dictionary and apply(gs, factory, JSON.to_native(json.data)):
		return
	_set_aside_bad_save()
	if is_inside_tree():
		gs.message.emit.call_deferred(INVALID_MESSAGE)  # o HUD ainda não existe neste ponto
	else:
		gs.message.emit(INVALID_MESSAGE)


## O próximo autosave sobrescreveria o arquivo recusado; guarda uma cópia para quem quiser recuperar.
func _set_aside_bad_save() -> void:
	var bad := save_path + ".bad"
	if FileAccess.file_exists(bad):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(bad))
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path), ProjectSettings.globalize_path(bad)) != OK:
		push_warning("Não foi possível guardar uma cópia do save inválido em " + bad)


func new_game() -> void:
	_wait_thread()
	# Sem janela e sem caminho próprio o arquivo é o save real de quem joga: não mexe.
	if (enabled or _overridden) and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	gs.reset()
	factory.reset()
	_since_save = 0.0
	get_tree().reload_current_scene()
