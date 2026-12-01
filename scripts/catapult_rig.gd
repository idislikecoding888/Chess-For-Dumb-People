extends Node3D
class_name CatapultRig

const WOOD_TEXTURE = preload("res://assets/textures/catapult_wood.png")
const IRON_TEXTURE = preload("res://assets/textures/forged_iron.png")

var arm_pivot: Node3D
var socket: Marker3D
var team_color: Color = Color(0.78, 0.16, 0.20)
var loaded: bool = false
var _arm_home: Vector3 = Vector3.ZERO

func build(side_color: Color) -> void:
	team_color = side_color
	var wood := _mat(Color(0.31, 0.15, 0.085), 0.08, 0.72)
	var wood_light := _mat(Color(0.49, 0.27, 0.13), 0.06, 0.63)
	var iron := _mat(Color(0.12, 0.14, 0.18), 0.72, 0.28)
	var gold := _mat(Color(0.91, 0.66, 0.24), 0.72, 0.25)
	var fabric := _mat(team_color, 0.04, 0.82)
	wood.albedo_texture = WOOD_TEXTURE
	wood.uv1_scale = Vector3(1.0, 2.0, 1.0)
	wood_light.albedo_texture = WOOD_TEXTURE
	wood_light.uv1_scale = Vector3(1.2, 2.2, 1.2)
	iron.albedo_texture = IRON_TEXTURE
	iron.uv1_scale = Vector3(1.0, 1.0, 1.0)

	_add_box(Vector3(1.65, 0.34, 2.25), Vector3(0, 0.38, 0.12), wood)
	_add_box(Vector3(1.78, 0.16, 0.28), Vector3(0, 0.20, -0.82), wood_light)
	_add_box(Vector3(1.78, 0.16, 0.28), Vector3(0, 0.20, 0.85), wood_light)
	_add_cylinder(0.52, 0.22, Vector3(-0.84, 0.53, 0.28), wood_light, Vector3(0, 0, 90))
	_add_cylinder(0.52, 0.22, Vector3(0.84, 0.53, 0.28), wood_light, Vector3(0, 0, 90))
	_add_cylinder(0.30, 0.08, Vector3(-0.96, 0.53, 0.28), iron, Vector3(0, 0, 90))
	_add_cylinder(0.30, 0.08, Vector3(0.96, 0.53, 0.28), iron, Vector3(0, 0, 90))
	_add_cylinder(0.10, 0.30, Vector3(-0.96, 0.53, 0.28), gold, Vector3(0, 0, 90))
	_add_cylinder(0.10, 0.30, Vector3(0.96, 0.53, 0.28), gold, Vector3(0, 0, 90))

	# A-frame supports and cross axle.
	_add_beam(Vector3(-0.62, 0.40, -0.34), Vector3(-0.62, 1.30, -0.02), 0.16, wood_light)
	_add_beam(Vector3(0.62, 0.40, -0.34), Vector3(0.62, 1.30, -0.02), 0.16, wood_light)
	_add_cylinder(0.16, 1.55, Vector3(0, 1.25, -0.02), iron, Vector3(0, 0, 90))
	_add_cylinder(0.22, 0.14, Vector3(-0.72, 1.28, -0.02), gold, Vector3(0, 0, 90))
	_add_cylinder(0.22, 0.14, Vector3(0.72, 1.28, -0.02), gold, Vector3(0, 0, 90))

	arm_pivot = Node3D.new()
	arm_pivot.position = Vector3(0, 1.30, -0.02)
	add_child(arm_pivot)
	_add_box(Vector3(0.22, 0.22, 2.45), Vector3(0, 0, -1.08), wood_light, arm_pivot)
	_add_box(Vector3(0.28, 0.30, 0.38), Vector3(0, 0.04, -2.22), wood, arm_pivot)
	_add_cylinder(0.32, 0.13, Vector3(0, 0.13, -2.28), iron, Vector3.ZERO, arm_pivot)
	_add_cylinder(0.24, 0.09, Vector3(0, 0.22, -2.28), gold, Vector3.ZERO, arm_pivot)
	# A shallow metal-and-leather cup makes the loading point read as a real sling cradle.
	var cradle := MeshInstance3D.new()
	var cradle_mesh := SphereMesh.new()
	cradle_mesh.radius = 0.34
	cradle_mesh.height = 0.24
	cradle.mesh = cradle_mesh
	cradle.scale = Vector3(1.0, 0.38, 1.0)
	cradle.position = Vector3(0, 0.31, -2.28)
	cradle.material_override = wood
	arm_pivot.add_child(cradle)
	var cradle_rim := MeshInstance3D.new()
	var cradle_rim_mesh := TorusMesh.new()
	cradle_rim_mesh.inner_radius = 0.22
	cradle_rim_mesh.outer_radius = 0.29
	cradle_rim.mesh = cradle_rim_mesh
	cradle_rim.position = Vector3(0, 0.40, -2.28)
	cradle_rim.material_override = gold
	arm_pivot.add_child(cradle_rim)
	_add_beam(Vector3(-0.24, 0.03, -2.30), Vector3(-0.44, 0.35, -2.10), 0.055, iron, arm_pivot)
	_add_beam(Vector3(0.24, 0.03, -2.30), Vector3(0.44, 0.35, -2.10), 0.055, iron, arm_pivot)
	
	socket = Marker3D.new()
	socket.position = Vector3(0, 0.30, -2.26)
	arm_pivot.add_child(socket)

	# Winding drum and team shield on the rear of the chassis.
	_add_cylinder(0.28, 0.44, Vector3(0, 0.88, 0.86), wood_light, Vector3(0, 0, 90))
	_add_cylinder(0.34, 0.12, Vector3(0, 0.88, 0.86), gold, Vector3(0, 0, 90))
	_add_box(Vector3(0.46, 0.58, 0.08), Vector3(0, 0.74, 1.12), fabric)
	_add_box(Vector3(0.30, 0.08, 0.10), Vector3(0, 0.92, 1.18), gold)
	
	visible = true

func get_socket_world() -> Vector3:
	if socket:
		return socket.global_position
	return global_position + Vector3.UP * 1.5 + Vector3.FORWARD * -1.5

func set_team_visible(value: bool) -> void:
	visible = value

func fire_animation() -> void:
	if not arm_pivot:
		return
	var tw := create_tween()
	tw.tween_property(arm_pivot, "rotation:x", 1.02, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.05)
	tw.tween_property(arm_pivot, "rotation:x", 0.10, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(arm_pivot, "rotation:x", 0.0, 0.43).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	loaded = false

func reset_arm() -> void:
	if arm_pivot:
		arm_pivot.rotation = Vector3.ZERO
	loaded = false

func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

func _add_box(size: Vector3, pos: Vector3, material: Material, parent: Node = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	if parent == null:
		add_child(node)
	else:
		parent.add_child(node)
	return node

func _add_cylinder(radius: float, height: float, pos: Vector3, material: Material, rotation_deg: Vector3 = Vector3.ZERO, parent: Node = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	node.mesh = mesh
	node.position = pos
	node.rotation_degrees = rotation_deg
	node.material_override = material
	if parent == null:
		add_child(node)
	else:
		parent.add_child(node)
	return node

func _add_beam(from_point: Vector3, to_point: Vector3, thickness: float, material: Material, parent: Node = null) -> MeshInstance3D:
	var beam := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	var direction: Vector3 = (to_point - from_point).normalized()
	var length: float = from_point.distance_to(to_point)
	mesh.size = Vector3(thickness, length, thickness)
	beam.mesh = mesh
	beam.position = (from_point + to_point) * 0.5
	# The beam's long axis is local +Y. Rotate it into the segment direction
	# without calling look_at() before this node has entered the scene tree.
	beam.quaternion = Quaternion(Vector3.UP, direction)
	beam.material_override = material
	if parent == null:
		add_child(beam)
	else:
		parent.add_child(beam)
	return beam
