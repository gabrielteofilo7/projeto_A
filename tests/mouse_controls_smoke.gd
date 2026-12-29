extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)

	await process_frame

	var guerreiro := scene.get_node("Guerreiro") as CharacterBody3D
	var main := scene
	guerreiro.global_position = Vector3(-10.0, 1.0, 7.0)
	scene.call("_process", 1.0)
	var camera := scene.get_node("Camera3D") as Camera3D
	var click_target := Vector3(-7.0, float(scene.call("_terrain_height_at", -7.0, 7.0)), 7.0)
	var click_screen_position := camera.unproject_position(click_target)
	var left_click := InputEventMouseButton.new()
	left_click.button_index = MOUSE_BUTTON_LEFT
	left_click.pressed = true
	left_click.position = click_screen_position
	main.call("_unhandled_input", left_click)
	var click_selected_ground: bool = (
		guerreiro.has_movement_target
		and Vector2(
			guerreiro.movement_target.x - click_target.x,
			guerreiro.movement_target.z - click_target.z
		).length() < 1.0
	)

	for frame in range(90):
		await physics_frame

	var moved := Vector2(
		guerreiro.global_position.x - guerreiro.movement_target.x,
		guerreiro.global_position.z - guerreiro.movement_target.z
	).length() < 0.5
	if not moved:
		print("MOUSE_MOVE_DIAGNOSTIC: player=", guerreiro.global_position, " destination=", guerreiro.movement_target, " horizontal_error=", Vector2(guerreiro.global_position.x - guerreiro.movement_target.x, guerreiro.global_position.z - guerreiro.movement_target.z).length(), " hp=", guerreiro.hp)
	var animation_ready := is_instance_valid(guerreiro.model_node) and is_instance_valid(guerreiro.animation_player)
	var idle_exists: bool = false
	var walk_exists: bool = false
	if animation_ready:
		for animation_name in guerreiro.animation_player.get_animation_list():
			if animation_name.begins_with("idle"):
				idle_exists = true
			if animation_name.begins_with("arm-swing"):
				walk_exists = true

	for skill_number in range(1, 10):
		if not InputMap.has_action("skill_" + str(skill_number)):
			print("MOUSE_CONTROLS_SMOKE_FAIL: missing_skill=", skill_number)
			quit(1)
			return

	var initial_yaw: float = float(main.get("camera_yaw"))
	var initial_pitch: float = float(main.get("camera_pitch"))
	var attack_target := scene.get_node("Inimigo") as CharacterBody3D
	guerreiro.global_position = attack_target.global_position
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	press.position = Vector2(100.0, 100.0)
	main.call("_unhandled_input", press)
	press.pressed = false
	main.call("_unhandled_input", press)
	var short_click_attacked: bool = guerreiro.attack_cooldown_remaining > 0.0

	guerreiro.attack_cooldown_remaining = 0.0
	press.pressed = true
	main.call("_unhandled_input", press)
	var drag := InputEventMouseMotion.new()
	drag.position = Vector2(110.0, 110.0)
	drag.relative = Vector2(10.0, 10.0)
	main.call("_unhandled_input", drag)
	press.pressed = false
	main.call("_unhandled_input", press)
	var drag_orbited: bool = not is_equal_approx(float(main.get("camera_yaw")), initial_yaw)
	var drag_did_not_attack: bool = is_zero_approx(guerreiro.attack_cooldown_remaining)
	var pitch_locked: bool = is_equal_approx(float(main.get("camera_pitch")), initial_pitch)
	var camera_approached: bool = float(main.get("camera_distance")) <= 8.0
	main.call("_process", 1.0)
	var viewport_size := camera.get_viewport().get_visible_rect().size
	var viewport_center := viewport_size * 0.5
	var camera_target_world := guerreiro.global_position + Vector3.UP * 0.8
	var camera_target_screen := camera.unproject_position(camera_target_world)
	var camera_centered := camera_target_screen.distance_to(viewport_center) <= 2.0
	var player_bottom_screen := camera.unproject_position(guerreiro.global_position)
	var player_top_screen := camera.unproject_position(guerreiro.global_position + Vector3.UP * 1.8)
	var player_screen_height := player_top_screen.distance_to(player_bottom_screen)
	var player_height_fraction := player_screen_height / maxf(viewport_size.y, 1.0)
	var player_large_enough := player_height_fraction >= 0.16

	if (
		InputMap.has_action("move_left_mouse")
		and moved
		and click_selected_ground
		and short_click_attacked
		and drag_orbited
		and drag_did_not_attack
		and pitch_locked
		and camera_approached
		and camera_centered
		and player_large_enough
		and idle_exists
		and walk_exists
	):
		print("MOUSE_CONTROLS_SMOKE_PASS: ground_click_move=true short_right_click_attack=true right_drag_orbit=true pitch_locked=true camera_approached=true camera_centered=true player_large=true skills=1-9")
		quit(0)
	else:
		print("MOUSE_CONTROLS_SMOKE_FAIL: moved=", moved,
			" short_click_attacked=", short_click_attacked,
			" drag_orbited=", drag_orbited,
			" drag_did_not_attack=", drag_did_not_attack,
			" pitch_locked=", pitch_locked,
			" camera_approached=", camera_approached,
			" camera_centered=", camera_centered,
			" player_height_fraction=", snappedf(player_height_fraction, 0.01))
		quit(1)
