extends Node

const ROOT = "res://mods-unpacked/Manixpcshot-SpudKit/"
const SETTINGS = "user://spud_kit.cfg"
const INK = Color("#130f1d")
const CARD = Color("#221a31")
const PAPER = Color("#f9f2eb")
const MUTED = Color("#c2b5cf")
const ACCENT = Color("#e6f577")
const GOLD = Color("#ffb76b")
const FONT = preload("res://resources/fonts/raw/Anybody-Medium.ttf")
const MULTIPLIERS = [1, 2, 3, 5, 10, 25, 50, 100]
const SECTION_ART = ["materials", "gear", "achievements", "display"]
const SECTION_TITLES = ["Materials vault", "Gear catalog", "Steam achievements", "Display & HUD"]
const SECTION_DETAILS = [
	"Set your Materials balance and multiply gains.",
	"Add items and weapons from the solo shop.",
	"Browse locked achievements and review their requirements.",
	"Choose what the performance HUD displays."
]
const SECTION_COLORS = [GOLD, Color("#6de9e5"), Color("#d3aeff"), Color("#a5f3b1")]

var layer: CanvasLayer
var overlay: Control
var frame: PanelContainer
var views: TabContainer
var hud: PanelContainer
var hud_label: Label
var status: Label
var wallet: Label
var session: Label
var amount: SpinBox
var multiplier: OptionButton
var catalog: ItemList
var filter: LineEdit
var category: OptionButton
var quantity: SpinBox
var item_info: Label
var grant: Button
var achievement_list: ItemList
var achievement_filter: LineEdit
var locked_only: CheckButton
var achievement_info: Label
var achievement_count: Label
var unlock_one: Button
var unlock_all: Button
var tween: Tween
var art_tween: Tween
var hero: Panel
var hero_image: TextureRect
var hero_title: Label
var hero_detail: Label
var hero_textures = []
var run: Node
var steam: Object
var active_scene: Node
var previous_focus: Control
var previous_mouse_mode = Input.MOUSE_MODE_VISIBLE
var menu_open = false
var paused_by_menu = false
var hud_visible = true
var hud_right = false
var motion = true
var artwork = true
var sample = 0.0
var confirmed_action = ""
var confirmation_until = 0
var achievement_count_loaded = 0


func _init() -> void:
	ModLoaderMod.install_script_extension(ROOT + "materials.gd")


func _ready() -> void:
	pause_mode = Node.PAUSE_MODE_PROCESS
	call_deferred("_start")


func _start() -> void:
	run = get_node("/root/RunData")
	if Engine.has_singleton("Steam"):
		steam = Engine.get_singleton("Steam")
	var config = ConfigFile.new()
	if config.load(SETTINGS) == OK:
		hud_visible = config.get_value("display", "hud", true) == true
		hud_right = config.get_value("display", "right", false) == true
		motion = config.get_value("display", "motion", true) == true
		artwork = config.get_value("display", "artwork", true) == true
	_build()
	print("[Spud Kit] Ready. Press F5 or F8.")


func _disable() -> void:
	_close()
	if run != null and _economy_available():
		run.spud_kit_multiplier = 1
	if layer != null:
		layer.queue_free()
	set_process(false)
	set_process_input(false)


func _input(event: InputEvent) -> void:
	if overlay == null or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.scancode in [KEY_F5, KEY_F8] or (menu_open and event.scancode == KEY_ESCAPE):
		get_tree().set_input_as_handled()
		if menu_open:
			_close()
		else:
			_open()


func _process(delta: float) -> void:
	if overlay == null:
		return
	if menu_open and not is_instance_valid(active_scene):
		_close()
	sample += delta
	if sample < 0.2:
		return
	sample = 0.0
	if hud_visible:
		var fps = Engine.get_frames_per_second()
		var viewport_size = get_viewport().size
		hud_label.text = "%d FPS   /   %.1f ms   /   %d x %d" % [fps, 1000.0 / max(1, fps), viewport_size.x, viewport_size.y]
	if menu_open:
		if confirmed_action != "" and OS.get_ticks_msec() >= confirmation_until:
			_cancel_confirmation()
		_update_controls()


func _open() -> void:
	active_scene = get_tree().current_scene
	previous_focus = frame.get_focus_owner()
	previous_mouse_mode = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	paused_by_menu = _is_solo_run() and not get_tree().paused
	if paused_by_menu:
		get_tree().paused = true
	menu_open = true
	status.text = ""
	overlay.show()
	views.grab_focus()
	_refresh_page(views.current_tab)
	_update_controls()
	tween.stop_all()
	frame.modulate.a = 1.0
	if motion:
		frame.modulate.a = 0.0
		tween.interpolate_property(frame, "modulate:a", 0.0, 1.0, 0.16, Tween.TRANS_QUAD, Tween.EASE_OUT)
		tween.start()


func _close() -> void:
	if not menu_open:
		return
	var focus = frame.get_focus_owner()
	if focus != null and frame.is_a_parent_of(focus):
		focus.release_focus()
	menu_open = false
	tween.stop_all()
	art_tween.stop_all()
	overlay.hide()
	_cancel_confirmation()
	if paused_by_menu:
		get_tree().paused = false
	paused_by_menu = false
	Input.set_mouse_mode(previous_mouse_mode)
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()
	previous_focus = null


func _style(fill: Color, edge: Color, corners: int, padding: int) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(corners)
	for side in [MARGIN_LEFT, MARGIN_TOP, MARGIN_RIGHT, MARGIN_BOTTOM]:
		box.set_default_margin(side, padding)
	return box


func _font(size: int) -> DynamicFont:
	var font = DynamicFont.new()
	font.font_data = FONT
	font.size = size
	font.use_filter = true
	return font


func _theme() -> Theme:
	var theme = Theme.new()
	theme.default_font = _font(27)
	var focus = _style(Color(0, 0, 0, 0), GOLD, 12, 0)
	focus.draw_center = false
	for kind in ["Button", "OptionButton", "CheckButton"]:
		theme.set_stylebox("normal", kind, _style(CARD, Color("#514460"), 12, 15))
		theme.set_stylebox("hover", kind, _style(Color("#3a304b"), ACCENT, 12, 15))
		theme.set_stylebox("pressed", kind, _style(Color("#49405a"), ACCENT, 12, 15))
		theme.set_stylebox("disabled", kind, _style(INK, Color("#42374e"), 12, 15))
		theme.set_stylebox("focus", kind, focus)
		theme.set_color("font_color", kind, PAPER)
		theme.set_color("font_color_hover", kind, ACCENT)
		theme.set_color("font_color_disabled", kind, MUTED.darkened(0.25))
	theme.set_stylebox("normal", "LineEdit", _style(INK, Color("#655371"), 11, 12))
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_color("font_color_placeholder", "LineEdit", MUTED)
	theme.set_color("font_color", "LineEdit", PAPER)
	theme.set_color("cursor_color", "LineEdit", ACCENT)
	theme.set_stylebox("bg", "ItemList", _style(INK, Color("#514460"), 12, 12))
	theme.set_stylebox("selected_focus", "ItemList", _style(Color("#3a304b"), ACCENT, 8, 6))
	theme.set_stylebox("selected", "ItemList", _style(Color("#3a304b"), Color("#746480"), 8, 6))
	theme.set_color("font_color", "ItemList", PAPER)
	theme.set_color("font_color_selected", "ItemList", ACCENT)
	theme.set_constant("vseparation", "ItemList", 12)
	theme.set_stylebox("panel", "TabContainer", _style(CARD, Color("#514460"), 13, 22))
	theme.set_stylebox("tab_fg", "TabContainer", _style(CARD, ACCENT, 10, 15))
	theme.set_stylebox("tab_bg", "TabContainer", _style(INK, Color("#514460"), 10, 15))
	theme.set_color("font_color_fg", "TabContainer", ACCENT)
	theme.set_color("font_color_bg", "TabContainer", PAPER)
	return theme


func _label(parent: Control, value: String, color: Color = PAPER) -> Label:
	var label = Label.new()
	label.text = value
	label.add_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Control, title: String, method: String, args: Array = []) -> Button:
	var button = Button.new()
	button.text = title
	button.rect_min_size.y = 54
	button.connect("pressed", self, method, args)
	parent.add_child(button)
	return button


func _primary(button: Button, color: Color) -> void:
	button.add_stylebox_override("normal", _style(color, color, 12, 15))
	button.add_stylebox_override("hover", _style(color.lightened(0.13), PAPER, 12, 15))
	button.add_stylebox_override("pressed", _style(color.darkened(0.18), PAPER, 12, 15))
	for state in ["font_color", "font_color_hover", "font_color_pressed"]:
		button.add_color_override(state, INK)


func _art_texture(name: String) -> Texture:
	var image = Image.new()
	if image.load(ROOT + "art/" + name + ".webp") != OK:
		push_warning("Spud Kit could not read artwork: " + name)
		return null
	var texture = ImageTexture.new()
	texture.create_from_image(image, Texture.FLAG_FILTER)
	return texture


func _build_hero(parent: Control) -> void:
	for name in SECTION_ART:
		hero_textures.append(_art_texture(name))
	hero = Panel.new()
	hero.rect_min_size.y = 182
	hero.rect_clip_content = true
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_stylebox_override("panel", _style(INK, Color("#49345c"), 14, 0))
	parent.add_child(hero)

	hero_image = TextureRect.new()
	hero_image.expand = true
	hero_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(hero_image)
	hero_image.set_anchors_and_margins_preset(Control.PRESET_WIDE)

	var gradient = Gradient.new()
	gradient.colors = PoolColorArray([INK, Color(INK.r, INK.g, INK.b, 0.0)])
	gradient.offsets = PoolRealArray([0.24, 0.68])
	var gradient_texture = GradientTexture.new()
	gradient_texture.gradient = gradient
	var veil = TextureRect.new()
	veil.expand = true
	veil.texture = gradient_texture
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(veil)
	veil.set_anchors_and_margins_preset(Control.PRESET_WIDE)

	var copy = VBoxContainer.new()
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(copy)
	copy.set_anchors_and_margins_preset(Control.PRESET_CENTER_LEFT)
	copy.margin_left = 26
	copy.margin_top = -51
	hero_title = _label(copy, "", ACCENT)
	hero_title.add_font_override("font", _font(55))
	hero_detail = _label(copy, "", PAPER)
	hero_detail.add_font_override("font", _font(25))


func _show_art(tab: int) -> void:
	hero_title.text = SECTION_TITLES[tab]
	hero_title.add_color_override("font_color", SECTION_COLORS[tab])
	hero_detail.text = SECTION_DETAILS[tab]
	hero_image.texture = hero_textures[tab]
	hero_image.anchor_left = 0.23 if tab <= 1 else 0.0
	hero.visible = artwork
	art_tween.stop_all()
	hero_image.modulate.a = 1.0
	if artwork and motion and menu_open:
		hero_image.modulate.a = 0.0
		art_tween.interpolate_property(hero_image, "modulate:a", 0.0, 1.0, 0.21, Tween.TRANS_QUAD, Tween.EASE_OUT)
		art_tween.start()


func _row(parent: Control) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_constant_override("separation", 14)
	parent.add_child(row)
	return row


func _page(title: String) -> VBoxContainer:
	var page = VBoxContainer.new()
	page.name = title
	page.add_constant_override("separation", 16)
	views.add_child(page)
	return page


func _number(parent: Control, maximum: int, initial: int) -> SpinBox:
	var number = SpinBox.new()
	number.min_value = 0
	number.max_value = maximum
	number.value = initial
	number.rect_min_size = Vector2(218, 54)
	parent.add_child(number)
	return number


func _search(parent: Control, hint: String, method: String) -> LineEdit:
	var field = LineEdit.new()
	field.placeholder_text = hint
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.connect("text_changed", self, method)
	parent.add_child(field)
	return field


func _list(parent: Control, method: String) -> ItemList:
	var list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.fixed_icon_size = Vector2(53, 53)
	list.connect("item_selected", self, method)
	parent.add_child(list)
	return list


func _build() -> void:
	layer = CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	overlay = Control.new()
	overlay.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	layer.add_child(overlay)
	var shade = ColorRect.new()
	shade.color = Color(0.04, 0.03, 0.07, 0.80)
	shade.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	overlay.add_child(shade)
	var center = MarginContainer.new()
	center.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	for edge in ["left", "right", "top", "bottom"]:
		center.add_constant_override("margin_" + edge, 20)
	overlay.add_child(center)
	var align = CenterContainer.new()
	center.add_child(align)
	frame = PanelContainer.new()
	frame.rect_min_size = Vector2(1440, 904)
	frame.theme = _theme()
	var frame_style = _style(INK, Color("#645375"), 23, 24)
	frame_style.border_width_top = 3
	frame_style.shadow_color = Color(0, 0, 0, 0.62)
	frame_style.shadow_size = 18
	frame.add_stylebox_override("panel", frame_style)
	align.add_child(frame)
	var body = VBoxContainer.new()
	body.add_constant_override("separation", 14)
	frame.add_child(body)
	var top = _row(body)
	var badge = TextureRect.new()
	badge.rect_min_size = Vector2(76, 76)
	badge.texture = _art_texture("badge")
	badge.expand = true
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(badge)
	var brand = VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(brand)
	_label(brand, "SPUD KIT", ACCENT).add_font_override("font", _font(43))
	_label(brand, "BROTATO", MUTED).add_font_override("font", _font(22))
	session = _label(top, "", MUTED)
	session.add_font_override("font", _font(22))
	_button(top, "Close  ·  F8", "_close")
	_build_hero(body)
	views = TabContainer.new()
	views.focus_mode = Control.FOCUS_ALL
	views.tab_align = TabContainer.ALIGN_LEFT
	views.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(views)
	_build_money()
	_build_items()
	_build_achievements()
	_build_display()
	status = _label(body, "", GOLD)
	status.clip_text = true
	status.rect_min_size.y = 32
	views.connect("tab_changed", self, "_refresh_page")
	overlay.hide()
	tween = Tween.new()
	add_child(tween)
	art_tween = Tween.new()
	add_child(art_tween)
	hud = PanelContainer.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_stylebox_override("panel", _style(INK, ACCENT, 11, 10))
	layer.add_child(hud)
	hud_label = _label(hud, "", ACCENT)
	hud_label.add_font_override("font", _font(25))
	_position_hud()


func _build_money() -> void:
	var page = _page("Materials")
	wallet = _label(page, "", ACCENT)
	wallet.add_font_override("font", _font(36))
	var presets = _row(page)
	for value in [100, 1000, 10000, 99999]:
		var preset = _button(presets, "+%d" % value, "_change_money", [value, false])
		preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if value == 99999:
			_primary(preset, GOLD)
	page.add_child(HSeparator.new())
	_label(page, "CUSTOM AMOUNT", MUTED)
	var edit = _row(page)
	amount = _number(edit, 999999, 1000)
	_primary(_button(edit, "Add", "_custom_money", [false]), GOLD)
	_button(edit, "Set balance", "_custom_money", [true])
	var multiplier_row = _row(page)
	var multiplier_text = _label(multiplier_row, "Gain multiplier", MUTED)
	multiplier_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	multiplier = OptionButton.new()
	multiplier.rect_min_size.x = 220
	for value in MULTIPLIERS:
		multiplier.add_item("x%d" % value)
	multiplier.connect("item_selected", self, "_set_multiplier")
	multiplier_row.add_child(multiplier)


func _build_items() -> void:
	var page = _page("Items")
	var controls = _row(page)
	filter = _search(controls, "Search items or weapons", "_fill_catalog")
	category = OptionButton.new()
	for value in ["Everything", "Items", "Weapons"]:
		category.add_item(value)
	category.connect("item_selected", self, "_fill_catalog")
	controls.add_child(category)
	catalog = _list(page, "_select_item")
	item_info = _label(page, "", MUTED)
	var actions = _row(page)
	_label(actions, "Quantity", MUTED)
	quantity = _number(actions, 99, 1)
	quantity.min_value = 1
	grant = _button(actions, "Add to inventory", "_grant_items")
	_primary(grant, SECTION_COLORS[1])


func _build_achievements() -> void:
	var page = _page("Achievements")
	achievement_count = _label(page, "", ACCENT)
	var controls = _row(page)
	achievement_filter = _search(controls, "Search Steam achievements", "_fill_achievements")
	locked_only = CheckButton.new()
	locked_only.text = "Locked only"
	locked_only.connect("toggled", self, "_fill_achievements")
	controls.add_child(locked_only)
	_button(controls, "Refresh", "_fill_achievements")
	achievement_list = _list(page, "_select_achievement")
	achievement_info = _label(page, "", MUTED)
	achievement_info.clip_text = true
	achievement_info.rect_min_size.y = 33
	var actions = _row(page)
	unlock_one = _button(actions, "Unlock selected", "_unlock", [false])
	unlock_all = _button(actions, "Unlock all", "_unlock", [true])
	_primary(unlock_all, SECTION_COLORS[2])


func _build_display() -> void:
	var page = _page("Display")
	_display_toggle(page, "FPS and frame time HUD", hud_visible, "_toggle_hud")
	_display_toggle(page, "HUD on the right", hud_right, "_toggle_side")
	_display_toggle(page, "Menu animation", motion, "_toggle_motion")
	_display_toggle(page, "Illustrated backgrounds", artwork, "_toggle_artwork")


func _display_toggle(parent: Control, title: String, enabled: bool, method: String) -> void:
	var toggle = CheckButton.new()
	toggle.text = title
	toggle.pressed = enabled
	toggle.connect("toggled", self, method)
	parent.add_child(toggle)


func _update_controls() -> void:
	session.text = "SOLO SHOP" if _in_shop() else ("WAVE %d" % run.current_wave if _is_solo_run() else "F5 / F8")
	if _is_solo_run() and _economy_available():
		wallet.text = "%d MATERIALS     /     WAVE %d" % [run.get_player_gold(0), run.current_wave]
		var index = MULTIPLIERS.find(run.spud_kit_multiplier)
		if multiplier.selected != index:
			multiplier.select(index)
		multiplier.disabled = false
	else:
		wallet.text = "Start a solo run to edit Materials."
		multiplier.disabled = true
	grant.disabled = not _in_shop() or catalog.get_selected_items().empty()


func _refresh_page(tab: int) -> void:
	_cancel_confirmation()
	status.text = ""
	_show_art(tab)
	if tab == 1:
		_fill_catalog()
	elif tab == 2:
		_fill_achievements()


func _scene_path() -> String:
	var scene = get_tree().current_scene
	return scene.filename if is_instance_valid(scene) else ""


func _is_solo_run() -> bool:
	return run != null and not run.is_coop_run and run.get_player_count() == 1 and (_scene_path() == "res://main.tscn" or _in_shop())


func _in_shop() -> bool:
	return _scene_path() == "res://ui/menus/shop/shop.tscn" and run != null and not run.is_coop_run and run.get_player_count() == 1


func _economy_available() -> bool:
	return run != null and run.has_method("spud_kit_set_materials")


func _custom_money(replace: bool) -> void:
	_change_money(int(amount.value), replace)


func _change_money(value: int, replace: bool) -> void:
	if not _is_solo_run() or not _economy_available():
		status.text = "Materials controls require an active solo run."
		return
	var target = value if replace else run.get_player_gold(0) + value
	run.spud_kit_set_materials(int(clamp(target, 0, 999999)))
	_update_controls()
	status.text = "Balance updated."


func _set_multiplier(index: int) -> void:
	if _is_solo_run() and _economy_available():
		run.spud_kit_multiplier = MULTIPLIERS[index]
		status.text = "Materials gains set to x%d." % MULTIPLIERS[index]


func _fill_catalog(_unused = null) -> void:
	var service = get_node("/root/ItemService")
	var query = filter.text.strip_edges().to_lower()
	catalog.clear()
	item_info.text = "Add gear from the solo shop between waves."
	var equipment = []
	if category.selected != 2:
		equipment += service.get_items()
	if category.selected != 1:
		equipment += service.get_weapons()
	var seen = {}
	var rows = []
	for item in equipment:
		if item == null or seen.has(item.my_id):
			continue
		seen[item.my_id] = true
		var title = tr(item.name)
		if query == "" or query in title.to_lower() or query in item.my_id.to_lower():
			rows.append({"title": title, "item": item})
	rows.sort_custom(self, "_sort_catalog")
	for row in rows:
		var item = row.item
		var kind = "Weapon / Tier %d" % (int(item.tier) + 1) if item is WeaponData else "Item"
		catalog.add_item("%s   /   %s" % [row.title, kind], item.icon)
		catalog.set_item_metadata(catalog.get_item_count() - 1, item)
	if catalog.get_item_count() == 0:
		item_info.text = "No gear matches this search."
	_update_controls()


func _sort_catalog(a: Dictionary, b: Dictionary) -> bool:
	return a.title.naturalnocasecmp_to(b.title) < 0


func _select_item(index: int) -> void:
	var item = catalog.get_item_metadata(index)
	item_info.text = tr(item.name) + "   /   " + item.my_id
	_update_controls()


func _grant_items() -> void:
	var selected = catalog.get_selected_items()
	if not _in_shop() or selected.empty():
		return
	var item = catalog.get_item_metadata(selected[0])
	var shop = get_tree().current_scene
	var added = 0
	for _copy in range(int(quantity.value)):
		if item is WeaponData:
			if not run.has_weapon_slot_available(item, 0):
				break
			shop.buy_weapon(item, 0)
		else:
			if run.get_remaining_max_nb_item(item, 0) <= 0:
				break
			shop.buy_item(item, 0)
		added += 1
	status.text = "Added %d × %s." % [added, tr(item.name)] if added > 0 else "This run has reached the item's or weapon's slot limit."


func _steam_available() -> bool:
	return is_instance_valid(steam) and steam.has_method("getNumAchievements") and steam.loggedOn()


func _fill_achievements(_unused = null) -> void:
	_cancel_confirmation()
	achievement_list.clear()
	achievement_count_loaded = 0
	unlock_one.disabled = true
	unlock_all.disabled = true
	achievement_info.text = "Unlocks are submitted to your Steam profile."
	var total = int(steam.getNumAchievements()) if _steam_available() else 0
	if total <= 0:
		achievement_count.text = "Steam achievements unavailable. Open Brotato from Steam."
		return
	var complete = 0
	var query = achievement_filter.text.strip_edges().to_lower()
	for index in range(total):
		var id = steam.getAchievementName(index)
		var data = steam.getAchievement(id)
		if not data.get("ret", true):
			continue
		achievement_count_loaded += 1
		var done = bool(data.get("achieved", false))
		complete += int(done)
		var title = steam.getAchievementDisplayAttribute(id, "name")
		var desc = steam.getAchievementDisplayAttribute(id, "desc")
		if (locked_only.pressed and done) or (query != "" and not query in (title + " " + desc + " " + id).to_lower()):
			continue
		achievement_list.add_item(("[Unlocked]  " if done else "[Locked]  ") + (title if title != "" else id))
		var row = achievement_list.get_item_count() - 1
		achievement_list.set_item_metadata(row, {"id": id, "done": done, "desc": desc})
		achievement_list.set_item_tooltip(row, desc)
	achievement_count.text = "%d / %d STEAM ACHIEVEMENTS UNLOCKED" % [complete, total]
	unlock_all.disabled = complete == total or achievement_count_loaded != total


func _select_achievement(index: int) -> void:
	_cancel_confirmation()
	var detail = achievement_list.get_item_metadata(index)
	achievement_info.text = detail.desc
	unlock_one.disabled = detail.done


func _cancel_confirmation() -> void:
	if confirmed_action != "":
		status.text = ""
	confirmed_action = ""
	if unlock_one != null:
		unlock_one.text = "Unlock selected"
		unlock_all.text = "Unlock all"


func _unlock(all: bool) -> void:
	if not _steam_available():
		status.text = "Steam is offline."
		return
	var rows = achievement_list.get_selected_items()
	var id = "*" if all else (achievement_list.get_item_metadata(rows[0]).id if not rows.empty() else "")
	if id == "":
		return
	if id != confirmed_action or OS.get_ticks_msec() >= confirmation_until:
		_cancel_confirmation()
		confirmed_action = id
		confirmation_until = OS.get_ticks_msec() + 10000
		status.text = "Press the same button again within 10 seconds to confirm."
		if all:
			unlock_all.text = "Confirm unlock all"
		else:
			unlock_one.text = "Confirm unlock"
		return
	_cancel_confirmation()
	var ids = [id]
	if all:
		ids.clear()
		for index in range(steam.getNumAchievements()):
			ids.append(steam.getAchievementName(index))
	var accepted = 0
	for target in ids:
		var data = steam.getAchievement(target)
		if data.get("ret", true) and not data.get("achieved", false) and steam.setAchievement(target):
			accepted += 1
	if accepted > 0 and steam.storeStats():
		_fill_achievements()
		status.text = "Submitted %d unlocks to Steam." % accepted
	else:
		status.text = "Steam did not accept the requested unlocks."


func _position_hud() -> void:
	hud.visible = hud_visible
	hud.set_anchors_and_margins_preset(Control.PRESET_TOP_RIGHT if hud_right else Control.PRESET_TOP_LEFT)
	hud.margin_top = 12
	hud.margin_left = -445 if hud_right else 12
	hud.margin_right = -12 if hud_right else 445


func _toggle_hud(enabled: bool) -> void:
	hud_visible = enabled
	_position_hud()
	_save_display()


func _toggle_side(enabled: bool) -> void:
	hud_right = enabled
	_position_hud()
	_save_display()


func _toggle_motion(enabled: bool) -> void:
	motion = enabled
	if not motion:
		art_tween.stop_all()
		hero_image.modulate.a = 1.0
	_save_display()


func _toggle_artwork(enabled: bool) -> void:
	artwork = enabled
	_show_art(views.current_tab)
	_save_display()


func _save_display() -> void:
	var config = ConfigFile.new()
	config.set_value("display", "hud", hud_visible)
	config.set_value("display", "right", hud_right)
	config.set_value("display", "motion", motion)
	config.set_value("display", "artwork", artwork)
	if config.save(SETTINGS) != OK:
		status.text = "Display settings could not be saved."
