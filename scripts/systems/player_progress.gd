extends Node

signal changed

const SKILL_MAGIC_BOLT := "magic_bolt"
const SKILL_TOAD_BURST := "toad_burst"
const ABILITY_DOUBLE_JUMP := "double_jump"
const STYLE_SHORT_SWORD := "short_sword"
const STYLE_GREATSWORD := "greatsword"
const SPAWN_START := "start"
const SPAWN_EXIT := "exit"
const SPAWN_SECRET := "secret"
const SPAWN_SAVE := "save"
const SPAWN_BOSS_LOOP := "boss_loop"
const SPAWN_BOSS_RIGHT := "boss_right"
const LEVEL_02_SECRET_TELEPORTER_FLAG := "level_02_secret_teleporter_active"
const ELITE_ROOM_BIRD_DEFEATED_FLAG := "elite_room_bird_defeated"
const SECRET_ROOM_BOSS_TELEPORTER_ACTIVE_FLAG := "secret_room_boss_teleporter_active"
const LEVEL_03_BOSS_LOOP_TELEPORTER_ACTIVE_FLAG := "level_03_boss_loop_teleporter_active"
const MOLE_PASS_FLAG := "mole_pass_acquired"
const SECOND_AREA_02_CRYSTAL_HUNTER_DEFEATED_FLAG := "second_area_02_crystal_hunter_defeated"
const SAVE_POINT_SAVE_ROOM := "save_room"
const SAVE_POINT_SECOND_AREA_03 := "second_area_03"
const DEFAULT_CHECKPOINT_SCENE := "res://scenes/levels/Level01.tscn"
const DEFAULT_CHECKPOINT_LEVEL_ID := "level_01"
const ITEM_LIFE_FLASK_UPGRADE := "life_flask_upgrade"
const ITEM_MAGIC_FLASK_UPGRADE := "magic_flask_upgrade"
const LEGACY_ITEM_HP_DRAUGHT := "hp_draught"
const LEGACY_ITEM_MP_DRAUGHT := "mp_draught"
const ITEM_HP_DRAUGHT := ITEM_LIFE_FLASK_UPGRADE
const ITEM_MP_DRAUGHT := ITEM_MAGIC_FLASK_UPGRADE
const LIFE_FLASK_HEAL_AMOUNT := 30
const MAGIC_FLASK_RESTORE_AMOUNT := 30
const BACKPACK_SIZE := 16
const HOTBAR_SIZE := 4
const HOTBAR_HP_INDEX := 0
const HOTBAR_MP_INDEX := 1
const ITEM_CATEGORY_HP_RECOVERY := "hp_recovery"
const ITEM_CATEGORY_MP_RECOVERY := "mp_recovery"
# (Old auto-level constants removed — now using souls-based manual leveling)

var claimed_rewards: Dictionary = {}
var unlocked_skills: Dictionary = {}
var unlocked_abilities: Dictionary = {}
var unlocked_styles: Dictionary = {}
var selected_skill_id: String = SKILL_MAGIC_BOLT
var selected_style_id: String = STYLE_SHORT_SWORD
var backpack_slots: Array = []
var hotbar_slots: Array[int] = []
var level: int = 1
var souls: int = 0
var vig: int = 10
var mnd: int = 10
var end: int = 10
var str_stat: int = 10
var dex: int = 10
var int_stat: int = 10
var vit: int = 10
var life_flask_max_charges: int = 1
var life_flask_charges: int = 1
var magic_flask_max_charges: int = 1
var magic_flask_charges: int = 1
var claimed_soul_sources: Dictionary = {}
var cleared_levels: Dictionary = {}
var pending_level_spawns: Dictionary = {}
var claimed_pickups: Dictionary = {}
var world_flags: Dictionary = {}
var discovered_save_points: Dictionary = {}
var defeated_enemies_since_bonfire: Dictionary = {}
var consumed_pickups_since_bonfire: Dictionary = {}
var has_runtime_vitals: bool = false
var runtime_hp: int = 0
var runtime_mp: int = 0
var runtime_sp: int = 0
var checkpoint_scene_path: String = DEFAULT_CHECKPOINT_SCENE
var checkpoint_level_id: String = DEFAULT_CHECKPOINT_LEVEL_ID
var checkpoint_spawn_id: String = SPAWN_START
var checkpoint_hp: int = -1
var checkpoint_mp: int = -1
var checkpoint_sp: int = -1
var checkpoint_life_flask_charges: int = -1
var checkpoint_magic_flask_charges: int = -1
var has_bonfire_checkpoint: bool = false
var fallen_souls_amount: int = 0
var fallen_souls_scene_path: String = ""
var fallen_souls_level_id: String = ""
var fallen_souls_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	reset_session()


func reset_session() -> void:
	claimed_rewards.clear()
	claimed_soul_sources.clear()
	cleared_levels.clear()
	pending_level_spawns.clear()
	claimed_pickups.clear()
	world_flags.clear()
	discovered_save_points.clear()
	defeated_enemies_since_bonfire.clear()
	consumed_pickups_since_bonfire.clear()
	has_runtime_vitals = false
	runtime_hp = 0
	runtime_mp = 0
	runtime_sp = 0
	checkpoint_scene_path = DEFAULT_CHECKPOINT_SCENE
	checkpoint_level_id = DEFAULT_CHECKPOINT_LEVEL_ID
	checkpoint_spawn_id = SPAWN_START
	checkpoint_hp = -1
	checkpoint_mp = -1
	checkpoint_sp = -1
	checkpoint_life_flask_charges = -1
	checkpoint_magic_flask_charges = -1
	has_bonfire_checkpoint = false
	_clear_fallen_souls(false)
	level = 1
	souls = 0
	vig = 10
	mnd = 10
	end = 10
	str_stat = 10
	dex = 10
	int_stat = 10
	vit = 10
	life_flask_max_charges = 1
	life_flask_charges = life_flask_max_charges
	magic_flask_max_charges = 1
	magic_flask_charges = magic_flask_max_charges
	unlocked_skills.clear()
	unlocked_skills[SKILL_MAGIC_BOLT] = true
	unlocked_abilities.clear()
	unlocked_styles.clear()
	unlocked_styles[STYLE_SHORT_SWORD] = true
	selected_skill_id = SKILL_MAGIC_BOLT
	selected_style_id = STYLE_SHORT_SWORD
	_initialize_inventory()
	changed.emit()


func is_reward_claimed(reward_id: String) -> bool:
	return claimed_rewards.has(reward_id)


func claim_reward(reward_id: String, _bonuses: Dictionary) -> bool:
	if is_reward_claimed(reward_id):
		return false

	claimed_rewards[reward_id] = true
	changed.emit()
	return true


func grant_souls(amount: int) -> Dictionary:
	if amount <= 0:
		return _souls_result(0)
	souls += amount
	changed.emit()
	return _souls_result(amount)


func grant_souls_once(source_id: String, amount: int) -> Dictionary:
	if source_id.is_empty() or amount <= 0 or claimed_soul_sources.has(source_id):
		return _souls_result(0)
	claimed_soul_sources[source_id] = true
	return grant_souls(amount)


func get_enemy_soul_reward(enemy: Node) -> int:
	if enemy == null:
		return 0
	var reward = enemy.get("soul_reward")
	if reward == null:
		return 0
	return maxi(0, int(reward))


func grant_enemy_souls(_source_prefix: String, enemy: Node, _stats: CombatStats = null) -> Dictionary:
	if enemy == null:
		return _souls_result(0)
	return grant_souls(get_enemy_soul_reward(enemy))


func grant_enemy_souls_once(source_prefix: String, enemy: Node, _stats: CombatStats = null) -> Dictionary:
	if enemy == null:
		return _souls_result(0)
	var source_id := "%s_%s" % [source_prefix, String(enemy.name)]
	return grant_souls_once(source_id, get_enemy_soul_reward(enemy))


func _souls_result(gained: int) -> Dictionary:
	return {
		"gained": gained,
		"old_level": level,
		"new_level": level,
		"leveled_up": false,
		"summary": "",
	}


func get_level() -> int:
	return level


func get_souls() -> int:
	return souls


func get_upgrade_cost(current_level: int) -> int:
	# Souls-like specific soul costs for early levels.
	var early_levels = [673, 673, 690, 707, 724, 741, 758, 775, 793, 811, 829, 847, 893]
	if current_level < early_levels.size():
		return early_levels[current_level]

	# Souls-like mathematical curve for later levels
	var x = float(current_level)
	return int(0.02 * x * x * x + 3.06 * x * x + 105.6 * x - 895.0)


func get_souls_display() -> String:
	return "%d" % souls


func refill_flasks() -> void:
	life_flask_charges = life_flask_max_charges
	magic_flask_charges = magic_flask_max_charges
	changed.emit()


func get_life_flask_display() -> String:
	return "%d/%d" % [life_flask_charges, life_flask_max_charges]


func get_magic_flask_display() -> String:
	return "%d/%d" % [magic_flask_charges, magic_flask_max_charges]


func use_life_flask(stats: CombatStats) -> Dictionary:
	if stats == null:
		return {"used": false, "message": "No target"}
	if life_flask_charges <= 0:
		return {"used": false, "message": "Life Flask is empty"}
	if stats.hp >= stats.max_hp:
		return {"used": false, "message": "HP is full"}

	var previous_hp: int = stats.hp
	life_flask_charges = max(0, life_flask_charges - 1)
	stats.set_hp(min(stats.max_hp, stats.hp + LIFE_FLASK_HEAL_AMOUNT))
	changed.emit()
	return {
		"used": true,
		"sound": "heal",
		"message": "Life Flask: +%d HP" % (stats.hp - previous_hp),
	}


func use_magic_flask(stats: CombatStats) -> Dictionary:
	if stats == null:
		return {"used": false, "message": "No target"}
	if magic_flask_charges <= 0:
		return {"used": false, "message": "Magic Flask is empty"}
	if stats.mp >= stats.max_mp:
		return {"used": false, "message": "MP is full"}

	var previous_mp: int = stats.mp
	magic_flask_charges = max(0, magic_flask_charges - 1)
	stats.set_mp(min(stats.max_mp, stats.mp + MAGIC_FLASK_RESTORE_AMOUNT))
	changed.emit()
	return {
		"used": true,
		"sound": "heal",
		"message": "Magic Flask: +%d MP" % (stats.mp - previous_mp),
	}


func is_flask_upgrade_item(item_id: String) -> bool:
	return _is_life_flask_upgrade(item_id) or _is_magic_flask_upgrade(item_id)


func add_flask_capacity(item_id: String, count: int = 1) -> bool:
	if count <= 0:
		return false
	if _is_life_flask_upgrade(item_id):
		life_flask_max_charges += count
		life_flask_charges = min(life_flask_max_charges, life_flask_charges + count)
		changed.emit()
		return true
	if _is_magic_flask_upgrade(item_id):
		magic_flask_max_charges += count
		magic_flask_charges = min(magic_flask_max_charges, magic_flask_charges + count)
		changed.emit()
		return true
	return false


func drop_souls_on_death(scene_path: String, level_id: String, death_position: Vector2) -> int:
	var dropped_amount: int = max(0, souls)
	_clear_fallen_souls(false)
	if dropped_amount <= 0:
		changed.emit()
		return 0

	souls = 0
	fallen_souls_amount = dropped_amount
	fallen_souls_scene_path = scene_path
	fallen_souls_level_id = level_id
	fallen_souls_position = death_position
	changed.emit()
	return dropped_amount


func has_fallen_souls() -> bool:
	return fallen_souls_amount > 0 and not fallen_souls_scene_path.is_empty()


func has_fallen_souls_for_scene(scene_path: String) -> bool:
	return has_fallen_souls() and fallen_souls_scene_path == scene_path


func get_fallen_souls_amount() -> int:
	return fallen_souls_amount


func get_fallen_souls_scene_path() -> String:
	return fallen_souls_scene_path


func get_fallen_souls_position() -> Vector2:
	return fallen_souls_position


func reclaim_fallen_souls(scene_path: String) -> int:
	if not has_fallen_souls_for_scene(scene_path):
		return 0

	var recovered: int = fallen_souls_amount
	_clear_fallen_souls(false)
	souls += recovered
	changed.emit()
	return recovered


func has_skill(skill_id: String) -> bool:
	return unlocked_skills.has(skill_id)


func unlock_skill(skill_id: String) -> bool:
	if skill_id.is_empty() or has_skill(skill_id):
		return false
	unlocked_skills[skill_id] = true
	changed.emit()
	return true


func set_selected_skill(skill_id: String) -> bool:
	if not has_skill(skill_id):
		return false
	selected_skill_id = skill_id
	changed.emit()
	return true


func get_selected_skill_id() -> String:
	if not has_skill(selected_skill_id):
		selected_skill_id = SKILL_MAGIC_BOLT
	return selected_skill_id


func get_skill_display_name(skill_id: String) -> String:
	match skill_id:
		SKILL_MAGIC_BOLT:
			return "Magic Bolt"
		SKILL_TOAD_BURST:
			return "Toad Burst"
		_:
			return "Unknown Skill"


func has_ability(ability_id: String) -> bool:
	return unlocked_abilities.has(ability_id)


func unlock_ability(ability_id: String) -> bool:
	if ability_id.is_empty() or has_ability(ability_id):
		return false
	if ability_id != ABILITY_DOUBLE_JUMP:
		return false
	unlocked_abilities[ability_id] = true
	changed.emit()
	return true


func get_ability_display_name(ability_id: String) -> String:
	match ability_id:
		ABILITY_DOUBLE_JUMP:
			return "Double Jump"
		_:
			return "Unknown Ability"


func set_selected_style(style_id: String) -> bool:
	if style_id != STYLE_SHORT_SWORD and style_id != STYLE_GREATSWORD:
		return false
	if not has_style(style_id):
		return false
	selected_style_id = style_id
	changed.emit()
	return true


func get_selected_style_id() -> String:
	if selected_style_id != STYLE_SHORT_SWORD and selected_style_id != STYLE_GREATSWORD:
		selected_style_id = STYLE_SHORT_SWORD
	if not has_style(selected_style_id):
		selected_style_id = STYLE_SHORT_SWORD
	return selected_style_id


func get_style_display_name(style_id: String) -> String:
	match style_id:
		STYLE_SHORT_SWORD:
			return "Short Sword"
		STYLE_GREATSWORD:
			return "Greatsword"
		_:
			return "Unknown Style"


func has_style(style_id: String) -> bool:
	return unlocked_styles.has(style_id)


func unlock_style(style_id: String) -> bool:
	if style_id.is_empty() or has_style(style_id):
		return false
	if style_id != STYLE_SHORT_SWORD and style_id != STYLE_GREATSWORD:
		return false
	unlocked_styles[style_id] = true
	changed.emit()
	return true


func mark_level_cleared(level_id: String) -> void:
	if level_id.is_empty():
		return
	if cleared_levels.has(level_id):
		return
	cleared_levels[level_id] = true
	changed.emit()


func is_level_cleared(level_id: String) -> bool:
	return cleared_levels.has(level_id)


func set_next_level_spawn(level_id: String, spawn_id: String) -> void:
	if level_id.is_empty():
		return
	pending_level_spawns[level_id] = spawn_id


func consume_next_level_spawn(level_id: String) -> String:
	var spawn_id := String(pending_level_spawns.get(level_id, SPAWN_START))
	pending_level_spawns.erase(level_id)
	if spawn_id == SPAWN_EXIT or spawn_id == SPAWN_SECRET or spawn_id == SPAWN_SAVE or spawn_id == SPAWN_BOSS_LOOP or spawn_id == SPAWN_BOSS_RIGHT:
		return spawn_id
	return SPAWN_START


func is_pickup_claimed(pickup_id: String) -> bool:
	return not pickup_id.is_empty() and claimed_pickups.has(pickup_id)


func claim_pickup(pickup_id: String) -> void:
	if pickup_id.is_empty():
		return
	claimed_pickups[pickup_id] = true
	changed.emit()


func mark_enemy_defeated_since_bonfire(level_id: String, enemy: Node) -> void:
	var state_id := _enemy_state_id(level_id, enemy)
	if state_id.is_empty():
		return
	defeated_enemies_since_bonfire[state_id] = true
	changed.emit()


func is_enemy_defeated_since_bonfire(level_id: String, enemy: Node) -> bool:
	var state_id := _enemy_state_id(level_id, enemy)
	return not state_id.is_empty() and defeated_enemies_since_bonfire.has(state_id)


func mark_pickup_consumed_since_bonfire(pickup_id: String) -> void:
	if pickup_id.is_empty():
		return
	consumed_pickups_since_bonfire[pickup_id] = true
	changed.emit()


func is_pickup_consumed_since_bonfire(pickup_id: String) -> bool:
	return not pickup_id.is_empty() and consumed_pickups_since_bonfire.has(pickup_id)


func is_world_flag_set(flag_id: String) -> bool:
	return not flag_id.is_empty() and world_flags.has(flag_id)


func set_world_flag(flag_id: String) -> void:
	if flag_id.is_empty():
		return
	world_flags[flag_id] = true
	changed.emit()


func get_world_flag_display_name(flag_id: String) -> String:
	match flag_id:
		MOLE_PASS_FLAG:
			return "City Pass"
		LEVEL_02_SECRET_TELEPORTER_FLAG:
			return "Boss Sigil"
		SECRET_ROOM_BOSS_TELEPORTER_ACTIVE_FLAG:
			return "NPC Link"
		LEVEL_03_BOSS_LOOP_TELEPORTER_ACTIVE_FLAG:
			return "Boss Loop Link"
		ELITE_ROOM_BIRD_DEFEATED_FLAG:
			return "Elite Room Clear"
		SECOND_AREA_02_CRYSTAL_HUNTER_DEFEATED_FLAG:
			return "Crystal Hunter Clear"
		_:
			return "Key Item"


func discover_save_point(save_point_id: String) -> void:
	if get_save_point_data(save_point_id).is_empty():
		return
	if discovered_save_points.has(save_point_id):
		return
	discovered_save_points[save_point_id] = true
	changed.emit()


func is_save_point_discovered(save_point_id: String) -> bool:
	return not save_point_id.is_empty() and discovered_save_points.has(save_point_id)


func get_save_point_destinations(current_save_point_id: String) -> Array[Dictionary]:
	var destinations: Array[Dictionary] = []
	for save_point_id in _all_save_point_ids():
		if save_point_id == current_save_point_id:
			continue
		if not is_save_point_discovered(save_point_id):
			continue
		var data := get_save_point_data(save_point_id)
		if not data.is_empty():
			destinations.append(data)
	return destinations


func get_save_point_data(save_point_id: String) -> Dictionary:
	match save_point_id:
		SAVE_POINT_SAVE_ROOM:
			return {
				"id": SAVE_POINT_SAVE_ROOM,
				"display_name": "Save Room",
				"scene_path": "res://scenes/levels/SaveRoom.tscn",
				"level_id": "save_room",
				"spawn_id": SPAWN_SAVE,
			}
		SAVE_POINT_SECOND_AREA_03:
			return {
				"id": SAVE_POINT_SECOND_AREA_03,
				"display_name": "Area 2-3 Save",
				"scene_path": "res://scenes/levels/SecondArea03.tscn",
				"level_id": "second_area_03",
				"spawn_id": SPAWN_SAVE,
			}
		_:
			return {}


func _all_save_point_ids() -> Array[String]:
	return [
		SAVE_POINT_SAVE_ROOM,
		SAVE_POINT_SECOND_AREA_03,
	]


func capture_stats(stats: CombatStats) -> void:
	if stats == null or stats.hp <= 0:
		return
	has_runtime_vitals = true
	runtime_hp = stats.hp
	runtime_mp = stats.mp
	runtime_sp = stats.sp


func save_checkpoint(stats: CombatStats, scene_path: String, level_id: String, spawn_id: String = SPAWN_START, recover_before_save: bool = true) -> void:
	if stats == null:
		return
	if recover_before_save:
		stats.reset()
	capture_stats(stats)
	checkpoint_scene_path = scene_path
	checkpoint_level_id = level_id
	checkpoint_spawn_id = spawn_id
	checkpoint_hp = stats.hp
	checkpoint_mp = stats.mp
	checkpoint_sp = stats.sp
	checkpoint_life_flask_charges = life_flask_charges
	checkpoint_magic_flask_charges = magic_flask_charges
	changed.emit()


func activate_bonfire(stats: CombatStats, scene_path: String, level_id: String, spawn_id: String = SPAWN_SAVE, recover_before_save: bool = false) -> void:
	if stats == null:
		return
	has_bonfire_checkpoint = true
	refresh_world_state_at_bonfire()
	refill_flasks()
	save_checkpoint(stats, scene_path, level_id, spawn_id, recover_before_save)


func refresh_world_state_at_bonfire() -> void:
	defeated_enemies_since_bonfire.clear()
	consumed_pickups_since_bonfire.clear()
	changed.emit()


func prepare_checkpoint_respawn() -> void:
	if not has_bonfire_checkpoint:
		checkpoint_scene_path = DEFAULT_CHECKPOINT_SCENE
		checkpoint_level_id = DEFAULT_CHECKPOINT_LEVEL_ID
		checkpoint_spawn_id = SPAWN_START
		checkpoint_hp = -1
		checkpoint_mp = -1
		checkpoint_sp = -1
		checkpoint_life_flask_charges = life_flask_max_charges
		checkpoint_magic_flask_charges = magic_flask_max_charges
		life_flask_charges = life_flask_max_charges
		magic_flask_charges = magic_flask_max_charges
		has_runtime_vitals = false
		set_next_level_spawn(DEFAULT_CHECKPOINT_LEVEL_ID, SPAWN_START)
		changed.emit()
		return
	set_next_level_spawn(checkpoint_level_id, checkpoint_spawn_id)
	if checkpoint_life_flask_charges >= 0:
		life_flask_charges = clampi(checkpoint_life_flask_charges, 0, life_flask_max_charges)
	if checkpoint_magic_flask_charges >= 0:
		magic_flask_charges = clampi(checkpoint_magic_flask_charges, 0, magic_flask_max_charges)
	if checkpoint_hp < 0:
		has_runtime_vitals = false
		changed.emit()
		return
	has_runtime_vitals = true
	runtime_hp = checkpoint_hp
	runtime_mp = checkpoint_mp
	runtime_sp = checkpoint_sp
	changed.emit()


func get_checkpoint_scene_path() -> String:
	return checkpoint_scene_path


func set_default_checkpoint(scene_path: String, level_id: String, spawn_id: String = SPAWN_START) -> void:
	if scene_path.is_empty() or level_id.is_empty():
		return
	checkpoint_scene_path = scene_path
	checkpoint_level_id = level_id
	checkpoint_spawn_id = spawn_id
	checkpoint_hp = -1
	checkpoint_mp = -1
	checkpoint_sp = -1
	checkpoint_life_flask_charges = -1
	checkpoint_magic_flask_charges = -1
	has_bonfire_checkpoint = false
	has_runtime_vitals = false
	set_next_level_spawn(level_id, spawn_id)
	changed.emit()


func restore_vitals_to(stats: CombatStats) -> void:
	if stats == null:
		return
	if has_runtime_vitals:
		stats.set_hp(clampi(runtime_hp, 1, stats.max_hp))
		stats.set_mp(clampi(runtime_mp, 0, stats.max_mp))
		stats.set_sp(clampi(runtime_sp, 0, stats.max_sp))
	else:
		stats.reset()
		capture_stats(stats)


func add_item(item_id: String, count: int = 1) -> bool:
	if item_id.is_empty() or count <= 0:
		return false

	for index in range(backpack_slots.size()):
		var slot: Dictionary = backpack_slots[index]
		if String(slot.get("item_id", "")) == item_id:
			slot["count"] = int(slot.get("count", 0)) + count
			_auto_assign_restricted_hotbar_for_item(item_id, index)
			changed.emit()
			return true

	for index in range(backpack_slots.size()):
		var slot: Dictionary = backpack_slots[index]
		if String(slot.get("item_id", "")).is_empty():
			slot["item_id"] = item_id
			slot["count"] = count
			_auto_assign_restricted_hotbar_for_item(item_id, index)
			changed.emit()
			return true

	return false


func get_backpack_slot(index: int) -> Dictionary:
	if index < 0 or index >= backpack_slots.size():
		return {}
	return backpack_slots[index]


func get_hotbar_assignment(index: int) -> int:
	if index < 0 or index >= hotbar_slots.size():
		return -1
	if index == HOTBAR_HP_INDEX or index == HOTBAR_MP_INDEX:
		return -1
	var required_category := get_hotbar_required_category(index)
	if required_category.is_empty():
		return hotbar_slots[index]
	if _backpack_slot_matches_category(hotbar_slots[index], required_category):
		return hotbar_slots[index]
	return -1


func get_hotbar_required_category(index: int) -> String:
	match index:
		_:
			return ""


func get_hotbar_requirement_name(index: int) -> String:
	match get_hotbar_required_category(index):
		ITEM_CATEGORY_HP_RECOVERY:
			return "HP recovery item"
		ITEM_CATEGORY_MP_RECOVERY:
			return "MP recovery item"
		_:
			return ""


func assign_hotbar_slot(hotbar_index: int, backpack_index: int) -> bool:
	if hotbar_index < 0 or hotbar_index >= HOTBAR_SIZE:
		return false
	if hotbar_index == HOTBAR_HP_INDEX or hotbar_index == HOTBAR_MP_INDEX:
		return false
	if backpack_index < 0 or backpack_index >= BACKPACK_SIZE:
		return false
	var slot := get_backpack_slot(backpack_index)
	var item_id := String(slot.get("item_id", ""))
	if item_id.is_empty() or int(slot.get("count", 0)) <= 0:
		return false
	var required_category := get_hotbar_required_category(hotbar_index)
	if not required_category.is_empty() and _get_item_category(item_id) != required_category:
		return false
	hotbar_slots[hotbar_index] = backpack_index
	changed.emit()
	return true


func clear_hotbar_slot(hotbar_index: int) -> bool:
	if hotbar_index < 0 or hotbar_index >= HOTBAR_SIZE:
		return false
	if hotbar_index == HOTBAR_HP_INDEX or hotbar_index == HOTBAR_MP_INDEX:
		return false
	if hotbar_slots[hotbar_index] < 0:
		return false
	hotbar_slots[hotbar_index] = -1
	changed.emit()
	return true


func use_hotbar_item(hotbar_index: int, stats: CombatStats, _actor: Node2D = null) -> Dictionary:
	if hotbar_index < 0 or hotbar_index >= HOTBAR_SIZE:
		return {"used": false, "message": "Invalid item slot"}
	if stats == null:
		return {"used": false, "message": "No target"}
	if hotbar_index == HOTBAR_HP_INDEX:
		return use_life_flask(stats)
	if hotbar_index == HOTBAR_MP_INDEX:
		return use_magic_flask(stats)

	var backpack_index := get_hotbar_assignment(hotbar_index)
	if backpack_index < 0 or backpack_index >= BACKPACK_SIZE:
		return {"used": false, "message": "No item assigned"}

	var slot := get_backpack_slot(backpack_index)
	var item_id := String(slot.get("item_id", ""))
	var count := int(slot.get("count", 0))
	if item_id.is_empty() or count <= 0:
		hotbar_slots[hotbar_index] = -1
		changed.emit()
		return {"used": false, "message": "No item assigned"}

	match item_id:
		ITEM_HP_DRAUGHT:
			if stats.hp >= stats.max_hp:
				return {"used": false, "message": "HP is full"}
			var previous_hp := stats.hp
			stats.set_hp(min(stats.max_hp, stats.hp + 30))
			_consume_backpack_item(backpack_index, 1)
			return {
				"used": true,
				"sound": "heal",
				"message": "%s used: +%d HP" % [get_item_display_name(item_id), stats.hp - previous_hp],
			}
		ITEM_MP_DRAUGHT:
			if stats.mp >= stats.max_mp:
				return {"used": false, "message": "MP is full"}
			var previous_mp := stats.mp
			stats.set_mp(min(stats.max_mp, stats.mp + 30))
			_consume_backpack_item(backpack_index, 1)
			return {
				"used": true,
				"sound": "heal",
				"message": "%s used: +%d MP" % [get_item_display_name(item_id), stats.mp - previous_mp],
			}
		_:
			return {"used": false, "message": "Item cannot be used"}


func get_item_display_name(item_id: String) -> String:
	match item_id:
		ITEM_LIFE_FLASK_UPGRADE, LEGACY_ITEM_HP_DRAUGHT:
			return "Life Flask"
		ITEM_MAGIC_FLASK_UPGRADE, LEGACY_ITEM_MP_DRAUGHT:
			return "Magic Flask"
		_:
			return "Unknown Item"


func get_item_description(item_id: String) -> String:
	match item_id:
		ITEM_LIFE_FLASK_UPGRADE, LEGACY_ITEM_HP_DRAUGHT:
			return "Increases Life Flask uses by 1."
		ITEM_MAGIC_FLASK_UPGRADE, LEGACY_ITEM_MP_DRAUGHT:
			return "Increases Magic Flask uses by 1."
		_:
			return ""


func apply_to(stats: CombatStats) -> void:
	if stats == null:
		return

	stats.max_hp = get_derived_max_hp()
	stats.max_mp = get_derived_max_mp()
	stats.max_sp = get_derived_max_sp()
	stats.defense = get_derived_defense()
	stats.attack = get_short_sword_attack(15)

	restore_vitals_to(stats)


func apply_level_up_to(stats: CombatStats) -> void:
	if stats == null:
		return

	stats.max_hp = get_derived_max_hp()
	stats.max_mp = get_derived_max_mp()
	stats.max_sp = get_derived_max_sp()
	stats.defense = get_derived_defense()
	stats.attack = get_short_sword_attack(15)

	# Heal to new maximums after leveling up (Souls-like bonfire behavior)
	stats.set_hp(stats.max_hp)
	stats.set_mp(stats.max_mp)
	stats.set_sp(stats.max_sp)
	capture_stats(stats)

func get_derived_max_hp(simulated_vig: int = -1) -> int:
	var v := vig if simulated_vig < 0 else simulated_vig
	if v <= 40:
		return 100 + int(float(v - 10) / 30.0 * 200.0)
	elif v <= 60:
		return 300 + int(float(v - 40) / 20.0 * 100.0)
	else:
		return 400 + int(float(v - 60) / 39.0 * 50.0)

func get_derived_max_mp(simulated_mnd: int = -1) -> int:
	var m := mnd if simulated_mnd < 0 else simulated_mnd
	if m <= 40:
		return 50 + int(float(m - 10) / 30.0 * 100.0)
	elif m <= 60:
		return 150 + int(float(m - 40) / 20.0 * 50.0)
	else:
		return 200 + int(float(m - 60) / 39.0 * 25.0)

func get_derived_max_sp(simulated_end: int = -1) -> int:
	var e := end if simulated_end < 0 else simulated_end
	if e <= 30:
		return 30 + (e - 10)
	else:
		return 50 + int(float(e - 30) / 2.0)

func get_derived_defense(simulated_end: int = -1, simulated_vit: int = -1) -> int:
	var e := end if simulated_end < 0 else simulated_end
	var v := vit if simulated_vit < 0 else simulated_vit
	return 3 + int(floor((e - 10) / 3.0)) + int(floor((v - 10) / 1.0))

func get_short_sword_attack(base_weapon_attack: int = 15, simulated_dex: int = -1) -> int:
	var d := dex if simulated_dex < 0 else simulated_dex
	return base_weapon_attack + (d - 10)

func get_greatsword_attack(base_weapon_attack: int = 15, simulated_str: int = -1) -> int:
	var s := str_stat if simulated_str < 0 else simulated_str
	return base_weapon_attack + int(floor(float(s - 10) * 1.5))


func _initialize_inventory() -> void:
	backpack_slots.clear()
	for _index in range(BACKPACK_SIZE):
		backpack_slots.append({
			"item_id": "",
			"count": 0,
		})
	hotbar_slots.clear()
	for _index in range(HOTBAR_SIZE):
		hotbar_slots.append(-1)


func _auto_assign_restricted_hotbar_for_item(item_id: String, backpack_index: int) -> void:
	var item_category := _get_item_category(item_id)
	var hotbar_index := _hotbar_index_for_category(item_category)
	if hotbar_index < 0:
		return
	if _backpack_slot_matches_category(hotbar_slots[hotbar_index], item_category):
		return
	hotbar_slots[hotbar_index] = backpack_index


func _hotbar_index_for_category(item_category: String) -> int:
	match item_category:
		ITEM_CATEGORY_HP_RECOVERY:
			return HOTBAR_HP_INDEX
		ITEM_CATEGORY_MP_RECOVERY:
			return HOTBAR_MP_INDEX
		_:
			return -1


func _get_item_category(item_id: String) -> String:
	match item_id:
		ITEM_LIFE_FLASK_UPGRADE, LEGACY_ITEM_HP_DRAUGHT:
			return ITEM_CATEGORY_HP_RECOVERY
		ITEM_MAGIC_FLASK_UPGRADE, LEGACY_ITEM_MP_DRAUGHT:
			return ITEM_CATEGORY_MP_RECOVERY
		_:
			return ""


func _backpack_slot_matches_category(backpack_index: int, item_category: String) -> bool:
	if backpack_index < 0 or backpack_index >= BACKPACK_SIZE:
		return false
	if item_category.is_empty():
		return false
	var slot := get_backpack_slot(backpack_index)
	return _get_item_category(String(slot.get("item_id", ""))) == item_category and int(slot.get("count", 0)) > 0


func _is_life_flask_upgrade(item_id: String) -> bool:
	return item_id == ITEM_LIFE_FLASK_UPGRADE or item_id == LEGACY_ITEM_HP_DRAUGHT


func _is_magic_flask_upgrade(item_id: String) -> bool:
	return item_id == ITEM_MAGIC_FLASK_UPGRADE or item_id == LEGACY_ITEM_MP_DRAUGHT


func _consume_backpack_item(backpack_index: int, count: int) -> void:
	if backpack_index < 0 or backpack_index >= BACKPACK_SIZE:
		return
	var slot := get_backpack_slot(backpack_index)
	slot["count"] = max(0, int(slot.get("count", 0)) - count)
	if int(slot["count"]) <= 0:
		slot["item_id"] = ""
		slot["count"] = 0
		for index in range(hotbar_slots.size()):
			if hotbar_slots[index] == backpack_index:
				hotbar_slots[index] = -1
	changed.emit()


func _clear_fallen_souls(emit_changed: bool = true) -> void:
	fallen_souls_amount = 0
	fallen_souls_scene_path = ""
	fallen_souls_level_id = ""
	fallen_souls_position = Vector2.ZERO
	if emit_changed:
		changed.emit()


func _enemy_state_id(level_id: String, enemy: Node) -> String:
	if level_id.is_empty() or enemy == null:
		return ""
	return "%s/%s" % [level_id, String(enemy.name)]
