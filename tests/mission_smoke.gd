extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)

	await process_frame

	var player: CharacterBody3D = scene.get_node("Guerreiro") as CharacterBody3D
	var enemy: CharacterBody3D = scene.get_node("Inimigo") as CharacterBody3D
	var guard: Node3D = scene.get_node("GuardaDaVila") as Node3D
	var interaction_key := InputEventKey.new()
	interaction_key.keycode = KEY_E
	interaction_key.pressed = true

	player.global_position = guard.global_position
	for frame in range(3):
		await physics_frame
	var prompt_visible: bool = scene.get_node("GameHUD/HUDRoot/InteractionPrompt").visible
	scene.call("_unhandled_input", interaction_key)
	var accepted: bool = bool(scene.get("quest_started"))
	enemy.take_damage(3)
	await physics_frame

	var loot: MeshInstance3D = get_nodes_in_group("loot")[0] as MeshInstance3D
	player.global_position = loot.global_position
	for frame in range(3):
		await process_frame

	player.global_position = guard.global_position
	for frame in range(3):
		await process_frame
	var ready_to_turn_in: bool = bool(scene.get("mission_ready_to_turn_in"))
	scene.call("_unhandled_input", interaction_key)

	var main_script: Node3D = scene as Node3D
	var complete: bool = bool(main_script.get("mission_complete"))
	var inventory: Array = main_script.get("inventory_items")
	var item_count: int = inventory.size()
	var xp: int = main_script.get("xp")
	var inventory_text: String = scene.get_node("GameHUD/HUDRoot/InventoryPanel/InventoryContents/InventoryItems").text

	if prompt_visible and accepted and ready_to_turn_in and complete and item_count >= 1 and xp >= 35 and "Fragmento da Campina" in inventory_text:
		print("MISSION_SMOKE_PASS: prompt=true accepted=true complete=true item=", item_count, " xp=", xp)
		quit(0)
	else:
		print("MISSION_SMOKE_FAIL: accepted=", accepted, " ready=", ready_to_turn_in, " complete=", complete, " item=", item_count, " xp=", xp)
		quit(1)
