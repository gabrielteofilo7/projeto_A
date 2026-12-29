extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed_scene := load("res://scenes/archive/vila_nova_character_test.tscn") as PackedScene
	if packed_scene == null:
		push_error("NEW_WARRIOR_SMOKE_FAIL: scene did not load")
		quit(1)
		return

	var scene := packed_scene.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame

	var player := scene.get_node("Guerreiro") as CharacterBody3D
	var model := player.model_node as Node3D
	var animation_player := player.animation_player as AnimationPlayer
	print("NEW_WARRIOR_MODEL_PATH=", player.model_scene_path)
	print("NEW_WARRIOR_MODEL_NAME=", model.name if model != null else "null")
	if model != null:
		var model_mesh_names: Array[String] = []
		for node in model.find_children("*", "MeshInstance3D", true, false):
			model_mesh_names.append((node as MeshInstance3D).name)
		print("NEW_WARRIOR_MESH_NAMES=", model_mesh_names)
	var animation_names: PackedStringArray = (
		animation_player.get_animation_list() if animation_player != null else PackedStringArray()
	)
	print("NEW_WARRIOR_ANIMATIONS=", animation_names)
	print("NEW_WARRIOR_PLAYBACK=", player.animation_playback)
	var model_ready: bool = (
		model != null
		and model.name == "ModeloGuerreiro"
		and model.is_visible_in_tree()
		and animation_player != null
		and "idle" in animation_names
		and "arm-swing" in animation_names
		and "weapon-raise" in animation_names
	)

	var weapon_holder := model.find_child("weapon", true, false) as Node3D
	var weapon_mesh: MeshInstance3D
	if model != null:
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := node as MeshInstance3D
			if mesh_instance.name.to_lower().contains("weapon"):
				weapon_mesh = mesh_instance
				break
	var weapon_ready: bool = (
		weapon_holder != null
		and weapon_mesh != null
		and weapon_mesh.mesh != null
		and weapon_mesh.is_visible_in_tree()
	)

	var armor_material_ready := false
	if model != null:
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := node as MeshInstance3D
			var material := mesh_instance.get_active_material(0)
			if material is StandardMaterial3D:
				var standard := material as StandardMaterial3D
				if standard.albedo_texture != null and standard.normal_texture != null:
					armor_material_ready = true
					break

	var enemy_count := get_nodes_in_group("enemies").size()
	var mob_ready: bool = enemy_count == 3
	var village_layout_ready: bool = (
		scene.has_node("VillageLayout/VillageSmithy")
		and scene.has_node("VillageLayout/VillageMarket")
		and scene.has_node("VillageLayout/VillageGuard")
		and scene.has_node("VillageLayout/VillageTree1")
		and scene.has_node("VillageLayout/VillageTree2")
		and scene.has_node("VillageLayout/VillageTree3")
		and scene.has_node("VillageLayout/VillageTree4")
	)
	var village_collisions_ready: bool = (
		scene.has_node("VillageLayout/VillageSmithy/VillageCollision")
		and scene.has_node("VillageLayout/VillageMarket/VillageCollision")
		and scene.has_node("VillageLayout/VillageGuard/VillageCollision")
		and scene.has_node("VillageLayout/VillageTree1/VillageCollision")
		and scene.has_node("VillageLayout/VillageTree2/VillageCollision")
		and scene.has_node("VillageLayout/VillageTree3/VillageCollision")
		and scene.has_node("VillageLayout/VillageTree4/VillageCollision")
	)
	var smithy_collision := (
		scene.get_node_or_null("VillageLayout/VillageSmithy/VillageCollision") as StaticBody3D
	)
	var collision_ray_hit := {}
	if smithy_collision != null:
		var ray_query := PhysicsRayQueryParameters3D.create(
			smithy_collision.global_position + Vector3.UP * 10.0,
			smithy_collision.global_position + Vector3.DOWN * 10.0,
			1
		)
		collision_ray_hit = scene.get_world_3d().direct_space_state.intersect_ray(ray_query)
	var village_collision_ray_ready: bool = (
		smithy_collision != null
		and collision_ray_hit.get("collider") == smithy_collision
	)
	var skill_results: Array[bool] = []
	for skill_number in range(1, 6):
		skill_results.append(bool(scene.call("activate_skill", skill_number)))
	var skills_ready: bool = skill_results.all(func(result: bool) -> bool:
		return result
	)

	var attack_animation_ready := false
	if player.animation_playback != null:
		player.play_attack_animation()
		for frame in range(12):
			await physics_frame
		attack_animation_ready = player.animation_playback.get_current_node() == "Attack"

	if (
		model_ready
		and weapon_ready
		and armor_material_ready
		and mob_ready
		and village_layout_ready
		and village_collisions_ready
		and village_collision_ray_ready
		and skills_ready
		and attack_animation_ready
	):
		print(
			"NEW_WARRIOR_SMOKE_PASS: model=true animations=3 weapon=true armor_pbr=true "
			+ "mobs=3 village=true collisions=true collision_ray=true skills=1-5 attack=true"
		)
		quit(0)
	else:
		push_error(
			"NEW_WARRIOR_SMOKE_FAIL: model=%s weapon=%s armor=%s mobs=%s village=%s "
			+ "collisions=%s collision_ray=%s skills=%s attack=%s"
			% [model_ready, weapon_ready, armor_material_ready, mob_ready, village_layout_ready,
				village_collisions_ready, village_collision_ray_ready, skills_ready,
				attack_animation_ready]
		)
		quit(1)
