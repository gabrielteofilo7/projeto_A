extends Node3D

@onready var player: CharacterBody3D = $Guerreiro
@onready var vale_scene: Node3D = $ValeDasNascentes

@export var village_layout_enabled: bool = true
@export var village_center: Vector3 = Vector3(-10.0, 0.0, 8.0)
@export_range(0.5, 1.2, 0.05) var village_asset_scale: float = 0.8


func _ready() -> void:
	var player_height: float = vale_scene.call("get_height_at_world", -2.0, 0.0)
	player.global_position = Vector3(-2.0, player_height + 1.1, 0.0)
	if village_layout_enabled:
		_build_village_layout()


func _build_village_layout() -> void:
	var layout := Node3D.new()
	layout.name = "VillageLayout"
	add_child(layout)

	_add_village_asset(
		layout,
		"VillageSmithy",
		"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-city-smithy-d8883eff.glb",
		village_center + Vector3(-5.5, 0.0, 0.0),
		deg_to_rad(18.0),
		village_asset_scale,
		Vector3(3.2, 2.6, 3.2)
	)
	_add_village_asset(
		layout,
		"VillageMarket",
		"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-market-stall-5d9f093b.glb",
		village_center + Vector3(0.0, 0.0, -4.5),
		deg_to_rad(-28.0),
		village_asset_scale,
		Vector3(3.0, 2.3, 2.8)
	)
	_add_village_asset(
		layout,
		"VillageGuard",
		"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-city-guard-52abf67b.glb",
		village_center + Vector3(4.5, 0.0, 2.0),
		deg_to_rad(-72.0),
		village_asset_scale,
		Vector3(1.2, 2.2, 1.2)
	)

	var tree_positions := [
		village_center + Vector3(-5.5, 0.0, 5.5),
		village_center + Vector3(5.0, 0.0, -5.0),
		village_center + Vector3(6.5, 0.0, 6.0),
		village_center + Vector3(-6.0, 0.0, -5.5)
	]
	for tree_index in range(tree_positions.size()):
		_add_village_asset(
			layout,
			"VillageTree%d" % (tree_index + 1),
			"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-city-broadleaf-tree-0328372c.glb",
			tree_positions[tree_index],
			deg_to_rad(float(tree_index) * 37.0),
			village_asset_scale * 1.15,
			Vector3(0.9, 3.0, 0.9)
		)


func _add_village_asset(
	parent: Node3D,
	node_name: String,
	model_path: String,
	world_position: Vector3,
	y_rotation: float,
	scale: float,
	collision_size: Vector3
) -> void:
	var scene := load(model_path) as PackedScene
	if scene == null:
		push_error("Could not load village asset: %s" % model_path)
		return
	var model := scene.instantiate() as Node3D
	model.name = node_name
	model.rotation.y = y_rotation
	model.scale = Vector3.ONE * scale
	model.position = Vector3(
		world_position.x,
		vale_scene.call("get_height_at_world", world_position.x, world_position.z),
		world_position.z
	)
	parent.add_child(model)
	_add_village_collision(model, collision_size)


func _add_village_collision(model: Node3D, collision_size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "VillageCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = collision_size
	shape.shape = box
	shape.position.y = collision_size.y * 0.5
	body.add_child(shape)
	model.add_child(body)


func activate_skill(skill_number: int) -> bool:
	var target := _get_target_enemy()
	if target == null:
		return false
	match skill_number:
		1:
			return player.perform_basic_attack(target)
		2:
			var damaged := 0
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if enemy is CharacterBody3D and player.global_position.distance_to(enemy.global_position) <= 5.0:
					enemy.call("take_damage", 1)
					damaged += 1
			player.play_attack_animation()
			return damaged > 0
		3:
			if player.global_position.distance_to(target.global_position) > 3.2:
				return false
			target.call("take_damage", 2)
			player.play_attack_animation()
			return true
		4:
			player.restore_health(30)
			return true
		5:
			if player.global_position.distance_to(target.global_position) > 6.0:
				return false
			target.call("take_damage", 2)
			player.play_attack_animation()
			return true
	return false


func _get_target_enemy() -> CharacterBody3D:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is CharacterBody3D and not bool(enemy.get("is_defeated")):
			return enemy
	return null
