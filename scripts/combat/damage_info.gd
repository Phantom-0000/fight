class_name DamageInfo
extends RefCounted

const SCRIPT_PATH := "res://scripts/combat/damage_info.gd"

var source: Node = null
var faction: String = "neutral"
var damage: int = 0
var knockback_direction: Vector2 = Vector2.ZERO
var knockback_force: float = 0.0
var hit_stun_time: float = 0.0
var element: String = ""
var tags: Array = []
var ignore_invincible: bool = false
var extra: Dictionary = {}


static func from_variant(value: Variant) -> DamageInfo:
	var damage_info_script := load(SCRIPT_PATH) as Script
	if value is RefCounted and value.get_script() == damage_info_script:
		return value

	var info = damage_info_script.new()
	if value is Dictionary:
		info._apply_dictionary(value)
	elif value != null:
		info.extra["raw"] = value
	return info


func to_dictionary() -> Dictionary:
	var data := extra.duplicate(true)
	data["source"] = source
	data["faction"] = faction
	data["damage"] = damage
	data["amount"] = damage
	data["knockback_direction"] = knockback_direction
	data["direction"] = knockback_direction
	data["knockback_force"] = knockback_force
	data["knockback"] = knockback_force
	data["hit_stun_time"] = hit_stun_time
	data["hitstun"] = hit_stun_time
	data["element"] = element
	data["tags"] = tags.duplicate(true)
	data["ignore_invincible"] = ignore_invincible
	return data


func _apply_dictionary(data: Dictionary) -> void:
	extra = data.duplicate(true)
	source = data.get("source", source)
	faction = String(data.get("faction", faction))
	damage = _read_int(data, ["damage", "amount"], damage)
	_apply_direction(data)
	_apply_knockback(data)
	hit_stun_time = _read_float(data, ["hit_stun_time", "hitstun", "hit_stun"], hit_stun_time)
	element = String(data.get("element", element))
	ignore_invincible = bool(data.get("ignore_invincible", ignore_invincible))
	_apply_tags(data.get("tags", tags))


func _apply_direction(data: Dictionary) -> void:
	var value = _read_value(data, ["knockback_direction", "direction"], knockback_direction)
	if value is Vector2:
		knockback_direction = value
	elif value is float or value is int:
		knockback_direction = Vector2(float(value), 0.0)


func _apply_knockback(data: Dictionary) -> void:
	var value = _read_value(data, ["knockback_force", "knockback"], knockback_force)
	if value is Vector2:
		knockback_direction = value
		knockback_force = value.length()
	elif value is float or value is int:
		knockback_force = float(value)


func _apply_tags(value: Variant) -> void:
	if value is Array:
		tags = (value as Array).duplicate(true)
	elif value is String:
		tags = [value]


func _read_value(data: Dictionary, keys: Array, default_value: Variant) -> Variant:
	for key in keys:
		if data.has(key):
			return data[key]
	return default_value


func _read_int(data: Dictionary, keys: Array, default_value: int) -> int:
	var value = _read_value(data, keys, default_value)
	if value is float or value is int:
		return int(value)
	return default_value


func _read_float(data: Dictionary, keys: Array, default_value: float) -> float:
	var value = _read_value(data, keys, default_value)
	if value is float or value is int:
		return float(value)
	return default_value
