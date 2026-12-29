extends CharacterBody3D

const ANIMATION_STATE_MACHINE = preload("res://scripts/animation_state_machine_helper.gd")

signal stats_changed
signal defeated
signal respawned

const SPEED := 5.0
const GRAVITY := 20.0
const ATTACK_COOLDOWN := 0.35
const ATTACK_RANGE := 3.2
const ATTACK_DAMAGE := 1

@export_file("*.glb") var model_scene_path := \
	"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-forest-ranger-ea5698b1.glb"
@export var wasd_movement_enabled := false

var attack_cooldown_remaining := 0.0
var max_hp := 100
var hp := 100
var max_resource := 100.0
var resource := 100.0
var is_dead := false
var spawn_position := Vector3.ZERO
var movement_target: Vector3
var has_movement_target := false
var model_node: Node3D
var animation_player: AnimationPlayer
var animation_tree: AnimationTree
var animation_playback: AnimationNodeStateMachinePlayback
var hit_flash_material: StandardMaterial3D
var hit_flash_tween: Tween
var leg_nodes: Array[Node3D] = []
var leg_base_rotations: Dictionary = {}
var movement_cycle_time := 0.0
var attack_animation_remaining := 0.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	spawn_position = global_position
	var ranger_scene := load(model_scene_path) as PackedScene
	if ranger_scene:
		var ranger := ranger_scene.instantiate()
		ranger.name = "ModeloGuerreiro"
		ranger.scale = Vector3.ONE * 0.9
		add_child(ranger)
		model_node = ranger
		model_node.rotation.y = PI
		_collect_leg_nodes(ranger)
		animation_player = _find_animation_player(ranger)
		_setup_animation_tree("arm-swing", PackedStringArray(["weapon-raise", "attack"]))
		_setup_hit_flash(ranger)
		_play_model_animation("idle")
		var placeholder := get_node_or_null("MeshInstance3D")
		if placeholder:
			placeholder.visible = false


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	attack_cooldown_remaining = max(0.0, attack_cooldown_remaining - delta)
	attack_animation_remaining = maxf(0.0, attack_animation_remaining - delta)
	resource = min(max_resource, resource + delta * 2.0)

	var input_vector := Vector2.ZERO
	if wasd_movement_enabled:
		input_vector = Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
		)

	if input_vector.length() > 1.0:
		input_vector = input_vector.normalized()

	if input_vector.length() > 0.0:
		has_movement_target = false
		velocity.x = input_vector.x * SPEED
		velocity.z = input_vector.y * SPEED
	elif has_movement_target:
		var target_flat := Vector3(movement_target.x, global_position.y, movement_target.z)
		var to_target := target_flat - global_position
		if to_target.length() <= 0.35:
			has_movement_target = false
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			var direction := to_target.normalized()
			velocity.x = direction.x * SPEED
			velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0.0, SPEED * delta * 8.0)
		velocity.z = move_toward(velocity.z, 0.0, SPEED * delta * 8.0)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	move_and_slide()

	_update_movement_animation(delta)

func _update_movement_animation(delta: float) -> void:
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	if horizontal_velocity.length() > 0.15:
		movement_cycle_time += delta * 7.0
		var target_position := global_position + horizontal_velocity.normalized()
		if model_node:
			model_node.look_at(target_position, Vector3.UP)
			model_node.rotate_y(PI)
		if attack_animation_remaining <= 0.0:
			_play_model_animation("arm-swing")
		_update_leg_movement(movement_cycle_time)
		if model_node:
			model_node.position.y = abs(sin(movement_cycle_time)) * 0.035
	else:
		movement_cycle_time = 0.0
		if attack_animation_remaining > 0.0:
			_reset_leg_movement()
			if model_node:
				model_node.position.y = 0.0
			return
		_play_model_animation("idle")
		_reset_leg_movement()
		if model_node:
			model_node.position.y = 0.0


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
		if animation_name == "arm-swing":
			state_name = "Move"
		elif animation_name == "weapon-raise" or animation_name == "attack":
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


func _collect_leg_nodes(root: Node) -> void:
	leg_nodes.clear()
	leg_base_rotations.clear()
	for node in root.find_children("*", "", true, false):
		if node is Node3D:
			var node_name: String = node.name.to_lower()
			if "thigh" in node_name or "shin" in node_name or "boot" in node_name:
				leg_nodes.append(node)
				leg_base_rotations[node.get_instance_id()] = node.rotation


func _update_leg_movement(cycle_time: float) -> void:
	for leg_node in leg_nodes:
		var node_name: String = leg_node.name.to_lower()
		var side_sign := 1.0
		if "-r" in node_name or "_r" in node_name or "right" in node_name:
			side_sign = -1.0
		var base_rotation: Vector3 = leg_base_rotations.get(leg_node.get_instance_id(), Vector3.ZERO)
		var swing := sin(cycle_time) * side_sign * 0.28
		leg_node.rotation = base_rotation
		leg_node.rotate_x(swing)


func _reset_leg_movement() -> void:
	for leg_node in leg_nodes:
		var base_rotation: Vector3 = leg_base_rotations.get(leg_node.get_instance_id(), Vector3.ZERO)
		leg_node.rotation = base_rotation


func move_to_world_point(world_position: Vector3) -> void:
	movement_target = world_position
	has_movement_target = true


func set_wasd_movement_enabled(enabled: bool) -> void:
	wasd_movement_enabled = enabled
	if not enabled:
		return
	has_movement_target = false


func perform_basic_attack(target: Node3D = null) -> bool:
	if attack_cooldown_remaining > 0.0:
		return false
	if not is_instance_valid(target) or not target.is_in_group("enemies"):
		return false
	if global_position.distance_to(target.global_position) > ATTACK_RANGE:
		return false

	attack_cooldown_remaining = ATTACK_COOLDOWN
	play_attack_animation()
	print("ATTACK: basic strike")
	target.call("take_damage", ATTACK_DAMAGE)
	return true


func play_attack_animation() -> void:
	attack_animation_remaining = 0.3
	if animation_player != null:
		var attack_animation := _resolve_animation_name("weapon-raise")
		if not attack_animation.is_empty():
			attack_animation_remaining = maxf(
				attack_animation_remaining,
				animation_player.get_animation(attack_animation).length
			)
	_play_model_animation("weapon-raise")


func spend_resource(amount: float) -> bool:
	if resource < amount:
		return false
	resource -= amount
	stats_changed.emit()
	return true


func restore_health(amount: int) -> int:
	var previous_hp := hp
	hp = mini(max_hp, hp + amount)
	stats_changed.emit()
	return hp - previous_hp


func take_damage(amount: int) -> void:
	if is_dead:
		return
	hp = maxi(0, hp - amount)
	_play_hit_flash()
	stats_changed.emit()
	if hp == 0:
		is_dead = true
		has_movement_target = false
		velocity = Vector3.ZERO
		defeated.emit()
		_respawn_after_delay()


func _respawn_after_delay() -> void:
	await get_tree().create_timer(3.0).timeout
	if not is_inside_tree():
		return
	global_position = spawn_position
	hp = max_hp
	resource = max_resource
	is_dead = false
	stats_changed.emit()
	respawned.emit()
