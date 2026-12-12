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
const ITEM_DESCRIPTION = preload("res://ui/menus/shop/item_description.tscn")
const COOP_BOT = preload("res://mods-unpacked/Manixpcshot-SpudKit/coop_bot.gd")
const MULTIPLIERS = [1, 2, 3, 5, 10, 25, 50, 100]
const SECTION_ART = ["materials", "gear", "achievements", "display", "display", "gear"]
const THEMES = [
	{"name": "Aurora", "prefix": "aurora-", "ink": Color("#0c1429"),
		"card": Color("#172641"), "edge": Color("#3d658b"), "accent": Color("#86ffdc")},
	{"name": "Workshop", "prefix": "", "ink": INK,
		"card": CARD, "edge": Color("#645375"), "accent": ACCENT}
]
const ART_LEFT_ANCHORS = [[0.0, 0.0, 0.20, 0.20, 0.20, 0.0], [0.23, 0.23, 0.0, 0.0, 0.0, 0.23]]
const SECTION_TITLES = ["Materials vault", "Gear catalog", "Steam achievements", "Display & HUD", "Player stats", "Character roster"]
const SECTION_DETAILS = [
	"Set your Materials balance and multiply gains.",
	"Add items and weapons from the solo shop.",
	"Browse locked achievements and review their requirements.",
	"Choose what the performance HUD displays.",
	"Set your base stats during a solo run.",
	"Browse and unlock characters for this save profile."
]
const SECTION_COLORS = [GOLD, Color("#6de9e5"), Color("#d3aeff"), Color("#a5f3b1"), Color("#90c5ff"), Color("#ffb9cf")]
const CHARACTERS_TAB = 5
const STATS = [
	["Damage", "stat_percent_damage", "%", -99, 999],
	["Movement speed", "stat_speed", "%", -99, 999, "speed_cap"],
	["Attack speed", "stat_attack_speed", "%", -99, 999],
	["Max HP", "stat_max_hp", "", 1, 999, "hp_cap"],
	["Armor", "stat_armor", "", -99, 999],
	["Dodge", "stat_dodge", "%", -99, 999, "dodge_cap"],
	["Critical chance", "stat_crit_chance", "%", -99, 999, "crit_chance_cap"],
	["Life steal", "stat_lifesteal", "%", -99, 100],
	["Melee damage", "stat_melee_damage", "", -99, 999],
	["Ranged damage", "stat_ranged_damage", "", -99, 999],
	["Elemental damage", "stat_elemental_damage", "", -99, 999],
	["HP regeneration", "stat_hp_regeneration", "", -99, 999],
	["Range", "stat_range", "", -99, 999],
	["Engineering", "stat_engineering", "", -99, 999],
	["Luck", "stat_luck", "", -99, 999],
	["Harvesting", "stat_harvesting", "", -99, 999]
]

var layer: CanvasLayer
var overlay: Control
var frame: PanelContainer
var views: TabContainer
var hud: PanelContainer
var hud_label: Label
var status: Label
var status_panel: PanelContainer
var wallet: Label
var brand_title: Label
var session: Label
var amount: SpinBox
var multiplier: OptionButton
var material_buttons = []
var catalog: ItemList
var filter: LineEdit
var category: OptionButton
var quantity: SpinBox
var item_info: Label
var catalog_count: Label
var item_title: Label
var item_description: Control
var preview_heading: Label
var preview_timer: Timer
var hover_row = -1
var preview_item: Resource
var grant: Button
var selected_item_id = ""
var achievement_list: ItemList
var achievement_filter: LineEdit
var locked_only: CheckButton
var achievement_info: Label
var achievement_count: Label
var achievement_bar: ProgressBar
var unlock_one: Button
var unlock_all: Button
var stat_list: ItemList
var stat_amount: SpinBox
var stat_title: Label
var stat_info: Label
var stat_apply: Button
var stat_steps: HBoxContainer
var selected_stat = 0
var character_list: ItemList
var character_query: LineEdit
var character_locked_only: CheckButton
var character_count: Label
var character_state: Label
var character_description: Control
var character_unlock: Button
var character_unlock_all: Button
var character_roster = []
var selected_character_id = ""
var character_confirmation = ""
var character_confirm_until = 0
var character_confirm_profile = -1
var tween: Tween
var art_tween: Tween
var hero: Panel
var hero_image: TextureRect
var hero_title: Label
var hero_detail: Label
var hero_gradient: Gradient
var hero_textures = {}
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
var theme_index = 0
var sample = 0.0
var confirmed_action = ""
var confirmation_until = 0
var achievement_count_loaded = 0
var coop_bot: Node
var bot_join: Button
var bot_confirm_until = 0
var bot_confirm_profile = -1


func _init() -> void:
	ModLoaderMod.install_script_extension(ROOT + "materials.gd")


func _ready() -> void:
	pause_mode = Node.PAUSE_MODE_PROCESS
	call_deferred("_start")


func _start() -> void:
	run = get_node("/root/RunData")
	coop_bot = COOP_BOT.new()
	coop_bot.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(coop_bot)
	if Engine.has_singleton("Steam"):
		steam = Engine.get_singleton("Steam")
	var config = ConfigFile.new()
	if config.load(SETTINGS) == OK:
		hud_visible = config.get_value("display", "hud", true) == true
		hud_right = config.get_value("display", "right", false) == true
		motion = config.get_value("display", "motion", true) == true
		artwork = config.get_value("display", "artwork", true) == true
		var saved_style = config.get_value("bot", "style", 0)
		var saved_distance = config.get_value("bot", "distance", 1)
		if typeof(saved_style) == TYPE_INT:
			coop_bot.set_style(saved_style)
		if typeof(saved_distance) == TYPE_INT:
			coop_bot.set_distance(saved_distance)
		var saved_theme = config.get_value("display", "theme", 0)
		if typeof(saved_theme) == TYPE_INT and saved_theme >= 0 and saved_theme < THEMES.size():
			theme_index = saved_theme
	_build()
	print("[Spud Kit] Ready. Press F5 or F8.")


func _disable() -> void:
	_close()
	if is_instance_valid(coop_bot):
		coop_bot.stop()
		coop_bot.queue_free()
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
	elif menu_open and event.scancode == KEY_TAB and event.control:
		get_tree().set_input_as_handled()
		var direction = -1 if event.shift else 1
		views.current_tab = posmod(views.current_tab + direction, views.get_tab_count())
		views.grab_focus()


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
		if character_confirmation != "" and OS.get_ticks_msec() >= character_confirm_until:
			_cancel_character_confirmation()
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
	bot_confirm_until = 0
	tween.stop_all()
	art_tween.stop_all()
	overlay.hide()
	_cancel_confirmation()
	_cancel_character_confirmation()
	_reset_item_hover()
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
	box.anti_aliasing = true
	for side in [MARGIN_LEFT, MARGIN_TOP, MARGIN_RIGHT, MARGIN_BOTTOM]:
		box.set_default_margin(side, padding)
	return box


func _button_face(fill: Color, edge: Color, depth: int) -> StyleBoxFlat:
	var face = _style(fill, edge, 12, 14)
	face.border_width_bottom = depth
	return face


func _font(size: int) -> DynamicFont:
	var font = DynamicFont.new()
	font.font_data = FONT
	font.size = size
	font.use_filter = true
	return font


func _theme() -> Theme:
	var palette = THEMES[theme_index]
	var ink: Color = palette.ink
	var card: Color = palette.card
	var edge: Color = palette.edge
	var accent: Color = palette.accent
	var theme = Theme.new()
	theme.default_font = _font(27)
	var focus = _style(Color(0, 0, 0, 0), accent, 12, 0)
	focus.set_border_width_all(3)
	focus.draw_center = false
	for kind in ["Button", "OptionButton", "CheckButton"]:
		theme.set_stylebox("normal", kind, _button_face(card.lightened(0.07), edge, 4))
		theme.set_stylebox("hover", kind, _button_face(card.lightened(0.19), accent, 4))
		theme.set_stylebox("pressed", kind, _button_face(card.lightened(0.13), accent, 1))
		theme.set_stylebox("disabled", kind, _button_face(ink, edge.darkened(0.28), 1))
		theme.set_stylebox("focus", kind, focus)
		theme.set_color("font_color", kind, PAPER)
		theme.set_color("font_color_hover", kind, accent)
		theme.set_color("font_color_disabled", kind, MUTED.darkened(0.25))
	theme.set_stylebox("normal", "LineEdit", _style(ink, edge, 11, 12))
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_color("font_color_placeholder", "LineEdit", MUTED)
	theme.set_color("font_color", "LineEdit", PAPER)
	theme.set_color("cursor_color", "LineEdit", accent)
	theme.set_stylebox("bg", "ItemList", _style(ink, edge, 12, 12))
	theme.set_stylebox("selected_focus", "ItemList", _style(card.lightened(0.14), accent, 8, 6))
	theme.set_stylebox("selected", "ItemList", _style(card.lightened(0.11), edge, 8, 6))
	theme.set_color("font_color", "ItemList", PAPER)
	theme.set_color("font_color_selected", "ItemList", accent)
	theme.set_constant("vseparation", "ItemList", 12)
	theme.set_stylebox("panel", "TabContainer", _style(card, edge, 13, 22))
	var tab_active = _style(card.linear_interpolate(accent, 0.19), accent, 11, 17)
	tab_active.border_width_bottom = 3
	theme.set_stylebox("tab_fg", "TabContainer", tab_active)
	theme.set_stylebox("tab_bg", "TabContainer", _style(ink, edge, 11, 17))
	theme.set_color("font_color_fg", "TabContainer", accent)
	theme.set_color("font_color_bg", "TabContainer", PAPER)
	theme.set_stylebox("panel", "PopupMenu", _style(ink, edge, 9, 8))
	theme.set_stylebox("hover", "PopupMenu", _style(card.lightened(0.14), accent, 6, 4))
	theme.set_color("font_color", "PopupMenu", PAPER)
	theme.set_color("font_color_hover", "PopupMenu", accent)
	theme.set_constant("vseparation", "PopupMenu", 12)
	theme.set_stylebox("bg", "ProgressBar", _style(ink, edge, 7, 0))
	theme.set_stylebox("fg", "ProgressBar", _style(SECTION_COLORS[2], SECTION_COLORS[2], 7, 0))
	return theme


func _apply_theme() -> void:
	var palette = THEMES[theme_index]
	var ink: Color = palette.ink
	var accent: Color = palette.accent
	frame.theme = _theme()
	var frame_style = _style(ink, palette.edge, 23, 24)
	frame_style.border_width_top = 3
	frame_style.shadow_color = Color(0, 0, 0, 0.62)
	frame_style.shadow_size = 18
	frame.add_stylebox_override("panel", frame_style)
	hero.add_stylebox_override("panel", _style(ink, palette.edge, 14, 0))
	hero_gradient.colors = PoolColorArray([ink, Color(ink.r, ink.g, ink.b, 0.0)])
	brand_title.add_color_override("font_color", accent)
	status_panel.add_stylebox_override("panel", _style(palette.card, palette.edge, 9, 8))
	hud.add_stylebox_override("panel", _style(ink, accent, 11, 10))
	hud_label.add_color_override("font_color", accent)


func _label(parent: Control, value: String, color: Color = PAPER) -> Label:
	var label = Label.new()
	label.text = value
	label.add_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Control, title: String, method: String, args: Array = []) -> Button:
	var button = Button.new()
	button.text = title
	button.rect_min_size.y = 58
	button.connect("pressed", self, method, args)
	parent.add_child(button)
	return button


func _primary(button: Button, color: Color) -> void:
	button.add_stylebox_override("normal", _button_face(color, color.darkened(0.30), 4))
	button.add_stylebox_override("hover", _button_face(color.lightened(0.14), PAPER, 4))
	button.add_stylebox_override("pressed", _button_face(color.darkened(0.10), color.darkened(0.24), 1))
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
	hero = Panel.new()
	hero.rect_min_size.y = 207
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

	hero_gradient = Gradient.new()
	hero_gradient.offsets = PoolRealArray([0.24, 0.68])
	var gradient_texture = GradientTexture.new()
	gradient_texture.gradient = hero_gradient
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
	hero.rect_min_size.y = 137 if tab in [1, 4, CHARACTERS_TAB] else 207
	var key = THEMES[theme_index].prefix + SECTION_ART[tab]
	if artwork and not hero_textures.has(key):
		hero_textures[key] = _art_texture(key)
	hero_image.texture = hero_textures.get(key)
	hero_image.anchor_left = ART_LEFT_ANCHORS[theme_index][tab]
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
	frame.rect_min_size = Vector2(1570, 979)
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
	brand_title = _label(brand, "SPUD KIT", ACCENT)
	brand_title.add_font_override("font", _font(43))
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
	_build_stats()
	_build_characters()
	status_panel = PanelContainer.new()
	body.add_child(status_panel)
	var footer = _row(status_panel)
	status = _label(footer, "", GOLD)
	status.clip_text = true
	status.rect_min_size.y = 32
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(footer, "Ctrl + Tab   Switch tab", MUTED).add_font_override("font", _font(21))
	views.connect("tab_changed", self, "_refresh_page")
	overlay.hide()
	tween = Tween.new()
	add_child(tween)
	art_tween = Tween.new()
	add_child(art_tween)
	hud = PanelContainer.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud_label = _label(hud, "", ACCENT)
	hud_label.add_font_override("font", _font(25))
	_apply_theme()
	_position_hud()


func _build_money() -> void:
	var page = _page("Materials")
	wallet = _label(page, "", ACCENT)
	wallet.add_font_override("font", _font(36))
	var presets = _row(page)
	for value in [100, 1000, 10000, 99999]:
		var preset = _button(presets, "+%d" % value, "_change_money", [value, false])
		material_buttons.append(preset)
		preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if value == 99999:
			_primary(preset, GOLD)
	page.add_child(HSeparator.new())
	_label(page, "CUSTOM AMOUNT", MUTED)
	var edit = _row(page)
	amount = _number(edit, 999999, 1000)
	var add = _button(edit, "Add", "_custom_money", [false])
	_primary(add, GOLD)
	material_buttons.append(add)
	material_buttons.append(_button(edit, "Set balance", "_custom_money", [true]))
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
	_button(controls, "Clear", "_clear_item_search")
	catalog_count = _label(page, "", SECTION_COLORS[1])
	var columns = _row(page)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_constant_override("separation", 20)
	catalog = _list(columns, "_select_item")
	catalog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catalog.rect_min_size = Vector2(700, 330)
	var details = _details_card(columns, 550)
	preview_heading = _label(details, "Hover over an item to see its effects", SECTION_COLORS[1])
	preview_heading.clip_text = true
	item_description = _build_description(details, 232)
	var selected_row = _row(details)
	item_title = _label(selected_row, "Select an item", PAPER)
	item_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_title.clip_text = true
	item_info = _label(selected_row, "", MUTED)
	item_info.rect_min_size.x = 130
	item_info.align = Label.ALIGN_RIGHT
	item_info.clip_text = true
	var actions = _row(details)
	_label(actions, "Quantity", MUTED)
	quantity = _number(actions, 99, 1)
	quantity.rect_min_size.x = 94
	quantity.min_value = 1
	grant = _button(actions, "Add to inventory", "_grant_items")
	grant.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_primary(grant, SECTION_COLORS[1])
	preview_timer = Timer.new()
	preview_timer.one_shot = true
	preview_timer.wait_time = 0.3
	preview_timer.connect("timeout", self, "_preview_hovered_item")
	add_child(preview_timer)
	catalog.connect("gui_input", self, "_catalog_input")
	catalog.connect("mouse_exited", self, "_reset_item_hover")


func _build_description(parent: Control, minimum_height: int = 180) -> Control:
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.rect_min_size.y = minimum_height
	scroll.scroll_horizontal_enabled = false
	parent.add_child(scroll)
	var description = ITEM_DESCRIPTION.instance()
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	description.hide_description_if_locked_in_codex = false
	description.silhouette_locked_items = false
	description.show_player_stats = false
	scroll.add_child(description)
	description.hide()
	return description


func _details_card(parent: Control, width: int) -> VBoxContainer:
	var panel = PanelContainer.new()
	panel.rect_min_size.x = width
	panel.add_stylebox_override("panel", _style(Color(0.06, 0.09, 0.15, 0.48), Color("#536483"), 14, 18))
	parent.add_child(panel)
	var details = VBoxContainer.new()
	details.add_constant_override("separation", 12)
	panel.add_child(details)
	return details


func _build_stats() -> void:
	var page = _page("Stats")
	var columns = _row(page)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_constant_override("separation", 20)
	stat_list = _list(columns, "_select_stat")
	stat_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_list.rect_min_size = Vector2(655, 330)
	for stat in STATS:
		stat_list.add_item(stat[0])
	stat_list.select(0)
	var details = _details_card(columns, 477)
	stat_title = _label(details, "Damage", SECTION_COLORS[4])
	stat_title.add_font_override("font", _font(34))
	stat_info = _label(details, "", MUTED)
	stat_info.autowrap = true
	_label(details, "New base value", MUTED)
	stat_amount = _number(details, 999, 0)
	stat_steps = _row(details)
	for step in [-10, 10, 50]:
		var quick = _button(stat_steps, "+%d" % step if step > 0 else str(step), "_adjust_stat_input", [step])
		quick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quick.hint_tooltip = "Adjust the draft, then press Set stat."
	stat_apply = _button(details, "Set stat", "_change_stat")
	_primary(stat_apply, SECTION_COLORS[4])


func _build_characters() -> void:
	var page = _page("Characters")
	var controls = _row(page)
	character_query = _search(controls, "Search characters", "_fill_characters")
	character_locked_only = CheckButton.new()
	character_locked_only.text = "Locked only"
	character_locked_only.connect("toggled", self, "_fill_characters")
	controls.add_child(character_locked_only)
	character_count = _label(page, "", SECTION_COLORS[CHARACTERS_TAB])
	var columns = _row(page)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	character_list = _list(columns, "_select_character")
	character_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	character_list.rect_min_size = Vector2(700, 330)
	var details = _details_card(columns, 550)
	character_state = _label(details, "", SECTION_COLORS[CHARACTERS_TAB])
	character_description = _build_description(details)
	var actions = _row(details)
	character_unlock = _button(actions, "Unlock selected", "_unlock_characters", [false])
	character_unlock_all = _button(actions, "Unlock all", "_unlock_characters", [true])
	_primary(character_unlock_all, SECTION_COLORS[CHARACTERS_TAB])


func _fill_characters(_unused = null) -> void:
	_cancel_character_confirmation()
	var service = get_node("/root/ItemService")
	character_roster = service.get_characters().duplicate()
	var rows = []
	for character in character_roster:
		rows.append({"title": character.get_name_text(), "item": character})
	rows.sort_custom(self, "_sort_catalog")
	character_list.clear()
	var query = character_query.text.strip_edges().to_lower()
	var locked_count = 0
	var available_count = 0
	var restored_index = -1
	for row in rows:
		var character = row.item
		var unlocked = ProgressData.characters_unlocked.has(character.my_id_hash)
		var available = _character_available(character)
		if available:
			available_count += 1
			locked_count += int(not unlocked)
		if (character_locked_only.pressed and (unlocked or not available)) or (query != "" and not query in row.title.to_lower() and not query in character.my_id):
			continue
		var state = "Unavailable" if not available else ("Unlocked" if unlocked else "Locked")
		character_list.add_item("%s   /   %s" % [row.title, state], character.get_icon())
		var index = character_list.get_item_count() - 1
		character_list.set_item_metadata(index, character)
		if character.my_id == selected_character_id:
			restored_index = index
	character_count.text = "%d / %d AVAILABLE CHARACTERS UNLOCKED" % [available_count - locked_count, available_count]
	character_unlock_all.disabled = locked_count == 0
	if restored_index >= 0:
		character_list.select(restored_index)
		character_list.ensure_current_is_visible()
		_select_character(restored_index)
	else:
		character_state.text = "Select a character"
		character_description.hide()
		character_unlock.disabled = true


func _character_available(character: Resource) -> bool:
	var service = get_node("/root/ItemService")
	return service.get_disabled_required_update(character) == null and service.get_disabled_required_dlc_stat(character) == ""


func _select_character(index: int) -> void:
	_cancel_character_confirmation()
	var character = character_list.get_item_metadata(index)
	selected_character_id = character.my_id
	var available = _character_available(character)
	var unlocked = ProgressData.characters_unlocked.has(character.my_id_hash)
	character_state.text = "Requires enabled content" if not available else ("Unlocked" if unlocked else "Locked")
	character_description.set_item(character, 0)
	character_description.show()
	character_unlock.disabled = not available or unlocked


func _cancel_character_confirmation() -> void:
	if character_confirmation == "":
		return
	character_confirmation = ""
	character_unlock.text = "Unlock selected"
	character_unlock_all.text = "Unlock all"
	status.text = ""


func _unlock_characters(all: bool) -> void:
	var selection = character_list.get_selected_items()
	if not all and selection.empty():
		return
	var targets = character_roster if all else [character_list.get_item_metadata(selection[0])]
	var action = "*" if all else targets[0].my_id
	var profile = ProgressData.current_profile_id
	if OS.get_ticks_msec() >= character_confirm_until or character_confirmation != action or character_confirm_profile != profile:
		_cancel_character_confirmation()
		character_confirmation = action
		character_confirm_profile = profile
		character_confirm_until = OS.get_ticks_msec() + 10000
		var button = character_unlock_all if all else character_unlock
		button.text = "Confirm unlock"
		status.text = "Press again to unlock in the current save profile."
		return
	_cancel_character_confirmation()
	var added = 0
	for character in targets:
		var id = character.my_id_hash
		if _character_available(character) and not ProgressData.characters_unlocked.has(id):
			ProgressData.characters_unlocked.append(id)
			added += 1
	if added > 0:
		ProgressData.save()
	_fill_characters()
	status.text = "Unlocked %d. Reopen character selection to see the updated roster." % added if added > 0 else "No locked characters to add."


func _build_achievements() -> void:
	var page = _page("Achievements")
	var progress_row = _row(page)
	achievement_count = _label(progress_row, "", SECTION_COLORS[2])
	achievement_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	achievement_bar = ProgressBar.new()
	achievement_bar.percent_visible = false
	achievement_bar.rect_min_size = Vector2(260, 14)
	achievement_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress_row.add_child(achievement_bar)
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
	var options = _row(page)
	options.add_constant_override("separation", 20)
	var appearance = VBoxContainer.new()
	appearance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	appearance.add_constant_override("separation", 14)
	options.add_child(appearance)
	_label(appearance, "APPEARANCE", SECTION_COLORS[3])
	var chooser = OptionButton.new()
	for palette in THEMES:
		chooser.add_item(palette.name)
	chooser.select(theme_index)
	chooser.connect("item_selected", self, "_set_theme")
	appearance.add_child(chooser)
	_display_toggle(appearance, "Illustrated backgrounds", artwork, "_toggle_artwork")
	_display_toggle(appearance, "Menu animation", motion, "_toggle_motion")

	var telemetry = VBoxContainer.new()
	telemetry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	telemetry.add_constant_override("separation", 14)
	options.add_child(telemetry)
	_label(telemetry, "PERFORMANCE HUD", SECTION_COLORS[3])
	_display_toggle(telemetry, "FPS and frame time", hud_visible, "_toggle_hud")
	_display_toggle(telemetry, "Position on the right", hud_right, "_toggle_side")
	_label(telemetry, "LOCAL CO-OP", SECTION_COLORS[3])
	bot_join = _button(telemetry, "Start a new run with bot", "_join_coop_bot")
	bot_join.hint_tooltip = "Start from the title screen. Any existing run is backed up after confirmation."
	_primary(bot_join, SECTION_COLORS[3])
	var bot_options = _row(telemetry)
	_bot_picker(bot_options, "Style", coop_bot.STYLE_NAMES, coop_bot.style_setting, "_set_bot_style")
	_bot_picker(bot_options, "Distance", coop_bot.DISTANCE_NAMES, coop_bot.distance_setting, "_set_bot_distance")


func _bot_picker(parent: Control, title: String, choices: Array, selected: int, method: String) -> void:
	var column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	_label(column, title, MUTED)
	var picker = OptionButton.new()
	for choice in choices:
		picker.add_item(choice)
	picker.select(selected)
	picker.connect("item_selected", self, method)
	column.add_child(picker)


func _set_bot_style(index: int) -> void:
	coop_bot.set_style(index)
	_save_display()


func _set_bot_distance(index: int) -> void:
	coop_bot.set_distance(index)
	_save_display()


func _join_coop_bot() -> void:
	if not coop_bot.can_join():
		return
	if ProgressData.saved_run_state.get("has_run_state", false):
		var profile = ProgressData.current_profile_id
		if bot_confirm_profile != profile or OS.get_ticks_msec() >= bot_confirm_until:
			bot_confirm_profile = profile
			bot_confirm_until = OS.get_ticks_msec() + 10000
			status.text = "Press again to back up the saved run and start co-op."
			return
		bot_confirm_until = 0
		if not coop_bot.backup_saved_run():
			status.text = "Could not back up the saved run. Co-op was not started."
			return
	if coop_bot.join():
		_close()
	else:
		status.text = "Could not start the co-op run."


func _display_toggle(parent: Control, title: String, enabled: bool, method: String) -> void:
	var toggle = CheckButton.new()
	toggle.text = title
	toggle.pressed = enabled
	toggle.connect("toggled", self, method)
	parent.add_child(toggle)


func _update_controls() -> void:
	bot_join.disabled = not coop_bot.can_join()
	var confirming_bot = bot_confirm_profile == ProgressData.current_profile_id and OS.get_ticks_msec() < bot_confirm_until
	if bot_confirm_until != 0 and not confirming_bot:
		bot_confirm_until = 0
		if status.text == "Press again to back up the saved run and start co-op.":
			status.text = ""
	bot_join.text = "Bot joined" if coop_bot.joined else ("Confirm new co-op run" if confirming_bot else "Start a new run with bot")
	session.text = "SOLO SHOP" if _in_shop() else ("WAVE %d" % run.current_wave if _is_solo_run() else "F5 / F8")
	var can_edit_materials = _is_solo_run() and _economy_available()
	multiplier.disabled = not can_edit_materials
	amount.editable = can_edit_materials
	for button in material_buttons:
		button.disabled = not can_edit_materials
	if can_edit_materials:
		wallet.text = "%d MATERIALS     /     WAVE %d" % [run.get_player_gold(0), run.current_wave]
		var index = MULTIPLIERS.find(run.spud_kit_multiplier)
		if multiplier.selected != index:
			multiplier.select(index)
	else:
		wallet.text = "Start a solo run to edit Materials."
	grant.disabled = not _in_shop() or catalog.get_selected_items().empty()
	grant.text = "Add to inventory" if _in_shop() else "Use solo shop"
	if views.current_tab == 4:
		_update_stat_readout()


func _refresh_page(tab: int) -> void:
	bot_confirm_until = 0
	_cancel_confirmation()
	_cancel_character_confirmation()
	_reset_item_hover()
	status.text = ""
	_show_art(tab)
	if tab == 1:
		_fill_catalog()
	elif tab == 2:
		_fill_achievements()
	elif tab == 4:
		_select_stat(selected_stat)
	elif tab == CHARACTERS_TAB:
		_fill_characters()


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
	_reset_item_hover(false)
	catalog.clear()
	_show_item_description(null, false)
	item_title.text = "Select an item"
	item_info.text = ""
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
	var restored_index = -1
	for row in rows:
		var item = row.item
		var kind = "Weapon / Tier %d" % (int(item.tier) + 1) if item is WeaponData else "Item"
		catalog.add_item("%s   /   %s" % [row.title, kind], item.icon)
		var index = catalog.get_item_count() - 1
		catalog.set_item_metadata(index, item)
		if item.my_id == selected_item_id:
			restored_index = index
	catalog_count.text = "%d MATCHES" % catalog.get_item_count()
	if catalog.get_item_count() == 0:
		item_title.text = "No gear matches this search."
	if restored_index >= 0:
		catalog.select(restored_index)
		catalog.ensure_current_is_visible()
		_select_item(restored_index)
	else:
		_update_controls()


func _clear_item_search() -> void:
	filter.clear()
	category.select(0)
	_fill_catalog()
	filter.grab_focus()


func _sort_catalog(a: Dictionary, b: Dictionary) -> bool:
	return a.title.naturalnocasecmp_to(b.title) < 0


func _select_item(index: int) -> void:
	_reset_item_hover(false)
	var item = catalog.get_item_metadata(index)
	selected_item_id = item.my_id
	item_title.text = "Selected: " + item.get_name_text()
	_show_item_description(item, false)
	item_info.text = ""
	if _is_solo_run():
		var owned = 0
		if item is WeaponData:
			for weapon in run.get_player_weapons_ref(0):
				if weapon.my_id == item.my_id:
					owned += 1
		else:
			owned = run.get_nb_item(item.my_id_hash, 0)
		item_info.text = "Owned: %d" % owned
	_update_controls()


func _catalog_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [BUTTON_WHEEL_UP, BUTTON_WHEEL_DOWN]:
		_reset_item_hover()
		return
	if not event is InputEventMouseMotion:
		return
	var index = catalog.get_item_at_position(event.position, true)
	if index == hover_row:
		return
	_reset_item_hover()
	if index >= 0:
		hover_row = index
		preview_timer.start()


func _preview_hovered_item() -> void:
	if menu_open and views.current_tab == 1 and hover_row >= 0 and hover_row < catalog.get_item_count():
		_show_item_description(catalog.get_item_metadata(hover_row), true)


func _reset_item_hover(restore_selection: bool = true) -> void:
	if hover_row < 0:
		return
	hover_row = -1
	preview_timer.stop()
	if not restore_selection:
		return
	var selection = catalog.get_selected_items()
	_show_item_description(catalog.get_item_metadata(selection[0]) if not selection.empty() else null, false)


func _show_item_description(item: Resource, hovering: bool) -> void:
	if item == null:
		preview_item = null
		item_description.hide()
		preview_heading.text = "Hover over an item to see its effects"
		return
	preview_heading.text = "HOVER PREVIEW" if hovering else "ITEM EFFECTS"
	if item != preview_item:
		item_description.get_parent().scroll_vertical = 0
		item_description.set_item(item, 0)
		preview_item = item
	item_description.show()


func _stats_available() -> bool:
	if not _is_solo_run() or not run.has_method("spud_kit_set_stat"):
		return false
	if _in_shop():
		return true
	var scene = get_tree().current_scene
	return not scene._players.empty() and is_instance_valid(scene._players[0])


func _select_stat(index: int) -> void:
	selected_stat = index
	var stat = STATS[index]
	stat_title.text = stat[0]
	stat_amount.min_value = stat[3]
	stat_amount.max_value = stat[4]
	stat_amount.value = run.get_player_effect(Keys.generate_hash(stat[1]), 0) if _stats_available() else 0
	_update_stat_readout()


func _update_stat_readout() -> void:
	var available = _stats_available()
	stat_apply.disabled = not available
	stat_amount.editable = available
	for step in stat_steps.get_children():
		step.disabled = not available
	if not available:
		stat_info.text = "Start a solo run or open its shop to edit stats."
		return
	var stat = STATS[selected_stat]
	var key = Keys.generate_hash(stat[1])
	var effective = Utils.get_stat(key, 0)
	if stat.size() == 6:
		effective = min(effective, run.get_player_effect(Keys.generate_hash(stat[5]), 0))
	stat_info.text = "Base: %d%s\nEffective: %s%s" % [
		int(run.get_player_effect(key, 0)), stat[2], str(stepify(effective, 0.1)), stat[2]
	]


func _change_stat() -> void:
	if not _stats_available():
		return
	var stat = STATS[selected_stat]
	var value = int(stat_amount.value)
	run.spud_kit_set_stat(Keys.generate_hash(stat[1]), value)
	_update_stat_readout()
	status.text = "%s base set to %d%s." % [stat[0], value, stat[2]]


func _adjust_stat_input(amount_delta: int) -> void:
	stat_amount.value += amount_delta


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
	_select_item(selected[0])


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
	achievement_bar.visible = total > 0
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
	achievement_bar.max_value = total
	achievement_bar.value = complete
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


func _set_theme(index: int) -> void:
	theme_index = index
	_apply_theme()
	_show_art(views.current_tab)
	_save_display()


func _save_display() -> void:
	var config = ConfigFile.new()
	config.set_value("display", "hud", hud_visible)
	config.set_value("display", "right", hud_right)
	config.set_value("display", "motion", motion)
	config.set_value("display", "artwork", artwork)
	config.set_value("display", "theme", theme_index)
	config.set_value("bot", "style", coop_bot.style_setting)
	config.set_value("bot", "distance", coop_bot.distance_setting)
	if config.save(SETTINGS) != OK:
		status.text = "Display settings could not be saved."
