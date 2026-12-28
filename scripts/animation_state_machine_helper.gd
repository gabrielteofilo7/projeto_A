extends RefCounted


static func configure(
	tree: AnimationTree,
	animation_player: AnimationPlayer,
	movement_prefix: String,
	attack_prefixes: PackedStringArray
) -> AnimationNodeStateMachinePlayback:
	var idle_animation := _find_animation(animation_player, "idle")
	var movement_animation := _find_animation(animation_player, movement_prefix)
	if idle_animation.is_empty() or movement_animation.is_empty():
		return null

	var state_machine := AnimationNodeStateMachine.new()
	_add_animation_state(state_machine, "Idle", idle_animation)
	_add_animation_state(state_machine, "Move", movement_animation)
	state_machine.add_transition("Start", "Idle", _make_transition(0.0))
	state_machine.add_transition("Idle", "Move", _make_transition(0.12))
	state_machine.add_transition("Move", "Idle", _make_transition(0.12))

	var attack_animation := ""
	for prefix in attack_prefixes:
		attack_animation = _find_animation(animation_player, prefix)
		if not attack_animation.is_empty():
			break

	if not attack_animation.is_empty():
		_add_animation_state(state_machine, "Attack", attack_animation)
		state_machine.add_transition("Idle", "Attack", _make_transition(0.08))
		state_machine.add_transition("Move", "Attack", _make_transition(0.08))
		state_machine.add_transition("Attack", "Idle", _make_transition(0.12))
		state_machine.add_transition("Attack", "Move", _make_transition(0.12))

	tree.tree_root = state_machine
	tree.anim_player = tree.get_path_to(animation_player)
	tree.active = true
	var playback := tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if playback == null:
		return null
	playback.start("Idle")
	return playback


static func _add_animation_state(
	state_machine: AnimationNodeStateMachine,
	state_name: String,
	animation_name: String
) -> void:
	var animation_node := AnimationNodeAnimation.new()
	animation_node.animation = animation_name
	state_machine.add_node(state_name, animation_node)


static func _make_transition(fade_time: float) -> AnimationNodeStateMachineTransition:
	var transition := AnimationNodeStateMachineTransition.new()
	transition.xfade_time = fade_time
	return transition


static func _find_animation(animation_player: AnimationPlayer, prefix: String) -> String:
	for animation_name in animation_player.get_animation_list():
		if animation_name.to_lower().begins_with(prefix.to_lower()):
			return animation_name
	return ""
