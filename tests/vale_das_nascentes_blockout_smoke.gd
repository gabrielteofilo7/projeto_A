extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed_scene := load("res://scenes/archive/vale_das_nascentes_blockout.tscn") as PackedScene
	if packed_scene == null:
		push_error("BLOCKOUT_SMOKE_FAIL: scene did not load")
		quit(1)
		return

	var scene := packed_scene.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame

	var terrain := scene.get_node_or_null("Terrain")
	var terrain_ready := (
		terrain != null
		and terrain.get_script() != null
		and bool(terrain.call("has_data"))
		and bool(terrain.get("collision_enabled"))
	)
	var terrain_data = terrain.call("get_data") if terrain_ready else null
	var heightmap: Image = terrain_data.call("get_image", 0) if terrain_data != null else null
	var editable_heightmap := (
		heightmap != null
		and heightmap.get_width() == 257
		and heightmap.get_height() == 257
		and String(terrain_data.resource_path).ends_with("resources/vale_das_nascentes/data.hterrain")
	)
	var heights_vary := false
	if editable_heightmap:
		var minimum_height := INF
		var maximum_height := -INF
		for z in range(0, heightmap.get_height(), 8):
			for x in range(0, heightmap.get_width(), 8):
				var sampled_height := heightmap.get_pixel(x, z).r
				minimum_height = minf(minimum_height, sampled_height)
				maximum_height = maxf(maximum_height, sampled_height)
		heights_vary = maximum_height - minimum_height > 4.0

	var texture_set = terrain.call("get_texture_set") if terrain_ready else null
	var texture_slots_ready := false
	if texture_set != null:
		texture_slots_ready = true
		for slot_index in 4:
			if (
				texture_set.call("get_texture", slot_index, 0) == null
				or texture_set.call("get_texture", slot_index, 1) == null
			):
				texture_slots_ready = false
	var ground_material_ready: bool = (
		terrain_ready
		and String(terrain.call("get_shader_type")) == "Classic4"
		and texture_set != null
		and texture_set.call("get_slots_count") == 4
		and texture_slots_ready
		and terrain.call("get_shader_param", "u_ground_uv_scale_per_texture") is Vector4
	)
	var pbr_continuity_ready: bool = (
		terrain_ready
		and terrain.call("get_shader_param", "u_triplanar") == true
		and terrain.call("get_shader_param", "u_tile_reduction") is Vector4
		and terrain.call("get_shader_param", "u_depth_blending") == true
		and terrain.call("get_shader_param", "u_specular") is float
	)
	var environment := scene.get_node("WorldEnvironment").environment as Environment
	var key_light := scene.get_node("KeyLight") as DirectionalLight3D
	print(
		"ATMOSPHERE_VALUES: fog=", environment.fog_enabled,
		" density=", environment.fog_density,
		" background=", environment.background_color,
		" ambient=", environment.ambient_light_energy,
		" sun=", key_light.light_energy,
		" shadow=", key_light.shadow_enabled
	)
	var atmosphere_ready: bool = (
		environment != null
		and environment.fog_enabled
		and absf(environment.fog_density - float(scene.get("atmosphere_fog_density"))) < 0.001
		and environment.background_color.is_equal_approx(
			scene.get("atmosphere_background_color")
		)
		and is_equal_approx(
			environment.ambient_light_energy,
			float(scene.get("atmosphere_ambient_energy"))
		)
		and key_light != null
		and key_light.shadow_enabled
		and is_equal_approx(
			key_light.light_energy,
			float(scene.get("atmosphere_sun_energy"))
		)
	)
	var micro_details := scene.get_node_or_null("TerrainMicroDetails")
	var rock_clusters_ready: bool = (
		micro_details != null
		and micro_details.has_node("RockCluster1")
		and micro_details.has_node("RockCluster2")
		and micro_details.has_node("RockCluster3")
	)
	var rock_material_ready := false
	if micro_details != null:
		for node in micro_details.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := node as MeshInstance3D
			var material := mesh_instance.get_active_material(0)
			if material is StandardMaterial3D:
				var standard := material as StandardMaterial3D
				if (
					standard.albedo_texture != null
					and standard.normal_texture != null
					and standard.roughness_texture != null
				):
					rock_material_ready = true
					break
	var grass_patches := scene.get_node_or_null("GrassPatches")
	var grass_patches_ready: bool = (
		grass_patches != null
		and grass_patches.has_node("GrassPatch1")
		and grass_patches.has_node("GrassPatch2")
		and grass_patches.has_node("GrassPatch3")
	)
	var grass_material_ready := false
	if grass_patches != null:
		for node in grass_patches.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := node as MeshInstance3D
			var material := mesh_instance.get_active_material(0)
			if material is StandardMaterial3D:
				var standard := material as StandardMaterial3D
				if (
					standard.albedo_texture != null
					and standard.normal_texture != null
					and standard.roughness_texture != null
				):
					grass_material_ready = true
					break
	var water_surface := scene.get_node_or_null("WaterFeature/WaterSurface") as MeshInstance3D
	var water_material := (
		water_surface.get_active_material(0) as StandardMaterial3D
		if water_surface != null
		else null
	)
	var water_feature_ready: bool = (
		water_surface != null
		and water_surface.mesh is PlaneMesh
		and water_material != null
		and water_material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
		and water_material.albedo_color.is_equal_approx(
			scene.get("water_feature_color")
		)
		and is_equal_approx(
			water_material.roughness,
			float(scene.get("water_feature_roughness"))
		)
	)
	var splat_texture: Texture2D = (
		terrain_data.call("get_texture", 2, 0, false)
		if terrain_data != null
		else null
	)
	var splatmap: Image = splat_texture.get_image() if splat_texture != null else null
	var ground_layers_ready := false
	if splatmap != null:
		var soil_max := 0.0
		var grass_max := 0.0
		var stone_max := 0.0
		var trail_max := 0.0
		for z in range(0, splatmap.get_height(), 8):
			for x in range(0, splatmap.get_width(), 8):
				var weight := splatmap.get_pixel(x, z)
				soil_max = maxf(soil_max, weight.r)
				grass_max = maxf(grass_max, weight.g)
				stone_max = maxf(stone_max, weight.b)
				trail_max = maxf(trail_max, weight.a)
		print(
			"GROUND_LAYER_MAXIMA: soil=", snappedf(soil_max, 0.01),
			" grass=", snappedf(grass_max, 0.01),
			" stone=", snappedf(stone_max, 0.01),
			" trail=", snappedf(trail_max, 0.01)
		)
		ground_layers_ready = (
			soil_max > 0.65
			and grass_max > 0.35
			and stone_max > 0.35
			and trail_max > 0.65
		)

	var routes: Dictionary = scene.call("get_route_points")
	var route_nodes := [
		scene.get_node_or_null("BlockoutVisuals/Route_Main"),
		scene.get_node_or_null("BlockoutVisuals/Route_WestCleft"),
		scene.get_node_or_null("BlockoutVisuals/Route_SoutheastKarst")
	]
	var routes_ready := routes.size() == 3 and route_nodes.all(func(node: Node) -> bool:
		return node is MeshInstance3D and (node as MeshInstance3D).mesh != null
	)
	var maximum_route_grade := 0.0
	var maximum_grade_location := ""
	for route_name in routes:
		var route: Array = routes[route_name]
		for segment_index in range(route.size() - 1):
			var start: Vector3 = route[segment_index]
			var finish: Vector3 = route[segment_index + 1]
			var segment_length := Vector2(finish.x - start.x, finish.z - start.z).length()
			var samples := maxi(1, ceili(segment_length))
			var previous_height: float = scene.call("get_height_at_world", start.x, start.z)
			for sample_index in range(1, samples + 1):
				var progress := float(sample_index) / float(samples)
				var sample_x := lerpf(start.x, finish.x, progress)
				var sample_z := lerpf(start.z, finish.z, progress)
				var sample_height: float = scene.call("get_height_at_world", sample_x, sample_z)
				var sample_distance := segment_length / float(samples)
				var grade := absf(sample_height - previous_height) / sample_distance
				if grade > maximum_route_grade:
					maximum_route_grade = grade
					maximum_grade_location = "%s_segment_%d" % [route_name, segment_index]
				previous_height = sample_height
	var routes_navigable := maximum_route_grade <= 0.4
	var landmarks_ready := (
		scene.has_node("BlockoutVisuals/Landmark_Patio_do_Veio")
		and scene.has_node("BlockoutVisuals/Landmark_Fenda_de_Brumalta")
		and scene.has_node("BlockoutVisuals/Landmark_Olho_de_Pedra_Oca")
		and scene.has_node("BlockoutVisuals/Landmark_Espinha_da_Andorinha")
		and scene.has_node("BlockoutVisuals/CentralMotif")
	)

	var collider_reference: Variant = terrain.get("_collider") if terrain_ready else null
	var ray_hit := {}
	if terrain_ready and collider_reference != null:
		var ray_query := PhysicsRayQueryParameters3D.create(
			Vector3(0.0, 30.0, 0.0), Vector3(0.0, -20.0, 0.0), 1
		)
		ray_hit = terrain.get_world_3d().direct_space_state.intersect_ray(ray_query)
	var collision_ready: bool = (
		collider_reference != null
		and not ray_hit.is_empty()
		and ray_hit.get("collider") == terrain
	)

	if (
		terrain_ready
		and editable_heightmap
		and heights_vary
		and ground_material_ready
		and pbr_continuity_ready
		and atmosphere_ready
		and rock_clusters_ready
		and rock_material_ready
		and grass_patches_ready
		and grass_material_ready
		and water_feature_ready
		and ground_layers_ready
		and routes_ready
		and routes_navigable
		and landmarks_ready
		and collision_ready
	):
		print(
			"BLOCKOUT_SMOKE_PASS: scene=true HTerrain=true editable_data=true resolution=257 "
			+ "varied_relief=true ground_material=true pbr_continuity=true atmosphere=true "
			+ "rock_micro_details=true grass_patches=true water_feature=true "
			+ "ground_layers=true routes=3 max_grade=",
			snappedf(maximum_route_grade, 0.01),
			" at=", maximum_grade_location, " landmarks=5 heightmap_collision=true"
		)
		quit(0)
	else:
		push_error(
			(
				"BLOCKOUT_SMOKE_FAIL: terrain=%s editable=%s relief=%s material=%s layers=%s routes=%s "
				+ "pbr=%s atmosphere=%s rocks=%s rock_material=%s grass=%s grass_material=%s "
				+ "water=%s grade=%s(%s) landmarks=%s collision=%s"
			)
			% [terrain_ready, editable_heightmap, heights_vary, ground_material_ready,
				ground_layers_ready, routes_ready, pbr_continuity_ready, atmosphere_ready,
				rock_clusters_ready, rock_material_ready, grass_patches_ready,
				grass_material_ready, water_feature_ready, routes_navigable,
				snappedf(maximum_route_grade, 0.01), landmarks_ready, collision_ready]
		)
		quit(1)
