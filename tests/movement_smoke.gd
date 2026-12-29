extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)

	await process_frame

	var guerreiro := scene.get_node("Guerreiro") as CharacterBody3D
	var start_position := guerreiro.global_position

	guerreiro.set_wasd_movement_enabled(false)
	Input.action_press("move_right")

	for frame in range(30):
		await physics_frame

	Input.action_release("move_right")
	var click_default_blocks_wasd := (
		guerreiro.global_position.distance_to(start_position) < 0.25
	)

	guerreiro.set_wasd_movement_enabled(true)

	Input.action_press("move_right")

	for frame in range(60):
		await physics_frame

	Input.action_release("move_right")

	var distance := guerreiro.global_position.distance_to(start_position)
	if click_default_blocks_wasd and distance > 3.0 and guerreiro.is_on_floor():
		print(
			"MOVEMENT_SMOKE_PASS: default_click=true wasd_option=true distance=",
			snappedf(distance, 0.01)
		)
		quit(0)
	else:
		print(
			"MOVEMENT_SMOKE_FAIL: default_click_blocks_wasd=",
			click_default_blocks_wasd,
			" distance=", snappedf(distance, 0.01)
		)
		quit(1)
