extends Enemy

const SPORE_AOE_SCENE := preload("res://scenes/attacks/EnemyAoe.tscn")


func _start_aoe_cast(target: Node2D = null) -> void:
	if _active_aoe != null and is_instance_valid(_active_aoe):
		return

	state = State.CAST
	_aoe_cooldown_timer = aoe_cooldown
	velocity.x = 0.0
	attack_hitbox.deactivate()
	visual.set_pose("cast", facing_dir)
	SoundManager.play_aoe_cast()

	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent()
	var aoe = SPORE_AOE_SCENE.instantiate() as Node2D
	parent.add_child(aoe)
	if aoe_targets_player and target != null:
		aoe.global_position = target.global_position + Vector2(0.0, -22.0)
	else:
		aoe.global_position = global_position + Vector2(0.0, -22.0)
	aoe.call(
		"setup",
		self,
		aoe_range,
		stats.attack + aoe_damage_bonus,
		stats.knockback_force + 35.0,
		stats.hit_stun_time + 0.08,
		aoe_cast_time,
		{
			"warning_fill": Color(0.3, 0.9, 0.42, 0.18),
			"warning_ring": Color(0.55, 1.0, 0.45, 0.62),
			"progress": Color(0.88, 1.0, 0.42, 0.9),
			"impact_fill": Color(0.3, 0.9, 0.42, 0.34),
			"impact_ring": Color(0.86, 1.0, 0.48, 0.88),
		}
	)
	aoe.connect("detonated", Callable(self, "_on_aoe_detonated"))
	_active_aoe = aoe
