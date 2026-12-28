extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame

	var player: CharacterBody3D = scene.get_node("Guerreiro") as CharacterBody3D
	var playback: AnimationNodeStateMachinePlayback = player.animation_playback
	await create_timer(0.2).timeout
	var idle_state: bool = playback != null and playback.get_current_node() == "Idle"
	var idle_advances: bool = (
		playback != null and playback.get_current_play_position() > 0.05
	)

	var weapon_mesh: MeshInstance3D
	for node in player.model_node.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.name.to_lower().contains("weapon"):
			weapon_mesh = mesh_instance
			break
	var weapon_visible: bool = (
		weapon_mesh != null and weapon_mesh.mesh != null and weapon_mesh.is_visible_in_tree()
	)
	var weapon_holder := player.model_node.find_child("weapon", true, false) as Node3D

	player.has_movement_target = true
	player.movement_target = player.global_position + Vector3(4.0, 0.0, 0.0)
	for frame in range(30):
		await physics_frame

	var move_state: bool = playback != null and playback.get_current_node() == "Move"
	var move_advances: bool = (
		playback != null and playback.get_current_play_position() > 0.05
	)
	var legs_moved := false
	for leg_node in player.leg_nodes:
		var base_rotation: Vector3 = player.leg_base_rotations.get(
			leg_node.get_instance_id(), Vector3.ZERO
		)
		if leg_node.rotation.distance_to(base_rotation) > 0.02:
			legs_moved = true
			break

	var moving_attack_weapon_rotation := Vector3.ZERO
	if weapon_holder != null:
		moving_attack_weapon_rotation = weapon_holder.rotation
	var skill_activated: bool = scene.call("activate_skill", 2) == true
	for frame in range(12):
		await physics_frame
	var attack_while_moving: bool = (
		playback != null and playback.get_current_node() == "Attack"
	)
	var attack_advances: bool = (
		playback != null and playback.get_current_play_position() > 0.05
	)
	var weapon_animates_while_moving: bool = (
		weapon_holder != null
		and weapon_holder.rotation.distance_to(moving_attack_weapon_rotation) > 0.02
	)
	player.has_movement_target = false
	player.velocity = Vector3.ZERO
	await create_timer(2.5).timeout
	var returned_to_idle: bool = (
		playback != null and playback.get_current_node() == "Idle"
	)
	var behavior_valid: bool = (
		idle_state
		and idle_advances
		and move_state
		and move_advances
		and legs_moved
		and skill_activated
		and attack_while_moving
		and attack_advances
		and weapon_visible
		and weapon_animates_while_moving
		and returned_to_idle
	)

	if behavior_valid:
		print("ANIMATION_SMOKE_PASS: idle=true move=true legs=true moving_attack=true weapon_visible=true weapon_animates=true return_to_idle=true")
		quit(0)
	else:
		print(
			"ANIMATION_SMOKE_FAIL: idle_state=", idle_state,
			" idle_advances=", idle_advances,
			" move_state=", move_state,
			" move_advances=", move_advances,
			" legs_moved=", legs_moved,
			" skill_activated=", skill_activated,
			" attack_while_moving=", attack_while_moving,
			" attack_advances=", attack_advances,
			" weapon_visible=", weapon_visible,
			" weapon_animates_while_moving=", weapon_animates_while_moving,
			" returned_to_idle=", returned_to_idle
		)
		quit(1)
