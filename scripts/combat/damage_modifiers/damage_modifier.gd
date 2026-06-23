class_name DamageModifier
extends Node

const DamageInfo := preload("res://scripts/combat/damage_info.gd")


func applies_to(_info: DamageInfo, _receiver: Node) -> bool:
	return true


func modify(info: DamageInfo, _receiver: Node) -> DamageInfo:
	return info


func on_damage_received(_info: DamageInfo, _receiver: Node, _final_damage: int) -> void:
	pass


func should_apply_hit_reaction(_info: DamageInfo, _receiver: Node, _final_damage: int) -> bool:
	return true


func on_hit_reaction_applied(_info: DamageInfo, _receiver: Node, _final_damage: int) -> void:
	pass
