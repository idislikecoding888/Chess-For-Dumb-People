extends Node3D

const PIECE_SCRIPT = preload("res://scripts/battle_piece.gd")
const CATAPULT_SCRIPT = preload("res://scripts/catapult_rig.gd")
const HUD_SCRIPT = preload("res://scripts/battle_hud.gd")
const SFX_LOAD = preload("res://assets/audio/load.wav")
const SFX_LAUNCH = preload("res://assets/audio/launch.wav")
const SFX_IMPACT = preload("res://assets/audio/impact.wav")
const SFX_VICTORY = preload("res://assets/audio/victory.wav")
const TEX_STONE_FLOOR = preload("res://assets/textures/stone_floor.png")
const TEX_CASTLE = preload("res://assets/textures/castle_masonry.png")

const TEX := {
	"pawn": preload("res://assets/characters/pawn.png"),
	"knight": preload("res://assets/characters/knight.png"),
	"bishop": preload("res://assets/characters/bishop.png"),
	"rook": preload("res://assets/characters/rook.png"),
	"queen": preload("res://assets/characters/queen.png"),
	"king": preload("res://assets/characters/king.png")
}
const TEX_BLUE := {
	"pawn": preload("res://assets/characters/blue/pawn.png"),
	"knight": preload("res://assets/characters/blue/knight.png"),
	"bishop": preload("res://assets/characters/blue/bishop.png"),
	"rook": preload("res://assets/characters/blue/rook.png"),
	"queen": preload("res://assets/characters/blue/queen.png"),
	"king": preload("res://assets/characters/blue/king.png")
}
const BACK_RANK := ["rook", "knight", "bishop", "queen", "king", "bishop", "knight", "rook"]
const PIECE_MASS := {"pawn": 0.72, "knight": 1.48, "bishop": 1.30, "rook": 2.65, "queen": 2.42, "king": 4.25}
const BASE_SPEED := {"pawn": 10.5, "knight": 10.0, "bishop": 9.8, "rook": 9.4, "queen": 9.2, "king": 9.0}
const SPREAD_DEG := {"pawn": 1.8, "knight": 5.2, "bishop": 2.6, "rook": 6.8, "queen": 3.0, "king": 8.2}
const TEAM_RED := Color(0.78, 0.16, 0.20)
const TEAM_BLUE := Color(0.16, 0.43, 0.82)
const BOARD_TOP := 0.66
const TILE := 1.0
const GRAVITY := 9.8

var pieces: Array[BattlePiece] = []
var catapults: Array[CatapultRig] = []
var active_catapult: CatapultRig
var camera: Camera3D
var hud: BattleHUD
var aim_mesh: MeshInstance3D
var aim_ring: MeshInstance3D
var aim_uncertainty: MeshInstance3D
var aim_material: StandardMaterial3D
var ring_material: StandardMaterial3D
var _loaded_piece: BattlePiece
var _selected_piece: BattlePiece
var _shot_piece: BattlePiece
var _current_team: int = 0
var _mode: int = 0
var _difficulty: int = 1
var _round: int = 1
var _power: float = 0.60
var _aim_direction: Vector3 = Vector3.ZERO
var _aim_dragging: bool = false
var _loading: bool = false
var _shot_active: bool = false
var _shot_elapsed: float = 0.0
var _settle_timer: float = 0.0
var _wind: float = 0.0
var _game_over: bool = false
var _paused: bool = false
var _active_ability: bool = false
var _ability_burst_done: bool = false
var _bot_busy: bool = false
var _battle_started: bool = false
var _environment_clock: float = 0.0
var _torch_lights: Array[OmniLight3D] = []
var _piece_home_before_load: Vector3 = Vector3.ZERO
var _count_cache: Dictionary = {}
var _load_audio: AudioStreamPlayer
var _launch_audio: AudioStreamPlayer
var _impact_audio: AudioStreamPlayer
var _victory_audio: AudioStreamPlayer

func _ready() -> void:
	randomize()
	_build_audio_players()
	_build_environment()
	_build_island()
	_build_board()
	_build_castle()
	_build_catapults()
	_build_aim_visuals()
	_spawn_armies()
	hud = HUD_SCRIPT.new()
	add_child(hud)
	hud.start_requested.connect(_on_start_requested)
	hud.unit_requested.connect(_on_unit_requested)
	hud.fire_requested.connect(_fire_selected)
	hud.power_changed.connect(_on_power_changed)
	hud.ability_requested.connect(_toggle_ability)
	hud.pause_requested.connect(_toggle_pause)
	hud.restart_requested.connect(_restart_match)
	hud.menu_requested.connect(_return_to_menu)
	hud.set_fire_enabled(false)
	hud.set_power(_power)
	_update_counts()
	_update_catapult_visibility()

func _process(delta: float) -> void:
	_environment_clock += delta
	for i in range(_torch_lights.size()):
		var light := _torch_lights[i]
		if is_instance_valid(light):
			light.light_energy = 1.7 + sin(_environment_clock * 7.2 + float(i) * 1.7) * 0.16
	if _loaded_piece and is_instance_valid(_loaded_piece) and active_catapult:
		_loaded_piece.global_position = active_catapult.get_socket_world()
		_loaded_piece.global_rotation = Vector3.ZERO
		if not _shot_active:
			_update_aim_visuals()
	elif aim_mesh and aim_mesh.visible:
		aim_mesh.visible = false
		aim_ring.visible = false
		aim_uncertainty.visible = false

func _physics_process(delta: float) -> void:
	if not _shot_active or not is_instance_valid(_shot_piece):
		return
	_shot_elapsed += delta
	if _shot_elapsed > 1.0 and _scene_is_quiet():
		_settle_timer += delta
	else:
		_settle_timer = 0.0
	if _shot_piece.global_position.y < -1.8:
		_shot_piece.is_knocked_down = true
		_finish_shot()
	elif _settle_timer > 1.0 or _shot_elapsed > 7.5:
		_finish_shot()
	_check_king_falls()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_toggle_pause()
		elif event.keycode == KEY_SPACE:
			_fire_selected()
		elif event.keycode == KEY_Q:
			_toggle_ability()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var clicked_piece := _piece_at_screen(event.position)
			if clicked_piece:
				if clicked_piece.team == _current_team and not clicked_piece.is_knocked_down and not _shot_active:
					_select_piece(clicked_piece)
			elif _loaded_piece and not _loading and not _shot_active:
				_aim_dragging = true
				_update_aim_from_screen(event.position)
		else:
			if _aim_dragging:
				_aim_dragging = false
				hud.set_aim_status("AIM SET  ·  ADJUST POWER, THEN FIRE")
				_update_aim_visuals()
	if event is InputEventMouseMotion and _aim_dragging:
		_update_aim_from_screen(event.position)

func _build_audio_players() -> void:
	_load_audio = _new_audio_player("LoadSFX", SFX_LOAD, -7.0)
	_launch_audio = _new_audio_player("LaunchSFX", SFX_LAUNCH, -5.0)
	_impact_audio = _new_audio_player("ImpactSFX", SFX_IMPACT, -4.0)
	_victory_audio = _new_audio_player("VictorySFX", SFX_VICTORY, -5.0)

func _new_audio_player(node_name: String, stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	return player

func _play_sfx(player: AudioStreamPlayer, pitch: float = 1.0) -> void:
	if is_instance_valid(player):
		player.pitch_scale = pitch
		player.play()

func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.11, 0.15, 0.34)
	sky_mat.sky_horizon_color = Color(0.96, 0.47, 0.30)
	sky_mat.ground_bottom_color = Color(0.12, 0.10, 0.18)
	sky_mat.ground_horizon_color = Color(0.55, 0.25, 0.24)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.16
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.47, 0.62)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.08
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43.0, -28.0, 0.0)
	sun.light_color = Color(1.0, 0.76, 0.58)
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-22.0, 145.0, 0.0)
	fill.light_color = Color(0.40, 0.56, 1.0)
	fill.light_energy = 0.38
	fill.shadow_enabled = false
	add_child(fill)

	camera = Camera3D.new()
	camera.name = "BattleCamera"
	camera.position = Vector3(0.0, 9.0, 12.9)
	camera.fov = 43.0
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.45, -0.25), Vector3.UP)
	camera.current = true

func _build_island() -> void:
	var rock := _mat(Color(0.19, 0.17, 0.20), 0.08, 0.93)
	var rock_light := _mat(Color(0.27, 0.23, 0.25), 0.04, 0.88)
	rock.albedo_texture = TEX_CASTLE
	rock.uv1_scale = Vector3(1.4, 1.4, 1.4)
	rock_light.albedo_texture = TEX_CASTLE
	rock_light.uv1_scale = Vector3(1.6, 1.6, 1.6)
	var gold := _mat(Color(0.76, 0.50, 0.20), 0.68, 0.28)
	_make_static_box(Vector3(15.0, 0.8, 15.0), Vector3(0, -0.30, 0), rock, "IslandCore")
	for i in range(14):
		var angle := TAU * float(i) / 14.0
		var radius := 6.4 + randf_range(-0.25, 0.35)
		var size := Vector3(randf_range(1.0, 2.0), randf_range(1.4, 2.4), randf_range(1.0, 2.0))
		var boulder := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		boulder.mesh = sphere
		boulder.scale = size
		boulder.position = Vector3(cos(angle) * radius, -1.0 + randf_range(-0.45, 0.30), sin(angle) * radius)
		boulder.material_override = rock_light if i % 2 == 0 else rock
		add_child(boulder)
		boulder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for i in range(5):
		var side := -1.0 if i % 2 == 0 else 1.0
		var waterfall := MeshInstance3D.new()
		var water := BoxMesh.new()
		water.size = Vector3(0.42, 4.4 + randf_range(0.0, 1.0), 0.18)
		waterfall.mesh = water
		waterfall.position = Vector3(side * (5.9 + randf_range(0.0, 0.8)), -2.5, -2.8 + float(i) * 1.25)
		var water_mat := _mat(Color(0.16, 0.54, 0.83, 0.74), 0.22, 0.2, Color(0.08, 0.34, 0.62))
		water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		waterfall.material_override = water_mat
		add_child(waterfall)
		var crest := MeshInstance3D.new()
		var foam := SphereMesh.new()
		foam.radius = 0.28
		foam.height = 0.45
		crest.mesh = foam
		crest.position = waterfall.position + Vector3(0, 2.2, 0)
		crest.scale = Vector3(1.5, 0.55, 0.6)
		crest.material_override = _mat(Color(0.74, 0.86, 0.94, 0.75), 0.0, 0.3)
		add_child(crest)
	# Floating fragments below the island add a sense of height.
	for i in range(9):
		var shard := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = Vector3(randf_range(0.5, 1.3), randf_range(0.65, 1.4), randf_range(0.5, 1.2))
		shard.mesh = cube
		shard.position = Vector3(randf_range(-5.5, 5.5), randf_range(-5.1, -3.1), randf_range(-5.5, 5.5))
		shard.rotation = Vector3(randf_range(-0.4, 0.4), randf_range(0.0, TAU), randf_range(-0.4, 0.4))
		shard.material_override = rock if i % 2 == 0 else rock_light
		add_child(shard)

func _build_board() -> void:
	var stone := _mat(Color(0.22, 0.19, 0.20), 0.12, 0.76)
	var gold := _mat(Color(0.83, 0.60, 0.25), 0.72, 0.28)
	var dark_tile := _mat(Color(0.22, 0.075, 0.075), 0.12, 0.58)
	var light_tile := _mat(Color(0.76, 0.58, 0.42), 0.07, 0.64)
	var inlay := _mat(Color(0.33, 0.20, 0.14), 0.22, 0.42)
	stone.albedo_texture = TEX_CASTLE
	stone.uv1_scale = Vector3(2.0, 2.0, 2.0)
	dark_tile.albedo_texture = TEX_STONE_FLOOR
	light_tile.albedo_texture = TEX_STONE_FLOOR
	var tile_material: StandardMaterial3D
	_make_static_box(Vector3(9.55, 0.52, 9.55), Vector3(0, 0.25, 0), stone, "BattleboardFoundation")
	for row in range(8):
		for col in range(8):
			var tile := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.968, 0.16, 0.968)
			tile.mesh = mesh
			tile.position = Vector3(float(col) - 3.5, 0.58, float(row) - 3.5)
			tile_material = (light_tile if (row + col) % 2 == 0 else dark_tile).duplicate() as StandardMaterial3D
			tile_material.uv1_offset = Vector3(randf(), randf(), 0.0)
			tile.material_override = tile_material
			tile.rotation.y = PI * 0.5 * float(randi_range(0, 3))
			tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(tile)
	# Gold-framed edge rails.
	_add_box(Vector3(9.9, 0.22, 0.22), Vector3(0, 0.44, -4.86), gold)
	_add_box(Vector3(9.9, 0.22, 0.22), Vector3(0, 0.44, 4.86), gold)
	_add_box(Vector3(0.22, 0.22, 9.9), Vector3(-4.86, 0.44, 0), gold)
	_add_box(Vector3(0.22, 0.22, 9.9), Vector3(4.86, 0.44, 0), gold)
	for side in [-1.0, 1.0]:
		for i in range(8):
			var bolt := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.055
			sphere.height = 0.11
			bolt.mesh = sphere
			bolt.position = Vector3(float(i) - 3.5, 0.57, side * 4.86)
			bolt.material_override = inlay
			add_child(bolt)
	# The board has a proper collision deck; the tile seams are visual only.
	_make_static_box(Vector3(9.25, 0.24, 9.25), Vector3(0, 0.54, 0), stone, "BoardCollisionDeck")

func _build_castle() -> void:
	var stone := _mat(Color(0.34, 0.31, 0.32), 0.06, 0.86)
	var stone_light := _mat(Color(0.48, 0.42, 0.39), 0.08, 0.8)
	stone.albedo_texture = TEX_CASTLE
	stone.uv1_scale = Vector3(2.2, 2.2, 2.2)
	stone_light.albedo_texture = TEX_CASTLE
	stone_light.uv1_scale = Vector3(2.0, 2.0, 2.0)
	var roof_red := _mat(Color(0.55, 0.09, 0.11), 0.12, 0.56)
	var roof_blue := _mat(Color(0.08, 0.22, 0.48), 0.18, 0.48)
	var gold := _mat(Color(0.92, 0.66, 0.26), 0.74, 0.26)
	# Rear keep and crenellated wall.
	_add_box(Vector3(13.0, 1.25, 0.6), Vector3(0, 1.00, -5.75), stone)
	_add_box(Vector3(13.0, 0.18, 0.72), Vector3(0, 1.68, -5.75), stone_light)
	for x in range(-6, 7):
		if x % 2 == 0:
			_add_box(Vector3(0.42, 0.32, 0.66), Vector3(float(x), 1.90, -5.75), stone_light)
	_add_tower(Vector3(-5.55, 0.0, -5.65), stone, stone_light, roof_blue, gold, 2.55)
	_add_tower(Vector3(5.55, 0.0, -5.65), stone, stone_light, roof_blue, gold, 2.55)
	_add_tower(Vector3(-5.45, 0.0, 5.45), stone, stone_light, roof_red, gold, 1.75)
	_add_tower(Vector3(5.45, 0.0, 5.45), stone, stone_light, roof_red, gold, 1.75)
	# Lateral parapets and gold crest panels.
	_add_box(Vector3(0.45, 1.35, 9.5), Vector3(-5.1, 1.05, 0), stone)
	_add_box(Vector3(0.45, 1.35, 9.5), Vector3(5.1, 1.05, 0), stone)
	_add_banner(Vector3(-5.16, 1.85, -2.0), TEAM_BLUE, true)
	_add_banner(Vector3(5.16, 1.85, -2.0), TEAM_BLUE, true)
	_add_banner(Vector3(-5.16, 1.85, 2.0), TEAM_RED, true)
	_add_banner(Vector3(5.16, 1.85, 2.0), TEAM_RED, true)
	# A raised gate at the rear anchors the castle silhouette.
	_add_box(Vector3(2.6, 2.8, 0.55), Vector3(0, 2.25, -6.18), stone)
	_add_box(Vector3(1.45, 1.65, 0.16), Vector3(0, 1.72, -5.86), _mat(Color(0.11, 0.08, 0.10), 0.34, 0.5))
	_add_box(Vector3(2.9, 0.20, 0.72), Vector3(0, 3.70, -6.18), gold)
	for x in [-0.72, 0.72]:
		_add_box(Vector3(0.10, 1.65, 0.24), Vector3(x, 1.72, -5.75), gold)
	_add_torch(Vector3(-2.0, 1.2, -5.15))
	_add_torch(Vector3(2.0, 1.2, -5.15))
	# Decorative stair and front entry platform.
	_add_box(Vector3(3.0, 0.28, 0.6), Vector3(0, 0.30, 5.3), stone_light)
	_add_box(Vector3(2.4, 0.24, 0.6), Vector3(0, 0.18, 5.72), stone)

func _add_tower(pos: Vector3, stone: Material, trim: Material, roof: Material, gold: Material, height: float) -> void:
	var base := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.76
	cylinder.bottom_radius = 0.92
	cylinder.height = height
	base.mesh = cylinder
	base.position = pos + Vector3(0, height * 0.5, 0)
	base.material_override = stone
	add_child(base)
	var rim := MeshInstance3D.new()
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = 0.94
	rim_mesh.bottom_radius = 0.94
	rim_mesh.height = 0.16
	rim.mesh = rim_mesh
	rim.position = pos + Vector3(0, height - 0.08, 0)
	rim.material_override = gold
	add_child(rim)
	var roof_node := MeshInstance3D.new()
	var roof_mesh := CylinderMesh.new()
	roof_mesh.top_radius = 0.12
	roof_mesh.bottom_radius = 0.82
	roof_mesh.height = 0.78
	roof_node.mesh = roof_mesh
	roof_node.position = pos + Vector3(0, height + 0.35, 0)
	roof_node.material_override = roof
	add_child(roof_node)
	for i in range(8):
		var angle := TAU * float(i) / 8.0
		var battlement := MeshInstance3D.new()
		var batt_mesh := BoxMesh.new()
		batt_mesh.size = Vector3(0.24, 0.36, 0.32)
		battlement.mesh = batt_mesh
		battlement.position = pos + Vector3(cos(angle) * 0.77, height + 0.12, sin(angle) * 0.77)
		battlement.material_override = trim
		add_child(battlement)
	var crest := MeshInstance3D.new()
	var crest_mesh := SphereMesh.new()
	crest_mesh.radius = 0.12
	crest_mesh.height = 0.24
	crest.mesh = crest_mesh
	crest.position = pos + Vector3(0, height + 0.86, 0)
	crest.material_override = gold
	add_child(crest)

func _add_banner(pos: Vector3, color: Color, side_mount: bool = false) -> void:
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.035
	pole_mesh.bottom_radius = 0.05
	pole_mesh.height = 1.55
	pole.mesh = pole_mesh
	pole.position = pos + Vector3(0, 0.73, 0)
	pole.material_override = _mat(Color(0.70, 0.48, 0.20), 0.78, 0.24)
	add_child(pole)
	var flag := MeshInstance3D.new()
	var flag_mesh := BoxMesh.new()
	flag_mesh.size = Vector3(0.72, 0.82, 0.055)
	flag.mesh = flag_mesh
	flag.position = pos + Vector3(0.36, 0.83, 0.02)
	flag.material_override = _mat(color, 0.02, 0.82)
	add_child(flag)
	var emblem := MeshInstance3D.new()
	var emblem_mesh := SphereMesh.new()
	emblem_mesh.radius = 0.14
	emblem_mesh.height = 0.18
	emblem.mesh = emblem_mesh
	emblem.position = flag.position + Vector3(0, 0.02, 0.042)
	emblem.scale = Vector3(1.0, 1.1, 0.35)
	emblem.material_override = _mat(Color(0.98, 0.76, 0.34), 0.68, 0.25)
	add_child(emblem)

func _add_torch(pos: Vector3) -> void:
	var bronze := _mat(Color(0.32, 0.17, 0.10), 0.72, 0.30)
	var flame := _mat(Color(1.0, 0.45, 0.10), 0.0, 0.18, Color(1.0, 0.24, 0.04))
	_add_cylinder(0.10, 0.88, pos + Vector3(0, 0.44, 0), bronze)
	_add_cylinder(0.25, 0.10, pos + Vector3(0, 0.87, 0), bronze)
	var fire := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.18
	sphere.height = 0.46
	fire.mesh = sphere
	fire.position = pos + Vector3(0, 1.18, 0)
	fire.scale = Vector3(0.72, 1.3, 0.72)
	fire.material_override = flame
	add_child(fire)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, 1.25, 0)
	light.light_color = Color(1.0, 0.38, 0.12)
	light.light_energy = 1.7
	light.omni_range = 4.8
	light.shadow_enabled = false
	add_child(light)
	_torch_lights.append(light)

func _build_catapults() -> void:
	var red := CATAPULT_SCRIPT.new()
	red.build(TEAM_RED)
	red.position = Vector3(-6.3, 0.10, 3.3)
	red.rotation.y = -1.08
	add_child(red)
	catapults.append(red)
	var blue := CATAPULT_SCRIPT.new()
	blue.build(TEAM_BLUE)
	blue.position = Vector3(6.3, 0.10, -3.3)
	blue.rotation.y = PI - 1.08
	add_child(blue)
	catapults.append(blue)
	active_catapult = red

func _build_aim_visuals() -> void:
	aim_material = _mat(Color(1.0, 0.88, 0.42), 0.0, 0.28, Color(1.0, 0.57, 0.11))
	aim_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aim_material.emission_enabled = true
	aim_material.emission_energy_multiplier = 1.6
	var immediate := ImmediateMesh.new()
	aim_mesh = MeshInstance3D.new()
	aim_mesh.mesh = immediate
	aim_mesh.material_override = aim_material
	aim_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aim_mesh)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.23
	ring.outer_radius = 0.29
	aim_ring = MeshInstance3D.new()
	aim_ring.mesh = ring
	aim_ring.material_override = aim_material
	add_child(aim_ring)
	var uncertainty := TorusMesh.new()
	uncertainty.inner_radius = 0.52
	uncertainty.outer_radius = 0.56
	aim_uncertainty = MeshInstance3D.new()
	aim_uncertainty.mesh = uncertainty
	aim_uncertainty.material_override = _mat(Color(1.0, 0.64, 0.20, 0.55), 0.0, 0.3, Color(1.0, 0.34, 0.08))
	var uncertain_mat := aim_uncertainty.material_override as StandardMaterial3D
	uncertain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	uncertain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	uncertain_mat.emission_enabled = true
	add_child(aim_uncertainty)
	aim_mesh.visible = false
	aim_ring.visible = false
	aim_uncertainty.visible = false

func _spawn_armies() -> void:
	pieces.clear()
	for col in range(8):
		_spawn_piece(BACK_RANK[col], 0, col, 7)
		_spawn_piece("pawn", 0, col, 6)
		_spawn_piece(BACK_RANK[col], 1, col, 0)
		_spawn_piece("pawn", 1, col, 1)

func _spawn_piece(kind: String, side: int, col: int, row: int) -> BattlePiece:
	var piece: BattlePiece = PIECE_SCRIPT.new()
	var color: Color = TEAM_RED if side == 0 else TEAM_BLUE
	var texture: Texture2D = TEX[kind] if side == 0 else TEX_BLUE[kind]
	piece.configure(kind, side, texture, PIECE_MASS[kind], color)
	piece.name = "%s_%s_%d" % ["Red" if side == 0 else "Blue", kind.capitalize(), pieces.size()]
	piece.home_position = _grid_to_world(col, row)
	piece.impact.connect(_on_piece_impact)
	add_child(piece)
	piece.global_position = piece.home_position
	pieces.append(piece)
	return piece

func _grid_to_world(col: int, row: int) -> Vector3:
	return Vector3(float(col) - 3.5, BOARD_TOP, float(row) - 3.5)

func _on_start_requested(mode: int, difficulty: int) -> void:
	_mode = mode
	_difficulty = difficulty
	_battle_started = true
	_current_team = 0
	_round = 1
	_game_over = false
	_paused = false
	get_tree().paused = false
	_restart_match(false)

func _on_unit_requested(kind: String) -> void:
	if not _battle_started or _game_over or _shot_active or _loading or _bot_busy:
		return
	var target: BattlePiece
	var farthest := -INF
	for piece in pieces:
		if not is_instance_valid(piece) or piece.team != _current_team or piece.piece_type != kind:
			continue
		if piece.is_knocked_down or piece.is_loaded or piece.is_active_projectile:
			continue
		var distance := piece.global_position.distance_to(catapults[_current_team].global_position)
		if distance > farthest:
			farthest = distance
			target = piece
	if target:
		_select_piece(target)

func _select_piece(piece: BattlePiece) -> void:
	if _game_over or _shot_active or _loading or _bot_busy or piece.team != _current_team:
		return
	if piece.is_knocked_down or piece.is_loaded or piece.is_active_projectile:
		return
	if _loaded_piece and _loaded_piece != piece:
		_return_loaded_piece()
	if _selected_piece and _selected_piece != piece:
		_selected_piece.set_selected(false)
	_selected_piece = piece
	_selected_piece.set_selected(true)
	active_catapult = catapults[_current_team]
	_update_catapult_visibility()
	hud.set_selected_piece(piece.piece_type, piece.team, _count_units(piece.piece_type, piece.team))
	hud.set_aim_status("UNIT SELECTED  ·  LOADING THE CATAPULT")
	hud.set_fire_enabled(false)
	_begin_loading(piece)

func _begin_loading(piece: BattlePiece) -> void:
	_play_sfx(_load_audio, randf_range(0.94, 1.06))
	_loading = true
	_piece_home_before_load = piece.global_position
	piece.set_loaded(true)
	var socket_target := active_catapult.get_socket_world()
	await piece.hop_to(socket_target, 1.05)
	if not is_instance_valid(piece) or _selected_piece != piece or _game_over:
		_loading = false
		return
	_loaded_piece = piece
	active_catapult.loaded = true
	_loading = false
	_aim_direction = Vector3.ZERO
	hud.set_fire_enabled(false)
	hud.set_aim_status("DRAG ON THE ARENA TO AIM  ·  SET POWER  ·  FIRE")
	if aim_mesh:
		aim_mesh.visible = false
		aim_ring.visible = false
		aim_uncertainty.visible = false

func _return_loaded_piece() -> void:
	if not _loaded_piece or not is_instance_valid(_loaded_piece):
		_loaded_piece = null
		return
	var piece := _loaded_piece
	_loaded_piece = null
	piece.set_selected(false)
	piece.is_loaded = false
	piece.collision_layer = 1
	piece.collision_mask = 1
	piece.freeze = true
	piece.sleeping = true
	var tw := create_tween()
	tw.tween_property(piece, "global_position", _piece_home_before_load, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if active_catapult:
		active_catapult.reset_arm()
	if aim_mesh:
		aim_mesh.visible = false
		aim_ring.visible = false
		aim_uncertainty.visible = false

func _piece_at_screen(screen_pos: Vector2) -> BattlePiece:
	var ray_from := camera.project_ray_origin(screen_pos)
	var ray_dir := camera.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_from + ray_dir * 100.0)
	query.collision_mask = 1
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return null
	var collider: Object = result.get("collider")
	if collider is BattlePiece:
		return collider as BattlePiece
	return null

func _update_aim_from_screen(screen_pos: Vector2) -> void:
	if not _loaded_piece or not active_catapult:
		return
	var from := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	var intersection: Variant = Plane(Vector3.UP, BOARD_TOP).intersects_ray(from, direction)
	if intersection == null or not (intersection is Vector3):
		return
	var socket_pos := active_catapult.get_socket_world()
	var flat := Vector3(intersection.x - socket_pos.x, 0.0, intersection.z - socket_pos.z)
	if flat.length() < 0.6:
		return
	_aim_direction = flat.normalized()
	_update_aim_visuals()
	hud.set_fire_enabled(true)
	hud.set_aim_status("AIM SET  ·  PREDICTION IS APPROXIMATE")

func _update_aim_visuals() -> void:
	if not _loaded_piece or not is_instance_valid(_loaded_piece) or not active_catapult:
		return
	if _aim_direction.length() < 0.2:
		aim_mesh.visible = false
		aim_ring.visible = false
		aim_uncertainty.visible = false
		return
	var start: Vector3 = active_catapult.get_socket_world()
	var type: String = _loaded_piece.piece_type
	var speed: float = _shot_speed(type) * lerpf(0.72, 1.20, _power)
	var elevation: float = deg_to_rad(48.0)
	var horizontal: Vector3 = _aim_direction.normalized()
	var velocity: Vector3 = horizontal * cos(elevation) * speed + Vector3.UP * sin(elevation) * speed
	var time_to_ground: float = _time_to_ground(start.y, velocity.y)
	var immediate: ImmediateMesh = aim_mesh.mesh as ImmediateMesh
	immediate.clear_surfaces()
	immediate.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, aim_material)
	for i: int in range(25):
		var t: float = time_to_ground * float(i) / 24.0
		var point: Vector3 = start + velocity * t + Vector3.DOWN * (0.5 * GRAVITY * t * t)
		immediate.surface_add_vertex(point)
	immediate.surface_end()
	var predicted: Vector3 = start + Vector3(velocity.x, 0.0, velocity.z) * time_to_ground
	predicted.y = BOARD_TOP + 0.07
	aim_ring.global_position = predicted
	aim_uncertainty.global_position = predicted + Vector3(0.0, 0.01, 0.0)
	var spread: float = deg_to_rad(float(SPREAD_DEG.get(type, 3.0))) + 0.012
	var radius: float = clampf(speed * time_to_ground * tan(spread), 0.24, 1.25)
	aim_uncertainty.scale = Vector3.ONE * (radius / 0.54)
	aim_mesh.visible = true
	aim_ring.visible = true
	aim_uncertainty.visible = true

func _time_to_ground(start_y: float, velocity_y: float) -> float:
	var discriminant := velocity_y * velocity_y + 2.0 * GRAVITY * maxf(0.0, start_y - BOARD_TOP)
	return (velocity_y + sqrt(discriminant)) / GRAVITY

func _on_power_changed(value: float) -> void:
	_power = value
	if _loaded_piece:
		_update_aim_visuals()

func _toggle_ability() -> void:
	if not _selected_piece or not _loaded_piece or _shot_active or _game_over or _bot_busy:
		return
	if not _selected_piece.special_charge:
		hud.set_aim_status("THIS UNIT HAS USED ITS SPECIAL")
		return
	_active_ability = not _active_ability
	_selected_piece.ability_primed = _active_ability
	hud.set_aim_status("SPECIAL ARMED  ·  %s" % _selected_piece.piece_type.to_upper() if _active_ability else "SPECIAL DISARMED")

func _fire_selected() -> void:
	if not _loaded_piece or _loading or _shot_active or _game_over or _bot_busy:
		return
	if _aim_direction.length() < 0.2:
		hud.set_aim_status("DRAG ON THE ARENA TO AIM")
		return
	_start_fire_sequence(false)

func _start_fire_sequence(from_bot: bool) -> void:
	if not _loaded_piece or _shot_active:
		return
	_shot_active = true
	var piece: BattlePiece = _loaded_piece
	var catapult: CatapultRig = active_catapult
	_selected_piece = null
	_active_ability = piece.ability_primed
	_ability_burst_done = false
	hud.set_fire_enabled(false)
	hud.set_aim_status("RELEASE!  ·  WATCH THE COLLISION")
	if aim_mesh:
		aim_mesh.visible = false
		aim_ring.visible = false
		aim_uncertainty.visible = false
	_play_sfx(_launch_audio, randf_range(0.96, 1.04))
	catapult.fire_animation()
	await get_tree().create_timer(0.12).timeout
	if not is_instance_valid(piece):
		_loaded_piece = null
		_shot_active = false
		hud.set_aim_status("THE LOADED UNIT WAS LOST  ·  SELECT ANOTHER")
		return
	piece.global_position = catapult.get_socket_world()
	_loaded_piece = null
	piece.set_loaded(false)
	var accuracy: float = float(SPREAD_DEG.get(piece.piece_type, 3.0))
	if piece.piece_type == "pawn" and _active_ability:
		accuracy *= 0.45
	if piece.piece_type == "king" and _active_ability:
		_protect_own_king(piece.team)
	var yaw_error: float = deg_to_rad(randf_range(-accuracy, accuracy)) + _wind
	var actual_heading: Vector3 = _aim_direction.rotated(Vector3.UP, yaw_error).normalized()
	var speed_multiplier: float = randf_range(0.955, 1.045)
	var speed: float = _shot_speed(piece.piece_type) * lerpf(0.72, 1.20, _power) * speed_multiplier
	var elevation: float = deg_to_rad(48.0)
	var initial_velocity: Vector3 = actual_heading * cos(elevation) * speed + Vector3.UP * sin(elevation) * speed
	piece.launch(initial_velocity)
	if _active_ability:
		piece.special_charge = false
	_shot_piece = piece
	_shot_elapsed = 0.0
	_settle_timer = 0.0
	_update_counts()

func _shot_speed(kind: String) -> float:
	var speed: float = BASE_SPEED[kind]
	return speed

func _on_piece_impact(projectile: BattlePiece, other: Node) -> void:
	if not _shot_active or projectile != _shot_piece:
		return
	_play_sfx(_impact_audio, randf_range(0.88, 1.12))
	if not (other is BattlePiece):
		if _active_ability and not _ability_burst_done and projectile.piece_type in ["queen", "bishop"]:
			var terrain_radius := 3.1 if projectile.piece_type == "queen" else 1.9
			var terrain_force := 14.0 if projectile.piece_type == "queen" else 8.5
			_apply_blast(projectile.global_position, terrain_radius, terrain_force, projectile)
			_ability_burst_done = true
		return
	if other is BattlePiece:
		var target := other as BattlePiece
		if target == projectile or target.is_knocked_down:
			return
		_spawn_sparks(target.global_position + Vector3.UP * 0.48, Color(1.0, 0.69, 0.28))
		var velocity: Vector3 = projectile.linear_velocity
		var speed: float = velocity.length()
		var push: Vector3 = velocity.normalized() * clampf(speed * 0.72, 3.8, 18.0)
		if projectile.piece_type == "rook" and projectile.has_been_fired and projectile.special_charge == false:
			push *= 1.28
		target.apply_hit_impulse(push, Vector3(randf_range(-2.4, 2.4), randf_range(-1.0, 1.0), randf_range(-2.4, 2.4)))
		if _active_ability and not _ability_burst_done and projectile.piece_type in ["queen", "bishop"]:
			var radius := 3.1 if projectile.piece_type == "queen" else 1.9
			var force := 14.0 if projectile.piece_type == "queen" else 8.5
			_apply_blast(target.global_position, radius, force, projectile)
			_ability_burst_done = true
		if projectile.piece_type == "knight" and projectile.ability_primed and not _ability_burst_done:
			projectile.linear_velocity *= 1.17
			projectile.apply_torque_impulse(Vector3(0.0, 1.8, 0.0))
			_ability_burst_done = true

func _apply_blast(origin: Vector3, radius: float, force: float, source: BattlePiece) -> void:
	for piece in pieces:
		if not is_instance_valid(piece) or piece == source or piece.is_knocked_down or piece.is_loaded:
			continue
		var distance := piece.global_position.distance_to(origin)
		if distance <= radius:
			var away := piece.global_position - origin
			away.y = maxf(0.3, away.y + 0.75)
			var strength := force * (1.0 - distance / radius)
			piece.apply_hit_impulse(away.normalized() * strength, Vector3(randf_range(-2.5, 2.5), randf_range(-1.0, 1.0), randf_range(-2.5, 2.5)))
	_spawn_burst(origin, Color(1.0, 0.62, 0.20), 0.8)

func _spawn_burst(at: Vector3, color: Color, scale: float) -> void:
	_spawn_sparks(at, color)
	if camera:
		var camera_home := Vector3(0.0, 9.0, 12.9)
		var shake := camera.create_tween()
		shake.tween_property(camera, "position", camera_home + Vector3(0.0, 0.11, 0.0), 0.045)
		shake.tween_property(camera, "position", camera_home, 0.17).set_trans(Tween.TRANS_SINE)
	var puff := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.45
	sphere.height = 0.9
	puff.mesh = sphere
	puff.position = at
	puff.scale = Vector3.ONE * 0.18
	var mat := _mat(color, 0.0, 0.2, color)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	puff.material_override = mat
	add_child(puff)
	var tw := create_tween()
	tw.tween_property(puff, "scale", Vector3.ONE * scale, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(puff, "transparency", 1.0, 0.46)
	tw.tween_callback(puff.queue_free)


func _spawn_sparks(at: Vector3, color: Color) -> void:
	var particles := GPUParticles3D.new()
	particles.name = "ImpactSparks"
	particles.amount = 30
	particles.lifetime = 0.72
	particles.one_shot = true
	particles.explosiveness = 0.96
	particles.local_coords = false
	var process_material := ParticleProcessMaterial.new()
	process_material.direction = Vector3.UP
	process_material.spread = 180.0
	process_material.initial_velocity_min = 2.2
	process_material.initial_velocity_max = 5.2
	process_material.gravity = Vector3(0.0, -8.5, 0.0)
	process_material.scale_min = 0.035
	process_material.scale_max = 0.11
	process_material.color = color.lightened(0.18)
	particles.process_material = process_material
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.055
	spark_mesh.height = 0.11
	particles.draw_pass_1 = spark_mesh
	particles.position = at
	add_child(particles)
	particles.emitting = true
	get_tree().create_timer(1.1).timeout.connect(particles.queue_free)

func _protect_own_king(team: int) -> void:
	for piece in pieces:
		if is_instance_valid(piece) and piece.team == team and piece.is_king and not piece.is_knocked_down:
			piece.is_protected = true
			_spawn_burst(piece.global_position + Vector3.UP * 0.8, TEAM_RED if team == 0 else TEAM_BLUE, 0.5)
			break

func _check_king_falls() -> void:
	if _game_over:
		return
	for piece in pieces:
		if not is_instance_valid(piece) or not piece.is_king:
			continue
		if piece.is_toppled() or piece.global_position.y < -1.6:
			_end_match(1 - piece.team)
			return

func _scene_is_quiet() -> bool:
	for piece in pieces:
		if not is_instance_valid(piece) or piece.freeze or piece.sleeping:
			continue
		if piece.linear_velocity.length() > 1.15 or piece.angular_velocity.length() > 2.1:
			return false
	return true

func _finish_shot() -> void:
	if not _shot_active:
		return
	if is_instance_valid(_shot_piece):
		_shot_piece.finish_flight()
		_shot_piece.ability_primed = false
		if _shot_piece.global_position.x < -6.1 or _shot_piece.global_position.x > 6.1 or _shot_piece.global_position.z < -6.1 or _shot_piece.global_position.z > 6.1:
			if not _shot_piece.is_king:
				_shot_piece.is_knocked_down = true
	for body in pieces:
		if not is_instance_valid(body):
			continue
		if body != _shot_piece and (body.is_active_projectile or body.is_toppled()):
			# Units knocked by the shot also complete their fall/landing/get-up sequence.
			body.finish_flight()
	if is_instance_valid(_shot_piece) and _shot_piece.is_king and _shot_piece.is_knocked_down:
		_end_match(1 - _shot_piece.team)
		return
	_shot_piece = null
	_shot_active = false
	_active_ability = false
	_aim_direction = Vector3.ZERO
	_round += 1
	_current_team = 1 - _current_team
	_wind = randf_range(-0.012, 0.012)
	_update_catapult_visibility()
	_update_counts()
	hud.set_turn(_current_team, _round)
	hud.set_fire_enabled(false)
	hud.set_aim_status("CHOOSE YOUR NEXT WARRIOR")
	if _mode == 0 and _current_team == 1:
		_start_bot_turn()

func _start_bot_turn() -> void:
	if _bot_busy or _game_over:
		return
	_bot_busy = true
	await get_tree().create_timer(0.72).timeout
	var candidates: Array[BattlePiece] = []
	for piece in pieces:
		if is_instance_valid(piece) and piece.team == 1 and not piece.is_knocked_down and not piece.is_active_projectile and not piece.is_loaded:
			candidates.append(piece)
	if candidates.is_empty():
		_bot_busy = false
		_end_match(0)
		return
	var chosen := candidates[randi() % candidates.size()]
	if _difficulty >= 1:
		var target_order := ["queen", "rook", "bishop", "knight", "pawn", "king"]
		for target_type in target_order:
			for candidate in candidates:
				if candidate.piece_type == target_type:
					chosen = candidate
					break
			if chosen.piece_type == target_type:
				break
	_select_piece_for_bot(chosen)
	await get_tree().create_timer(1.2).timeout
	if not is_instance_valid(chosen) or _game_over:
		_bot_busy = false
		return
	if not _loaded_piece:
		_loaded_piece = chosen
		chosen.set_loaded(true)
		chosen.global_position = active_catapult.get_socket_world()
	chosen.global_position = active_catapult.get_socket_world()
	var king_target := _find_king(0)
	if king_target:
		var predicted_target := king_target.global_position + Vector3(randf_range(-0.7, 0.7), 0.0, randf_range(-0.9, 0.9))
		var flat := predicted_target - active_catapult.get_socket_world()
		flat.y = 0.0
		_aim_direction = flat.normalized()
	else:
		_aim_direction = Vector3(0.0, 0.0, 1.0)
	_power = 0.78 if _difficulty == 2 else 0.69 if _difficulty == 1 else 0.60
	if _difficulty == 0:
		_aim_direction = _aim_direction.rotated(Vector3.UP, deg_to_rad(randf_range(-15.0, 15.0)))
	elif _difficulty == 1:
		_aim_direction = _aim_direction.rotated(Vector3.UP, deg_to_rad(randf_range(-8.0, 8.0)))
	else:
		_aim_direction = _aim_direction.rotated(Vector3.UP, deg_to_rad(randf_range(-4.0, 4.0)))
	hud.set_selected_piece(chosen.piece_type, chosen.team, _count_units(chosen.piece_type, chosen.team))
	hud.set_aim_status("BLUE KINGDOM IS READYING A SHOT")
	hud.set_power(_power)
	_update_aim_visuals()
	await get_tree().create_timer(0.62).timeout
	_bot_busy = false
	_start_fire_sequence(true)

func _select_piece_for_bot(piece: BattlePiece) -> void:
	if _selected_piece and is_instance_valid(_selected_piece):
		_selected_piece.set_selected(false)
	_selected_piece = piece
	_selected_piece.set_selected(true)
	active_catapult = catapults[1]
	_update_catapult_visibility()
	_loading = true
	piece.set_loaded(true)
	await piece.hop_to(active_catapult.get_socket_world(), 0.82)
	if is_instance_valid(piece):
		_loaded_piece = piece
		active_catapult.loaded = true
	_loading = false

func _end_match(winner: int) -> void:
	if _game_over:
		return
	_game_over = true
	_play_sfx(_victory_audio, 1.0)
	_shot_active = false
	_loading = false
	_bot_busy = false
	if _loaded_piece and is_instance_valid(_loaded_piece):
		_loaded_piece.set_loaded(false)
		_loaded_piece.freeze = true
		_loaded_piece.sleeping = true
		_loaded_piece.global_position = _piece_home_before_load
	_loaded_piece = null
	for piece in pieces:
		if is_instance_valid(piece) and piece.piece_type == "pawn":
			piece.play_match_outcome(piece.team == winner)
	hud.set_fire_enabled(false)
	hud.show_result(winner)

func _restart_match(show_menu: bool = false) -> void:
	get_tree().paused = false
	_paused = false
	_game_over = false
	_shot_active = false
	_loading = false
	_bot_busy = false
	_aim_dragging = false
	_active_ability = false
	_shot_piece = null
	_selected_piece = null
	_loaded_piece = null
	_current_team = 0
	_round = 1
	_power = 0.60
	_aim_direction = Vector3.ZERO
	_wind = randf_range(-0.01, 0.01)
	for catapult in catapults:
		catapult.reset_arm()
	for piece in pieces:
		if is_instance_valid(piece):
			remove_child(piece)
			piece.queue_free()
	pieces.clear()
	_spawn_armies()
	active_catapult = catapults[0]
	_update_catapult_visibility()
	hud.set_power(_power)
	hud.set_turn(0, 1)
	hud.set_fire_enabled(false)
	hud.set_aim_status("CHOOSE A WARRIOR FROM THE UNIT DECK")
	_update_counts()
	if show_menu:
		hud.menu_layer.visible = true
	else:
		hud.menu_layer.visible = false

func _return_to_menu() -> void:
	get_tree().paused = false
	_paused = false
	_game_over = true
	_shot_active = false
	_loaded_piece = null
	_selected_piece = null
	_battle_started = false

func _toggle_pause() -> void:
	if not _battle_started or _game_over:
		return
	_paused = not _paused
	get_tree().paused = _paused
	hud.show_pause(_paused)

func _update_catapult_visibility() -> void:
	for i in range(catapults.size()):
		catapults[i].visible = i == _current_team
	active_catapult = catapults[_current_team]

func _update_counts() -> void:
	var counts := {"pawn": 0, "knight": 0, "bishop": 0, "rook": 0, "queen": 0, "king": 0}
	var red_total := 0
	var blue_total := 0
	for piece in pieces:
		if not is_instance_valid(piece) or piece.is_knocked_down:
			continue
		if piece.team == 0:
			red_total += 1
		else:
			blue_total += 1
		if piece.team == _current_team and not piece.is_loaded and not piece.is_active_projectile:
			counts[piece.piece_type] = int(counts[piece.piece_type]) + 1
	_count_cache = counts
	if hud:
		hud.set_ammo_counts(counts)
		hud.set_team_counts(red_total, blue_total)

func _count_units(kind: String, team: int) -> int:
	var count := 0
	for piece in pieces:
		if is_instance_valid(piece) and piece.team == team and piece.piece_type == kind and not piece.is_knocked_down and not piece.is_loaded:
			count += 1
	return count

func _find_king(team: int) -> BattlePiece:
	for piece in pieces:
		if is_instance_valid(piece) and piece.team == team and piece.is_king:
			return piece
	return null

func _make_static_box(size: Vector3, pos: Vector3, material: Material, node_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	mesh_node.material_override = material
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(mesh_node)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	return body

func _add_box(size: Vector3, pos: Vector3, material: Material, parent: Node = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if parent == null:
		add_child(node)
	else:
		parent.add_child(node)
	return node

func _add_cylinder(radius: float, height: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	add_child(node)
	return node

func _mat(color: Color, metallic: float = 0.0, roughness: float = 0.7, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	if emission != Color.BLACK:
		material.emission_enabled = true
		material.emission = emission
	return material
