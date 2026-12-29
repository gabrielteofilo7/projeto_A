extends SceneTree


func _init() -> void:
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)

	await process_frame

	var enemy: CharacterBody3D = scene.get_node("Inimigo") as CharacterBody3D
	var player: CharacterBody3D = scene.get_node("Guerreiro") as CharacterBody3D
	var auto_attack_toggle := scene.get_node(
		"GameHUD/HUDRoot/AutoAttackModeToggle"
	) as Button
	var default_enabled: bool = (
		bool(scene.get("auto_basic_attack_enabled"))
		and auto_attack_toggle.text == "Autoataque: Ligado"
	)
	enemy.set_physics_process(false)
	enemy.global_position = player.global_position + Vector3.RIGHT * 10.0
	scene.call("_select_target", enemy)
	var initial_hp: int = enemy.hp

	await create_timer(0.5).timeout
	var outside_range_unchanged: bool = enemy.hp == initial_hp
	enemy.global_position = player.global_position + Vector3.RIGHT * 2.0
	await create_timer(0.5).timeout
	var attacked_automatically: bool = enemy.hp < initial_hp

	auto_attack_toggle.pressed.emit()
	var disabled: bool = (
		not bool(scene.get("auto_basic_attack_enabled"))
		and auto_attack_toggle.text == "Autoataque: Desligado"
	)
	var hp_after_disable: int = enemy.hp
	await create_timer(0.5).timeout
	var stopped_while_disabled: bool = enemy.hp == hp_after_disable

	var manual_enemy: CharacterBody3D = scene.get_node("InimigoPatrulha") as CharacterBody3D
	manual_enemy.set_physics_process(false)
	manual_enemy.global_position = player.global_position + Vector3.RIGHT * 2.0
	scene.call("_select_target", manual_enemy)
	var manual_enemy_hp: int = manual_enemy.hp
	await create_timer(0.5).timeout
	var stopped_on_other_target: bool = manual_enemy.hp == manual_enemy_hp
	var right_click := InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.position = Vector2(100.0, 100.0)
	right_click.pressed = true
	scene.call("_unhandled_input", right_click)
	right_click.pressed = false
	scene.call("_unhandled_input", right_click)
	var manual_attack_works: bool = manual_enemy.hp < manual_enemy_hp

	auto_attack_toggle.pressed.emit()
	var reenabled: bool = (
		bool(scene.get("auto_basic_attack_enabled"))
		and auto_attack_toggle.text == "Autoataque: Ligado"
	)
	var hp_after_manual_attack: int = manual_enemy.hp
	await create_timer(0.5).timeout
	var resumed_after_reenable: bool = manual_enemy.hp < hp_after_manual_attack
	scene.call("_select_target", null)
	var hp_after_deselect: int = manual_enemy.hp
	await create_timer(0.5).timeout
	var stopped_after_deselect: bool = manual_enemy.hp == hp_after_deselect

	if (
		default_enabled
		and outside_range_unchanged
		and attacked_automatically
		and disabled
		and stopped_while_disabled
		and stopped_on_other_target
		and manual_attack_works
		and reenabled
		and resumed_after_reenable
		and stopped_after_deselect
	):
		print(
			"AUTO_ATTACK_SMOKE_PASS: default_on=true outside_range=true auto_attack=true "
			+ "disabled=true manual_works=true reenabled=true deselected=true"
		)
		quit(0)
	else:
		print(
			"AUTO_ATTACK_SMOKE_FAIL: default_enabled=",
			default_enabled,
			" outside_range_unchanged=",
			outside_range_unchanged,
			" attacked_automatically=",
			attacked_automatically,
			" disabled=",
			disabled,
			" stopped_while_disabled=",
			stopped_while_disabled,
			" stopped_on_other_target=",
			stopped_on_other_target,
			" manual_attack_works=",
			manual_attack_works,
			" reenabled=",
			reenabled,
			" resumed_after_reenable=",
			resumed_after_reenable,
			" stopped_after_deselect=",
			stopped_after_deselect
		)
		quit(1)
