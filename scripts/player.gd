extends CharacterBody3D
## Jogador em primeira pessoa: anda com WASD, olha com o mouse, pula com Espaço.

@onready var camera: Camera3D = $Camera

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var speed: float
var jump_velocity: float
var mouse_sensitivity: float
var clean_progress := 0.0  # 0 a 1, lido pelo HUD


func _ready() -> void:
	var cfg := GameState.config
	speed = cfg.get_value("player", "speed")
	jump_velocity = cfg.get_value("player", "jump_velocity")
	mouse_sensitivity = cfg.get_value("player", "mouse_sensitivity")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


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
