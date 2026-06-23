extends Enemy

const GuardDamageModifier := preload("res://scripts/combat/damage_modifiers/guard_damage_modifier.gd")

@export var front_damage_multiplier: float = 0.45
@export var front_guard_min_raw_damage: int = 6
@export var front_guard_hit_stun_time: float = 0.08

const FRONT_GUARD_MODIFIER_NAME := "FrontGuardDamageModifier"


func _ready() -> void:
	ensure_front_guard_modifier()
	super._ready()


func ensure_front_guard_modifier() -> void:
	var modifier := get_node_or_null(FRONT_GUARD_MODIFIER_NAME) as GuardDamageModifier
	if modifier == null:
		modifier = GuardDamageModifier.new()
		modifier.name = FRONT_GUARD_MODIFIER_NAME
		add_child(modifier)

	modifier.front_arc_degrees = 180.0
	modifier.source_horizontal_min_distance = 2.0
	modifier.damage_multiplier = front_damage_multiplier
	modifier.knockback_multiplier = 0.0
	modifier.use_fixed_hitstun = true
	modifier.fixed_hitstun_time = front_guard_hit_stun_time
	modifier.min_damage = front_guard_min_raw_damage
	modifier.show_guard_text = true
	modifier.guard_text = "Guard"
	modifier.guard_text_color = Color(0.78, 0.92, 1.0, 1.0)
	modifier.guard_text_offset = Vector2(0.0, -92.0)
	modifier.suppress_hit_reaction = false
	modifier.zero_velocity_x_after_reaction = true
	modifier.zero_grounded_velocity_y_after_reaction = true
