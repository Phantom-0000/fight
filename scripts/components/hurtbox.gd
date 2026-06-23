class_name Hurtbox
extends Area2D

const DamageInfo := preload("res://scripts/combat/damage_info.gd")

@export var faction: String = "neutral"

@onready var actor: Node = get_parent()


func receive_hit(raw_info: Variant) -> void:
	var info := DamageInfo.from_variant(raw_info)
	if actor != null and actor.has_method("receive_hit"):
		actor.receive_hit(info)
