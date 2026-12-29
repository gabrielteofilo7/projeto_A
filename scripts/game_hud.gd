extends CanvasLayer

signal skill_requested(skill_index: int)
signal basic_attack_requested
signal interact_requested
signal movement_mode_requested
signal auto_attack_mode_requested

const PANEL_COLOR := Color(0.035, 0.055, 0.065, 0.9)
const BORDER_COLOR := Color(0.55, 0.38, 0.16, 0.95)
const TEXT_COLOR := Color(0.91, 0.88, 0.76)

var player_name_label: Label
var player_level_label: Label
var health_bar: ProgressBar
var resource_bar: ProgressBar
var experience_bar: ProgressBar
var target_panel: PanelContainer
var target_name_label: Label
var target_health_bar: ProgressBar
var quest_label: Label
var interaction_prompt: PanelContainer
var interaction_prompt_label: Label
var map_area: Control
var player_marker: ColorRect
var quest_marker: ColorRect
var enemy_markers: Dictionary = {}
var hotbar_buttons: Array[Button] = []
var movement_mode_button: Button
var auto_attack_mode_button: Button
var version_label: Label
var inventory_panel: PanelContainer
var inventory_label: Label
var chat_label: Label
var _map_refresh_elapsed := 0.0
var _controller: Node
var _button_normal_style: StyleBoxTexture
var _button_hover_style: StyleBoxTexture
var _button_pressed_style: StyleBoxTexture
var _button_disabled_style: StyleBoxTexture


func _ready() -> void:
	_button_normal_style = _make_button_style(
		PANEL_COLOR.lerp(BORDER_COLOR, 0.16),
		PANEL_COLOR,
		BORDER_COLOR
	)
	_button_hover_style = _make_button_style(
		PANEL_COLOR.lerp(BORDER_COLOR, 0.34),
		PANEL_COLOR.lerp(Color(0.18, 0.13, 0.07), 0.28),
		BORDER_COLOR.lerp(TEXT_COLOR, 0.38)
	)
	_button_pressed_style = _make_button_style(
		PANEL_COLOR.lerp(Color.BLACK, 0.12),
		PANEL_COLOR.lerp(BORDER_COLOR, 0.18),
		BORDER_COLOR.lerp(TEXT_COLOR, 0.2)
	)
	_button_disabled_style = _make_button_style(
		PANEL_COLOR.lerp(Color(0.22, 0.24, 0.24), 0.12),
		PANEL_COLOR.lerp(Color(0.1, 0.12, 0.12), 0.2),
		BORDER_COLOR.lerp(PANEL_COLOR, 0.58)
	)
	_build_interface()


func _process(delta: float) -> void:
	_map_refresh_elapsed += delta
	if _map_refresh_elapsed >= 0.2 and is_instance_valid(_controller):
		_map_refresh_elapsed = 0.0
		_update_minimap()


func initialize(controller: Node) -> void:
	_controller = controller
	update_snapshot()


func update_snapshot() -> void:
	if not is_instance_valid(_controller) or not is_instance_valid(_controller.get("guerreiro")):
		return
	var player := _controller.get("guerreiro") as CharacterBody3D
	player_name_label.text = "GUERREIRO"
	player_level_label.text = "NÍVEL %d" % int(_controller.get("player_level"))
	_set_bar(health_bar, player.hp, player.max_hp, "PV %d / %d" % [player.hp, player.max_hp])
	_set_bar(resource_bar, player.resource, player.max_resource, "FOCO %d / %d" % [roundi(player.resource), roundi(player.max_resource)])
	_set_bar(
		experience_bar,
		int(_controller.get("xp")),
		int(_controller.get("xp_to_next_level")),
		"EXP %d / %d" % [int(_controller.get("xp")), int(_controller.get("xp_to_next_level"))]
	)
	_update_inventory(_controller.get("inventory_items"))
	update_quest(
		int(_controller.get("enemies_defeated")),
		_controller.get("inventory_items").size() > 0,
		bool(_controller.get("mission_complete")),
		bool(_controller.get("quest_started")),
		bool(_controller.get("mission_ready_to_turn_in"))
	)


func update_target(target: Node) -> void:
	if not is_instance_valid(target):
		target_panel.hide()
		return
	target_panel.show()
	target_name_label.text = "%s  |  Nv. %d" % [target.get("display_name"), int(target.get("level"))]
	_set_bar(
		target_health_bar,
		int(target.get("hp")),
		int(target.get("max_hp")),
		"PV %d / %d" % [int(target.get("hp")), int(target.get("max_hp"))]
	)


func update_cooldowns(remaining: Array[float]) -> void:
	for index in range(min(5, hotbar_buttons.size(), remaining.size())):
		var button := hotbar_buttons[index]
		var skill_icon := button.get_node_or_null("SkillIcon") as TextureRect
		if skill_icon == null:
			push_error("Skill button %s is missing its icon." % button.name)
			return
		if remaining[index] > 0.0:
			button.text = "%d\n%s\n%.1fs" % [
				index + 1,
				_get_skill_name(index + 1),
				remaining[index]
			]
			button.disabled = true
			skill_icon.modulate = TEXT_COLOR.lerp(Color(0.55, 0.57, 0.55), 0.4)
		else:
			button.text = "%d\n%s" % [index + 1, _get_skill_name(index + 1)]
			button.disabled = false
			skill_icon.modulate = TEXT_COLOR
	for index in range(5, hotbar_buttons.size()):
		hotbar_buttons[index].disabled = true


func update_target_health(target: Node) -> void:
	if is_instance_valid(target) and target == _controller.get("selected_target"):
		update_target(target)


func update_quest(defeated: int, has_loot: bool, complete: bool, started: bool, ready_to_turn_in: bool) -> void:
	if complete:
		quest_label.text = "A TORRE: CAMPINA\nMissão concluída!\nFale com o guarda para outra missão."
		return
	if not started:
		quest_label.text = "A TORRE: CAMPINA\nFale com o guarda para aceitar a missão."
		return
	if ready_to_turn_in:
		quest_label.text = "A TORRE: CAMPINA\nObjetivos concluídos!\nFale com o guarda para receber a recompensa."
		return
	quest_label.text = "A TORRE: CAMPINA\nDerrote inimigos: %d / 1\nColete fragmento: %s\nVolte à Vila dos Ventos" % [
		min(defeated, 1),
		"✓" if has_loot else "0 / 1"
	]


func update_interaction_prompt(visible: bool, prompt: String) -> void:
	interaction_prompt.visible = visible
	interaction_prompt_label.text = prompt


func update_movement_mode(wasd_enabled: bool) -> void:
	movement_mode_button.text = "Movimento: %s" % ("WASD" if wasd_enabled else "Clique")
	movement_mode_button.tooltip_text = (
		"Alternar para movimento por clique."
		if wasd_enabled
		else "Alternar para movimento por WASD."
	)


func update_auto_attack_mode(enabled: bool) -> void:
	auto_attack_mode_button.text = "Autoataque: %s" % ("Ligado" if enabled else "Desligado")
	auto_attack_mode_button.tooltip_text = (
		"Desativar ataques automáticos; clique direito continua disponível."
		if enabled
		else "Ativar ataques automáticos ao alvo selecionado em alcance."
	)


func add_chat_message(message: String) -> void:
	var lines: Array[String] = []
	for line in chat_label.text.split("\n", false):
		lines.append(line)
	lines.append(message)
	while lines.size() > 5:
		lines.remove_at(0)
	chat_label.text = "\n".join(lines)


func _build_interface() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_player_panel(root)
	_build_target_panel(root)
	_build_minimap(root)
	_build_quest_panel(root)
	_build_chat_panel(root)
	_build_hotbar(root)
	_build_interaction_prompt(root)
	_build_inventory_panel(root)
	_build_movement_mode_button(root)
	_build_auto_attack_mode_button(root)
	_build_version_label(root)


func _build_player_panel(root: Control) -> void:
	var panel := _make_panel(
		root,
		"PlayerPanel",
		Control.PRESET_TOP_LEFT,
		Vector4(16, 16, 326, 158)
	)
	var content := _make_vbox(panel, 8)
	var heading := HBoxContainer.new()
	content.add_child(heading)
	player_name_label = _make_label("Guerreiro", 17)
	player_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(player_name_label)
	player_level_label = _make_label("NÍVEL 1", 13)
	player_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(player_level_label)
	health_bar = _make_progress_bar(Color(0.68, 0.13, 0.12))
	resource_bar = _make_progress_bar(Color(0.12, 0.38, 0.78))
	experience_bar = _make_progress_bar(Color(0.78, 0.62, 0.15))
	content.add_child(health_bar)
	content.add_child(resource_bar)
	content.add_child(experience_bar)


func _build_target_panel(root: Control) -> void:
	target_panel = _make_panel(
		root,
		"TargetPanel",
		Control.PRESET_CENTER_TOP,
		Vector4(-210, 16, 210, 121)
	)
	var content := _make_vbox(target_panel, 7)
	target_name_label = _make_label("Alvo", 16)
	content.add_child(target_name_label)
	target_health_bar = _make_progress_bar(Color(0.72, 0.18, 0.14))
	content.add_child(target_health_bar)
	target_panel.hide()


func _build_minimap(root: Control) -> void:
	var panel := _make_panel(
		root,
		"MinimapPanel",
		Control.PRESET_TOP_RIGHT,
		Vector4(-246, 16, -16, 166)
	)
	var content := _make_vbox(panel, 5)
	var heading := _make_label("CAMPINA DOS VENTOS", 12)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(heading)
	map_area = Control.new()
	map_area.name = "MapArea"
	map_area.custom_minimum_size = Vector2(206, 104)
	map_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(map_area)
	var background := ColorRect.new()
	background.color = Color(0.12, 0.2, 0.16, 0.95)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_area.add_child(background)
	for line_index in range(1, 4):
		var grid_line := ColorRect.new()
		grid_line.color = Color(0.5, 0.58, 0.46, 0.18)
		if line_index == 2:
			grid_line.position = Vector2(0, 51)
			grid_line.size = Vector2(206, 1)
		else:
			grid_line.position = Vector2(51.5 * line_index, 0)
			grid_line.size = Vector2(1, 104)
		map_area.add_child(grid_line)
	player_marker = _make_marker(Color(0.35, 0.88, 1.0), 9)
	player_marker.position = Vector2(98.5, 47.5)
	map_area.add_child(player_marker)
	quest_marker = _make_marker(Color(1.0, 0.78, 0.2), 7)
	map_area.add_child(quest_marker)


func _build_quest_panel(root: Control) -> void:
	var panel := _make_panel(
		root,
		"QuestPanel",
		Control.PRESET_TOP_RIGHT,
		Vector4(-246, 176, -16, 316)
	)
	quest_label = _make_label("", 13)
	quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(quest_label)


func _build_chat_panel(root: Control) -> void:
	var panel := _make_panel(
		root,
		"ChatPanel",
		Control.PRESET_BOTTOM_LEFT,
		Vector4(16, -280, 366, -116)
	)
	var content := _make_vbox(panel, 6)
	var heading := _make_label("REGISTRO DE AVENTURA", 11)
	content.add_child(heading)
	chat_label = _make_label("Bem-vindo à Campina dos Ventos.", 12)
	chat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chat_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(chat_label)


func _build_hotbar(root: Control) -> void:
	var panel := _make_panel(
		root,
		"Hotbar",
		Control.PRESET_CENTER_BOTTOM,
		Vector4(-403, -98, 403, -16)
	)
	var content := HBoxContainer.new()
	content.name = "HotbarButtons"
	content.add_theme_constant_override("separation", 6)
	panel.add_child(content)
	for skill_index in range(1, 10):
		var button := Button.new()
		button.name = "Skill%dButton" % skill_index
		button.text = (
			"%d\n%s" % [skill_index, _get_skill_name(skill_index)]
			if skill_index <= 5
			else "%d\nVazio" % skill_index
		)
		button.custom_minimum_size = Vector2(72, 64)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 11)
		button.tooltip_text = (
			_get_skill_description(skill_index)
			if skill_index <= 5
			else "Espaço de habilidade vazio."
		)
		_style_hud_button(button)
		if skill_index <= 5:
			var skill_icon := TextureRect.new()
			skill_icon.name = "SkillIcon"
			skill_icon.texture = _make_skill_icon(skill_index)
			skill_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			skill_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			skill_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			skill_icon.modulate = TEXT_COLOR
			skill_icon.anchor_left = 1.0
			skill_icon.anchor_right = 1.0
			skill_icon.offset_left = -22
			skill_icon.offset_right = -4
			skill_icon.offset_top = 4
			skill_icon.offset_bottom = 22
			button.add_child(skill_icon)
			button.pressed.connect(_on_skill_button_pressed.bind(skill_index))
		else:
			button.disabled = true
		content.add_child(button)
		hotbar_buttons.append(button)
	var basic_button := Button.new()
	basic_button.name = "BasicAttackButton"
	basic_button.text = "RMB\nAtaque"
	basic_button.custom_minimum_size = Vector2(72, 64)
	basic_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	basic_button.add_theme_font_size_override("font_size", 11)
	basic_button.tooltip_text = "Ataque básico: golpeia o alvo selecionado."
	_style_hud_button(basic_button)
	basic_button.pressed.connect(func(): basic_attack_requested.emit())
	content.add_child(basic_button)


func _build_movement_mode_button(root: Control) -> void:
	movement_mode_button = Button.new()
	movement_mode_button.name = "MovementModeToggle"
	movement_mode_button.text = "Movimento: Clique"
	movement_mode_button.custom_minimum_size = Vector2(180, 28)
	movement_mode_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	movement_mode_button.offset_left = 415
	movement_mode_button.offset_top = -90
	movement_mode_button.offset_right = 595
	movement_mode_button.offset_bottom = -55
	movement_mode_button.tooltip_text = "Alternar para movimento por WASD."
	_style_hud_button(movement_mode_button)
	movement_mode_button.pressed.connect(func(): movement_mode_requested.emit())
	root.add_child(movement_mode_button)


func _build_auto_attack_mode_button(root: Control) -> void:
	auto_attack_mode_button = Button.new()
	auto_attack_mode_button.name = "AutoAttackModeToggle"
	auto_attack_mode_button.custom_minimum_size = Vector2(180, 28)
	auto_attack_mode_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	auto_attack_mode_button.offset_left = 415
	auto_attack_mode_button.offset_top = -129
	auto_attack_mode_button.offset_right = 595
	auto_attack_mode_button.offset_bottom = -94
	auto_attack_mode_button.add_theme_font_size_override("font_size", 12)
	_style_hud_button(auto_attack_mode_button)
	auto_attack_mode_button.pressed.connect(func(): auto_attack_mode_requested.emit())
	root.add_child(auto_attack_mode_button)


func _build_version_label(root: Control) -> void:
	version_label = Label.new()
	version_label.name = "VersionLabel"
	version_label.text = "A Torre • v%s" % ProjectSettings.get_setting(
		"application/config/version",
		"0.1.0"
	)
	version_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	version_label.offset_left = 16
	version_label.offset_top = -36
	version_label.offset_right = 196
	version_label.offset_bottom = -12
	version_label.custom_minimum_size = Vector2(180, 24)
	version_label.add_theme_color_override("font_color", TEXT_COLOR)
	version_label.add_theme_font_size_override("font_size", 12)
	version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(version_label)


func _build_inventory_panel(root: Control) -> void:
	var button := Button.new()
	button.name = "InventoryToggle"
	button.text = "Mochila"
	button.custom_minimum_size = Vector2(180, 28)
	button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	button.offset_left = 415
	button.offset_top = -51
	button.offset_right = 595
	button.offset_bottom = -16
	button.tooltip_text = "Abrir ou fechar a mochila."
	_style_hud_button(button)
	button.pressed.connect(_toggle_inventory)
	root.add_child(button)

	inventory_panel = _make_panel(
		root,
		"InventoryPanel",
		Control.PRESET_CENTER,
		Vector4(-250, -165, 250, 165)
	)
	var content := _make_vbox(inventory_panel, 12)
	content.name = "InventoryContents"
	content.add_child(_make_label("MOCHILA", 20))
	inventory_label = _make_label("Vazia", 15)
	inventory_label.name = "InventoryItems"
	inventory_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inventory_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(inventory_label)
	var close_button := Button.new()
	close_button.name = "InventoryCloseButton"
	close_button.text = "Fechar"
	close_button.tooltip_text = "Fechar a mochila."
	_style_hud_button(close_button)
	close_button.pressed.connect(_toggle_inventory)
	content.add_child(close_button)
	inventory_panel.hide()


func _build_interaction_prompt(root: Control) -> void:
	interaction_prompt = _make_panel(
		root,
		"InteractionPrompt",
		Control.PRESET_CENTER_BOTTOM,
		Vector4(-210, -166, 210, -114)
	)
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	interaction_prompt.add_child(content)
	interaction_prompt_label = _make_label("Falar com o Guarda", 13)
	interaction_prompt_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(interaction_prompt_label)
	var interact_button := Button.new()
	interact_button.name = "InteractButton"
	interact_button.text = "Falar (E)"
	interact_button.tooltip_text = "Interagir com o personagem próximo."
	_style_hud_button(interact_button)
	interact_button.pressed.connect(func(): interact_requested.emit())
	content.add_child(interact_button)
	interaction_prompt.hide()


func _style_hud_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _button_normal_style)
	button.add_theme_stylebox_override("hover", _button_hover_style)
	button.add_theme_stylebox_override("pressed", _button_pressed_style)
	button.add_theme_stylebox_override("disabled", _button_disabled_style)
	button.add_theme_stylebox_override("focus", _button_hover_style)
	button.add_theme_color_override("font_color", TEXT_COLOR)
	button.add_theme_color_override("font_hover_color", TEXT_COLOR.lightened(0.12))
	button.add_theme_color_override("font_pressed_color", TEXT_COLOR)
	button.add_theme_color_override("font_disabled_color", TEXT_COLOR.lerp(Color(0.55, 0.57, 0.55), 0.4))
	button.add_theme_color_override("font_focus_color", TEXT_COLOR)
	button.add_theme_color_override("icon_normal_color", TEXT_COLOR)
	button.add_theme_color_override("icon_hover_color", TEXT_COLOR.lightened(0.12))
	button.add_theme_color_override("icon_pressed_color", TEXT_COLOR)
	button.add_theme_color_override("icon_disabled_color", TEXT_COLOR.lerp(Color(0.55, 0.57, 0.55), 0.4))
	button.add_theme_color_override("icon_focus_color", TEXT_COLOR)


func _make_button_style(top_color: Color, bottom_color: Color, border_color: Color) -> StyleBoxTexture:
	const texture_size := 40
	const corner_radius := 8
	const border_width := 2
	var image := Image.create(texture_size, texture_size, false, Image.FORMAT_RGBA8)
	for y in range(texture_size):
		var amount := float(y) / float(texture_size - 1)
		var fill_color := top_color.lerp(bottom_color, amount)
		for x in range(texture_size):
			var dx: int = maxi(maxi(corner_radius - x, 0), x - (texture_size - corner_radius - 1))
			var dy: int = maxi(maxi(corner_radius - y, 0), y - (texture_size - corner_radius - 1))
			if dx * dx + dy * dy > corner_radius * corner_radius:
				continue
			var is_border := (
				x < border_width
				or x >= texture_size - border_width
				or y < border_width
				or y >= texture_size - border_width
			)
			image.set_pixel(x, y, border_color if is_border else fill_color)
	var style := StyleBoxTexture.new()
	style.texture = ImageTexture.create_from_image(image)
	style.texture_margin_left = corner_radius
	style.texture_margin_right = corner_radius
	style.texture_margin_top = corner_radius
	style.texture_margin_bottom = corner_radius
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


func _make_skill_icon(skill_index: int) -> Texture2D:
	var paths := [
		'<path d="M7 25 22 10l3-3-1 5L9 27l-4 1z"/><path d="m17 10 5 5M5 24l4 4"/>',
		'<path d="M16 5a11 11 0 1 1-10 7"/><path d="m5 7 1 5 5-1"/>',
		'<path d="m18 4-9 11 6 1-2 12 9-13-6-1z"/>',
		'<path d="M13 25V8a3 3 0 0 1 6 0v11"/><path d="M19 11a5 5 0 0 1 4 5M19 6a10 10 0 0 1 8 10"/><path d="M10 28h12"/>',
		'<path d="M4 16h17"/><path d="m16 9 7 7-7 7"/><path d="M5 10 2 10M5 22l-3 0"/>'
	]
	var svg: String = (
		'<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">'
		+ '<g fill="none" stroke="#ffffff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">'
		+ paths[skill_index - 1]
		+ "</g></svg>"
	)
	var image := Image.new()
	var error := image.load_svg_from_string(svg)
	if error != OK:
		push_error("Could not load HUD skill icon %d (error %d)." % [skill_index, error])
		return null
	return ImageTexture.create_from_image(image)


func _make_panel(
	parent: Control,
	panel_name: String,
	anchor_preset: Control.LayoutPreset,
	offsets: Vector4
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = panel_name
	panel.set_anchors_and_offsets_preset(anchor_preset)
	panel.offset_left = offsets.x
	panel.offset_top = offsets.y
	panel.offset_right = offsets.z
	panel.offset_bottom = offsets.w
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func _make_vbox(parent: Control, separation: int) -> VBoxContainer:
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", separation)
	parent.add_child(content)
	return content


func _make_label(label_text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = label_text
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _make_progress_bar(fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 20)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _make_bar_style(Color(0.07, 0.09, 0.1)))
	bar.add_theme_stylebox_override("fill", _make_bar_style(fill_color))
	var value_label := _make_label("", 11)
	value_label.name = "BarValue"
	value_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(value_label)
	return bar


func _make_bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	return style


func _set_bar(bar: ProgressBar, current: float, maximum: float, text_value: String) -> void:
	bar.max_value = max(maximum, 1)
	bar.value = current
	bar.tooltip_text = text_value
	bar.get_node("BarValue").text = text_value


func _update_inventory(items: Array) -> void:
	if items.is_empty():
		inventory_label.text = "Vazia"
		return
	var item_counts: Dictionary = {}
	for item in items:
		item_counts[item] = int(item_counts.get(item, 0)) + 1
	var lines: PackedStringArray = []
	for item_name in item_counts:
		lines.append("%s  x%d" % [item_name, item_counts[item_name]])
	inventory_label.text = "\n".join(lines)


func _update_minimap() -> void:
	var player := _controller.get("guerreiro") as CharacterBody3D
	player_marker.position = Vector2(map_area.size.x * 0.5 - 4.5, map_area.size.y * 0.5 - 4.5)
	var village_marker := _controller.get_node_or_null("MarcadorVila") as Node3D
	if is_instance_valid(village_marker):
		var village_offset := village_marker.global_position - player.global_position
		quest_marker.position = Vector2(
			map_area.size.x * 0.5 + village_offset.x * 2.2,
			map_area.size.y * 0.5 + village_offset.z * 2.2
		) - quest_marker.size * 0.5
	var live_ids: Array[int] = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is Node3D:
			continue
		var marker_id: int = enemy.get_instance_id()
		live_ids.append(marker_id)
		if not enemy_markers.has(marker_id):
			var marker := _make_marker(Color(0.95, 0.24, 0.18), 6)
			map_area.add_child(marker)
			enemy_markers[marker_id] = marker
		var relative_position: Vector3 = enemy.global_position - player.global_position
		var map_position := Vector2(
			map_area.size.x * 0.5 + relative_position.x * 2.2,
			map_area.size.y * 0.5 + relative_position.z * 2.2
		)
		var enemy_marker: ColorRect = enemy_markers[marker_id]
		enemy_marker.position = map_position - enemy_marker.size * 0.5
	for marker_id in enemy_markers.keys():
		if marker_id not in live_ids:
			enemy_markers[marker_id].queue_free()
			enemy_markers.erase(marker_id)


func _make_marker(color: Color, diameter: float) -> ColorRect:
	var marker := ColorRect.new()
	marker.color = color
	marker.size = Vector2.ONE * diameter
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return marker


func _toggle_inventory() -> void:
	inventory_panel.visible = not inventory_panel.visible


func _on_skill_button_pressed(skill_index: int) -> void:
	skill_requested.emit(skill_index)


func _get_skill_name(skill_index: int) -> String:
	var names := ["Golpe", "Redemoinho", "Ruptura", "Brado", "Investida"]
	return names[skill_index - 1]


func _get_skill_description(skill_index: int) -> String:
	var descriptions := [
		"Golpe rápido: causa dano a um alvo próximo.",
		"Redemoinho: atinge inimigos próximos.",
		"Ruptura: ataque pesado contra o alvo selecionado.",
		"Brado: recupera vida e fortalece o Guerreiro.",
		"Investida: aproxima-se de um alvo e o golpeia."
	]
	return descriptions[skill_index - 1]
