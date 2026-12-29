extends CharacterBody3D

const ANIMATION_STATE_MACHINE = preload("res://scripts/animation_state_machine_helper.gd")

signal enemy_defeated(enemy_position: Vector3)
signal health_changed(current_hp: int, maximum_hp: int)

const AGGRO_RANGE := 7.5
const ATTACK_RANGE := 1.65
const LEASH_RANGE := 12.0
const ATTACK_COOLDOWN := 1.35
const ATTACK_DAMAGE := 7
const STRONG_ATTACK_DAMAGE := 12
const STRONG_ATTACK_TELEGRAPH_DELAY := 1.0
const STRONG_ATTACK_RADIUS := 2.2
const RESPAWN_DELAY := 8.0

@export_enum("Goblin", "Wolf", "Rat") var enemy_kind := "Wolf"

var display_name := "Lobo das Campinas"
var level := 1
var max_hp := 3
var hp := max_hp
var patrol_center: Vector3
var patrol_axis := Vector3.RIGHT
var patrol_radius := 2.5
var patrol_speed := 0.8
var patrol_direction := 1.0
var chase_speed := 2.2
var attack_cooldown_remaining := 0.0
var is_aggroed := false
var is_defeated := false
var attack_animation_remaining := 0.0
var movement_cycle_time := 0.0
var model_base_position := Vector3.ZERO
var leg_nodes: Array[Node3D] = []
var leg_base_rotations: Dictionary = {}
var player: CharacterBody3D
var model_node: Node3D
var animation_player: AnimationPlayer
var animation_tree: AnimationTree
var animation_playback: AnimationNodeStateMachinePlayback
var hit_flash_material: StandardMaterial3D
var hit_flash_tween: Tween
var strong_attack_counter := 0
var strong_attack_pending := false
var strong_attack_telegraph: MeshInstance3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	patrol_center = global_position
	player = get_parent().get_node_or_null("Guerreiro") as CharacterBody3D
	var model_name: String
	match enemy_kind:
		"Goblin":
			display_name = "Goblin Saqueador"
			model_name = "fantasy-mmo-city-and-townsfolk-goblin-scavenger-35af904a.glb"
		"Rat":
			display_name = "Rato da Campina"
			max_hp = 2
			hp = max_hp
			chase_speed = 2.8
			model_name = "fantasy-mmo-city-and-townsfolk-giant-sewer-rat-6c583512.glb"
		_:
			model_name = "fantasy-mmo-city-and-townsfolk-city-wolf-571ed42b.glb"

	var model_scene := load("res://assets/models_converted/" + model_name) as PackedScene
	if model_scene:
		var model := model_scene.instantiate()
		model.name = "ModeloInimigo"
		model.scale = Vector3.ONE * 1.0
		add_child(model)
		model_node = model
		model_base_position = model.position
		_collect_leg_nodes(model)
		animation_player = _find_animation_player(model)
		var movement_prefix := "tail-wag"
		if enemy_kind == "Goblin":
			movement_prefix = "arm-swing"
		_setup_animation_tree(movement_prefix, PackedStringArray(["weapon-raise", "attack", "bite"]))
		_setup_hit_flash(model)
		_play_model_animation("idle")
		var placeholder := get_node_or_null("MeshInstance3D")
		if placeholder:
			placeholder.visible = false


func _physics_process(delta: float) -> void:
	if not is_inside_tree() or is_defeated:
		return
	attack_cooldown_remaining = maxf(0.0, attack_cooldown_remaining - delta)
	attack_animation_remaining = maxf(0.0, attack_animation_remaining - delta)

	var player_distance := INF
	if is_instance_valid(player) and player.hp > 0:
		player_distance = global_position.distance_to(player.global_position)
		if player_distance <= AGGRO_RANGE or (is_aggroed and player_distance <= LEASH_RANGE):
			is_aggroed = true
		elif player_distance > LEASH_RANGE:
			is_aggroed = false
	elif is_instance_valid(player):
		is_aggroed = false

	if is_aggroed and is_instance_valid(player):
		var direction := player.global_position - global_position
		direction.y = 0.0
		if player_distance > ATTACK_RANGE:
			velocity = direction.normalized() * chase_speed
		else:
			velocity = Vector3.ZERO
			if attack_cooldown_remaining <= 0.0:
				_play_model_animation("weapon-raise")
				attack_animation_remaining = 0.3
				attack_cooldown_remaining = ATTACK_COOLDOWN
				_perform_attack()
	else:
		var offset := global_position - patrol_center
		var axis_offset := offset.dot(patrol_axis)
		if absf(axis_offset) >= patrol_radius:
			patrol_direction *= -1.0
		velocity = patrol_axis * patrol_speed * patrol_direction
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	move_and_slide()

	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	if model_node and horizontal_velocity.length_squared() > 0.01:
		movement_cycle_time += delta * 8.0
		model_node.look_at(global_position + horizontal_velocity.normalized(), Vector3.UP)
		model_node.position.y = model_base_position.y + absf(sin(movement_cycle_time)) * 0.055
		_update_leg_movement(movement_cycle_time)
		var movement_animation := "tail-wag"
		if enemy_kind == "Goblin":
			movement_animation = "arm-swing"
		_play_model_animation(movement_animation)
	elif model_node:
		movement_cycle_time = 0.0
		model_node.position = model_base_position
		_reset_leg_movement()
		if attack_animation_remaining <= 0.0:
			_play_model_animation("idle")


func _collect_leg_nodes(root: Node) -> void:
	leg_nodes.clear()
	leg_base_rotations.clear()
	for node in root.find_children("*", "", true, false):
		if node is Node3D:
			var node_name: String = node.name.to_lower()
			if "leg" in node_name or "paw" in node_name or "thigh" in node_name:
				leg_nodes.append(node)
				leg_base_rotations[node.get_instance_id()] = node.rotation


func _update_leg_movement(cycle_time: float) -> void:
	for index in range(leg_nodes.size()):
		var leg_node := leg_nodes[index]
		var base_rotation: Vector3 = leg_base_rotations.get(leg_node.get_instance_id(), Vector3.ZERO)
		var side_sign := 1.0 if index % 2 == 0 else -1.0
		leg_node.rotation = base_rotation
		leg_node.rotate_x(sin(cycle_time) * side_sign * 0.22)


func _reset_leg_movement() -> void:
	for leg_node in leg_nodes:
		var base_rotation: Vector3 = leg_base_rotations.get(leg_node.get_instance_id(), Vector3.ZERO)
		leg_node.rotation = base_rotation


func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
	_play_hit_flash()
	health_changed.emit(hp, max_hp)
	print("ENEMY_HIT: hp=", hp)

	if hp <= 0:
		is_defeated = true
		is_aggroed = false
		remove_from_group("enemies")
		collision_layer = 0
		hide()
		set_physics_process(false)
		_spawn_temporary_loot()
		print("ENEMY_DEFEATED")
		enemy_defeated.emit(global_position)
		_respawn_after_delay()
	elif is_instance_valid(player):
		is_aggroed = true


func _perform_attack() -> void:
	if enemy_kind != "Goblin":
		player.take_damage(ATTACK_DAMAGE)
		return
	strong_attack_counter += 1
	if strong_attack_counter % 3 == 0:
		_start_strong_attack()
	else:
		player.take_damage(ATTACK_DAMAGE)


func _start_strong_attack() -> void:
	if strong_attack_pending or not is_instance_valid(player):
		return
	strong_attack_pending = true
	var impact_position := player.global_position
	_spawn_strong_attack_telegraph(impact_position)
	get_tree().create_timer(STRONG_ATTACK_TELEGRAPH_DELAY).timeout.connect(
		func(): _resolve_strong_attack(impact_position)
	)


func _spawn_strong_attack_telegraph(impact_position: Vector3) -> void:
	var telegraph := MeshInstance3D.new()
	telegraph.name = "StrongAttackTelegraph"
	telegraph.add_to_group("strong_attack_telegraphs")
	var telegraph_mesh := CylinderMesh.new()
	telegraph_mesh.top_radius = STRONG_ATTACK_RADIUS
	telegraph_mesh.bottom_radius = STRONG_ATTACK_RADIUS
	telegraph_mesh.height = 0.035
	telegraph.mesh = telegraph_mesh
	var telegraph_material := StandardMaterial3D.new()
	telegraph_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	telegraph_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	telegraph_material.albedo_color = Color(0.95, 0.08, 0.04, 0.58)
	telegraph_material.emission_enabled = true
	telegraph_material.emission = Color(1.0, 0.03, 0.01)
	telegraph_material.emission_energy_multiplier = 1.2
	telegraph.material_override = telegraph_material
	get_parent().add_child(telegraph)
	telegraph.global_position = Vector3(
		impact_position.x,
		impact_position.y - 0.95,
		impact_position.z
	)
	strong_attack_telegraph = telegraph


func _resolve_strong_attack(impact_position: Vector3) -> void:
	if is_instance_valid(strong_attack_telegraph):
		strong_attack_telegraph.queue_free()
	strong_attack_telegraph = null
	strong_attack_pending = false
	if not is_instance_valid(player) or is_defeated:
		return
	if player.global_position.distance_to(impact_position) <= STRONG_ATTACK_RADIUS:
		player.take_damage(STRONG_ATTACK_DAMAGE)


func _respawn_after_delay() -> void:
	await get_tree().create_timer(RESPAWN_DELAY).timeout
	if not is_inside_tree():
		return
	global_position = patrol_center
	velocity = Vector3.ZERO
	hp = max_hp
	attack_cooldown_remaining = 0.0
	is_aggroed = false
	is_defeated = false
	show()
	collision_layer = 2
	collision_mask = 1
	add_to_group("enemies")
	set_physics_process(true)
	health_changed.emit(hp, max_hp)


func _find_animation_player(root: Node) -> AnimationPlayer:
	for child in root.find_children("*", "AnimationPlayer", true, false):
		if child is AnimationPlayer:
			return child
	return null


func _setup_animation_tree(movement_prefix: String, attack_prefixes: PackedStringArray) -> void:
	if animation_player == null:
		return
	animation_tree = AnimationTree.new()
	animation_tree.name = "AnimationTree"
	add_child(animation_tree)
	animation_playback = ANIMATION_STATE_MACHINE.configure(
		animation_tree,
		animation_player,
		movement_prefix,
		attack_prefixes
	)
	if animation_playback == null:
		animation_tree.queue_free()
		animation_tree = null


func _setup_hit_flash(model: Node3D) -> void:
	hit_flash_material = StandardMaterial3D.new()
	hit_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hit_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hit_flash_material.albedo_color = Color(1.0, 0.18, 0.08, 0.0)
	hit_flash_material.emission_enabled = true
	hit_flash_material.emission = Color(1.0, 0.08, 0.02)
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		mesh_instance.material_overlay = hit_flash_material


func _play_hit_flash() -> void:
	if hit_flash_material == null:
		return
	if hit_flash_tween != null and hit_flash_tween.is_running():
		hit_flash_tween.kill()
	hit_flash_material.albedo_color = Color(1.0, 0.18, 0.08, 0.72)
	hit_flash_tween = create_tween()
	hit_flash_tween.tween_interval(0.06)
	hit_flash_tween.tween_property(hit_flash_material, "albedo_color:a", 0.0, 0.18)


func _play_model_animation(animation_name: String) -> void:
	if animation_player == null:
		return
	var resolved_name := _resolve_animation_name(animation_name)
	if animation_playback != null and animation_tree != null:
		var state_machine := animation_tree.tree_root as AnimationNodeStateMachine
		var state_name := "Idle"
		if animation_name == "arm-swing" or animation_name == "tail-wag":
			state_name = "Move"
		elif animation_name == "weapon-raise" or animation_name == "attack" or animation_name == "bite":
			state_name = "Attack"
		if state_machine != null and state_machine.has_node(state_name):
			if state_name == "Attack" and animation_playback.get_current_node() == "Attack":
				animation_playback.start("Attack", true)
			else:
				animation_playback.travel(state_name)
			return
	if resolved_name != "" and animation_player.current_animation != resolved_name:
		animation_player.play(resolved_name)


func _resolve_animation_name(animation_name: String) -> String:
	if animation_player.has_animation(animation_name):
		return animation_name
	for available_name in animation_player.get_animation_list():
		if available_name.to_lower().begins_with(animation_name.to_lower()):
			return available_name
	return ""


func _spawn_temporary_loot() -> void:
	var loot := MeshInstance3D.new()
	loot.name = "Fragmento_%d" % get_instance_id()
	loot.add_to_group("loot")
	loot.position = global_position

	var mesh := SphereMesh.new()
	mesh.radius = 0.2
	mesh.height = 0.4
	loot.mesh = mesh

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.9, 0.75, 0.2)
	loot.material_override = material

	get_parent().add_child(loot)
