extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame

	var hud := scene.get_node("GameHUD/HUDRoot")
	var hud_layer := scene.get_node("GameHUD")
	var initial_window_size := root.size
	var responsive_geometry_results: Dictionary = {}
	var responsive_geometry_pass := true
	for viewport_size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await process_frame
		await process_frame
		var geometry := _check_hud_geometry(hud, viewport_size)
		var result_key := "%dx%d" % [viewport_size.x, viewport_size.y]
		responsive_geometry_results[result_key] = geometry
		responsive_geometry_pass = responsive_geometry_pass and geometry.passed
	root.size = initial_window_size
	await process_frame
	await process_frame

	var chat_rect := (hud.get_node("ChatPanel") as Control).get_global_rect()
	var hotbar_rect := (hud.get_node("Hotbar") as Control).get_global_rect()
	var chat_hotbar_separated := not chat_rect.intersects(hotbar_rect)
	var player := scene.get_node("Guerreiro") as CharacterBody3D
	var first_enemy := scene.get_node("Inimigo") as CharacterBody3D
	var second_enemy := scene.get_node("InimigoPatrulha") as CharacterBody3D
	var required_panels := [
		"PlayerPanel",
		"TargetPanel",
		"MinimapPanel",
		"QuestPanel",
		"ChatPanel",
		"Hotbar",
		"InteractionPrompt",
		"InventoryPanel",
		"MovementModeToggle",
		"AutoAttackModeToggle",
		"VersionLabel"
	]
	var hud_ready := true
	for panel_name in required_panels:
		hud_ready = hud_ready and hud.has_node(panel_name)

	var buttons: Array[Node] = hud.find_children("*", "Button", true, false)
	var all_button_states_styled := buttons.size() >= 14
	var all_button_tooltips_present := buttons.size() >= 14
	var button_styles_reused := buttons.size() >= 14
	var normal_style_reference: StyleBoxTexture
	for button_node in buttons:
		var button := button_node as Button
		for state in ["normal", "hover", "pressed", "disabled"]:
			all_button_states_styled = (
				all_button_states_styled
				and button.has_theme_stylebox_override(state)
			)
		var normal_style := button.get_theme_stylebox("normal") as StyleBoxTexture
		button_styles_reused = (
			button_styles_reused and normal_style != null and normal_style.texture != null
		)
		if normal_style_reference == null:
			normal_style_reference = normal_style
		else:
			button_styles_reused = button_styles_reused and normal_style == normal_style_reference
		all_button_tooltips_present = all_button_tooltips_present and not button.tooltip_text.is_empty()
	var button_gradient_visible := false
	if normal_style_reference != null:
		var gradient_texture := normal_style_reference.texture as ImageTexture
		if gradient_texture != null:
			var normal_style_image := gradient_texture.get_image()
			button_gradient_visible = (
				normal_style_image.get_pixel(20, 5) != normal_style_image.get_pixel(20, 35)
				and normal_style_image.get_pixel(0, 20) != normal_style_image.get_pixel(20, 20)
			)

	var skill_icons_distinct := true
	var skill_icon_data: Array[PackedByteArray] = []
	for skill_index in range(1, 6):
		var skill_button := hud.get_node("Hotbar/HotbarButtons/Skill%dButton" % skill_index) as Button
		var skill_icon := skill_button.find_child("SkillIcon", false, false) as TextureRect
		skill_icons_distinct = skill_icons_distinct and is_instance_valid(skill_icon) and skill_icon.texture != null
		if is_instance_valid(skill_icon) and skill_icon.texture != null:
			skill_icon_data.append(skill_icon.texture.get_image().get_data())
	if skill_icon_data.size() == 5:
		for first_index in range(skill_icon_data.size()):
			for second_index in range(first_index + 1, skill_icon_data.size()):
				skill_icons_distinct = skill_icons_distinct and (
					skill_icon_data[first_index] != skill_icon_data[second_index]
				)
	else:
		skill_icons_distinct = false

	var skill_slots_visible := true
	var empty_slots_visible := true
	for skill_index in range(1, 10):
		var skill_button := hud.get_node(
			"Hotbar/HotbarButtons/Skill%dButton" % skill_index
		) as Button
		skill_slots_visible = skill_slots_visible and skill_button != null
		if skill_index >= 6:
			empty_slots_visible = (
				empty_slots_visible
				and skill_button.disabled
				and skill_button.text.contains("Vazio")
			)

	var version_label := hud.get_node("VersionLabel") as Label
	var version_visible := version_label.visible and version_label.text.contains("v0.1.0")

	var movement_toggle := hud.get_node("MovementModeToggle") as Button
	movement_toggle.pressed.emit()
	var movement_toggle_works := bool(scene.get("wasd_movement_enabled"))
	movement_toggle.pressed.emit()
	var auto_attack_toggle := hud.get_node("AutoAttackModeToggle") as Button
	var auto_attack_toggle_default := (
		bool(scene.get("auto_basic_attack_enabled"))
		and auto_attack_toggle.text == "Autoataque: Ligado"
	)

	var camera := scene.get_node("Camera3D") as Camera3D
	var target_screen_position := camera.unproject_position(first_enemy.global_position)
	scene.call("_handle_world_click", target_screen_position)
	var enemy_selected: bool = scene.get("selected_target") == first_enemy
	var target_panel_visible: bool = hud.get_node("TargetPanel").visible
	var tab_key := InputEventKey.new()
	tab_key.keycode = KEY_TAB
	tab_key.pressed = true
	scene.call("_input", tab_key)
	var tab_cycles_target: bool = scene.get("selected_target") != first_enemy
	var selection_ring := scene.get("selected_target_ring") as MeshInstance3D
	var selection_ring_visible := is_instance_valid(selection_ring) and selection_ring.visible
	scene.call("_select_target", first_enemy)

	var key_attack := InputEventKey.new()
	key_attack.keycode = KEY_1
	key_attack.pressed = true
	scene.call("_unhandled_input", key_attack)
	var hotkey_skill_works: bool = first_enemy.hp == 1
	var skill_cooldown_blocks_repeat: bool = not bool(scene.call("activate_skill", 1)) and first_enemy.hp == 1
	var cooldowns: Array[float] = [0.5, 0.0, 0.0, 0.0, 0.0]
	var first_skill_icon := (
		hud.get_node("Hotbar/HotbarButtons/Skill1Button/SkillIcon") as TextureRect
	)
	var enabled_icon_color: Color = first_skill_icon.modulate
	hud_layer.call("update_cooldowns", cooldowns)
	var cooldown_disables_button: bool = (hud.get_node("Hotbar/HotbarButtons/Skill1Button") as Button).disabled
	var cooldown_dims_icon: bool = first_skill_icon.modulate != enabled_icon_color
	cooldowns[0] = 0.0
	hud_layer.call("update_cooldowns", cooldowns)
	var cooldown_reenables_button: bool = not (hud.get_node("Hotbar/HotbarButtons/Skill1Button") as Button).disabled
	var cooldown_restores_icon: bool = first_skill_icon.modulate == enabled_icon_color

	var resource_before_aoe: float = player.resource
	var aoe_works: bool = bool(scene.call("activate_skill", 2)) and first_enemy.hp == 0 and first_enemy.is_defeated
	var resource_spent: bool = player.resource < resource_before_aoe
	await physics_frame

	var inventory_button := hud.get_node("InventoryToggle") as Button
	inventory_button.pressed.emit()
	var inventory_opens: bool = hud.get_node("InventoryPanel").visible
	(hud.find_child("InventoryCloseButton", true, false) as Button).pressed.emit()
	var inventory_closes: bool = not hud.get_node("InventoryPanel").visible
	inventory_button.pressed.emit()

	var basic_attack_requests: Array[int] = []
	hud_layer.basic_attack_requested.connect(func(): basic_attack_requests.append(1))
	(hud.get_node("Hotbar/HotbarButtons/BasicAttackButton") as Button).pressed.emit()
	var basic_attack_button_works: bool = basic_attack_requests.size() == 1

	var interaction_requests: Array[int] = []
	hud_layer.interact_requested.connect(func(): interaction_requests.append(1))
	hud.get_node("InteractionPrompt").show()
	(hud.find_child("InteractButton", true, false) as Button).pressed.emit()
	var interaction_button_works: bool = interaction_requests.size() == 1
	hud.get_node("InteractionPrompt").hide()

	player.hp = 40
	var heal_works: bool = bool(scene.call("activate_skill", 4)) and player.hp == 70
	scene.call("_select_target", second_enemy)
	var heavy_strike_rejects_out_of_range: bool = not bool(scene.call("activate_skill", 3)) and second_enemy.hp == 3
	var charge_works: bool = bool(scene.call("activate_skill", 5)) and second_enemy.hp == 0
	scene.call("_award_xp", 90)
	var level_up_works: bool = (
		int(scene.get("player_level")) == 2
		and int(scene.get("xp")) == 0
		and player.max_hp == 110
	)

	if (
		hud_ready
		and responsive_geometry_pass
		and chat_hotbar_separated
		and enemy_selected
		and target_panel_visible
		and tab_cycles_target
		and selection_ring_visible
		and all_button_states_styled
		and button_styles_reused
		and button_gradient_visible
		and all_button_tooltips_present
		and skill_icons_distinct
		and skill_slots_visible
		and empty_slots_visible
		and version_visible
		and movement_toggle_works
		and auto_attack_toggle_default
		and hotkey_skill_works
		and skill_cooldown_blocks_repeat
		and cooldown_disables_button
		and cooldown_dims_icon
		and cooldown_reenables_button
		and cooldown_restores_icon
		and aoe_works
		and resource_spent
		and inventory_opens
		and inventory_closes
		and basic_attack_button_works
		and interaction_button_works
		and heal_works
		and heavy_strike_rejects_out_of_range
		and charge_works
		and level_up_works
	):
		print(
			"RPG_INTERFACE_SMOKE_PASS: hud=true geometry_1280x720=",
			responsive_geometry_results["1280x720"].passed,
			" geometry_1920x1080=",
			responsive_geometry_results["1920x1080"].passed,
			" chat_hotbar_separated=true target=true tab=true ring=true button_styles=true shared_gradient=true tooltips=true skill_icons=true slots=9 empty=4 version=true movement_toggle=true auto_attack_toggle=true hotkey=true cooldown=true cooldown_disabled=true icon_dimmed=true cooldown_reenabled=true icon_restored=true aoe=true resource=true inventory=true inventory_close=true basic_attack_button=true interaction_button=true heal=true range_check=true charge=true level_up=true"
		)
		quit(0)
	else:
		print(
			"RPG_INTERFACE_SMOKE_FAIL: hud=", hud_ready,
			" responsive_geometry=", responsive_geometry_pass,
			" geometry_1280x720=", responsive_geometry_results.get("1280x720", {}).get("passed", false),
			" geometry_1920x1080=", responsive_geometry_results.get("1920x1080", {}).get("passed", false),
			" geometry_details=", JSON.stringify(responsive_geometry_results),
			" chat_hotbar_separated=", chat_hotbar_separated,
			" target=", enemy_selected,
			" target_panel=", target_panel_visible,
			" tab=", tab_cycles_target,
			" ring=", selection_ring_visible,
			" button_styles=", all_button_states_styled,
			" shared_gradient=", button_styles_reused and button_gradient_visible,
			" tooltips=", all_button_tooltips_present,
			" skill_icons=", skill_icons_distinct,
			" skill_slots=", skill_slots_visible,
			" empty_slots=", empty_slots_visible,
			" version=", version_visible,
			" movement_toggle=", movement_toggle_works,
			" auto_attack_toggle=", auto_attack_toggle_default,
			" hotkey=", hotkey_skill_works,
			" cooldown=", skill_cooldown_blocks_repeat,
			" cooldown_disabled=", cooldown_disables_button,
			" icon_dimmed=", cooldown_dims_icon,
			" cooldown_reenabled=", cooldown_reenables_button,
			" icon_restored=", cooldown_restores_icon,
			" aoe=", aoe_works,
			" resource=", resource_spent,
			" inventory=", inventory_opens,
			" inventory_close=", inventory_closes,
			" basic_attack_button=", basic_attack_button_works,
			" interaction_button=", interaction_button_works,
			" heal=", heal_works,
			" range_check=", heavy_strike_rejects_out_of_range,
			" charge=", charge_works,
			" level_up=", level_up_works
		)
		quit(1)


func _check_hud_geometry(hud: Control, viewport_size: Vector2i) -> Dictionary:
	var player_rect := (hud.get_node("PlayerPanel") as Control).get_global_rect()
	var target_rect := (hud.get_node("TargetPanel") as Control).get_global_rect()
	var minimap_rect := (hud.get_node("MinimapPanel") as Control).get_global_rect()
	var quest_rect := (hud.get_node("QuestPanel") as Control).get_global_rect()
	var chat_rect := (hud.get_node("ChatPanel") as Control).get_global_rect()
	var hotbar_rect := (hud.get_node("Hotbar") as Control).get_global_rect()
	var auto_attack_rect := (hud.get_node("AutoAttackModeToggle") as Control).get_global_rect()
	var movement_rect := (hud.get_node("MovementModeToggle") as Control).get_global_rect()
	var inventory_button_rect := (hud.get_node("InventoryToggle") as Control).get_global_rect()
	var version_rect := (hud.get_node("VersionLabel") as Control).get_global_rect()
	var inventory_rect := (hud.get_node("InventoryPanel") as Control).get_global_rect()
	var prompt_rect := (hud.get_node("InteractionPrompt") as Control).get_global_rect()

	var all_rects: Array[Rect2] = [
		player_rect,
		target_rect,
		minimap_rect,
		quest_rect,
		chat_rect,
		hotbar_rect,
		auto_attack_rect,
		movement_rect,
		inventory_button_rect,
		version_rect,
		inventory_rect,
		prompt_rect
	]
	var all_inside_viewport := true
	for rect in all_rects:
		all_inside_viewport = all_inside_viewport and _rect_is_inside_viewport(rect, viewport_size)

	var top_panel_rects: Array[Rect2] = [
		player_rect,
		target_rect,
		minimap_rect,
		quest_rect
	]
	var top_panels_separated := _rects_are_disjoint(top_panel_rects)
	var visible_hud_rects: Array[Rect2] = [
		player_rect,
		target_rect,
		minimap_rect,
		quest_rect,
		chat_rect,
		hotbar_rect,
		auto_attack_rect,
		movement_rect,
		inventory_button_rect,
		version_rect
	]
	var visible_regions_separated := _rects_are_disjoint(visible_hud_rects)
	var action_rects: Array[Rect2] = [
		auto_attack_rect,
		movement_rect,
		inventory_button_rect
	]
	var actions_separated := _rects_are_disjoint(action_rects)
	var actions_next_to_hotbar := true
	var hotbar_right := hotbar_rect.position.x + hotbar_rect.size.x
	var hotbar_center_y := hotbar_rect.get_center().y
	var action_group_center_y := (
		auto_attack_rect.position.y
		+ inventory_button_rect.position.y
		+ inventory_button_rect.size.y
	) * 0.5
	for rect in action_rects:
		actions_next_to_hotbar = (
			actions_next_to_hotbar
			and abs(rect.position.x - hotbar_right - 12.0) <= 1.0
		)
	actions_next_to_hotbar = (
		actions_next_to_hotbar
		and abs(action_group_center_y - hotbar_center_y) <= 20.0
	)
	var bottom_hud_separated := (
		not chat_rect.intersects(hotbar_rect)
		and not hotbar_rect.intersects(auto_attack_rect)
		and not hotbar_rect.intersects(movement_rect)
		and not hotbar_rect.intersects(inventory_button_rect)
		and not chat_rect.intersects(auto_attack_rect)
		and not chat_rect.intersects(movement_rect)
		and not chat_rect.intersects(inventory_button_rect)
		and not chat_rect.intersects(version_rect)
		and not version_rect.intersects(hotbar_rect)
		and not version_rect.intersects(auto_attack_rect)
		and not version_rect.intersects(movement_rect)
		and not version_rect.intersects(inventory_button_rect)
	)
	var chat_above_version := (
		chat_rect.position.y > float(viewport_size.y) * 0.4
		and chat_rect.position.y + chat_rect.size.y < version_rect.position.y
	)
	var hotbar_centered: bool = abs(hotbar_rect.get_center().x - float(viewport_size.x) * 0.5) <= 1.0
	var centered_overlays: bool = (
		abs(inventory_rect.get_center().x - float(viewport_size.x) * 0.5) <= 1.0
		and abs(inventory_rect.get_center().y - float(viewport_size.y) * 0.5) <= 1.0
		and abs(prompt_rect.get_center().x - float(viewport_size.x) * 0.5) <= 1.0
	)
	var prompt_inside_viewport := _rect_is_inside_viewport(prompt_rect, viewport_size)
	var prompt_above_and_separate_from_hotbar := (
		prompt_rect.position.y + prompt_rect.size.y <= hotbar_rect.position.y
		and not prompt_rect.intersects(hotbar_rect)
	)
	var corner_anchors_respected: bool = (
		abs(player_rect.position.x - 16.0) <= 1.0
		and abs(player_rect.position.y - 16.0) <= 1.0
		and abs(minimap_rect.position.x + minimap_rect.size.x - float(viewport_size.x) + 16.0) <= 1.0
		and abs(quest_rect.position.x + quest_rect.size.x - float(viewport_size.x) + 16.0) <= 1.0
		and abs(chat_rect.position.x - 16.0) <= 1.0
		and abs(version_rect.position.x - 16.0) <= 1.0
		and abs(version_rect.position.y + version_rect.size.y - float(viewport_size.y) + 12.0) <= 1.0
	)
	var passed: bool = (
		all_inside_viewport
		and top_panels_separated
		and visible_regions_separated
		and actions_separated
		and actions_next_to_hotbar
		and bottom_hud_separated
		and chat_above_version
		and hotbar_centered
		and centered_overlays
		and prompt_inside_viewport
		and prompt_above_and_separate_from_hotbar
		and corner_anchors_respected
	)
	return {
		"passed": passed,
		"inside": all_inside_viewport,
		"top_separated": top_panels_separated,
		"visible_regions_separated": visible_regions_separated,
		"actions_separated": actions_separated,
		"actions_next_to_hotbar": actions_next_to_hotbar,
		"bottom_separated": bottom_hud_separated,
		"chat_above_version": chat_above_version,
		"hotbar_centered": hotbar_centered,
		"overlays_centered": centered_overlays,
		"prompt_inside": prompt_inside_viewport,
		"prompt_above_hotbar": prompt_above_and_separate_from_hotbar,
		"corner_anchors": corner_anchors_respected,
		"viewport": str(viewport_size),
		"hotbar_rect": str(hotbar_rect),
		"actions": [str(auto_attack_rect), str(movement_rect), str(inventory_button_rect)]
	}


func _rect_is_inside_viewport(rect: Rect2, viewport_size: Vector2i) -> bool:
	return (
		rect.position.x >= -0.5
		and rect.position.y >= -0.5
		and rect.position.x + rect.size.x <= float(viewport_size.x) + 0.5
		and rect.position.y + rect.size.y <= float(viewport_size.y) + 0.5
	)


func _rects_are_disjoint(rects: Array[Rect2]) -> bool:
	for first_index in range(rects.size()):
		for second_index in range(first_index + 1, rects.size()):
			if rects[first_index].intersects(rects[second_index]):
				return false
	return true
