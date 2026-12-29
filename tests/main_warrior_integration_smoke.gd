extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _measure_pose(player: CharacterBody3D, model: Node3D, scene: Node) -> Dictionary:
	var bounds := AABB()
	var has_bounds := false
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var world_bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
		if has_bounds:
			bounds = bounds.merge(world_bounds)
		else:
			bounds = world_bounds
			has_bounds = true
	var ground_height: float = scene.call(
		"_terrain_height_at", player.global_position.x, player.global_position.z
	)
	return {
		"bounds": bounds,
		"has_bounds": has_bounds,
		"ground_height": ground_height,
		"grounded": has_bounds and absf(bounds.position.y - ground_height) <= 0.12,
		"legible": (
			has_bounds
			and bounds.size.y >= 1.8
			and bounds.size.y <= 1.95
			and bounds.size.y > bounds.size.x
			and bounds.size.y > bounds.size.z
		),
	}


func _assembled_pose_ready(model: Node3D) -> bool:
	var head := model.find_child("Head", true, false) as Node3D
	var torso := model.find_child("Torso", true, false) as Node3D
	var arm_left := model.find_child("Arm_L", true, false) as Node3D
	var arm_right := model.find_child("Arm_R", true, false) as Node3D
	return (
		head != null
		and torso != null
		and arm_left != null
		and arm_right != null
		and head.position.z < -1.8
		and torso.position.z < -1.1
		and arm_left.position.x < -0.5
		and arm_right.position.x > 0.5
		and arm_left.position.z < -1.0
		and arm_right.position.z < -1.0
	)


func _assembled_pose_description(model: Node3D) -> String:
	var head := model.find_child("Head", true, false) as Node3D
	var torso := model.find_child("Torso", true, false) as Node3D
	var arm_left := model.find_child("Arm_L", true, false) as Node3D
	var arm_right := model.find_child("Arm_R", true, false) as Node3D
	return "head=%s torso=%s arm_left=%s arm_right=%s model_rot=%s" % [
		head.position if head != null else Vector3.INF,
		torso.position if torso != null else Vector3.INF,
		arm_left.position if arm_left != null else Vector3.INF,
		arm_right.position if arm_right != null else Vector3.INF,
		model.rotation,
	]


func _run() -> void:
	var packed_scene := load("res://scenes/main.tscn") as PackedScene
	if packed_scene == null:
		push_error("MAIN_WARRIOR_SMOKE_FAIL: main scene did not load")
		quit(1)
		return

	var scene := packed_scene.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	for frame in range(10):
		await physics_frame

	var player := scene.get_node("Guerreiro") as CharacterBody3D
	var model := player.model_node as Node3D
	var animation_player := player.animation_player as AnimationPlayer
	var playback := player.animation_playback as AnimationNodeStateMachinePlayback
	var orientation_root: Node3D
	if model != null:
		orientation_root = model.get_node_or_null("AxisCorrection") as Node3D
	var model_path_ready: bool = (
		player.model_scene_path == "res://assets/models_converted/new-dark-warrior.glb"
		and model != null
		and model.name == "ModeloGuerreiro"
		and is_equal_approx(model.scale.x, 0.61)
		and is_equal_approx(model.scale.y, 0.61)
		and is_equal_approx(model.scale.z, 0.61)
		and is_equal_approx(model.position.y, -0.71)
	)
	var orientation_ready: bool = (
		orientation_root != null
		and is_equal_approx(orientation_root.rotation.x, PI / 2.0)
	)
	var model_scale_ready: bool = (
		model != null
		and is_equal_approx(model.scale.x, 0.61)
		and is_equal_approx(model.scale.y, 0.61)
		and is_equal_approx(model.scale.z, 0.61)
		and is_equal_approx(model.position.y, -0.71)
	)
	var clips_ready: bool = (
		animation_player != null
		and animation_player.has_animation("idle")
		and animation_player.has_animation("arm-swing")
		and animation_player.has_animation("weapon-raise")
	)
	var idle_ready: bool = playback != null and playback.get_current_node() == "Idle"
	var idle_pose_ready: bool = model != null and _assembled_pose_ready(model)
	var idle_pose_description := _assembled_pose_description(model)

	var weapon_mesh: MeshInstance3D
	if model != null:
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := node as MeshInstance3D
			if mesh_instance.name.to_lower() == "weaponblade":
				weapon_mesh = mesh_instance
				break
	var weapon_ready: bool = (
		weapon_mesh != null
		and weapon_mesh.mesh != null
		and weapon_mesh.is_visible_in_tree()
	)

	var idle_measurement := _measure_pose(player, model, scene)

	player.has_movement_target = true
	player.movement_target = player.global_position + Vector3(3.0, 0.0, 0.0)
	for frame in range(24):
		await physics_frame
	var move_ready: bool = playback != null and playback.get_current_node() == "Move"
	var move_pose_ready: bool = model != null and _assembled_pose_ready(model)
	var move_pose_description := _assembled_pose_description(model)
	var move_rotation := model.rotation if model != null else Vector3.INF
	var move_level_ready: bool = (
		absf(move_rotation.x) <= 0.01
		and absf(move_rotation.z) <= 0.01
	)
	var move_measurement := _measure_pose(player, model, scene)

	player.play_attack_animation()
	for frame in range(8):
		await physics_frame
	var attack_ready: bool = playback != null and playback.get_current_node() == "Attack"
	var attack_pose_ready: bool = model != null and _assembled_pose_ready(model)
	var attack_pose_description := _assembled_pose_description(model)
	var attack_rotation := model.rotation if model != null else Vector3.INF
	var attack_level_ready: bool = (
		absf(attack_rotation.x) <= 0.01
		and absf(attack_rotation.z) <= 0.01
	)
	var attack_advances: bool = (
		playback != null and playback.get_current_play_position() > 0.05
	)
	var attack_measurement := _measure_pose(player, model, scene)

	player.has_movement_target = false
	player.velocity = Vector3.ZERO
	for frame in range(240):
		await physics_frame
		if (
			playback != null
			and playback.get_current_node() == "Idle"
			and player.attack_animation_remaining <= 0.0
		):
			for settle_frame in range(6):
				await physics_frame
			break
	var idle_return_ready: bool = (
		playback != null and playback.get_current_node() == "Idle"
		and model != null and _assembled_pose_ready(model)
	)
	var idle_return_pose_description := _assembled_pose_description(model)
	var idle_return_measurement := _measure_pose(player, model, scene)

	if (
		model_path_ready
		and clips_ready
		and orientation_ready
		and model_scale_ready
		and idle_ready
		and idle_pose_ready
		and move_ready
		and move_pose_ready
		and move_level_ready
		and attack_ready
		and attack_pose_ready
		and attack_level_ready
		and attack_advances
		and idle_return_ready
		and weapon_ready
		and idle_measurement.grounded
		and move_measurement.grounded
		and attack_measurement.grounded
		and idle_return_measurement.grounded
		and idle_measurement.legible
		and move_measurement.legible
		and attack_measurement.legible
		and idle_return_measurement.legible
	):
		print(
			"MAIN_WARRIOR_SMOKE_PASS: original_model=true upright=true scale=0.61 "
			+ "idle/move/attack/return_idle_assembled=true "
			+ "move_attack_level=true "
			+ "arm_swing=true weapon_raise=true attack_advances=true sword_blade_visible=true "
			+ "grounded_and_human_bounds=true "
			+ "idle_xyz=", idle_measurement.bounds.size.snapped(Vector3.ONE * 0.01),
			" move_xyz=", move_measurement.bounds.size.snapped(Vector3.ONE * 0.01),
			" attack_xyz=", attack_measurement.bounds.size.snapped(Vector3.ONE * 0.01),
			" return_idle_xyz=",
			idle_return_measurement.bounds.size.snapped(Vector3.ONE * 0.01),
			" bottoms=",
			Vector4(
				idle_measurement.bounds.position.y,
				move_measurement.bounds.position.y,
				attack_measurement.bounds.position.y,
				idle_return_measurement.bounds.position.y
			).snapped(Vector4.ONE * 0.01)
		)
		quit(0)
	else:
		push_error(
			"MAIN_WARRIOR_SMOKE_FAIL: model=%s orientation=%s scale=%s clips=%s "
			% [model_path_ready, orientation_ready, model_scale_ready, clips_ready]
			+ "idle=%s/%s move=%s/%s level=%s attack=%s/%s level=%s advances=%s return_idle=%s "
			% [idle_ready, idle_pose_ready, move_ready, move_pose_ready,
				move_level_ready, attack_ready, attack_pose_ready, attack_level_ready,
				attack_advances, idle_return_ready]
			+ "sword_blade=%s idle=%s move=%s attack=%s return_idle=%s "
			% [weapon_ready, idle_measurement, move_measurement,
				attack_measurement, idle_return_measurement]
			+ "poses(idle/move/attack/return)=%s | %s | %s | %s"
			% [idle_pose_description, move_pose_description,
				attack_pose_description, idle_return_pose_description]
		)
		quit(1)
