extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	for frame in range(120):
		await physics_frame

	var player := scene.get_node("Guerreiro") as CharacterBody3D
	var ground := scene.get_node("Ground") as MeshInstance3D
	var collision := scene.get_node("GroundCollision/CollisionShape3D") as CollisionShape3D
	var enemies: Array = get_nodes_in_group("enemies")
	var terrain_min := INF
	var terrain_max := -INF
	for sample_index in range(25):
		var coordinate := -16.0 + sample_index * 1.3
		var height: float = scene.call("_terrain_height_at", coordinate, -coordinate * 0.35)
		terrain_min = minf(terrain_min, height)
		terrain_max = maxf(terrain_max, height)

	var terrain_ready := ground.mesh is ArrayMesh and collision.shape is ConcavePolygonShape3D
	var terrain_varies := terrain_max - terrain_min > 0.2
	var trail_flat: bool = absf(float(scene.call("_terrain_height_at", 0.0, 0.0))) < 0.001
	var landmarks_ready := (
		scene.has_node("GuardaDaVila")
		and scene.has_node("AcampamentoDosViajantes")
		and scene.get_children().filter(func(child): return child.name.begins_with("ArvoreCampina")).size() == 8
	)
	var three_enemy_types: bool = (
		enemies.size() == 3
		and scene.get_node("Inimigo").display_name == "Goblin Saqueador"
		and scene.get_node("InimigoPatrulha").display_name == "Lobo das Campinas"
		and scene.get_node("InimigoRato").display_name == "Rato da Campina"
	)
	var enemies_aggro: bool = bool(scene.get_node("Inimigo").get("is_aggroed")) and player.hp < player.max_hp
	var player_grounded := player.is_on_floor()

	player.take_damage(999)
	var defeat_triggers_respawn: bool = player.is_dead and player.hp == 0
	await create_timer(3.2).timeout
	var respawn_works: bool = (
		not player.is_dead
		and player.hp == player.max_hp
		and Vector2(player.global_position.x, player.global_position.z).length() < 0.5
	)

	if terrain_ready and terrain_varies and trail_flat and landmarks_ready \
		and three_enemy_types and enemies_aggro and player_grounded \
		and defeat_triggers_respawn and respawn_works:
		print("WORLD_SMOKE_PASS: terrain=true trail=true landmarks=true enemy_types=3 aggro=true grounded=true respawn=true")
		quit(0)
	else:
		print(
			"WORLD_SMOKE_FAIL: terrain=", terrain_ready,
			" varied=", terrain_varies,
			" trail=", trail_flat,
			" landmarks=", landmarks_ready,
			" enemy_types=", three_enemy_types,
			" aggro=", enemies_aggro,
			" grounded=", player_grounded,
			" death=", defeat_triggers_respawn,
			" respawn=", respawn_works,
			" hp=", player.hp,
			" terrain_range=", terrain_max - terrain_min
		)
		quit(1)
