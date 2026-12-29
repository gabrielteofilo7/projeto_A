extends Node3D

@onready var camera: Camera3D = $Camera3D
@onready var guerreiro: CharacterBody3D = $Guerreiro
@onready var player_name_label: Label3D = $Guerreiro/PlayerNameLabel

const CAMERA_ROTATION_SENSITIVITY := 0.005
const MOUSE_DRAG_THRESHOLD := 5.0
const CAMERA_TARGET_HEIGHT := 0.8
const CAMERA_DISTANCE_STAGES := [7.5, 10.5, 14.5]
const SKILL_COOLDOWNS := [1.8, 5.0, 8.0, 12.0, 8.0]
const SKILL_RESOURCE_COSTS := [0.0, 18.0, 25.0, 20.0, 15.0]
const TERRAIN_HALF_SIZE := 20.0
const TERRAIN_RESOLUTION := 64
const CAMPFIRE_STONE_MATERIAL = preload("res://resources/materials/campfire_stone_material.tres")
const GROUND_FLOWER_POSITIONS: Array[Vector2] = [
	Vector2(4.0, -10.0),
	Vector2(8.0, -6.0),
	Vector2(12.0, -9.0),
	Vector2(3.0, -15.0),
	Vector2(-4.0, 10.0),
	Vector2(-9.0, 4.0),
	Vector2(-11.0, 8.0),
	Vector2(-3.0, 16.0)
]
const GROUND_STONE_POSITIONS: Array[Vector2] = [
	Vector2(5.0, -13.0),
	Vector2(13.0, -4.0),
	Vector2(-4.0, 14.0),
	Vector2(-12.0, 4.0),
	Vector2(-5.0, 17.0),
	Vector2(14.0, 3.0),
	Vector2(-14.0, 2.0),
	Vector2(2.0, -18.0)
]

@export_range(7.0, 20.0, 0.1) var camera_distance := 14.5
@export_range(10.0, 65.0, 1.0) var camera_pitch_degrees := 35.0
@export var wasd_movement_enabled := false

var auto_basic_attack_enabled := true
var camera_yaw := 0.0
var camera_pitch := 0.0
var camera_distance_stage := 2
var right_mouse_pressed := false
var right_mouse_dragged := false
var right_mouse_press_position := Vector2.ZERO
var hud: CanvasLayer
var selected_target: Node3D
var selected_target_ring: MeshInstance3D
var skill_cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var enemies_defeated := 0
var quest_enemies_defeated := 0
var quest_fragments_collected := 0
var inventory_items: Array[String] = []
var xp := 0
var xp_to_next_level := 100
var player_level := 1
var quest_started := false
var mission_ready_to_turn_in := false
var mission_complete := false
var near_guard := false
var terrain_noise := FastNoiseLite.new()
var attack_decal_texture: Texture2D


func _ready() -> void:
	camera_yaw = deg_to_rad(45.0)
	camera_pitch = deg_to_rad(camera_pitch_degrees)
	_update_player_name_label()
	_configure_terrain_noise()
	_build_terrain()
	_add_ground_decorations()
	attack_decal_texture = _create_attack_decal_texture()

	var hud_script := load("res://scripts/game_hud.gd") as GDScript
	hud = hud_script.new() as CanvasLayer
	hud.name = "GameHUD"
	add_child(hud)
	hud.skill_requested.connect(activate_skill)
	hud.basic_attack_requested.connect(_perform_basic_attack)
	hud.interact_requested.connect(_interact_with_guard)
	hud.movement_mode_requested.connect(_toggle_movement_mode)
	hud.auto_attack_mode_requested.connect(_toggle_auto_attack_mode)
	hud.initialize(self)
	guerreiro.set_wasd_movement_enabled(wasd_movement_enabled)
	hud.update_movement_mode(wasd_movement_enabled)
	hud.update_auto_attack_mode(auto_basic_attack_enabled)
	guerreiro.stats_changed.connect(_on_player_stats_changed)
	guerreiro.defeated.connect(_on_player_defeated)
	guerreiro.respawned.connect(_on_player_respawned)

	print("SMOKE_PASS: main scene loaded")
	print("SMOKE_PASS: 3D camera present=", has_node("Camera3D"))
	print("SMOKE_PASS: ground present=", has_node("Ground"))
	print("SMOKE_PASS: player present=", has_node("Guerreiro"))
	print("SMOKE_PASS: village marker present=", has_node("MarcadorVila"))
	print("SMOKE_PASS: enemy patrol count=", get_tree().get_nodes_in_group("enemies").size())

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_signal("enemy_defeated"):
			enemy.enemy_defeated.connect(_on_enemy_defeated)
	_load_village_assets()
	_update_mission_status()
	hud.add_chat_message("Explore a Campina, derrote inimigos e recupere fragmentos.")


func _process(delta: float) -> void:
	var camera_target := guerreiro.global_position + Vector3.UP * CAMERA_TARGET_HEIGHT
	var horizontal_distance := camera_distance * cos(camera_pitch)
	var camera_offset := Vector3(
		horizontal_distance * sin(camera_yaw),
		camera_distance * sin(camera_pitch),
		horizontal_distance * cos(camera_yaw)
	)
	var target_position := camera_target + camera_offset
	camera.global_position = camera.global_position.lerp(target_position, 1.0 - exp(-6.0 * delta))
	camera.look_at(camera_target)

	for skill_index in range(skill_cooldowns.size()):
		skill_cooldowns[skill_index] = maxf(0.0, skill_cooldowns[skill_index] - delta)
	hud.update_snapshot()
	hud.update_target(selected_target)
	hud.update_cooldowns(skill_cooldowns)
	_update_selection_ring()
	_try_auto_attack()

	for loot_node in get_tree().get_nodes_in_group("loot"):
		if loot_node is MeshInstance3D and guerreiro.global_position.distance_to(loot_node.global_position) <= 1.2:
			inventory_items.append("Fragmento da Campina")
			if quest_started and not mission_complete:
				quest_fragments_collected += 1
			_award_xp(10)
			loot_node.queue_free()
			hud.add_chat_message("Coletado: Fragmento da Campina (+10 EXP)")
			_update_mission_status()

	if (
		quest_started
		and not mission_complete
		and quest_enemies_defeated >= 1
		and quest_fragments_collected >= 1
	):
		var guard := get_node_or_null("GuardaDaVila") as Node3D
		if is_instance_valid(guard) and guerreiro.global_position.distance_to(guard.global_position) <= 3.5:
			if not mission_ready_to_turn_in:
				mission_ready_to_turn_in = true
				_update_mission_status()
	elif mission_ready_to_turn_in:
		mission_ready_to_turn_in = false
		_update_mission_status()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			right_mouse_pressed = true
			right_mouse_dragged = false
			right_mouse_press_position = event.position
		elif right_mouse_pressed:
			if not right_mouse_dragged:
				_perform_basic_attack()
			right_mouse_pressed = false
			right_mouse_dragged = false
	elif (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	):
		if get_viewport().gui_get_hovered_control() != null:
			return
		var stage_step := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		_set_camera_distance_stage(camera_distance_stage + stage_step)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_handle_world_click(event.position)
	elif event is InputEventMouseMotion and right_mouse_pressed:
		if not right_mouse_dragged:
			var drag_distance: float = event.position.distance_to(right_mouse_press_position)
			if drag_distance < MOUSE_DRAG_THRESHOLD:
				return
			right_mouse_dragged = true
			_rotate_camera(event.position - right_mouse_press_position)
		else:
			_rotate_camera(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		for skill_index in range(1, 10):
			if event.is_action_pressed("skill_" + str(skill_index)):
				activate_skill(skill_index)
				return
		if event.is_action_pressed("cycle_target"):
			_cycle_target()
			return
		if event.is_action_pressed("interact"):
			_interact_with_guard()


func _input(event: InputEvent) -> void:
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.keycode == KEY_TAB
	):
		_cycle_target()
		get_viewport().set_input_as_handled()


func _handle_world_click(screen_position: Vector2) -> void:
	var ray_camera := get_viewport().get_camera_3d()
	if ray_camera == null:
		return
	var ray_origin := ray_camera.project_ray_origin(screen_position)
	var ray_direction := ray_camera.project_ray_normal(screen_position)
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_direction * 200.0)
	query.collision_mask = 3
	query.exclude = [guerreiro.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider := hit.get("collider") as Node3D
		if is_instance_valid(collider) and collider.is_in_group("enemies"):
			_select_target(collider)
			return
		_select_target(null)
		var world_position: Vector3 = hit.get("position")
		guerreiro.move_to_world_point(world_position)
		return

	if absf(ray_direction.y) < 0.0001:
		return
	var distance := -ray_origin.y / ray_direction.y
	if distance > 0.0:
		_select_target(null)
		guerreiro.move_to_world_point(ray_origin + ray_direction * distance)


func _select_target(target: Node3D) -> void:
	selected_target = target if is_instance_valid(target) else null
	hud.update_target(selected_target)
	_update_selection_ring()


func _cycle_target() -> void:
	var enemies: Array[Node3D] = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node3D and not enemy.is_queued_for_deletion():
			enemies.append(enemy)
	if enemies.is_empty():
		_select_target(null)
		hud.add_chat_message("Nenhum inimigo próximo.")
		return
	enemies.sort_custom(_sort_enemies_by_distance)
	if not is_instance_valid(selected_target):
		_select_target(enemies[0])
		return
	var current_index := enemies.find(selected_target)
	var next_index := (current_index + 1) % enemies.size() if current_index >= 0 else 0
	_select_target(enemies[next_index])


func _sort_enemies_by_distance(a: Node3D, b: Node3D) -> bool:
	return (
		guerreiro.global_position.distance_to(a.global_position)
		< guerreiro.global_position.distance_to(b.global_position)
	)


func _update_selection_ring() -> void:
	if not is_instance_valid(selected_target):
		if is_instance_valid(selected_target_ring):
			selected_target_ring.hide()
		return
	if not is_instance_valid(selected_target_ring):
		selected_target_ring = MeshInstance3D.new()
		selected_target_ring.name = "SelectionRing"
		selected_target_ring.add_to_group("selection_rings")
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.62
		ring_mesh.outer_radius = 0.78
		selected_target_ring.mesh = ring_mesh
		var ring_material := StandardMaterial3D.new()
		ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_material.albedo_color = Color(0.28, 0.78, 1.0, 0.9)
		ring_material.emission_enabled = true
		ring_material.emission = Color(0.12, 0.56, 1.0)
		ring_material.emission_energy_multiplier = 1.4
		selected_target_ring.material_override = ring_material
		selected_target_ring.rotation.x = PI * 0.5
		add_child(selected_target_ring)
	selected_target_ring.show()
	selected_target_ring.global_position = selected_target.global_position + Vector3.DOWN * 0.75


func _interact_with_guard() -> void:
	var guard := get_node_or_null("GuardaDaVila") as Node3D
	if not is_instance_valid(guard) or guerreiro.global_position.distance_to(guard.global_position) > 4.0:
		hud.add_chat_message("Aproxime-se do guarda para interagir.")
		return

	if mission_complete:
		quest_started = true
		mission_complete = false
		quest_enemies_defeated = 0
		quest_fragments_collected = 0
		mission_ready_to_turn_in = false
		hud.add_chat_message("Nova missão aceita: patrulhe a Campina.")
	elif not quest_started:
		quest_started = true
		quest_enemies_defeated = 0
		quest_fragments_collected = 0
		hud.add_chat_message("Missão aceita: derrote um inimigo e traga um fragmento.")
	elif mission_ready_to_turn_in:
		mission_complete = true
		mission_ready_to_turn_in = false
		_award_xp(20)
		hud.add_chat_message("Missão concluída! (+20 EXP)")
	else:
		hud.add_chat_message("O guarda aguarda notícias da Campina.")
	_update_mission_status()
	_update_interaction_prompt()


func _update_interaction_prompt() -> void:
	var prompt := "E — Falar com o Guarda"
	if mission_complete:
		prompt = "E — Aceitar outra missão"
	elif not quest_started:
		prompt = "E — Aceitar missão da Campina"
	elif mission_ready_to_turn_in:
		prompt = "E — Entregar missão e receber recompensa"
	else:
		prompt = "E — Falar com o Guarda"
	hud.update_interaction_prompt(near_guard, prompt)


func _on_guard_area_body_entered(body: Node3D) -> void:
	if body == guerreiro:
		near_guard = true
		_update_interaction_prompt()


func _on_guard_area_body_exited(body: Node3D) -> void:
	if body == guerreiro:
		near_guard = false
		_update_interaction_prompt()


func _perform_basic_attack() -> void:
	var target := _resolve_target(1000.0)
	if not is_instance_valid(target):
		hud.add_chat_message("Nenhum inimigo selecionado.")
		return
	var distance_to_target := guerreiro.global_position.distance_to(target.global_position)
	if distance_to_target > 3.2:
		var approach := target.global_position - guerreiro.global_position
		guerreiro.move_to_world_point(target.global_position - approach.normalized() * 2.2)
		hud.add_chat_message("Aproximando-se de %s." % target.display_name)
		return
	if guerreiro.perform_basic_attack(target):
		_show_basic_attack_feedback(target)


func _try_auto_attack() -> void:
	if not auto_basic_attack_enabled:
		return
	var target := selected_target
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return
	if not target.is_in_group("enemies"):
		return
	if guerreiro.global_position.distance_to(target.global_position) > 3.2:
		return
	if guerreiro.perform_basic_attack(target):
		_show_basic_attack_feedback(target)


func _show_basic_attack_feedback(target: Node3D) -> void:
	_spawn_damage_number(target.global_position, 1, Color(1.0, 0.83, 0.31))
	_spawn_attack_vfx(target.global_position)
	hud.add_chat_message("Ataque básico: %s." % target.display_name)


func activate_skill(skill_index: int) -> bool:
	if skill_index < 1 or skill_index > 5:
		return false
	var cooldown_index := skill_index - 1
	if skill_cooldowns[cooldown_index] > 0.0:
		hud.add_chat_message("Habilidade em recarga.")
		return false

	var target: Node3D
	match skill_index:
		1:
			target = _resolve_target(4.0)
			if not _can_hit_target(target, 4.0):
				return false
			_damage_enemy(target, 2)
		2:
			var nearby_enemies := _find_enemies_in_range(4.5)
			if nearby_enemies.is_empty():
				hud.add_chat_message("Nenhum inimigo próximo para o Redemoinho.")
				return false
			if not guerreiro.spend_resource(SKILL_RESOURCE_COSTS[cooldown_index]):
				hud.add_chat_message("Foco insuficiente.")
				return false
			_spawn_area_ring()
			for enemy in nearby_enemies:
				_damage_enemy(enemy, 2)
		3:
			target = _resolve_target(4.5)
			if not _can_hit_target(target, 4.5):
				return false
			if not guerreiro.spend_resource(SKILL_RESOURCE_COSTS[cooldown_index]):
				hud.add_chat_message("Foco insuficiente.")
				return false
			_damage_enemy(target, 4)
		4:
			if guerreiro.hp >= guerreiro.max_hp:
				hud.add_chat_message("Sua vida já está cheia.")
				return false
			if not guerreiro.spend_resource(SKILL_RESOURCE_COSTS[cooldown_index]):
				hud.add_chat_message("Foco insuficiente.")
				return false
			var healed: int = guerreiro.restore_health(30)
			hud.add_chat_message("Brado de Guerra: +%d PV." % healed)
		5:
			target = _resolve_target(8.0)
			if not _can_hit_target(target, 8.0):
				return false
			if not guerreiro.spend_resource(SKILL_RESOURCE_COSTS[cooldown_index]):
				hud.add_chat_message("Foco insuficiente.")
				return false
			var approach := target.global_position - guerreiro.global_position
			if approach.length() > 1.6:
				guerreiro.move_to_world_point(target.global_position - approach.normalized() * 1.4)
			_damage_enemy(target, 3)

	skill_cooldowns[cooldown_index] = SKILL_COOLDOWNS[cooldown_index]
	hud.add_chat_message("Habilidade usada: %s." % ["Golpe", "Redemoinho", "Ruptura", "Brado", "Investida"][cooldown_index])
	return true


func _resolve_target(maximum_range: float) -> Node3D:
	if is_instance_valid(selected_target) and not selected_target.is_queued_for_deletion():
		return selected_target
	var nearest: Node3D
	var nearest_distance := maximum_range
	for enemy in _find_enemies_in_range(maximum_range):
		var distance: float = guerreiro.global_position.distance_to(enemy.global_position)
		if distance <= nearest_distance:
			nearest = enemy
			nearest_distance = distance
	if is_instance_valid(nearest):
		_select_target(nearest)
	return nearest


func _can_hit_target(target: Node3D, maximum_range: float) -> bool:
	if not is_instance_valid(target):
		hud.add_chat_message("Selecione um alvo válido.")
		return false
	if guerreiro.global_position.distance_to(target.global_position) > maximum_range:
		hud.add_chat_message("O alvo está fora de alcance.")
		return false
	return true


func _find_enemies_in_range(maximum_range: float) -> Array[Node3D]:
	var nearby: Array[Node3D] = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node3D and not enemy.is_queued_for_deletion():
			if guerreiro.global_position.distance_to(enemy.global_position) <= maximum_range:
				nearby.append(enemy)
	return nearby


func _damage_enemy(target: Node3D, damage: int) -> void:
	guerreiro.play_attack_animation()
	_spawn_damage_number(target.global_position, damage, Color(1.0, 0.46, 0.24))
	_spawn_attack_vfx(target.global_position)
	target.take_damage(damage)
	hud.add_chat_message("%s sofreu %d de dano." % [target.display_name, damage])


func _create_attack_decal_texture() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var radius := Vector2(x, y).distance_to(Vector2(31.5, 31.5)) / 31.5
			var alpha := 1.0 - smoothstep(0.45, 1.0, radius)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(image)


func _spawn_attack_vfx(impact_position: Vector3) -> void:
	_spawn_attack_particles(impact_position + Vector3.UP * 0.65)
	_spawn_attack_decal(impact_position)


func _spawn_attack_particles(world_position: Vector3) -> void:
	var particles := CPUParticles3D.new()
	particles.name = "AttackParticles"
	particles.add_to_group("attack_particles")
	particles.amount = 14
	particles.lifetime = 0.42
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.initial_velocity_min = 1.4
	particles.initial_velocity_max = 3.2
	particles.gravity = Vector3(0.0, -3.0, 0.0)
	particles.scale_amount_min = 0.7
	particles.scale_amount_max = 1.2

	var particle_mesh := SphereMesh.new()
	particle_mesh.radius = 0.07
	particle_mesh.height = 0.14
	var particle_material := StandardMaterial3D.new()
	particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_material.albedo_color = Color(1.0, 0.58, 0.16)
	particle_material.emission_enabled = true
	particle_material.emission = Color(1.0, 0.24, 0.04)
	particle_material.emission_energy_multiplier = 1.5
	particle_mesh.material = particle_material
	particles.mesh = particle_mesh

	add_child(particles)
	particles.global_position = world_position
	particles.emitting = true
	get_tree().create_timer(particles.lifetime + 0.1).timeout.connect(particles.queue_free)


func _spawn_attack_decal(impact_position: Vector3) -> void:
	var decal := Decal.new()
	decal.name = "AttackImpactDecal"
	decal.add_to_group("attack_decals")
	decal.texture_albedo = attack_decal_texture
	decal.albedo_mix = 0.75
	decal.size = Vector3(1.3, 0.45, 1.3)
	decal.modulate = Color(0.95, 0.2, 0.06, 0.65)
	add_child(decal)
	decal.global_position = Vector3(
		impact_position.x,
		_terrain_height_at(impact_position.x, impact_position.z) + 0.22,
		impact_position.z
	)

	var tween := create_tween()
	tween.tween_interval(0.45)
	tween.tween_property(decal, "modulate:a", 0.0, 0.45)
	tween.tween_callback(decal.queue_free)


func _spawn_damage_number(world_position: Vector3, amount: int, color: Color) -> void:
	var number := Label3D.new()
	number.text = "-%d" % amount
	number.font_size = 56
	number.outline_size = 10
	number.modulate = color
	number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(number)
	number.global_position = world_position + Vector3.UP * 1.8
	var tween := create_tween()
	tween.tween_property(number, "global_position", number.global_position + Vector3.UP * 1.2, 0.65)
	tween.parallel().tween_property(number, "modulate", Color(color.r, color.g, color.b, 0.0), 0.65)
	tween.tween_callback(number.queue_free)


func _spawn_area_ring() -> void:
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 3.5
	ring_mesh.outer_radius = 3.75
	ring.mesh = ring_mesh
	var ring_material := StandardMaterial3D.new()
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_material.albedo_color = Color(0.65, 0.88, 1.0, 0.85)
	ring_material.emission_enabled = true
	ring_material.emission = Color(0.22, 0.58, 1.0)
	ring.material_override = ring_material
	add_child(ring)
	ring.global_position = guerreiro.global_position + Vector3.UP * 0.12
	ring.scale = Vector3.ONE * 0.55
	var tween := create_tween()
	tween.tween_property(ring, "scale", Vector3.ONE, 0.4)
	tween.parallel().tween_property(ring_material, "albedo_color:a", 0.0, 0.4)
	tween.tween_callback(ring.queue_free)


func _rotate_camera(mouse_delta: Vector2) -> void:
	camera_yaw -= mouse_delta.x * CAMERA_ROTATION_SENSITIVITY


func _set_camera_distance_stage(stage_index: int) -> void:
	camera_distance_stage = clampi(stage_index, 0, CAMERA_DISTANCE_STAGES.size() - 1)
	camera_distance = CAMERA_DISTANCE_STAGES[camera_distance_stage]


func _toggle_movement_mode() -> void:
	wasd_movement_enabled = not wasd_movement_enabled
	guerreiro.set_wasd_movement_enabled(wasd_movement_enabled)
	hud.update_movement_mode(wasd_movement_enabled)


func _toggle_auto_attack_mode() -> void:
	auto_basic_attack_enabled = not auto_basic_attack_enabled
	hud.update_auto_attack_mode(auto_basic_attack_enabled)
	hud.add_chat_message(
		"Ataque automático %s."
		% ("ativado" if auto_basic_attack_enabled else "desativado")
	)


func _configure_terrain_noise() -> void:
	terrain_noise.seed = 42618
	terrain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	terrain_noise.frequency = 0.055
	terrain_noise.fractal_octaves = 3
	terrain_noise.fractal_gain = 0.35


func _terrain_height_at(world_x: float, world_z: float) -> float:
	var distance_from_trail := absf(world_x - world_z)
	var hill_factor := smoothstep(1.0, 4.0, distance_from_trail)
	return terrain_noise.get_noise_2d(world_x, world_z) * 1.15 * hill_factor


func _build_terrain() -> void:
	var ground := get_node("Ground") as MeshInstance3D
	ground.position = Vector3.ZERO
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step_size := TERRAIN_HALF_SIZE * 2.0 / float(TERRAIN_RESOLUTION)
	for z_index in range(TERRAIN_RESOLUTION):
		for x_index in range(TERRAIN_RESOLUTION):
			var x0 := -TERRAIN_HALF_SIZE + x_index * step_size
			var x1 := x0 + step_size
			var z0 := -TERRAIN_HALF_SIZE + z_index * step_size
			var z1 := z0 + step_size
			var uv0 := Vector2(float(x_index), float(z_index)) / TERRAIN_RESOLUTION
			var uv_x := Vector2(float(x_index + 1), float(z_index)) / TERRAIN_RESOLUTION
			var uv_z := Vector2(float(x_index), float(z_index + 1)) / TERRAIN_RESOLUTION
			var uv_xz := Vector2(float(x_index + 1), float(z_index + 1)) / TERRAIN_RESOLUTION
			var a := Vector3(x0, _terrain_height_at(x0, z0), z0)
			var b := Vector3(x1, _terrain_height_at(x1, z0), z0)
			var c := Vector3(x0, _terrain_height_at(x0, z1), z1)
			var d := Vector3(x1, _terrain_height_at(x1, z1), z1)
			surface.set_uv(uv0)
			surface.add_vertex(a)
			surface.set_uv(uv_z)
			surface.add_vertex(c)
			surface.set_uv(uv_x)
			surface.add_vertex(b)
			surface.set_uv(uv_x)
			surface.add_vertex(b)
			surface.set_uv(uv_z)
			surface.add_vertex(c)
			surface.set_uv(uv_xz)
			surface.add_vertex(d)

	surface.index()
	surface.generate_normals()
	var terrain_mesh := surface.commit()
	ground.mesh = terrain_mesh

	var ground_collision := get_node("GroundCollision/CollisionShape3D") as CollisionShape3D
	var terrain_shape := ConcavePolygonShape3D.new()
	terrain_shape.set_faces(terrain_mesh.get_faces())
	terrain_shape.backface_collision = true
	ground_collision.position = Vector3.ZERO
	ground_collision.shape = terrain_shape


func _add_ground_decorations() -> void:
	var flower_surface := SurfaceTool.new()
	flower_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flower_colors: Array[Color] = [
		Color(0.98, 0.82, 0.38),
		Color(0.94, 0.91, 0.76),
		Color(0.78, 0.68, 0.9)
	]
	for flower_index in range(GROUND_FLOWER_POSITIONS.size()):
		var ground_position: Vector2 = GROUND_FLOWER_POSITIONS[flower_index]
		var flower_origin := Vector3(
			ground_position.x,
			_terrain_height_at(ground_position.x, ground_position.y),
			ground_position.y
		)
		var blossom_center := flower_origin + Vector3.UP * 0.36
		var flower_color: Color = flower_colors[flower_index % flower_colors.size()]
		for stem_side in range(4):
			var stem_angle := TAU * float(stem_side) / 4.0
			var stem_outward := Vector3(cos(stem_angle), 0.0, sin(stem_angle))
			var stem_side_vector := Vector3(-stem_outward.z, 0.0, stem_outward.x) * 0.018
			var stem_base := flower_origin
			var stem_tip := flower_origin + Vector3.UP * 0.35
			var base_a := stem_base - stem_side_vector
			var base_b := stem_base + stem_side_vector
			var tip_a := stem_tip - stem_side_vector
			var tip_b := stem_tip + stem_side_vector
			_append_ground_triangle(flower_surface, base_a, tip_a, tip_b, Color(0.19, 0.38, 0.09), stem_outward)
			_append_ground_triangle(flower_surface, base_a, tip_b, base_b, Color(0.19, 0.38, 0.09), stem_outward)

		for petal_index in range(5):
			var angle := TAU * float(petal_index) / 5.0
			var radial := Vector3(cos(angle), 0.0, sin(angle))
			var side := Vector3(-radial.z, 0.0, radial.x)
			var inner := blossom_center + radial * 0.025
			var outer := blossom_center + radial * 0.145
			var side_a := blossom_center + radial * 0.08 + side * 0.045
			var side_b := blossom_center + radial * 0.08 - side * 0.045
			_append_ground_triangle(flower_surface, inner, side_a, outer, flower_color, Vector3.UP)
			_append_ground_triangle(flower_surface, inner, outer, side_b, flower_color, Vector3.UP)

		var center_color := Color(1.0, 0.68, 0.18)
		for center_segment in range(8):
			var start_angle := TAU * float(center_segment) / 8.0
			var end_angle := TAU * float(center_segment + 1) / 8.0
			var center := blossom_center + Vector3.UP * 0.008
			var ring_start := blossom_center + Vector3(cos(start_angle) * 0.035, 0.008, sin(start_angle) * 0.035)
			var ring_end := blossom_center + Vector3(cos(end_angle) * 0.035, 0.008, sin(end_angle) * 0.035)
			_append_ground_triangle(flower_surface, center, ring_end, ring_start, center_color, Vector3.UP)

	var flowers := MeshInstance3D.new()
	flowers.name = "GroundFlowers"
	flowers.mesh = flower_surface.commit()
	var flower_material := StandardMaterial3D.new()
	flower_material.vertex_color_use_as_albedo = true
	flower_material.roughness = 0.84
	flowers.material_override = flower_material
	flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flowers)

	var stone_surface := SurfaceTool.new()
	stone_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stone_index in range(GROUND_STONE_POSITIONS.size()):
		var ground_position: Vector2 = GROUND_STONE_POSITIONS[stone_index]
		var stone_scale := Vector3(
			0.27 + float(stone_index % 3) * 0.035,
			0.15 + float(stone_index % 2) * 0.025,
			0.21 + float(stone_index % 4) * 0.02
		)
		var stone_origin := Vector3(
			ground_position.x,
			_terrain_height_at(ground_position.x, ground_position.y),
			ground_position.y
		)
		var stone_top := stone_origin + Vector3.UP * stone_scale.y * 0.82
		var stone_bottom := stone_origin - Vector3.UP * stone_scale.y * 0.42
		var stone_ring: Array[Vector3] = []
		var rotation_offset := deg_to_rad(float(stone_index * 37))
		for ring_index in range(6):
			var angle := TAU * float(ring_index) / 6.0 + rotation_offset
			var uneven_height := float((ring_index * 3 + stone_index) % 4 - 1) * stone_scale.y * 0.11
			stone_ring.append(
				stone_origin
				+ Vector3(cos(angle) * stone_scale.x, uneven_height, sin(angle) * stone_scale.z)
			)
		var stone_color := Color(0.48, 0.46, 0.39) * (0.9 + float(stone_index % 3) * 0.07)
		for ring_index in range(stone_ring.size()):
			var next_index := (ring_index + 1) % stone_ring.size()
			_append_stone_triangle(
				stone_surface, stone_top, stone_ring[ring_index], stone_ring[next_index], stone_origin, stone_color
			)
			_append_stone_triangle(
				stone_surface, stone_bottom, stone_ring[next_index], stone_ring[ring_index], stone_origin,
				stone_color * 0.82
			)

	var stones := MeshInstance3D.new()
	stones.name = "GroundStones"
	stones.mesh = stone_surface.commit()
	var stone_material := StandardMaterial3D.new()
	stone_material.vertex_color_use_as_albedo = true
	stone_material.roughness = 0.94
	stones.material_override = stone_material
	stones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stones)


func _append_ground_triangle(
	surface: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	color: Color,
	normal: Vector3
) -> void:
	for vertex in [a, b, c]:
		surface.set_normal(normal)
		surface.set_color(color)
		surface.add_vertex(vertex)


func _append_stone_triangle(
	surface: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	origin: Vector3,
	color: Color
) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal.dot((a + b + c) / 3.0 - origin) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	_append_ground_triangle(surface, a, b, c, color, normal)


func _on_enemy_defeated(enemy_position: Vector3) -> void:
	enemies_defeated += 1
	if quest_started and not mission_complete:
		quest_enemies_defeated += 1
	_award_xp(5)
	if is_instance_valid(selected_target) and selected_target.global_position.distance_to(enemy_position) < 0.1:
		_select_target(null)
	hud.add_chat_message("Inimigo derrotado! (+5 EXP)")
	_update_mission_status()


func _on_player_stats_changed() -> void:
	hud.update_snapshot()


func _on_player_defeated() -> void:
	hud.add_chat_message("Você foi derrotado. Retornará à Vila em 3 segundos.")


func _on_player_respawned() -> void:
	hud.add_chat_message("Você se recuperou e voltou à Vila dos Ventos.")


func _award_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_to_next_level:
		xp -= xp_to_next_level
		player_level += 1
		_update_player_name_label()
		xp_to_next_level = 100 + (player_level - 1) * 50
		guerreiro.max_hp += 10
		guerreiro.restore_health(10)
		hud.add_chat_message("Nível %d alcançado!" % player_level)


func _update_player_name_label() -> void:
	player_name_label.text = "Guerreiro | Nível %d" % player_level


func _update_mission_status() -> void:
	hud.update_quest(
		quest_enemies_defeated,
		quest_fragments_collected > 0,
		mission_complete,
		quest_started,
		mission_ready_to_turn_in
	)


func _load_village_assets() -> void:
	var smithy_scene := load("res://assets/models_converted/fantasy-mmo-city-and-townsfolk-city-smithy-d8883eff.glb") as PackedScene
	if smithy_scene:
		var smithy := smithy_scene.instantiate()
		smithy.name = "SmithyTemporario"
		smithy.position = Vector3(-8.0, _terrain_height_at(-8.0, -10.0), -10.0)
		smithy.scale = Vector3.ONE * 0.8
		add_child(smithy)
		_add_model_collision(smithy)

	var market_scene := load("res://assets/models_converted/fantasy-mmo-city-and-townsfolk-market-stall-5d9f093b.glb") as PackedScene
	if market_scene:
		var market := market_scene.instantiate()
		market.name = "MercadoTemporario"
		market.position = Vector3(-14.0, _terrain_height_at(-14.0, -8.0), -8.0)
		market.scale = Vector3.ONE * 0.8
		add_child(market)
		_add_model_collision(market)

	var guard_scene := load("res://assets/models_converted/fantasy-mmo-city-and-townsfolk-city-guard-52abf67b.glb") as PackedScene
	if guard_scene:
		var guard := guard_scene.instantiate()
		guard.name = "GuardaDaVila"
		guard.position = Vector3(-11.0, _terrain_height_at(-11.0, -12.0), -12.0)
		guard.scale = Vector3.ONE * 0.8
		add_child(guard)
		_setup_guard_interaction(guard)

	var tree_scene := load("res://assets/models_converted/fantasy-mmo-city-and-townsfolk-city-broadleaf-tree-0328372c.glb") as PackedScene
	if tree_scene:
		var tree_positions := [
			Vector3(-18.0, 0.0, -17.0),
			Vector3(-18.0, 0.0, -4.0),
			Vector3(-16.0, 0.0, 8.0),
			Vector3(-14.0, 0.0, 17.0),
			Vector3(17.0, 0.0, -16.0),
			Vector3(18.0, 0.0, -3.0),
			Vector3(16.0, 0.0, 10.0),
			Vector3(8.0, 0.0, 18.0)
		]
		for tree_index in range(tree_positions.size()):
			var tree := tree_scene.instantiate()
			tree.name = "ArvoreCampina%d" % (tree_index + 1)
			var tree_position: Vector3 = tree_positions[tree_index]
			tree_position.y = _terrain_height_at(tree_position.x, tree_position.z)
			tree.position = tree_position
			tree.scale = Vector3.ONE * 1.5
			add_child(tree)
			_add_tree_collision(tree)

	_add_campfire()


func _add_model_collision(model: Node3D) -> void:
	var combined_bounds := AABB()
	var found_mesh := false
	var mesh_instances: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		mesh_instances.append(model)

	for mesh_node in mesh_instances:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var relative_transform := model.global_transform.affine_inverse() * mesh_instance.global_transform
		var mesh_bounds := _transform_aabb(mesh_instance.get_aabb(), relative_transform)
		if found_mesh:
			combined_bounds = combined_bounds.merge(mesh_bounds)
		else:
			combined_bounds = mesh_bounds
			found_mesh = true

	if not found_mesh:
		push_error("Cannot create scenery collision for %s: no mesh bounds found." % model.name)
		return

	var body := _create_scenery_collision_body(model)
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = combined_bounds.size
	shape.shape = box
	shape.position = combined_bounds.get_center()
	body.add_child(shape)


func _transform_aabb(bounds: AABB, transform: Transform3D) -> AABB:
	var first_corner := transform * bounds.position
	var transformed_bounds := AABB(first_corner, Vector3.ZERO)
	for x_sign in [0.0, 1.0]:
		for y_sign in [0.0, 1.0]:
			for z_sign in [0.0, 1.0]:
				var corner := bounds.position + bounds.size * Vector3(x_sign, y_sign, z_sign)
				transformed_bounds = transformed_bounds.expand(transform * corner)
	return transformed_bounds


func _add_tree_collision(tree: Node3D) -> void:
	var body := _create_scenery_collision_body(tree)
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var trunk := CapsuleShape3D.new()
	trunk.radius = 0.28
	trunk.height = 2.4
	shape.shape = trunk
	shape.position.y = 1.2
	body.add_child(shape)


func _create_scenery_collision_body(parent: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "SceneryCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)
	return body


func _setup_guard_interaction(guard: Node3D) -> void:
	var guard_body := StaticBody3D.new()
	guard_body.name = "CollisionBody"
	guard_body.position.y = 0.9
	guard_body.collision_layer = 1
	guard_body.collision_mask = 0
	var guard_collision := CollisionShape3D.new()
	var guard_shape := CapsuleShape3D.new()
	guard_shape.radius = 0.35
	guard_shape.height = 1.8
	guard_collision.shape = guard_shape
	guard_body.add_child(guard_collision)
	guard.add_child(guard_body)

	var interaction_area := Area3D.new()
	interaction_area.name = "InteractionArea"
	interaction_area.position.y = 0.9
	interaction_area.collision_layer = 0
	interaction_area.collision_mask = 4
	var area_collision := CollisionShape3D.new()
	var area_shape := SphereShape3D.new()
	area_shape.radius = 4.0
	area_collision.shape = area_shape
	interaction_area.add_child(area_collision)
	interaction_area.body_entered.connect(_on_guard_area_body_entered)
	interaction_area.body_exited.connect(_on_guard_area_body_exited)
	guard.add_child(interaction_area)


func _add_campfire() -> void:
	var campfire := Node3D.new()
	campfire.name = "AcampamentoDosViajantes"
	campfire.position = Vector3(8.0, _terrain_height_at(8.0, 10.0), 10.0)
	add_child(campfire)

	var flame := MeshInstance3D.new()
	flame.name = "Chama"
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.25
	flame_mesh.height = 0.5
	flame.mesh = flame_mesh
	var flame_material := StandardMaterial3D.new()
	flame_material.albedo_color = Color(1.0, 0.27, 0.04)
	flame_material.emission_enabled = true
	flame_material.emission = Color(1.0, 0.2, 0.025)
	flame_material.emission_energy_multiplier = 2.0
	flame.material_override = flame_material
	flame.position.y = 0.4
	campfire.add_child(flame)

	var firelight := OmniLight3D.new()
	firelight.position.y = 1.2
	firelight.light_color = Color(1.0, 0.49, 0.18)
	firelight.light_energy = 1.4
	firelight.omni_range = 7.0
	campfire.add_child(firelight)

	for stone_index in range(5):
		var angle := TAU * float(stone_index) / 5.0
		var stone := MeshInstance3D.new()
		var stone_mesh := SphereMesh.new()
		stone_mesh.radius = 0.18
		stone_mesh.height = 0.25
		stone.mesh = stone_mesh
		stone.material_override = CAMPFIRE_STONE_MATERIAL
		stone.position = Vector3(cos(angle) * 0.6, 0.1, sin(angle) * 0.6)
		campfire.add_child(stone)

	var collision_body := _create_scenery_collision_body(campfire)
	var collision_shape := CollisionShape3D.new()
	collision_shape.name = "CollisionShape3D"
	var fire_ring := CylinderShape3D.new()
	fire_ring.radius = 0.72
	fire_ring.height = 0.55
	collision_shape.shape = fire_ring
	collision_shape.position.y = 0.275
	collision_body.add_child(collision_shape)
