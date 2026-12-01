extends RigidBody3D
class_name BattlePiece

signal impact(piece: BattlePiece, other: Node)

const PAWN_MODEL_PATH := "res://assets/pawn/pawn_idle.fbx"
const PAWN_ANIMATION_LIBRARY_PATHS := {
	"run": "res://assets/pawn/animations/pawn_run.fbx",
	"falling": "res://assets/pawn/animations/pawn_falling.fbx",
	"landing": "res://assets/pawn/animations/pawn_landing.fbx",
	"catapult": "res://assets/pawn/animations/pawn_catapult_launch.fbx",
	"get_up": "res://assets/pawn/animations/pawn_get_up.fbx",
	"victory": "res://assets/pawn/animations/pawn_victory.fbx",
	"losing": "res://assets/pawn/animations/pawn_losing.fbx",
}

var piece_type: String = "pawn"
var team: int = 0
var mass_value: float = 1.0
var is_king: bool = false
var is_loaded: bool = false
var is_active_projectile: bool = false
var has_been_fired: bool = false
var is_knocked_down: bool = false
var is_selected: bool = false
var is_protected: bool = false
var ability_primed: bool = false
var special_charge: bool = true
var home_position: Vector3 = Vector3.ZERO
var visual_root: Node3D
var character_sprite: Sprite3D
var team_ring: MeshInstance3D
var selection_ring: MeshInstance3D
var pawn_model: Node3D
var pawn_animation_player: AnimationPlayer
var pawn_animation_paths: Dictionary = {}
var _pawn_animation_state: String = ""
var _idle_clock: float = 0.0
var _impact_cooldown: float = 0.0

func configure(kind: String, side: int, texture: Texture2D, piece_mass: float, team_color: Color) -> void:
	piece_type = kind
	team = side
	mass_value = piece_mass
	mass = piece_mass
	is_king = kind == "king"
	continuous_cd = true
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 8
	linear_damp = 0.28
	angular_damp = 1.7
	collision_layer = 1
	collision_mask = 1
	var physics_material := PhysicsMaterial.new()
	physics_material.friction = 0.78
	physics_material.bounce = 0.22
	physics_material_override = physics_material

	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.31 if kind != "king" else 0.36
	capsule.height = 1.06 if kind != "king" else 1.28
	collider.shape = capsule
	collider.position.y = 0.54 if kind != "king" else 0.64
	add_child(collider)

	visual_root = Node3D.new()
	visual_root.position.y = 0.0
	add_child(visual_root)

	team_ring = MeshInstance3D.new()
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 0.47 if kind != "king" else 0.53
	ring_mesh.bottom_radius = ring_mesh.top_radius
	ring_mesh.height = 0.075
	team_ring.mesh = ring_mesh
	team_ring.position.y = 0.055
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = team_color
	ring_material.metallic = 0.36
	ring_material.roughness = 0.3
	ring_material.emission_enabled = true
	ring_material.emission = team_color.darkened(0.25)
	team_ring.material_override = ring_material
	visual_root.add_child(team_ring)

	selection_ring = MeshInstance3D.new()
	var select_mesh := TorusMesh.new()
	select_mesh.inner_radius = 0.48
	select_mesh.outer_radius = 0.54
	selection_ring.mesh = select_mesh
	selection_ring.position.y = 0.105
	var select_material := StandardMaterial3D.new()
	select_material.albedo_color = Color(1.0, 0.78, 0.25)
	select_material.emission_enabled = true
	select_material.emission = Color(1.0, 0.55, 0.08)
	selection_ring.material_override = select_material
	selection_ring.visible = false
	visual_root.add_child(selection_ring)

	var has_rigged_pawn := false
	if kind == "pawn":
		has_rigged_pawn = _build_rigged_pawn(side)

	# Pawns use the newly rigged 3D character. Other classes retain their
	# established illustrated visuals until their own models are produced.
	if not has_rigged_pawn:
		_build_depth_silhouette(kind, team_color)
		_build_character_sprite(kind, side, texture)

	# The rigged Pawn already has a full 3D silhouette; its coloured base ring
	# is enough to distinguish teams. Keep the pennant on the illustrated classes.
	if kind != "pawn":
		var flag_pole := MeshInstance3D.new()
		var pole_mesh := CylinderMesh.new()
		pole_mesh.top_radius = 0.018
		pole_mesh.bottom_radius = 0.024
		pole_mesh.height = 0.48
		flag_pole.mesh = pole_mesh
		flag_pole.position = Vector3(0.35, 0.40, -0.02)
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(0.92, 0.66, 0.24)
		gold.metallic = 0.68
		gold.roughness = 0.26
		flag_pole.material_override = gold
		visual_root.add_child(flag_pole)

		var pennant := MeshInstance3D.new()
		var pennant_mesh := BoxMesh.new()
		pennant_mesh.size = Vector3(0.22, 0.27, 0.035)
		pennant.mesh = pennant_mesh
		pennant.position = Vector3(0.45, 0.45, -0.02)
		var pennant_material := StandardMaterial3D.new()
		pennant_material.albedo_color = team_color.lightened(0.08)
		pennant_material.roughness = 0.72
		pennant.material_override = pennant_material
		visual_root.add_child(pennant)

	body_entered.connect(_on_body_entered)
	freeze = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	sleeping = true


func _build_character_sprite(kind: String, side: int, texture: Texture2D) -> void:
	character_sprite = Sprite3D.new()
	character_sprite.texture = texture
	character_sprite.pixel_size = 0.00155 if kind != "king" else 0.00172
	# Face each army toward the opposing back rank; the camera remains fixed.
	character_sprite.rotation.y = PI if side == 0 else 0.0
	character_sprite.position = Vector3(0.0, 0.535 if kind != "king" else 0.64, 0.035)
	character_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	character_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	character_sprite.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	character_sprite.alpha_antialiasing_edge = 0.35
	character_sprite.shaded = false
	character_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	character_sprite.transparent = true
	character_sprite.double_sided = true
	character_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	visual_root.add_child(character_sprite)

func _build_rigged_pawn(side: int) -> bool:
	if not ResourceLoader.exists(PAWN_MODEL_PATH):
		push_warning("Rigged Pawn model not found at %s; using the original Pawn visual." % PAWN_MODEL_PATH)
		return false

	var model_resource: Resource = load(PAWN_MODEL_PATH)
	if not (model_resource is PackedScene):
		push_warning("Pawn model did not import as a scene. Check the Import dock for pawn_idle.fbx.")
		return false

	pawn_model = (model_resource as PackedScene).instantiate() as Node3D
	if pawn_model == null:
		push_warning("Could not instantiate the rigged Pawn scene; using the original Pawn visual.")
		return false

	pawn_model.name = "RiggedPawnModel"
	# The animation lab established that this FBX needs a 10x scene scale
	# to match the game's one-unit-tall physics pieces.
	pawn_model.scale = Vector3.ONE * 10.0
	# Keep the two armies facing one another, as the previous character art did.
	pawn_model.rotation.y = PI if side == 0 else 0.0
	visual_root.add_child(pawn_model)

	pawn_animation_player = _find_animation_player(pawn_model)
	if pawn_animation_player == null:
		push_warning("Rigged Pawn imported, but no AnimationPlayer was found inside pawn_idle.fbx.")
		return true

	_register_pawn_animation_libraries()
	if not pawn_animation_player.animation_finished.is_connected(_on_pawn_animation_finished):
		pawn_animation_player.animation_finished.connect(_on_pawn_animation_finished)
	_play_pawn_animation("idle")
	return true

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null

func _register_pawn_animation_libraries() -> void:
	if pawn_animation_player == null:
		return

	# The idle clip is embedded in the skinned master FBX.
	var base_library := pawn_animation_player.get_animation_library("")
	if base_library != null:
		var base_names := base_library.get_animation_list()
		if not base_names.is_empty():
			pawn_animation_paths["idle"] = String(base_names[0])

	# The seven motion-only FBXs are imported as AnimationLibrary resources.
	for state_variant in PAWN_ANIMATION_LIBRARY_PATHS.keys():
		var state := String(state_variant)
		var source_path := String(PAWN_ANIMATION_LIBRARY_PATHS[state_variant])
		if not ResourceLoader.exists(source_path):
			push_warning("Pawn animation file not found: %s" % source_path)
			continue
		var loaded_resource: Resource = load(source_path)
		if not (loaded_resource is AnimationLibrary):
			push_warning("%s must be imported as an AnimationLibrary." % source_path)
			continue
		if pawn_animation_player.has_animation_library(state):
			pawn_animation_player.remove_animation_library(state)
		pawn_animation_player.add_animation_library(state, loaded_resource as AnimationLibrary)
		var names := (loaded_resource as AnimationLibrary).get_animation_list()
		if not names.is_empty():
			pawn_animation_paths[state] = "%s/%s" % [state, String(names[0])]

	_set_pawn_animation_loop("idle", true)
	_set_pawn_animation_loop("run", true)
	print("Rigged Pawn animation clips ready: ", pawn_animation_paths.keys())

func _set_pawn_animation_loop(state: String, should_loop: bool) -> void:
	if pawn_animation_player == null or not pawn_animation_paths.has(state):
		return
	var animation_path := String(pawn_animation_paths[state])
	if not pawn_animation_player.has_animation(animation_path):
		return
	var animation := pawn_animation_player.get_animation(animation_path)
	if animation != null:
		animation.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE

func _play_pawn_animation(state: String, speed: float = 1.0) -> void:
	if pawn_animation_player == null or not pawn_animation_paths.has(state):
		return
	var animation_path := String(pawn_animation_paths[state])
	if not pawn_animation_player.has_animation(animation_path):
		return
	_pawn_animation_state = state
	pawn_animation_player.play(animation_path, 0.12, speed)

func _on_pawn_animation_finished(_animation_name: StringName) -> void:
	match _pawn_animation_state:
		"catapult":
			if is_active_projectile:
				_play_pawn_animation("falling")
		"landing":
			if is_knocked_down:
				_play_pawn_animation("losing")
			else:
				_play_pawn_animation("get_up")
		"get_up":
			if not is_knocked_down:
				_play_pawn_animation("idle")

func play_match_outcome(did_win: bool) -> void:
	if piece_type != "pawn":
		return
	_play_pawn_animation("victory" if did_win else "losing")

func _build_depth_silhouette(kind: String, team_color: Color) -> void:
	# A compact 3D armour rig sits behind the supplied high-detail character render.
	# It gives the rigid body visible depth when it rolls, while keeping the art faithful head-on.
	var scale_factor := 1.16 if kind == "king" else 1.0
	var armor := StandardMaterial3D.new()
	armor.albedo_color = team_color.darkened(0.42)
	armor.metallic = 0.58
	armor.roughness = 0.38
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = team_color.darkened(0.28)
	cloth.metallic = 0.08
	cloth.roughness = 0.76
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.78, 0.51, 0.20)
	gold.metallic = 0.72
	gold.roughness = 0.28

	var cape := MeshInstance3D.new()
	var cape_mesh := BoxMesh.new()
	cape_mesh.size = Vector3(0.36, 0.43, 0.075) * scale_factor
	cape.mesh = cape_mesh
	cape.position = Vector3(0.0, 0.51 * scale_factor, -0.16)
	cape.material_override = cloth
	visual_root.add_child(cape)

	_add_depth_capsule(0.145 * scale_factor, 0.43 * scale_factor, Vector3(0.0, 0.58 * scale_factor, -0.11), armor)
	_add_depth_sphere(0.145 * scale_factor, Vector3(0.0, 0.80 * scale_factor, -0.12), armor)
	_add_depth_capsule(0.073 * scale_factor, 0.34 * scale_factor, Vector3(-0.225 * scale_factor, 0.60 * scale_factor, -0.105), armor, -20.0)
	_add_depth_capsule(0.073 * scale_factor, 0.34 * scale_factor, Vector3(0.225 * scale_factor, 0.60 * scale_factor, -0.105), armor, 20.0)
	_add_depth_capsule(0.078 * scale_factor, 0.27 * scale_factor, Vector3(-0.105 * scale_factor, 0.34 * scale_factor, -0.105), armor, -5.0)
	_add_depth_capsule(0.078 * scale_factor, 0.27 * scale_factor, Vector3(0.105 * scale_factor, 0.34 * scale_factor, -0.105), armor, 5.0)
	_add_depth_sphere(0.105 * scale_factor, Vector3(-0.205 * scale_factor, 0.69 * scale_factor, -0.105), gold)
	_add_depth_sphere(0.105 * scale_factor, Vector3(0.205 * scale_factor, 0.69 * scale_factor, -0.105), gold)
	var belt := MeshInstance3D.new()
	var belt_mesh := CylinderMesh.new()
	belt_mesh.top_radius = 0.16 * scale_factor
	belt_mesh.bottom_radius = 0.16 * scale_factor
	belt_mesh.height = 0.075 * scale_factor
	belt.mesh = belt_mesh
	belt.position = Vector3(0.0, 0.47 * scale_factor, -0.10)
	belt.material_override = gold
	visual_root.add_child(belt)

func _add_depth_capsule(radius: float, height: float, pos: Vector3, material: Material, tilt_degrees: float = 0.0) -> void:
	var node := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	node.mesh = mesh
	node.position = pos
	node.rotation_degrees.z = tilt_degrees
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	visual_root.add_child(node)

func _add_depth_sphere(radius: float, pos: Vector3, material: Material) -> void:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	visual_root.add_child(node)

func _process(delta: float) -> void:
	_idle_clock += delta
	if _impact_cooldown > 0.0:
		_impact_cooldown -= delta
	if is_loaded:
		visual_root.position.y = sin(_idle_clock * 7.0) * 0.025
	elif not is_active_projectile and not is_knocked_down and not is_loaded:
		visual_root.position.y = sin(_idle_clock * 3.8) * 0.018
	else:
		visual_root.position.y = 0.0
	if is_selected and selection_ring:
		selection_ring.rotation.y += delta * 0.9

func set_selected(value: bool) -> void:
	is_selected = value
	if selection_ring:
		selection_ring.visible = value
	if visual_root:
		var target_scale := Vector3.ONE * (1.045 if value else 1.0)
		var tw := create_tween()
		tw.tween_property(visual_root, "scale", target_scale, 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func hop_to(target: Vector3, duration: float = 1.0) -> void:
	freeze = true
	sleeping = true
	is_loaded = true
	_play_pawn_animation("run")
	var start := global_position
	var peak := (start + target) * 0.5 + Vector3.UP * 0.30
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE)
	tw.set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "global_position", peak, duration * 0.46)
	tw.parallel().tween_property(visual_root, "rotation:z", deg_to_rad(-9.0), duration * 0.46)
	tw.tween_property(self, "global_position", target, duration * 0.54)
	tw.parallel().tween_property(visual_root, "rotation:z", 0.0, duration * 0.54)
	await tw.finished
	if is_loaded:
		_play_pawn_animation("idle")

func set_loaded(value: bool) -> void:
	is_loaded = value
	if value:
		freeze = true
		sleeping = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
	else:
		collision_layer = 1
		collision_mask = 1

func launch(initial_velocity: Vector3) -> void:
	is_loaded = false
	is_active_projectile = true
	has_been_fired = true
	is_knocked_down = false
	freeze = false
	sleeping = false
	collision_layer = 1
	collision_mask = 1
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_play_pawn_animation("catapult")
	apply_central_impulse(initial_velocity * mass_value)
	apply_torque_impulse(Vector3(randf_range(-0.8, 0.8), randf_range(-0.5, 0.5), randf_range(-0.8, 0.8)) * mass_value)

func apply_hit_impulse(impulse: Vector3, torque: Vector3 = Vector3.ZERO) -> void:
	if is_knocked_down or is_loaded:
		return
	freeze = false
	sleeping = false
	is_active_projectile = true
	if is_protected:
		impulse *= 0.58
		is_protected = false
	_play_pawn_animation("falling")
	apply_central_impulse(impulse)
	apply_torque_impulse(torque)

func get_uprightness() -> float:
	return global_transform.basis.y.normalized().dot(Vector3.UP)

func is_toppled() -> bool:
	return get_uprightness() < 0.48

func finish_flight() -> void:
	is_active_projectile = false
	if is_toppled():
		is_knocked_down = true
		is_selected = false
		if selection_ring:
			selection_ring.visible = false
	else:
		sleeping = true
	_play_pawn_animation("landing")

func _on_body_entered(other: Node) -> void:
	if not is_active_projectile or is_loaded or _impact_cooldown > 0.0:
		return
	if other == self:
		return
	_impact_cooldown = 0.075
	impact.emit(self, other)
