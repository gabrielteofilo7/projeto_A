extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)

	await process_frame

	var enemy: CharacterBody3D = scene.get_node("Inimigo") as CharacterBody3D
	var player := scene.get_node("Guerreiro") as CharacterBody3D
	var initial_hp: int = enemy.hp
	var player_hp_before: int = player.hp
	var original_player_position := player.global_position
	enemy.call("_start_strong_attack")
	var telegraph_visible := get_nodes_in_group("strong_attack_telegraphs").size() > 0
	player.global_position = original_player_position + Vector3(5.0, 0.0, 0.0)
	await create_timer(1.2).timeout
	var escaped_telegraph: bool = player.hp == player_hp_before
	player.global_position = original_player_position
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.position = Vector2(100.0, 100.0)

	for attack_number in range(3):
		click.pressed = true
		scene.call("_unhandled_input", click)
		click.pressed = false
		scene.call("_unhandled_input", click)
		await physics_frame

		if attack_number < 2:
			await create_timer(0.4).timeout

	await physics_frame

	var defeated: bool = enemy.hp == 0 and enemy.is_defeated and not enemy.is_in_group("enemies")
	var loot := get_nodes_in_group("loot").size() > 0

	if initial_hp == 3 and defeated and loot and telegraph_visible and escaped_telegraph:
		print("COMBAT_SMOKE_PASS: hp=3, hits=3, loot=present, telegraph=visible, escape=true")
		quit(0)
	else:
		print(
			"COMBAT_SMOKE_FAIL: initial_hp=", initial_hp,
			" defeated=", defeated,
			" telegraph=", telegraph_visible,
			" escaped=", escaped_telegraph
		)
		quit(1)
