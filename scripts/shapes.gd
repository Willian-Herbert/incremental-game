## Malhas, colisões e materiais compartilhados. Cada um é criado uma vez só e
## reaproveitado por todos os objetos (bem mais leve que um por objeto).
## Use com: const Shapes = preload("res://scripts/shapes.gd")

static var _meshes := {}
static var _shapes := {}
static var _materials := {}
static var _instance_color_material: StandardMaterial3D


static func mesh(category: int) -> Mesh:
	if not _meshes.has(category):
		_meshes[category] = _make_mesh(category)
	return _meshes[category]


static func shape(category: int) -> Shape3D:
	if not _shapes.has(category):
		_shapes[category] = _make_shape(category)
	return _shapes[category]


static func material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.8
		_materials[color] = m
	return _materials[color]


## Material que usa a cor de cada instância do MultiMesh (prateleiras).
static func instance_color_material() -> StandardMaterial3D:
	if _instance_color_material == null:
		_instance_color_material = StandardMaterial3D.new()
		_instance_color_material.vertex_color_use_as_albedo = true
		_instance_color_material.vertex_color_is_srgb = true  # cores iguais às do material comum
		_instance_color_material.roughness = 0.8
	return _instance_color_material


# Poucos segmentos = low-poly e leve com milhares de cópias.
static func _make_mesh(category: int) -> Mesh:
	match category:
		0:
			var box := BoxMesh.new()
			box.size = Vector3.ONE * 0.3
			return box
		1:
			var sphere := SphereMesh.new()
			sphere.radius = 0.17
			sphere.height = 0.34
			sphere.radial_segments = 10
			sphere.rings = 5
			return sphere
		2:
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.14
			cylinder.bottom_radius = 0.14
			cylinder.height = 0.32
			cylinder.radial_segments = 10
			cylinder.rings = 0
			return cylinder
		3:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.17
			cone.height = 0.34
			cone.radial_segments = 10
			cone.rings = 0
			return cone
		_:
			var torus := TorusMesh.new()
			torus.inner_radius = 0.08
			torus.outer_radius = 0.18
			torus.rings = 12
			torus.ring_segments = 6
			return torus


# Colisões simples (só servem para a mira e para o jogador não atravessar).
static func _make_shape(category: int) -> Shape3D:
	match category:
		0:
			var box := BoxShape3D.new()
			box.size = Vector3.ONE * 0.3
			return box
		1:
			var sphere := SphereShape3D.new()
			sphere.radius = 0.17
			return sphere
		2:
			return _cylinder_shape(0.14, 0.32)
		3:
			return _cylinder_shape(0.17, 0.34)  # cone aproximado por cilindro
		_:
			return _cylinder_shape(0.18, 0.1)  # toro aproximado por disco


static func _cylinder_shape(radius: float, height: float) -> CylinderShape3D:
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	return c


static var _glass := {}


## Caixa translúcida para ver os objetos dentro da máquina.
static func glass_material(color: Color) -> StandardMaterial3D:
	if not _glass.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(color, 0.45)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.8
		_glass[color] = m
	return _glass[color]


static var _ghosts := {}


## Cópia translúcida para a colocação: verde se cabe, vermelha se não.
static func ghost_material(ok: bool) -> StandardMaterial3D:
	if not _ghosts.has(ok):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.9, 0.3, 0.4) if ok else Color(0.95, 0.2, 0.2, 0.4)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ghosts[ok] = m
	return _ghosts[ok]
