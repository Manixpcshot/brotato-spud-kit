extends Node

const SEAT = 1
const DEVICE = 11
const MOVE_ACTIONS = ["analog_move_right_11", "analog_move_left_11", "analog_move_down_11", "analog_move_up_11"]
const DIRECTIONS = [Vector2.RIGHT, Vector2(1, 1), Vector2.DOWN, Vector2(-1, 1),
	Vector2.LEFT, Vector2(-1, -1), Vector2.UP, Vector2(1, -1)]
const SHOP_SCENE = "res://ui/menus/shop/coop_shop.tscn"
const PREFERENCES = [
	[WeaponType.MELEE, ["stat_melee_damage", "stat_attack_speed"]],
	[WeaponType.RANGED, ["stat_ranged_damage", "stat_attack_speed"]],
	[-1, ["stat_max_hp", "stat_armor", "stat_dodge"]]
]
const STYLE_NAMES = ["Random", "Melee", "Ranged", "Defense"]
const DISTANCE_NAMES = ["Close", "Medium", "Wide"]
const DISTANCE_RANGES = [Vector2(235, 285), Vector2(280, 380), Vector2(390, 460)]

var joined = false
var elapsed = 0.0
var boosted = false
var rng = RandomNumberGenerator.new()
var preference = 0
var style_setting = 0
var distance_setting = 1
var shop_id = 0
var shop_purchases = 0
var orbit_angle = 0.0
var orbit_radius = 310.0
var orbit_direction = 1.0
var steering = Vector2.ZERO
var desired_steering = Vector2.ZERO


func can_join() -> bool:
	var scene = get_tree().current_scene
	return (
		is_instance_valid(scene)
		and scene.filename == MenuData.title_screen_scene
		and not DEVICE in Input.get_connected_joypads()
	)


func backup_saved_run() -> bool:
	var loader = ProgressDataLoaderV3.new(ProgressData.SAVE_DIR, ProgressData.current_profile_id)
	var source: String = loader.run_save_path
	var backup = "%s.spud-%d-%d.bak" % [source, OS.get_unix_time(), OS.get_ticks_msec()]
	return Directory.new().copy(source, backup) == OK


func join() -> bool:
	if not can_join():
		return false
	var character = null
	for candidate in ItemService.get_characters():
		if candidate.my_id == "character_well_rounded":
			character = candidate
			break
	var starter = null
	for weapon in ItemService.get_weapons():
		if weapon.tier == 0 and weapon.my_id.begins_with("weapon_stick"):
			starter = weapon
			break
	if character == null or starter == null:
		return false
	for action in InputMap.get_actions():
		var name = str(action)
		if name.ends_with("_7"):
			var bot_action = name.trim_suffix("_7") + "_%d" % DEVICE
			if not InputMap.has_action(bot_action):
				InputMap.add_action(bot_action)
	for action in MOVE_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.1)
	RunData.reset()
	RunData.set_coop_run(true)
	RunData.play_mode = RunData.PlayMode.COOP
	CoopService.clear()
	CoopService._add_player(CoopService.KEYBOARD_REMAPPED_DEVICE_ID, CoopService.PlayerType.KEYBOARD_AND_MOUSE)
	CoopService._add_player(DEVICE, CoopService.PlayerType.KEYBOARD_AND_MOUSE)
	RunData.set_player_count(2)
	for player_index in range(2):
		RunData.add_character(character, player_index)
		RunData.add_weapon(starter, player_index, true)
	RunData.add_starting_items_and_weapons()
	joined = true
	boosted = false
	rng.randomize()
	set_style(style_setting)
	set_distance(distance_setting)
	orbit_direction = -1.0 if rng.randf() < 0.5 else 1.0
	orbit_angle = rng.randf_range(0.0, TAU)
	shop_id = 0
	get_tree().call_deferred("change_scene", MenuData.game_scene)
	return true


func set_style(index: int) -> void:
	style_setting = clamp(index, 0, STYLE_NAMES.size() - 1)
	preference = rng.randi_range(0, PREFERENCES.size() - 1) if style_setting == 0 else style_setting - 1


func set_distance(index: int) -> void:
	distance_setting = clamp(index, 0, DISTANCE_RANGES.size() - 1)
	var limits = DISTANCE_RANGES[distance_setting]
	orbit_radius = rng.randf_range(limits.x, limits.y)


func stop() -> void:
	joined = false
	_move(Vector2.ZERO)


func _move(direction: Vector2) -> void:
	var components = [direction.x, -direction.x, direction.y, -direction.y]
	for index in MOVE_ACTIONS.size():
		var action = MOVE_ACTIONS[index]
		if not InputMap.has_action(action):
			continue
		if components[index] > 0.0:
			Input.action_press(action, components[index])
		elif Input.is_action_pressed(action):
			Input.action_release(action)


func _process(delta: float) -> void:
	if not joined:
		return
	var scene = get_tree().current_scene
	if not is_instance_valid(scene):
		return
	if not RunData.is_coop_run or CoopService.get_remapped_player_device(SEAT) != DEVICE:
		stop()
		return
	if scene.filename == MenuData.game_scene and not get_tree().paused:
		steering = steering.linear_interpolate(desired_steering, min(1.0, delta * 8.0))
		_move(steering)
	else:
		steering = Vector2.ZERO
		desired_steering = Vector2.ZERO
		_move(Vector2.ZERO)
	elapsed += delta
	if elapsed < 0.13:
		return
	elapsed = 0.0
	if scene.filename == MenuData.game_scene:
		_play_wave(scene)
	elif scene.filename == SHOP_SCENE and not get_tree().paused:
		_ready_at_shop(scene)


func _play_wave(scene: Node) -> void:
	var upgrades = scene._upgrades_ui
	if upgrades.visible and upgrades._player_is_choosing[SEAT]:
		desired_steering = Vector2.ZERO
		var panel = upgrades._get_player_container(SEAT)
		if panel.is_showing_item():
			if panel._take_button.disabled:
				panel._on_DiscardButton_pressed()
			else:
				panel._on_TakeButton_pressed()
		elif not panel._old_upgrades.empty():
			panel._on_choose_button_pressed(panel._old_upgrades[0])
		return
	if get_tree().paused or scene._players.size() <= SEAT:
		return
	var bot = scene._players[SEAT]
	var human = scene._players[0]
	if not is_instance_valid(bot) or bot.dead or not is_instance_valid(human):
		desired_steering = Vector2.ZERO
		return
	if not boosted:
		boosted = true
		RunData.add_stat(Keys.stat_max_hp_hash, 28, SEAT)
		RunData.add_stat(Keys.stat_percent_damage_hash, 65, SEAT)
		RunData.add_stat(Keys.stat_speed_hash, 22, SEAT)
		RunData.add_stat(Keys.stat_armor_hash, 9, SEAT)
	orbit_angle += orbit_direction * 0.075
	desired_steering = _pick_direction(bot.global_position, human.global_position, scene._entity_spawner.get_all_enemies(false))


func _pick_direction(position: Vector2, ally: Vector2, enemies: Array) -> Vector2:
	var arena = ZoneService.current_zone_rect.grow(-65.0)
	var target = ally + Vector2(cos(orbit_angle), sin(orbit_angle)) * orbit_radius
	if arena.size.x > 0.0 and arena.size.y > 0.0:
		target.x = clamp(target.x, arena.position.x, arena.end.x)
		target.y = clamp(target.y, arena.position.y, arena.end.y)
	var nearby = []
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.global_position.distance_squared_to(position) < 400.0 * 400.0:
			nearby.append(enemy.global_position)
	var best_score = -INF
	var best = Vector2.ZERO
	for direction in DIRECTIONS + [Vector2.ZERO]:
		var step = direction.normalized()
		var candidate = position + step * 90.0
		var separation = candidate.distance_to(ally)
		var score = -candidate.distance_to(target) * 0.52 + step.dot(steering) * 25.0
		score -= max(0.0, 210.0 - separation) * 1.6
		score -= max(0.0, separation - orbit_radius - 140.0) * 0.9
		if arena.size.x > 0.0 and arena.size.y > 0.0 and not arena.has_point(candidate):
			score -= 250.0
		for enemy_position in nearby:
			score -= max(0.0, 165.0 - candidate.distance_to(enemy_position)) * 1.5
		if score > best_score:
			best_score = score
			best = step
	return best


func _ready_at_shop(shop: Node) -> void:
	if shop.get_instance_id() != shop_id:
		shop_id = shop.get_instance_id()
		shop_purchases = 0
	if shop._player_pressed_go_button[SEAT]:
		return
	var inventory = shop._get_shop_items_container(SEAT)
	if shop._player_pressed_go_button[0] or shop_purchases >= 3:
		shop._on_GoButton_pressed(SEAT)
		return
	if inventory._is_delay_active:
		return

	var best = null
	var top_score = -INF
	for slot in inventory._shop_items:
		if not is_instance_valid(slot) or not slot.active or slot.locked or slot.item_data == null:
			continue
		var item = slot.item_data
		if item.is_meca or slot.value > RunData.get_player_currency(SEAT):
			continue
		if item is WeaponData:
			if not inventory._can_weapon_be_bought(slot):
				continue
		elif item.get_category() != Category.ITEM or RunData.get_remaining_max_nb_item(item, SEAT) <= 0:
			continue
		var score = _purchase_score(item, slot.value)
		if score > top_score:
			best = slot
			top_score = score

	if best == null:
		shop._on_GoButton_pressed(SEAT)
		return
	# Go through the game's buy handler, which deactivates the slot and starts its cooldown.
	inventory.on_shop_item_buy_button_pressed(best)
	shop_purchases += 1


func _purchase_score(item: Resource, cost: int) -> float:
	var taste = PREFERENCES[preference]
	var score = item.tier * 1.5 + rng.randf_range(0.0, 5.0) - cost * 0.015
	if item is WeaponData:
		score += 4.0 if RunData.get_player_weapons(SEAT).size() < 4 else 0.0
		if item.type == taste[0]:
			score += 6.0
	else:
		for effect in item.effects:
			if Keys.hash_to_string.get(effect.key_hash, "") in taste[1] and typeof(effect.value) in [TYPE_REAL, TYPE_INT]:
				score += clamp(float(effect.value) * 0.85, -8.0, 8.0)
	return score
