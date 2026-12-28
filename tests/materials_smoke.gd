extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame

	var ground := scene.get_node("Ground") as MeshInstance3D
	var ground_collision := scene.get_node("GroundCollision/CollisionShape3D") as CollisionShape3D
	var ground_material := ground.material_override as ShaderMaterial
	var detail_normal := ground_material.get_shader_parameter("detail_normal_map") as Texture2D
	var marker := scene.get_node("MarcadorVila") as MeshInstance3D
	var marker_material := marker.material_override as StandardMaterial3D
	var campfire := scene.get_node("AcampamentoDosViajantes")
	var stones: Array[MeshInstance3D] = []
	for child in campfire.get_children():
		if child is MeshInstance3D and child.name != "Chama":
			stones.append(child as MeshInstance3D)

	var terrain_material_ready := (
		ground_material.shader != null
		and detail_normal != null
		and float(ground_material.get_shader_parameter("roughness_min")) < 0.9
		and float(ground_material.get_shader_parameter("roughness_max")) > 0.9
	)
	var marker_material_ready := marker_material != null and marker_material.rim_enabled
	var stones_share_material := stones.size() == 5
	for stone in stones:
		stones_share_material = stones_share_material and stone.material_override == stones[0].material_override

	if (
		terrain_material_ready
		and marker_material_ready
		and stones_share_material
		and ground.mesh is ArrayMesh
		and ground_collision.shape is ConcavePolygonShape3D
	):
		print("MATERIALS_SMOKE_PASS: terrain_detail=true marker_rim=true shared_stones=true collision_preserved=true")
		quit(0)
	else:
		print(
			"MATERIALS_SMOKE_FAIL: terrain=", terrain_material_ready,
			" marker=", marker_material_ready,
			" stones=", stones.size(),
			" shared=", stones_share_material,
			" collision=", ground_collision.shape is ConcavePolygonShape3D
		)
		quit(1)
