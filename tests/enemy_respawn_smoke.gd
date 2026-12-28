extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame

	var enemy := scene.get_node("Inimigo") as CharacterBody3D
	enemy.take_damage(999)
	var death_hides_and_drops: bool = (
		enemy.is_defeated
		and not enemy.is_in_group("enemies")
		and not enemy.visible
		and get_nodes_in_group("loot").size() == 1
	)

	await create_timer(8.2).timeout
	var respawn_restores: bool = (
		not enemy.is_defeated
		and enemy.hp == enemy.max_hp
		and enemy.is_in_group("enemies")
		and enemy.visible
	)

	if death_hides_and_drops and respawn_restores:
		print("ENEMY_RESPAWN_SMOKE_PASS: defeated=true loot=true respawn=true")
		quit(0)
	else:
		print("ENEMY_RESPAWN_SMOKE_FAIL: death=", death_hides_and_drops, " respawn=", respawn_restores)
		quit(1)
