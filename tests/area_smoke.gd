extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)

	await process_frame

	var first_enemy: CharacterBody3D = scene.get_node("Inimigo") as CharacterBody3D
	var second_enemy: CharacterBody3D = scene.get_node("InimigoPatrulha") as CharacterBody3D
	var marker: MeshInstance3D = scene.get_node("MarcadorVila") as MeshInstance3D

	var first_start := first_enemy.global_position
	var second_start := second_enemy.global_position

	for frame in range(60):
		await physics_frame

	var first_moved := first_enemy.global_position.distance_to(first_start) > 0.1
	var second_moved := second_enemy.global_position.distance_to(second_start) > 0.1

	if first_moved and second_moved and is_instance_valid(marker):
		print("AREA_SMOKE_PASS: patrol_1=true patrol_2=true village_marker=true")
		quit(0)
	else:
		print("AREA_SMOKE_FAIL: patrol_1=", first_moved, " patrol_2=", second_moved)
		quit(1)
