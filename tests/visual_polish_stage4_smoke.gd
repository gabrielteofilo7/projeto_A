extends SceneTree


func _init() -> void:
	var scene := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame

	var warrior := scene.get_node("Guerreiro") as CharacterBody3D
	var name_label := warrior.get_node("PlayerNameLabel") as Label3D
	var initial_label_is_visible := (
		name_label.is_visible_in_tree()
		and name_label.billboard == BaseMaterial3D.BILLBOARD_ENABLED
		and name_label.global_position.y > warrior.global_position.y
		and name_label.text == "Guerreiro | Nível 1"
		and name_label.modulate.a > 0.9
		and name_label.outline_modulate.a > 0.9
	)
	scene.call("_award_xp", 100)
	var level_label_updates := (
		int(scene.get("player_level")) == 2
		and name_label.text == "Guerreiro | Nível 2"
	)

	var world_environment := scene.get_node("WorldEnvironment") as WorldEnvironment
	var environment := world_environment.environment
	var sky := environment.sky as Sky
	var sky_material := sky.sky_material as ProceduralSkyMaterial
	var sky_top := sky_material.sky_top_color
	var sky_horizon := sky_material.sky_horizon_color
	var sky_is_clear_and_blue := (
		sky_top.b >= 0.9
		and sky_top.b > sky_top.r + 0.45
		and sky_top.g > 0.6
		and sky_horizon.b >= 0.95
		and sky_horizon.b > sky_horizon.r + 0.2
		and sky_material.sky_energy_multiplier >= 1.0
	)

	var tree_count := 0
	var visible_leaf_trees := 0
	for child in scene.get_children():
		if not child.name.begins_with("ArvoreCampina"):
			continue
		tree_count += 1
		if _has_visible_green_leaf_mesh(child):
			visible_leaf_trees += 1
	var all_trees_keep_visible_green_leaves := (
		tree_count == 8
		and visible_leaf_trees == 8
	)

	if (
		initial_label_is_visible
		and level_label_updates
		and sky_is_clear_and_blue
		and all_trees_keep_visible_green_leaves
	):
		print(
			"VISUAL_POLISH_STAGE4_SMOKE_PASS: nameplate=true level_2=true "
			+ "sky_clear_blue=true visible_green_leaf_trees=%d/8" % visible_leaf_trees
		)
		quit(0)
	else:
		print(
			"VISUAL_POLISH_STAGE4_SMOKE_FAIL: nameplate=", initial_label_is_visible,
			" level_2=", level_label_updates,
			" sky_clear_blue=", sky_is_clear_and_blue,
			" sky_top=", sky_top,
			" sky_horizon=", sky_horizon,
			" trees=", tree_count,
			" visible_green_leaf_trees=", visible_leaf_trees
		)
		quit(1)


func _has_visible_green_leaf_mesh(tree: Node) -> bool:
	var mesh_nodes: Array[Node] = tree.find_children("*", "MeshInstance3D", true, false)
	if tree is MeshInstance3D:
		mesh_nodes.append(tree)
	for mesh_node in mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if not mesh_instance.is_visible_in_tree() or mesh_instance.mesh == null:
			continue
		var leaf_name := (
			"leaf" in mesh_instance.name.to_lower()
			or "leaf" in mesh_instance.mesh.resource_name.to_lower()
		)
		if not leaf_name:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var material := mesh_instance.get_active_material(surface_index) as StandardMaterial3D
			if material == null or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var leaf_color := material.albedo_color
			if leaf_color.g > leaf_color.r and leaf_color.g > leaf_color.b * 0.75:
				return true
	return false
