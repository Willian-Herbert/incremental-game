extends CharacterBody3D
## Jogador em primeira pessoa: anda com WASD, olha com o mouse, pula com Espaço.
## Com E, pede ao GameState para pegar, guardar ou soltar o objeto mirado.

const Rules = preload("res://scripts/rules.gd")
const Shapes = preload("res://scripts/shapes.gd")
# shortcut: um jogador só; no coop vira o id de rede (multiplayer.get_unique_id()).
const PLAYER_ID := 1

@onready var camera: Camera3D = $Camera
@onready var ray: RayCast3D = $Camera/Ray
@onready var hand: MeshInstance3D = $Camera/Hand

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var speed: float
var jump_velocity: float
var mouse_sensitivity: float
var restore_time: float
var clean_progress := 0.0  # 0 a 1, lido pelo HUD


func _ready() -> void:
	var cfg := GameState.config
	speed = cfg.get_value("player", "speed")
	jump_velocity = cfg.get_value("player", "jump_velocity")
	mouse_sensitivity = cfg.get_value("player", "mouse_sensitivity")
	restore_time = cfg.get_value("bench", "restore_time")
	ray.target_position = Vector3(0, 0, -cfg.get_value("player", "reach"))
	ray.add_exception(self)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameState.held_changed.connect(_on_held_changed)


func _unhandled_input(event: InputEvent) -> void:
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


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	# get_vector devolve (x, y) de -1 a 1; y negativo = para frente.
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := transform.basis * Vector3(input.x, 0, input.y)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()
	_update_cleaning(delta)


## Segurar E mirando na bancada com um objeto sujo na mão enche a barra.
func _update_cleaning(delta: float) -> void:
	var id := GameState.held_by(PLAYER_ID)
	var target := _target()
	var cleaning: bool = id != -1 and not GameState.objects[id].clean 		and target != null and target.is_in_group("bench") 		and Input.is_action_pressed("interact")
	if not cleaning:
		clean_progress = 0.0
		return
	clean_progress += delta / restore_time
	if clean_progress >= 1.0:
		clean_progress = 0.0
		GameState.restore(PLAYER_ID)


## O que está no centro da tela (ou null).
func _target() -> Node:
	return ray.get_collider() if ray.is_colliding() else null


func _interact() -> void:
	var target := _target()
	if target == null:
		return
	if GameState.held_by(PLAYER_ID) == -1:
		if target.has_meta("object_id"):
			GameState.try_pick(PLAYER_ID, target.get_meta("object_id"))
	elif target.is_in_group("shelf"):
		GameState.try_store(PLAYER_ID, target.category, hand.global_transform)
	elif target.is_in_group("floor"):
		var id := GameState.held_by(PLAYER_ID)
		var height: float = Rules.HALF_HEIGHTS[GameState.objects[id].category]
		var spot := ray.get_collision_point() + Vector3.UP * height
		GameState.drop(PLAYER_ID, Transform3D(Basis(Vector3.UP, randf() * TAU), spot))


func _on_held_changed(player_id: int) -> void:
	if player_id != PLAYER_ID:
		return
	var id := GameState.held_by(PLAYER_ID)
	hand.visible = id != -1
	if id != -1:
		var obj := GameState.objects[id]
		hand.mesh = Shapes.mesh(obj.category)
		hand.material_override = Shapes.material(Rules.color_of(obj))
