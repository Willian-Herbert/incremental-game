extends Node3D
## Cercas das zonas trancadas, com a placa de nome e preço.
##
## Cada zona trancada ganha uma cerca em cada lado que divide com outra zona,
## ficando do lado de dentro dela: assim a cerca de uma zona nunca se sobrepõe à
## da vizinha e comprar uma zona só abre o lado dela.

const Rules = preload("res://scripts/rules.gd")
const HEIGHT := 3.0
const THICKNESS := 0.3
const SINK_TIME := 1.0

func _ready() -> void:
	var zones: Array = GameState.config.get_section_keys("zones")
	for zone: String in zones:
		if GameState.zones_unlocked.has(zone):
			continue
		for other: String in zones:
			if other != zone and Rules.rects_touch(GameState.zone_rect(zone), GameState.zone_rect(other)):
				_add_fence(zone, other)
	GameState.zone_unlocked.connect(_on_zone_unlocked)


func _add_fence(zone: String, neighbour: String) -> void:
	var rect := GameState.zone_rect(zone)
	var next := GameState.zone_rect(neighbour)
	var x0 := maxf(rect.position.x, next.position.x)
	var x1 := minf(rect.end.x, next.end.x)
	var z0 := maxf(rect.position.y, next.position.y)
	var z1 := minf(rect.end.y, next.end.y)
	var size := Vector3(x1 - x0, HEIGHT, z1 - z0)
	var center := Vector3((x0 + x1) / 2.0, HEIGHT / 2.0, (z0 + z1) / 2.0)
	var inset := THICKNESS / 2.0
	if is_zero_approx(size.x):  # divisa vertical (x fixo)
		size.x = THICKNESS
		center.x += inset if is_equal_approx(x0, rect.position.x) else -inset
	else:
		size.z = THICKNESS
		center.z += inset if is_equal_approx(z0, rect.position.y) else -inset

	var fence := StaticBody3D.new()
	fence.add_to_group("fence")
	fence.set_meta("zone", zone)
	fence.position = center
	var box := BoxMesh.new()
	box.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = _material()
	fence.add_child(mesh)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.name = "Collision"
	fence.add_child(collision)

	var item := "zone_" + zone
	var label := Label3D.new()
	label.text = "%s — %d moedas" % [Rules.ITEM_NAMES[item].trim_prefix("Zona: "), GameState.price(item)]
	label.font_size = 96
	label.outline_size = 16
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 0.6, 0)
	fence.add_child(label)
	add_child(fence)


func _material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.85, 0.35, 0.2, 0.85)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _on_zone_unlocked(zone: String) -> void:
	# O grupo só tem cercas vivas: as que afundaram já saíram dele e podem ter sido liberadas.
	for fence: Node3D in get_tree().get_nodes_in_group("fence"):
		if fence.get_meta("zone") != zone:
			continue
		# Sai do grupo e da colisão já: durante o tween ele não pode barrar nem ser mirado.
		fence.remove_from_group("fence")
		(fence.get_node("Collision") as CollisionShape3D).set_deferred("disabled", true)
		var tween: Tween = fence.create_tween()
		tween.tween_property(fence, "position:y", -HEIGHT, SINK_TIME)
		tween.tween_callback(fence.queue_free)
