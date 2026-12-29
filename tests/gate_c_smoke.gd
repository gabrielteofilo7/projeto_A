extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame

	var player := scene.get_node("Guerreiro") as CharacterBody3D
	var goblin := scene.get_node("Inimigo") as CharacterBody3D
	var wolf := scene.get_node("InimigoPatrulha") as CharacterBody3D
	var player_machine := player.animation_tree.tree_root as AnimationNodeStateMachine
	var goblin_machine := goblin.animation_tree.tree_root as AnimationNodeStateMachine
	var wolf_machine := wolf.animation_tree.tree_root as AnimationNodeStateMachine
	var state_machines_ready: bool = (
		player.animation_tree.active
		and player_machine.has_node("Idle")
		and player_machine.has_node("Move")
		and player_machine.has_node("Attack")
		and goblin_machine.has_node("Attack")
		and wolf_machine.has_node("Idle")
		and wolf_machine.has_node("Move")
		and not wolf_machine.has_node("Attack")
	)

	scene.set("auto_basic_attack_enabled", false)
	scene.call("_perform_basic_attack")
	await physics_frame
	var particles: Array = get_nodes_in_group("attack_particles")
	var decals: Array = get_nodes_in_group("attack_decals")
	var hit_flash_active: bool = (
		goblin.hp == 2
		and goblin.hit_flash_material.albedo_color.a > 0.5
	)
	var attack_vfx_ready := (
		not particles.is_empty()
		and particles[0] is CPUParticles3D
		and not decals.is_empty()
		and decals[0] is Decal
		and (decals[0] as Decal).texture_albedo != null
	)

	await create_timer(1.1).timeout
	await process_frame
	var remaining_particles := get_nodes_in_group("attack_particles").size()
	var remaining_decals := get_nodes_in_group("attack_decals").size()
	var hit_flash_alpha: float = goblin.hit_flash_material.albedo_color.a
	var vfx_cleaned_up: bool = (
		remaining_particles == 0
		and remaining_decals == 0
		and hit_flash_alpha < 0.01
	)

	if state_machines_ready and hit_flash_active and attack_vfx_ready and vfx_cleaned_up:
		print("GATE_C_SMOKE_PASS: state_machines=true hit_flash=true particles=true decal=true cleanup=true")
		quit(0)
	else:
		print(
			"GATE_C_SMOKE_FAIL: state_machines=", state_machines_ready,
			" hit_flash=", hit_flash_active,
			" particles_and_decal=", attack_vfx_ready,
			" cleanup=", vfx_cleaned_up,
			" remaining_particles=", remaining_particles,
			" remaining_decals=", remaining_decals,
			" hit_flash_alpha=", hit_flash_alpha
		)
		quit(1)
