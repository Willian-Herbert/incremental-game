extends CharacterBody3D
## Corpo de um auxiliar: anda até o alvo que Factory manda e avisa quando chega.
##
## Quem decide o que fazer é Factory (helpers[id].phase); aqui só há o caminho.

const Rules = preload("res://scripts/rules.gd")
const Shapes = preload("res://scripts/shapes.gd")
## A caixa é um obstáculo, então o caminho acaba na borda dela e não no centro.
const ARRIVE_BIN := 1.5
const ARRIVE_SHELF := 0.7
## Refaz o pedido de caminho de tempos em tempos: a malha pode ter sido refeita ou ainda não existir.
const REPATH_INTERVAL := 1.0

var helper_id := -1

var _speed: float
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _last_target := Vector3(INF, INF, INF)
var _repath_left := 0.0
var _shown_item := -1
var _stuck_seconds: float
var _stuck_time := 0.0
var _best_distance := INF

@onready var agent: NavigationAgent3D = $Agent
@onready var carried: MeshInstance3D = $Carried


func _ready() -> void:
	add_to_group("helper")
	set_meta("helper_id", helper_id)
	_speed = GameState.config.get_value("helpers", "speed")
	_stuck_seconds = GameState.config.get_value("helpers", "stuck_seconds")


func _physics_process(delta: float) -> void:
	if not Factory.helpers.has(helper_id):
		return
	var helper: Dictionary = Factory.helpers[helper_id]
	_show_carried(helper.item if helper.phase == "to_shelf" else -1)
	var moving := false
	if helper.phase != "idle":
		var target := Factory.helper_target(helper_id)
		if not target.is_equal_approx(_last_target):
			_best_distance = INF
			_stuck_time = 0.0
		if _flat_distance(target) < (ARRIVE_BIN if helper.phase == "to_bin" else ARRIVE_SHELF):
			Factory.helper_arrived(helper_id)
			_last_target = Vector3(INF, INF, INF)
		elif _is_stuck(target, delta):
			Factory.helper_gave_up(helper_id)
			_last_target = Vector3(INF, INF, INF)
		else:
			_repath_left -= delta
			if _repath_left <= 0.0 or not target.is_equal_approx(_last_target):
				agent.target_position = target
				_last_target = target
				_repath_left = REPATH_INTERVAL
			var next := agent.get_next_path_position()
			var heading := Vector3(next.x - global_position.x, 0.0, next.z - global_position.z)
			# Sem caminho (malha não pronta ou alvo inalcançável) o próximo ponto é o próprio: espera e tenta de novo.
			if heading.length() > 0.05 and not agent.is_navigation_finished():
				heading = heading.normalized()
				velocity.x = heading.x * _speed
				velocity.z = heading.z * _speed
				rotation.y = lerp_angle(rotation.y, atan2(-heading.x, -heading.z), 10.0 * delta)
				moving = true
	if not moving:
		velocity.x = 0.0
		velocity.z = 0.0
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()
	Factory.set_helper_position(helper_id, global_position)


## Sem chegar mais perto por `stuck_seconds`: alvo inalcançável ou caminho preso.
func _is_stuck(target: Vector3, delta: float) -> bool:
	var distance := _flat_distance(target)
	if distance < _best_distance - 0.1:
		_best_distance = distance
		_stuck_time = 0.0
		return false
	_stuck_time += delta
	return _stuck_time >= _stuck_seconds


func _flat_distance(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


func _show_carried(item: int) -> void:
	if item == _shown_item:
		return
	_shown_item = item
	carried.visible = item >= 0
	if item >= 0:
		var obj: Dictionary = GameState.objects[item]
		carried.mesh = Shapes.mesh(obj.category)
		carried.material_override = Shapes.material(Rules.color_of(obj))
