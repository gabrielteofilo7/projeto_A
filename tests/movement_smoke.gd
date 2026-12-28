extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)

	await process_frame

	var guerreiro := scene.get_node("Guerreiro") as CharacterBody3D
	var start_position := guerreiro.global_position

	Input.action_press("move_right")

	for frame in range(60):
		await physics_frame

	Input.action_release("move_right")

	var distance := guerreiro.global_position.distance_to(start_position)
	if distance > 3.0 and guerreiro.is_on_floor():
		print("MOVEMENT_SMOKE_PASS: distance=", snappedf(distance, 0.01))
		quit(0)
	else:
		print("MOVEMENT_SMOKE_FAIL: distance=", snappedf(distance, 0.01))
		quit(1)
