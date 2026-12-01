extends CanvasLayer
class_name BattleHUD

signal start_requested(mode: int, difficulty: int)
signal unit_requested(piece_type: String)
signal fire_requested
signal power_changed(value: float)
signal ability_requested
signal pause_requested
signal restart_requested
signal menu_requested

const UNIT_ORDER := ["pawn", "knight", "bishop", "rook", "queen", "king"]
const UNIT_NAMES := {"pawn": "PAWN", "knight": "KNIGHT", "bishop": "BISHOP", "rook": "ROOK", "queen": "QUEEN", "king": "KING"}
const ABILITY_NAMES := {"pawn": "QUICK FUSE", "knight": "VAULT STRIKE", "bishop": "ARCANE BURST", "rook": "SIEGE CORE", "queen": "NOVA BURST", "king": "CROWN GUARD"}
const ABILITY_HELP := {
	"pawn": "A light, steady launch with a tighter spread.",
	"knight": "A spring-loaded bounce that can carry through a second hit.",
	"bishop": "An arcane burst that shoves nearby pieces on impact.",
	"rook": "A brutal siege impact with extra knockback.",
	"queen": "A wide Nova shockwave around the first impact.",
	"king": "A guarded launch; the crown absorbs one incoming shove."
}
const TEX_PATHS := {
	"pawn": "res://assets/characters/pawn.png",
	"knight": "res://assets/characters/knight.png",
	"bishop": "res://assets/characters/bishop.png",
	"rook": "res://assets/characters/rook.png",
	"queen": "res://assets/characters/queen.png",
	"king": "res://assets/characters/king.png"
}
const TEX_BLUE_PATHS := {
	"pawn": "res://assets/characters/blue/pawn.png",
	"knight": "res://assets/characters/blue/knight.png",
	"bishop": "res://assets/characters/blue/bishop.png",
	"rook": "res://assets/characters/blue/rook.png",
	"queen": "res://assets/characters/blue/queen.png",
	"king": "res://assets/characters/blue/king.png"
}
const ABILITY_ICON_PATHS := {
	"pawn": "res://assets/ui/ability_pawn.svg",
	"knight": "res://assets/ui/ability_knight.svg",
	"bishop": "res://assets/ui/ability_bishop.svg",
	"rook": "res://assets/ui/ability_rook.svg",
	"queen": "res://assets/ui/ability_queen.svg",
	"king": "res://assets/ui/ability_king.svg"
}

var root_control: Control
var top_bar: PanelContainer
var bottom_bar: PanelContainer
var menu_layer: Control
var turn_label: Label
var turn_subtitle: Label
var red_status: Label
var blue_status: Label
var selected_name: Label
var selected_desc: Label
var ability_button: Button
var fire_button: Button
var power_slider: HSlider
var power_value: Label
var aim_hint: Label
var unit_buttons: Dictionary = {}
var mode_label: Label
var difficulty_picker: OptionButton
var _current_type: String = "pawn"
var _current_team: int = 0
var _difficulty: int = 1
var _mode: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	build_interface()

func build_interface() -> void:
	root_control = Control.new()
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)
	_build_top_bar()
	_build_bottom_bar()
	_build_menu()

func _style(bg: Color, border: Color, radius: int = 16) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 10.0
	box.content_margin_bottom = 10.0
	return box

func _label(text: String, size: int, color: Color = Color(0.96, 0.92, 0.84), bold: bool = true) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label

func _button(text: String, color: Color, min_size: Vector2 = Vector2(120, 48)) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _style(color, color.lightened(0.24), 13))
	button.add_theme_stylebox_override("hover", _style(color.lightened(0.14), Color(1.0, 0.76, 0.34), 13))
	button.add_theme_stylebox_override("pressed", _style(color.darkened(0.16), Color(1.0, 0.72, 0.28), 13))
	button.add_theme_stylebox_override("focus", _style(color, Color(1.0, 0.76, 0.34), 13))
	return button

func _build_top_bar() -> void:
	top_bar = PanelContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_left = 18.0
	top_bar.offset_top = 14.0
	top_bar.offset_right = -18.0
	top_bar.offset_bottom = 110.0
	top_bar.add_theme_stylebox_override("panel", _style(Color(0.055, 0.045, 0.055, 0.94), Color(0.62, 0.39, 0.16), 18))
	root_control.add_child(top_bar)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	top_bar.add_child(margin)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	margin.add_child(row)

	var red_panel := _team_panel("RED KINGDOM", Color(0.70, 0.12, 0.17), "red")
	row.add_child(red_panel)
	row.add_spacer(false)

	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 0)
	center.custom_minimum_size.x = 310
	row.add_child(center)
	var title := _label("CHESS FOR DUMB PEOPLE", 22, Color(1.0, 0.78, 0.35))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)
	turn_label = _label("RED'S TURN", 24)
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(turn_label)
	turn_subtitle = _label("ROUND 01  ·  ONE SHOT PER TURN", 11, Color(0.69, 0.68, 0.66))
	turn_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(turn_subtitle)
	row.add_spacer(false)

	var blue_panel := _team_panel("BLUE KINGDOM", Color(0.13, 0.39, 0.72), "blue")
	row.add_child(blue_panel)
	var pause := _button("Ⅱ", Color(0.17, 0.16, 0.19), Vector2(58, 58))
	pause.add_theme_font_size_override("font_size", 24)
	pause.pressed.connect(func(): pause_requested.emit())
	row.add_child(pause)

func _team_panel(title_text: String, tint: Color, side: String) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 62)
	panel.add_theme_stylebox_override("panel", _style(tint.darkened(0.60), tint.lightened(0.15), 14))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var crest := PanelContainer.new()
	crest.custom_minimum_size = Vector2(52, 52)
	crest.add_theme_stylebox_override("panel", _style(tint, Color(0.95, 0.70, 0.27), 15))
	var crest_portrait := TextureRect.new()
	crest_portrait.texture = load(TEX_PATHS["king"] if side == "red" else TEX_BLUE_PATHS["king"])
	crest_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest_portrait.custom_minimum_size = Vector2(48, 52)
	crest_portrait.modulate = Color(1.0, 0.66, 0.63) if side == "red" else Color(0.63, 0.82, 1.0)
	crest.add_child(crest_portrait)
	row.add_child(crest)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(_label(title_text, 16))
	var status := _label("KING  ·  16 UNITS", 11, Color(0.83, 0.80, 0.74), false)
	words.add_child(status)
	row.add_child(words)
	if side == "red":
		red_status = status
	else:
		blue_status = status
	return panel

func _build_bottom_bar() -> void:
	bottom_bar = PanelContainer.new()
	bottom_bar.anchor_left = 0.0
	bottom_bar.anchor_right = 1.0
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.offset_left = 18.0
	bottom_bar.offset_right = -18.0
	bottom_bar.offset_top = -176.0
	bottom_bar.offset_bottom = -14.0
	bottom_bar.add_theme_stylebox_override("panel", _style(Color(0.055, 0.045, 0.055, 0.96), Color(0.62, 0.39, 0.16), 18))
	root_control.add_child(bottom_bar)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	bottom_bar.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(row)

	var selected_panel := PanelContainer.new()
	selected_panel.custom_minimum_size = Vector2(205, 130)
	selected_panel.add_theme_stylebox_override("panel", _style(Color(0.13, 0.095, 0.09), Color(0.47, 0.31, 0.16), 14))
	row.add_child(selected_panel)
	var selected_row := HBoxContainer.new()
	selected_row.add_theme_constant_override("separation", 8)
	selected_panel.add_child(selected_row)
	var portrait := TextureRect.new()
	portrait.texture = load(TEX_PATHS["pawn"])
	portrait.custom_minimum_size = Vector2(66, 108)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.name = "SelectedPortrait"
	selected_row.add_child(portrait)
	var selected_words := VBoxContainer.new()
	selected_words.alignment = BoxContainer.ALIGNMENT_CENTER
	selected_row.add_child(selected_words)
	selected_name = _label("CHOOSE A UNIT", 15, Color(1.0, 0.81, 0.42))
	selected_words.add_child(selected_name)
	selected_desc = _label("Load a warrior into the siege engine.", 10, Color(0.79, 0.76, 0.72), false)
	selected_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	selected_desc.custom_minimum_size.x = 110
	selected_words.add_child(selected_desc)

	var deck := HBoxContainer.new()
	deck.add_theme_constant_override("separation", 7)
	deck.alignment = BoxContainer.ALIGNMENT_CENTER
	deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(deck)
	for kind in UNIT_ORDER:
		var button := Button.new()
		button.custom_minimum_size = Vector2(82, 124)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.text = UNIT_NAMES[kind]
		button.icon = load(TEX_PATHS[kind])
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.expand_icon = true
		button.add_theme_font_size_override("font_size", 12)
		button.add_theme_color_override("font_color", Color(0.98, 0.93, 0.83))
		button.add_theme_stylebox_override("normal", _style(Color(0.15, 0.12, 0.12), Color(0.39, 0.30, 0.22), 12))
		button.add_theme_stylebox_override("hover", _style(Color(0.25, 0.16, 0.12), Color(1.0, 0.72, 0.26), 12))
		button.add_theme_stylebox_override("pressed", _style(Color(0.44, 0.19, 0.10), Color(1.0, 0.82, 0.44), 12))
		button.add_theme_stylebox_override("focus", _style(Color(0.22, 0.15, 0.11), Color(1.0, 0.72, 0.26), 12))
		button.pressed.connect(func(): unit_requested.emit(kind))
		deck.add_child(button)
		unit_buttons[kind] = button

	var ability_col := VBoxContainer.new()
	ability_col.custom_minimum_size.x = 150
	ability_col.alignment = BoxContainer.ALIGNMENT_CENTER
	ability_col.add_theme_constant_override("separation", 6)
	row.add_child(ability_col)
	ability_button = _button("ABILITY  ·  Q", Color(0.36, 0.18, 0.47), Vector2(142, 55))
	ability_button.add_theme_font_size_override("font_size", 13)
	var ability_icon_source: Texture2D = load(ABILITY_ICON_PATHS["pawn"]) as Texture2D
	if ability_icon_source != null:
		var ability_icon_image: Image = ability_icon_source.get_image()
		if ability_icon_image != null:
			ability_icon_image.resize(36, 36, Image.INTERPOLATE_LANCZOS)
			ability_button.icon = ImageTexture.create_from_image(ability_icon_image)
	ability_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ability_button.expand_icon = false
	ability_button.pressed.connect(func(): ability_requested.emit())
	ability_col.add_child(ability_button)
	var ability_hint := _label("ONE CHARGE PER UNIT", 10, Color(0.72, 0.67, 0.74), false)
	ability_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ability_col.add_child(ability_hint)

	var control_panel := PanelContainer.new()
	control_panel.custom_minimum_size = Vector2(290, 130)
	control_panel.add_theme_stylebox_override("panel", _style(Color(0.12, 0.07, 0.08), Color(0.62, 0.30, 0.20), 14))
	row.add_child(control_panel)
	var control_row := HBoxContainer.new()
	control_row.add_theme_constant_override("separation", 12)
	control_panel.add_child(control_row)
	var power_col := VBoxContainer.new()
	power_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	power_col.alignment = BoxContainer.ALIGNMENT_CENTER
	control_row.add_child(power_col)
	var p_row := HBoxContainer.new()
	p_row.add_child(_label("CATAPULT POWER", 12, Color(1.0, 0.82, 0.51)))
	power_value = _label("60%", 16, Color(1.0, 0.94, 0.76))
	power_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	power_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_row.add_child(power_value)
	power_col.add_child(p_row)
	power_slider = HSlider.new()
	power_slider.min_value = 0.35
	power_slider.max_value = 1.0
	power_slider.step = 0.01
	power_slider.value = 0.60
	power_slider.custom_minimum_size = Vector2(140, 24)
	power_slider.value_changed.connect(_on_power_changed)
	power_col.add_child(power_slider)
	aim_hint = _label("DRAG ON THE ARENA TO AIM", 10, Color(0.72, 0.70, 0.67), false)
	power_col.add_child(aim_hint)
	fire_button = _button("FIRE!", Color(0.72, 0.10, 0.13), Vector2(96, 100))
	fire_button.add_theme_font_size_override("font_size", 24)
	fire_button.pressed.connect(func(): fire_requested.emit())
	control_row.add_child(fire_button)

func _build_menu() -> void:
	menu_layer = Control.new()
	menu_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	root_control.add_child(menu_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.012, 0.025, 0.48)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(590, 520)
	panel.add_theme_stylebox_override("panel", _style(Color(0.07, 0.045, 0.06, 0.98), Color(0.86, 0.58, 0.22), 24))
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)
	var brand_row := HBoxContainer.new()
	brand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_row.add_theme_constant_override("separation", 14)
	col.add_child(brand_row)
	var brand_crest := TextureRect.new()
	brand_crest.texture = load("res://assets/ui/brand_crest.svg")
	brand_crest.custom_minimum_size = Vector2(82, 82)
	brand_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brand_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brand_row.add_child(brand_crest)
	var brand_words := VBoxContainer.new()
	brand_words.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_words.add_child(_label("CHESS FOR", 19, Color(1.0, 0.89, 0.66)))
	brand_words.add_child(_label("DUMB PEOPLE", 30, Color(1.0, 0.65, 0.45)))
	var sub := _label("PHYSICS-BASED SIEGE CHESS", 16, Color(0.96, 0.88, 0.74))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand_words.add_child(sub)
	brand_row.add_child(brand_words)
	var description := _label("A siege game disguised as chess. Load a warrior,\nset your power, and send the enemy King flying.", 14, Color(0.75, 0.73, 0.72), false)
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(description)
	var divider := HSeparator.new()
	col.add_child(divider)
	col.add_child(_label("CHOOSE YOUR BATTLE", 13, Color(1.0, 0.80, 0.43)))
	var solo := _button("SOLO SIEGE  ·  VS BOT", Color(0.63, 0.12, 0.16), Vector2(0, 58))
	solo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	solo.pressed.connect(func(): _start(0))
	col.add_child(solo)
	var duel := _button("LOCAL DUEL  ·  RED VS BLUE", Color(0.13, 0.34, 0.65), Vector2(0, 58))
	duel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	duel.pressed.connect(func(): _start(1))
	col.add_child(duel)
	var diff_row := HBoxContainer.new()
	diff_row.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_row.add_theme_constant_override("separation", 12)
	col.add_child(diff_row)
	diff_row.add_child(_label("BOT SKILL", 13, Color(0.88, 0.80, 0.66)))
	difficulty_picker = OptionButton.new()
	difficulty_picker.custom_minimum_size = Vector2(190, 42)
	difficulty_picker.add_item("ROOKIE", 0)
	difficulty_picker.add_item("TACTICIAN", 1)
	difficulty_picker.add_item("WARLORD", 2)
	difficulty_picker.select(1)
	diff_row.add_child(difficulty_picker)
	var foot := _label("AIM: CLICK + DRAG ON THE ARENA  ·  POWER: SLIDER  ·  FIRE: BUTTON", 10, Color(0.65, 0.62, 0.61), false)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(foot)

func _start(mode: int) -> void:
	_mode = mode
	_difficulty = difficulty_picker.get_selected_id()
	menu_layer.visible = false
	top_bar.visible = true
	bottom_bar.visible = true
	start_requested.emit(mode, _difficulty)

func show_result(winner: int) -> void:
	menu_layer.visible = true
	for child in menu_layer.get_children():
		child.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.01, 0.02, 0.68)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 350)
	panel.add_theme_stylebox_override("panel", _style(Color(0.08, 0.045, 0.05), Color(0.90, 0.61, 0.24), 22))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	panel.add_child(col)
	var win_text := "RED KINGDOM WINS!" if winner == 0 else "BLUE KINGDOM WINS!"
	var title := _label(win_text, 32, Color(1.0, 0.80, 0.36))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var line := _label("THE KING HAS FALLEN", 16)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(line)
	var again := _button("REMATCH", Color(0.67, 0.12, 0.15), Vector2(300, 58))
	again.pressed.connect(func(): restart_requested.emit(); menu_layer.visible = false)
	col.add_child(again)
	var back := _button("MAIN MENU", Color(0.18, 0.19, 0.24), Vector2(300, 48))
	back.pressed.connect(func(): menu_requested.emit(); _restore_menu())
	col.add_child(back)

func _restore_menu() -> void:
	for child in menu_layer.get_children():
		child.queue_free()
	menu_layer.queue_free()
	menu_layer = null
	# Rebuild the same compact title overlay without touching the 3D arena.
	_build_menu()

func show_pause(paused: bool) -> void:
	if paused:
		menu_layer.visible = true
		for child in menu_layer.get_children():
			child.queue_free()
		var dim := ColorRect.new()
		dim.color = Color(0.02, 0.01, 0.02, 0.58)
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		menu_layer.add_child(dim)
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		menu_layer.add_child(center)
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(420, 260)
		panel.add_theme_stylebox_override("panel", _style(Color(0.08, 0.045, 0.05), Color(0.90, 0.61, 0.24), 22))
		center.add_child(panel)
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 16)
		panel.add_child(col)
		col.add_child(_label("BATTLE PAUSED", 28, Color(1.0, 0.80, 0.36)))
		var resume := _button("RESUME", Color(0.62, 0.12, 0.16), Vector2(270, 54))
		resume.pressed.connect(func(): pause_requested.emit())
		col.add_child(resume)
		var restart := _button("RESTART MATCH", Color(0.18, 0.20, 0.27), Vector2(270, 48))
		restart.pressed.connect(func(): restart_requested.emit(); menu_layer.visible = false)
		col.add_child(restart)
	else:
		menu_layer.visible = false

func set_turn(team: int, round_number: int) -> void:
	_current_team = team
	turn_label.text = "RED'S TURN" if team == 0 else "BLUE'S TURN"
	turn_label.add_theme_color_override("font_color", Color(1.0, 0.54, 0.46) if team == 0 else Color(0.46, 0.72, 1.0))
	turn_subtitle.text = "ROUND %02d  ·  ONE SHOT PER TURN" % round_number
	for kind in unit_buttons.keys():
		var unit_card := unit_buttons[kind] as Button
		unit_card.icon = load(TEX_PATHS[kind] if team == 0 else TEX_BLUE_PATHS[kind])
	if _mode == 1:
		red_status.text = "PLAYER 1  ·  RED"
		blue_status.text = "PLAYER 2  ·  BLUE"
	else:
		red_status.text = "YOUR ARMY  ·  RED"
		blue_status.text = "BOT OPPONENT  ·  BLUE"

func set_selected_piece(kind: String, side: int, count: int = 0) -> void:
	_current_type = kind
	var portrait := root_control.find_child("SelectedPortrait", true, false) as TextureRect
	if portrait:
		portrait.texture = load(TEX_PATHS[kind] if side == 0 else TEX_BLUE_PATHS[kind])
	selected_name.text = UNIT_NAMES[kind]
	selected_desc.text = ABILITY_HELP[kind]
	ability_button.text = ABILITY_NAMES[kind] + "  ·  Q"
	ability_button.icon = load(ABILITY_ICON_PATHS[kind])
	ability_button.disabled = false
	for type in unit_buttons.keys():
		var button := unit_buttons[type] as Button
		if type == kind:
			button.add_theme_stylebox_override("normal", _style(Color(0.34, 0.15, 0.10), Color(1.0, 0.72, 0.24), 12))
		else:
			button.add_theme_stylebox_override("normal", _style(Color(0.15, 0.12, 0.12), Color(0.39, 0.30, 0.22), 12))
	if count > 0:
		selected_desc.text = "%s  ·  %d READY" % [ABILITY_HELP[kind], count]

func set_team_counts(red_count: int, blue_count: int) -> void:
	if red_status:
		red_status.text = "KING  ·  %02d UNITS LEFT" % red_count
	if blue_status:
		blue_status.text = "KING  ·  %02d UNITS LEFT" % blue_count

func set_ammo_counts(counts: Dictionary) -> void:
	for kind in unit_buttons.keys():
		var button := unit_buttons[kind] as Button
		var count := int(counts.get(kind, 0))
		button.disabled = count <= 0
		button.text = "%s\n×%d" % [UNIT_NAMES[kind], count]
		button.tooltip_text = "%s  ·  %d ready" % [UNIT_NAMES[kind], count]

func set_power(value: float) -> void:
	if power_slider:
		power_slider.set_value_no_signal(value)
	if power_value:
		power_value.text = "%d%%" % roundi(value * 100.0)

func set_aim_status(text: String) -> void:
	if aim_hint:
		aim_hint.text = text

func set_fire_enabled(enabled: bool) -> void:
	if fire_button:
		fire_button.disabled = not enabled
		fire_button.text = "FIRE!" if enabled else "LOAD UNIT"

func _on_power_changed(value: float) -> void:
	power_value.text = "%d%%" % roundi(value * 100.0)
	power_changed.emit(value)
