extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame

	var player := scene.get_node("Guerreiro") as CharacterBody3D
	var scenery_paths: Array[String] = [
		"ArvoreCampina1",
		"ArvoreCampina2",
		"ArvoreCampina3",
		"ArvoreCampina4",
		"ArvoreCampina5",
		"ArvoreCampina6",
		"ArvoreCampina7",
		"ArvoreCampina8",
		"SmithyTemporario",
		"MercadoTemporario",
		"AcampamentoDosViajantes"
	]
	var scenery_ready := true
	var scenery_blocked := true
	var failed_paths: Array[String] = []

	for path in scenery_paths:
		var prop := scene.get_node_or_null(path) as Node3D
		if prop == null:
			scenery_ready = false
			scenery_blocked = false
			failed_paths.append(path + ":missing")
			continue

		var body := prop.get_node_or_null("SceneryCollision") as StaticBody3D
		var shape := body.get_node_or_null("CollisionShape3D") as CollisionShape3D if body else null
		if shape == null or shape.shape == null or body.collision_layer != 1:
			scenery_ready = false
			scenery_blocked = false
			failed_paths.append(path + ":missing_collision")
			continue

		if not _player_blocked_by(player, prop, shape):
			scenery_blocked = false
			failed_paths.append(path + ":not_blocking")

	var enemy := scene.get_node("Inimigo") as CharacterBody3D
	var actor_collision_unchanged := (
		(player.collision_mask & enemy.collision_layer) == 0
		and (enemy.collision_mask & player.collision_layer) == 0
	)

	if scenery_ready and scenery_blocked and actor_collision_unchanged:
		print("SCENERY_COLLISION_SMOKE_PASS: props=11 blocked=true actor_collision_unchanged=true")
		quit(0)
	else:
		print(
			"SCENERY_COLLISION_SMOKE_FAIL: props_ready=", scenery_ready,
			" blocked=", scenery_blocked,
			" actors_unchanged=", actor_collision_unchanged,
			" failures=", failed_paths
		)
		quit(1)


func _player_blocked_by(player: CharacterBody3D, prop: Node3D, shape: CollisionShape3D) -> bool:
	var probe := player.global_transform
	var motion := Vector3.ZERO
	if prop.name.begins_with("ArvoreCampina"):
		probe.origin = prop.global_position + Vector3(-1.0, 1.0, 0.0)
		motion = Vector3(2.0, 0.0, 0.0)
	elif prop.name == "AcampamentoDosViajantes":
		probe.origin = prop.global_position + Vector3(-1.0, 1.0, 0.0)
		motion = Vector3(2.0, 0.0, 0.0)
	else:
		var box := shape.shape as BoxShape3D
		if box == null:
			return false
		probe.origin = Vector3(
			shape.global_position.x - box.size.x * 0.5 - 1.0,
			shape.global_position.y,
			shape.global_position.z
		)
		motion = Vector3(box.size.x + 2.0, 0.0, 0.0)
	return player.test_move(probe, motion)
