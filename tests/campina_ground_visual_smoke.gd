extends SceneTree


func _init() -> void:
	var scene_a := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var scene_b := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene_a)
	root.add_child(scene_b)
	await process_frame

	var ground := scene_a.get_node("Ground") as MeshInstance3D
	var material := ground.material_override as ShaderMaterial
	var environment := (scene_a.get_node("WorldEnvironment") as WorldEnvironment).environment
	var light := scene_a.get_node("DirectionalLight3D") as DirectionalLight3D
	var flowers := scene_a.get_node("GroundFlowers") as MeshInstance3D
	var stones := scene_a.get_node("GroundStones") as MeshInstance3D
	var flower_material := flowers.material_override as StandardMaterial3D
	var stone_material := stones.material_override as StandardMaterial3D
	var flower_vertices: PackedVector3Array = flowers.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var stone_vertices: PackedVector3Array = stones.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]

	var grass_shadow: Vector3 = material.get_shader_parameter("grass_shadow_color")
	var grass_sunlit: Vector3 = material.get_shader_parameter("grass_sunlit_color")
	var grass_bloom: Vector3 = material.get_shader_parameter("grass_bloom_color")
	var dirt_sunlit: Vector3 = material.get_shader_parameter("dirt_sunlit_color")
	var path_half_width: float = material.get_shader_parameter("path_half_width")
	var path_edge_width: float = material.get_shader_parameter("path_edge_width")
	var grass_is_bright_and_varied := (
		grass_sunlit.y > 0.4
		and grass_bloom.y - grass_shadow.y > 0.2
		and grass_bloom.x > grass_sunlit.x
	)
	var path_is_legible := (
		dirt_sunlit.x > grass_sunlit.x * 1.3
		and path_half_width >= 1.8
		and path_edge_width >= 0.7
	)
	var atmosphere_is_neutral := (
		environment.fog_enabled
		and environment.fog_light_color.b <= environment.fog_light_color.r
		and environment.fog_density <= 0.002
		and environment.fog_depth_begin >= 20.0
		and environment.ambient_light_energy >= 0.6
	)
	var shadows_are_softened := light.shadow_enabled and light.light_angular_distance >= 1.0
	var decoration_counts_are_lightweight := (
		flowers.mesh is ArrayMesh
		and stones.mesh is ArrayMesh
		and flower_material.vertex_color_use_as_albedo
		and stone_material.vertex_color_use_as_albedo
		and flower_vertices.size() == 624
		and stone_vertices.size() == 288
	)
	var decorations_have_no_collisions := (
		flowers.find_children("*", "CollisionObject3D", true, false).is_empty()
		and stones.find_children("*", "CollisionObject3D", true, false).is_empty()
	)
	var decorations_are_off_route := _vertices_are_off_route_and_play_areas(
		flower_vertices,
		stone_vertices
	)
	var decorations_are_deterministic := _meshes_match(
		flowers.mesh,
		stones.mesh,
		scene_b.get_node("GroundFlowers").mesh,
		scene_b.get_node("GroundStones").mesh
	)
	var ground_collision_preserved := (
		scene_a.get_node("GroundCollision/CollisionShape3D").shape is ConcavePolygonShape3D
	)

	if (
		grass_is_bright_and_varied
		and path_is_legible
		and atmosphere_is_neutral
		and shadows_are_softened
		and decoration_counts_are_lightweight
		and decorations_have_no_collisions
		and decorations_are_off_route
		and decorations_are_deterministic
		and ground_collision_preserved
	):
		print(
			"CAMPINA_GROUND_VISUAL_SMOKE_PASS: grass=true path=true atmosphere=true "
			+ "soft_shadows=true deterministic_decoration=true collisions_unchanged=true"
		)
		quit(0)
	else:
		print(
			"CAMPINA_GROUND_VISUAL_SMOKE_FAIL: grass=", grass_is_bright_and_varied,
			" path=", path_is_legible,
			" atmosphere=", atmosphere_is_neutral,
			" shadows=", shadows_are_softened,
			" counts=", decoration_counts_are_lightweight,
			" no_decoration_collisions=", decorations_have_no_collisions,
			" safe_positions=", decorations_are_off_route,
			" deterministic=", decorations_are_deterministic,
			" ground_collision=", ground_collision_preserved
		)
		quit(1)


func _vertices_are_off_route_and_play_areas(
	flowers: PackedVector3Array,
	stones: PackedVector3Array
) -> bool:
	var protected_positions: Array[Vector2] = [
		Vector2.ZERO,
		Vector2(0.0, -3.0),
		Vector2(6.0, 4.0),
		Vector2(-6.0, 6.0),
		Vector2(8.0, 10.0),
		Vector2(-8.0, -10.0),
		Vector2(-14.0, -8.0),
		Vector2(-11.0, -12.0)
	]
	for vertices in [flowers, stones]:
		for position in vertices:
			if absf(position.x - position.z) < 5.0:
				return false
			for protected_position in protected_positions:
				if Vector2(position.x, position.z).distance_to(protected_position) < 3.0:
					return false
	return true


func _meshes_match(
	first_flowers: Mesh,
	first_stones: Mesh,
	second_flowers: Mesh,
	second_stones: Mesh
) -> bool:
	for meshes in [
		[first_flowers, second_flowers],
		[first_stones, second_stones]
	]:
		var first := meshes[0] as Mesh
		var second := meshes[1] as Mesh
		var first_vertices: PackedVector3Array = first.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var second_vertices: PackedVector3Array = second.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		if first_vertices.size() != second_vertices.size():
			return false
		for vertex_index in range(first_vertices.size()):
			if not first_vertices[vertex_index].is_equal_approx(second_vertices[vertex_index]):
				return false
	return true
