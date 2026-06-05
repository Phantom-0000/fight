class_name Hurtbox
extends Area2D

@export var faction: String = "neutral"

@onready var actor: Node = get_parent()


func receive_hit(damage_info: Dictionary) -> void:
	if actor != null and actor.has_method("receive_hit"):
		actor.receive_hit(damage_info)
