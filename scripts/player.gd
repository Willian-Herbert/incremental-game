extends CharacterBody3D
## Jogador em primeira pessoa: anda com WASD, olha com o mouse, pula com Espaço.
## Com E, pede ao GameState para pegar, guardar ou soltar o objeto mirado.

const Rules = preload("res://scripts/rules.gd")
const Shapes = preload("res://scripts/shapes.gd")
const FactoryView = preload("res://scripts/factory_view.gd")
# shortcut: um jogador só; no coop vira o id de rede (multiplayer.get_unique_id()).
const PLAYER_ID := 1

@onready var camera: Camera3D = $Camera
@onready var ray: RayCast3D = $Camera/Ray
@onready var hand: MeshInstance3D = $Camera/Hand

@export var shop: Node

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var speed: float
var jump_velocity: float
var mouse_sensitivity: float
var bench_restore_time: float
var magnet_timer := 0.0
var clean_progress := 0.0  # 0 a 1, lido pelo HUD
var placing := ""  # tipo de máquina sendo posicionada; "" fora do modo
var placing_dir := 0
var placing_cell := Vector2i.ZERO
var _has_cell := false
var _ghost: Node3D
var _ghost_ok := false
var _last_problem := ""


func _ready() -> void:
	var cfg := GameState.config
	speed = cfg.get_value("player", "speed")
	jump_velocity = cfg.get_value("player", "jump_velocity")
	mouse_sensitivity = cfg.get_value("player", "mouse_sensitivity")
	bench_restore_time = cfg.get_value("bench", "restore_time")
	ray.target_position = Vector3(0, 0, -cfg.get_value("player", "reach"))
	ray.add_exception(self)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameState.held_changed.connect(_on_held_changed)


func _unhandled_input(event: InputEvent) -> void:
	# Com a loja aberta ela cuida do Esc; aqui nada pode recapturar o mouse nem interagir.
	if _shop_open():
		return
	if placing != "" and _placing_input(event):
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotate_x(-event.relative.y * mouse_sensitivity)
		camera.rotation.x = clampf(camera.rotation.x, -1.5, 1.5)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and not captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("remove"):
		_remove_target()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump") and not _shop_open():
		velocity.y = jump_velocity

	# get_vector devolve (x, y) de -1 a 1; y negativo = para frente.
	var input := Vector2.ZERO if _shop_open() else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := transform.basis * Vector3(input.x, 0, input.y)
	var current_speed: float = speed * pow(GameState.config.get_value("upgrades", "walk_factor") as float, GameState.upgrade_level("walk_speed"))
	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed
	move_and_slide()
	_update_cleaning(delta)
	_update_magnet(delta)
	if placing != "":
		_update_ghost()


## Segurar E mirando na bancada com algum objeto sujo na mão enche a barra.
func _update_cleaning(delta: float) -> void:
	var target := _target()
	var cleaning := not _shop_open() and Input.is_action_pressed("interact") and target != null and target.is_in_group("bench") and _has_dirty_item()
	if not cleaning:
		clean_progress = 0.0
		return
	# Lido na hora: o upgrade pode ser comprado com a barra já enchendo.
	var restore_time: float = bench_restore_time * pow(GameState.config.get_value("upgrades", "clean_factor") as float, GameState.upgrade_level("clean_speed"))
	clean_progress += delta / restore_time
	if clean_progress >= 1.0:
		clean_progress = 0.0
		GameState.restore(PLAYER_ID)


func _has_dirty_item() -> bool:
	return GameState.held_items(PLAYER_ID).any(func(id): return not GameState.objects[id].clean)


## Com o ímã, segurar E mirando na pilha pega um objeto a cada intervalo.
func _update_magnet(delta: float) -> void:
	var target := _target()
	if _shop_open() or GameState.upgrade_level("magnet") == 0 or target == null or not target.has_meta("object_id") or not Input.is_action_pressed("interact"):
		magnet_timer = 0.0
		return
	magnet_timer += delta
	if magnet_timer >= GameState.config.get_value("upgrades", "magnet_interval") as float:
		magnet_timer = 0.0
		GameState.try_pick(PLAYER_ID, target.get_meta("object_id"))


func _shop_open() -> bool:
	return shop != null and shop.is_open()


func start_placing(type: String) -> void:
	stop_placing()
	placing = type
	placing_dir = 0
	_has_cell = false
	_last_problem = ""
	_ghost = FactoryView.make_visual(type)
	_ghost.top_level = true
	_ghost.visible = false
	for node in _ghost.get_children():
		node.material_override = Shapes.ghost_material(true)
	add_child(_ghost)
	FactoryView.set_visual_dir(_ghost, placing_dir)


func stop_placing() -> void:
	placing = ""
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null


## true se o evento foi do modo de colocação; o mouse segue para o olhar normal.
func _placing_input(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_cancel"):
		stop_placing()
	elif event.is_action_pressed("rotate"):
		placing_dir = (placing_dir + 1) % 4
		FactoryView.set_visual_dir(_ghost, placing_dir)
	elif event.is_action_pressed("interact"):
		_confirm_placing()
	else:
		return false
	return true


func _confirm_placing() -> void:
	if not _has_cell:
		return
	var type := placing
	if Factory.try_place_machine(PLAYER_ID, type, placing_cell, placing_dir):
		# A célula acabou de ficar ocupada; sem isso o aviso de "ocupada" apareceria logo após colocar.
		_last_problem = Factory.can_place(type, placing_cell)
		if GameState.coins < GameState.price(type):
			stop_placing()
			GameState.message.emit("Moedas insuficientes para outra.")
	elif Factory.can_place(type, placing_cell) == "":
		stop_placing()  # o aviso de moedas já saiu em spend()


func _update_ghost() -> void:
	var hit := ray.get_collider() if ray.is_colliding() else null
	_has_cell = true
	if hit != null and hit.is_in_group("floor"):
		placing_cell = Rules.cell_of(ray.get_collision_point(), GameState.config.get_value("grid", "cell_size"))
	elif hit != null and hit.is_in_group("machine"):
		placing_cell = hit.get_meta("cell")
	else:
		_has_cell = false
		_last_problem = ""
		_ghost.visible = false
		return
	var problem := Factory.can_place(placing, placing_cell)
	var ok := problem == ""
	if ok != _ghost_ok or not _ghost.visible:
		_ghost_ok = ok
		for node in _ghost.get_children():
			node.material_override = Shapes.ghost_material(ok)
	if problem != _last_problem:
		_last_problem = problem
		if problem != "":
			GameState.message.emit(problem)
	_ghost.visible = true
	_ghost.global_position = Rules.cell_center(placing_cell, GameState.config.get_value("grid", "cell_size"))


func _remove_target() -> void:
	var target := _target()
	if target == null:
		return
	if target.is_in_group("machine"):
		Factory.try_remove_machine(PLAYER_ID, target.get_meta("cell"))
	elif target.is_in_group("helper"):
		Factory.try_remove_helper(PLAYER_ID, target.get_meta("helper_id"))


## O que está no centro da tela (ou null).
func _target() -> Node:
	return ray.get_collider() if ray.is_colliding() else null


func _interact() -> void:
	var target := _target()
	if target == null:
		return
	var stack := GameState.held_items(PLAYER_ID)
	if target.has_meta("object_id"):
		GameState.try_pick(PLAYER_ID, target.get_meta("object_id"))
	elif target.is_in_group("fence"):
		GameState.try_buy_zone(PLAYER_ID, target.get_meta("zone"))
	elif target.is_in_group("terminal"):
		shop.open()
	elif target.is_in_group("machine"):
		_use_machine(target.get_meta("cell"))
	elif target.is_in_group("section_sign"):
		GameState.try_buy_section(PLAYER_ID, target.get_meta("category"))
	elif stack.is_empty():
		return
	elif target.is_in_group("shelf"):
		GameState.try_store(PLAYER_ID, target.category, hand.global_transform)
	elif target.is_in_group("floor"):
		var height: float = Rules.HALF_HEIGHTS[GameState.objects[stack.back()].category]
		var spot := ray.get_collision_point() + Vector3.UP * height
		GameState.drop(PLAYER_ID, Transform3D(Basis(Vector3.UP, randf() * TAU), spot))


func _use_machine(cell: Vector2i) -> void:
	if not Factory.machines.has(cell):
		return  # o corpo some um quadro depois da máquina
	var type: String = Factory.machines[cell].type
	if type == "sorter":
		Factory.cycle_filter(PLAYER_ID, cell)
	elif type == "washer" or type == "bin":
		Factory.try_insert_from_player(PLAYER_ID, cell)


func _on_held_changed(player_id: int) -> void:
	if player_id != PLAYER_ID:
		return
	var stack := GameState.held_items(PLAYER_ID)
	hand.visible = not stack.is_empty()
	if not stack.is_empty():
		var obj := GameState.objects[stack.back()]
		hand.mesh = Shapes.mesh(obj.category)
		hand.material_override = Shapes.material(Rules.color_of(obj))
