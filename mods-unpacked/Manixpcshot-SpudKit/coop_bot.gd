extends Node

const SEAT = 1
const DEVICE = 11
const MOVE_ACTIONS = ["analog_move_right_11", "analog_move_left_11", "analog_move_down_11", "analog_move_up_11"]
const DIRECTIONS = [Vector2.RIGHT, Vector2(1, 1), Vector2.DOWN, Vector2(-1, 1),
	Vector2.LEFT, Vector2(-1, -1), Vector2.UP, Vector2(1, -1)]

var joined = false
var elapsed = 0.0
var boosted = false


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
	get_tree().call_deferred("change_scene", MenuData.game_scene)
	return true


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
	elapsed += delta
	if elapsed < 0.13:
		return
	elapsed = 0.0
	if scene.filename != MenuData.game_scene:
		_move(Vector2.ZERO)
	if scene.filename == MenuData.game_scene:
		_play_wave(scene)
	elif scene.filename == "res://ui/menus/shop/coop_shop.tscn" and not get_tree().paused:
		_ready_at_shop(scene)


func _play_wave(scene: Node) -> void:
	var upgrades = scene._upgrades_ui
	if upgrades.visible and upgrades._player_is_choosing[SEAT]:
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
		return
	if not boosted:
		boosted = true
		RunData.add_stat(Keys.stat_max_hp_hash, 28, SEAT)
		RunData.add_stat(Keys.stat_percent_damage_hash, 65, SEAT)
		RunData.add_stat(Keys.stat_speed_hash, 22, SEAT)
		RunData.add_stat(Keys.stat_armor_hash, 9, SEAT)
	_move(_pick_direction(bot.global_position, human.global_position, scene._entity_spawner.get_all_enemies(false)))


func _pick_direction(position: Vector2, ally: Vector2, enemies: Array) -> Vector2:
	var best_score = -INF
	var best = Vector2.ZERO
	for direction in DIRECTIONS:
		var step = direction.normalized()
		var candidate = position + step * 125
		var score = -abs(candidate.distance_to(ally) - 155) * 0.45
		for enemy in enemies:
			if not is_instance_valid(enemy) or enemy.global_position.distance_squared_to(position) > 400 * 400:
				continue
			var distance = candidate.distance_to(enemy.global_position)
			score -= max(0.0, 170.0 - distance) * 1.4
		if score > best_score:
			best_score = score
			best = step
	return best


func _ready_at_shop(shop: Node) -> void:
	if shop._player_pressed_go_button[SEAT]:
		return
	for slot in shop._get_shop_items_container(SEAT)._shop_items:
		if not is_instance_valid(slot) or not slot.active or slot.locked or slot.item_data == null:
			continue
		var item = slot.item_data
		if item.is_meca or slot.value > RunData.get_player_gold(SEAT):
			continue
		if item is WeaponData and RunData.has_weapon_slot_available(item, SEAT):
			shop.on_shop_item_bought(slot, SEAT)
			break
	shop._on_GoButton_pressed(SEAT)
