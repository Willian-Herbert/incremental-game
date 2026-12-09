extends StaticBody3D
## Corredor de prateleira de uma categoria, que cresce em seções de colunas x linhas vagas.
##
## O corredor corre de corridor_origin para -Z, com a frente das vagas para +X.
## Os objetos guardados viram instâncias de um MultiMesh (1 chamada de desenho
## por corredor, sem física). Ao guardar, uma cópia temporária voa da mão até
## a vaga com um tween; quando chega, a instância da vaga aparece e toca um som.

const Rules = preload("res://scripts/rules.gd")
const Shapes = preload("res://scripts/shapes.gd")
const PLAYER_ID := 1  # shortcut: um jogador só, igual a player.gd
const SLOT := 0.45   # distância entre vagas (m)
const PLANK := 0.04  # espessura da tábua
const DEPTH := 0.5
const BONUS_GLOW_TIME := 2.0

## Qual categoria este corredor aceita (0 cubo, 1 esfera, 2 cilindro, 3 cone, 4 toro).
@export_range(0, 4) var category := 0

var _columns: int
var _rows: int
var _per_section: int
var _section_length: float
var _snap_time: float
var _multimesh := MultiMesh.new()
var _sound := AudioStreamPlayer3D.new()
var _sign_body := StaticBody3D.new()
var _sign_label := Label3D.new()
var _sign_shape := CollisionShape3D.new()
# Um material por seção, para o bônus acender só a seção completa.
var _section_materials: Array[StandardMaterial3D] = []
var _bonus_glow: Array[bool] = []
var _highlighted := false


func _ready() -> void:
	add_to_group("shelf")
	position = Rules.corridor_origin(category)
	_columns = GameState.config.get_value("shelf", "columns")
	_rows = GameState.config.get_value("shelf", "rows")
	_per_section = _columns * _rows
	_section_length = _columns * SLOT
	_snap_time = GameState.config.get_value("shelf", "snap_time")
	var max_sections: int = GameState.config.get_value("shelf", "max_sections")

	var label := Label3D.new()
	label.text = Rules.CATEGORY_NAMES[category].to_upper()
	label.font_size = 96
	label.outline_size = 16
	label.rotation_degrees.y = 90
	label.position = Vector3(0, _rows * SLOT + PLANK + 0.3, -_section_length / 2)
	add_child(label)

	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.mesh = Shapes.mesh(category)
	_multimesh.instance_count = max_sections * _per_section
	_multimesh.visible_instance_count = 0
	for slot in _multimesh.instance_count:
		_multimesh.set_instance_transform(slot, Transform3D(Basis(), _slot_position(slot)))
	var instances := MultiMeshInstance3D.new()
	instances.multimesh = _multimesh
	instances.material_override = Shapes.instance_color_material()
	add_child(instances)

	_sound.stream = _snap_sound()
	_sound.max_polyphony = 4
	add_child(_sound)

	_sign_body.add_to_group("section_sign")
	_sign_body.set_meta("category", category)
	var sign_box := BoxShape3D.new()
	sign_box.size = Vector3(1.6, 0.8, 0.2)
	_sign_shape.shape = sign_box
	_sign_body.add_child(_sign_shape)
	_sign_label.font_size = 48
	_sign_label.outline_size = 10
	_sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign_body.add_child(_sign_label)
	add_child(_sign_body)

	var marker := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.35
	disc.bottom_radius = 0.35
	disc.height = 0.02
	marker.mesh = disc
	marker.material_override = Shapes.material(Rules.CATEGORY_COLORS[category])
	marker.position = (Rules.corridor_entry(category) - Rules.corridor_origin(category)) + Vector3(0, 0.01, 0)
	add_child(marker)

	for section in GameState.sections[category]:
		_build_section(section)
	_refresh_sign()
	var stored: Array = GameState.shelves[category]
	for slot in stored.size():
		_multimesh.set_instance_color(slot, Rules.color_of(GameState.objects[stored[slot]]))
	_multimesh.visible_instance_count = stored.size()

	GameState.object_stored.connect(_on_object_stored)
	GameState.section_completed.connect(_on_section_completed)
	GameState.section_added.connect(_on_section_added)
	GameState.held_changed.connect(_on_held_changed)
	GameState.zone_unlocked.connect(func(_zone): _refresh_sign())
	GameState.purchased.connect(func(_item, _cost): _refresh_sign())
	_on_held_changed(PLAYER_ID)


## Vaga -> posição local: colunas ao longo de -Z, linhas para cima.
func _slot_position(slot: int) -> Vector3:
	var section := slot / _per_section
	var column := slot % _columns
	var row := (slot % _per_section) / _columns
	var z := -(section * _section_length + (column + 0.5) * SLOT)
	return Vector3(0, row * SLOT + PLANK + Rules.HALF_HEIGHTS[category], z)


func _build_section(section: int) -> void:
	var color: Color = Rules.CATEGORY_COLORS[category]
	var height := _rows * SLOT + PLANK
	var z_mid := -(section * _section_length + _section_length / 2)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	material.emission = color
	_section_materials.append(material)
	_bonus_glow.append(false)
	var side := SurfaceTool.new()
	_append_box(side, Vector3(0.05, height, _section_length + 0.1), Vector3(-DEPTH / 2, height / 2, z_mid))
	var planks := SurfaceTool.new()
	for row in _rows + 1:
		_append_box(planks, Vector3(DEPTH, PLANK, _section_length + 0.1), Vector3(0, row * SLOT + PLANK / 2, z_mid))
	# Uma malha por seção em vez de uma por tábua: menos chamadas de desenho, nas sombras também.
	var mesh := ArrayMesh.new()
	side.commit(mesh)
	planks.commit(mesh)
	mesh.surface_set_material(0, Shapes.material(color.darkened(0.4)))
	mesh.surface_set_material(1, material)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	add_child(instance)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(DEPTH, height, _section_length)
	collision.shape = box
	collision.position = Vector3(0, height / 2, z_mid)
	add_child(collision)
	_refresh_glow()


func _append_box(tool: SurfaceTool, size: Vector3, pos: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = size
	tool.append_from(box, 0, Transform3D(Basis(), pos))


## A placa fica na ponta que cresce, na altura dos olhos, no meio do corredor de passagem.
func _refresh_sign() -> void:
	var sections: int = GameState.sections[category]
	var max_sections: int = GameState.config.get_value("shelf", "max_sections")
	var allowed := Rules.sections_allowed(GameState.zones_unlocked.has("deposito"), max_sections, GameState.config.get_value("shelf", "sections_without_deposito"))
	_sign_body.position = Vector3(1.2, 1.3, -(sections * _section_length) - 0.3)
	_sign_shape.disabled = sections >= max_sections
	_sign_label.visible = sections < max_sections
	if sections >= allowed:
		_sign_label.text = "Corredor cheio" if sections >= max_sections else "+%d vagas\n(abra o Depósito)" % _per_section
	else:
		_sign_label.text = "+%d vagas — %d moedas" % [_per_section, GameState.price_section(category)]


func _refresh_glow() -> void:
	for section in _section_materials.size():
		var material := _section_materials[section]
		material.emission_enabled = _bonus_glow[section] or _highlighted
		material.emission_energy_multiplier = 1.5 if _bonus_glow[section] else 0.4


func _on_section_added(cat: int) -> void:
	if cat != category:
		return
	_build_section(GameState.sections[category] - 1)
	_refresh_sign()


func _on_section_completed(cat: int, section: int) -> void:
	if cat != category:
		return
	# O objeto ainda está voando até a vaga; o bônus só aparece quando ele encaixa.
	await get_tree().create_timer(_snap_time).timeout
	_bonus_glow[section] = true
	_refresh_glow()
	_sound.pitch_scale = 0.6
	_sound.position = _slot_position(section * _per_section)
	_sound.play()
	await get_tree().create_timer(BONUS_GLOW_TIME).timeout
	_bonus_glow[section] = false
	_refresh_glow()


func _on_held_changed(player_id: int) -> void:
	if player_id != PLAYER_ID:
		return
	var stack := GameState.held_items(PLAYER_ID)
	_highlighted = GameState.upgrade_level("highlight") > 0 and not stack.is_empty() and GameState.objects[stack.back()].category == category
	_refresh_glow()


func _on_object_stored(id: int, slot: int, from: Transform3D) -> void:
	var obj := GameState.objects[id]
	if obj.category != category:
		return
	var color := Rules.color_of(obj)
	var flying := MeshInstance3D.new()
	flying.mesh = Shapes.mesh(category)
	flying.material_override = Shapes.material(color)
	add_child(flying)
	flying.global_transform = from
	var target := Transform3D(global_basis, to_global(_slot_position(slot)))
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(flying, "global_transform", target, _snap_time)
	tween.tween_callback(func():
		_multimesh.set_instance_color(slot, color)
		_multimesh.visible_instance_count = maxi(_multimesh.visible_instance_count, slot + 1)
		_sound.position = _slot_position(slot)
		_sound.pitch_scale = 1.5 if obj.rare else randf_range(0.9, 1.1)
		_sound.play()
		flying.queue_free())


# shortcut: som provisório gerado em código (um "plim" que cai de tom); troque por um arquivo .ogg quando houver arte sonora.
static func _snap_sound() -> AudioStreamWAV:
	const RATE := 44100
	const SECONDS := 0.12
	var samples := int(RATE * SECONDS)
	var data := PackedByteArray()
	data.resize(samples * 2)  # 16 bits por amostra
	var phase := 0.0
	for i in samples:
		var t := float(i) / samples
		phase += TAU * lerpf(1200.0, 700.0, t) / RATE
		var volume := exp(-6.0 * t) * 0.5
		data.encode_s16(i * 2, int(sin(phase) * volume * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
