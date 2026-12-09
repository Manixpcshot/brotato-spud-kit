extends "res://singletons/run_data.gd"

var spud_kit_multiplier = 1


func reset(restart: bool = false) -> void:
	spud_kit_multiplier = 1
	.reset(restart)


func add_gold(value: int, player_index: int) -> void:
	if value > 0 and player_index == 0 and not is_coop_run and spud_kit_multiplier > 1:
		var current = get_player_gold(player_index)
		value = max(value, min(value * spud_kit_multiplier, 999999 - current))
	.add_gold(value, player_index)


func spud_kit_set_materials(value: int) -> void:
	players_data[0].gold = value
	emit_signal("gold_changed", value, 0)


func spud_kit_set_stat(stat_key: int, value: int) -> void:
	players_data[0].effects[stat_key] = value
	LinkedStats.reset_player(0)
	emit_signal("stats_updated", 0)
