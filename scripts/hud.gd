extends CanvasLayer

enum bottom_bars{NONE, WINDOWS, OPTIONS}

@export var research_unlocks: Dictionary[NodePath, String]
@export var level_unlocks: Dictionary[NodePath, int]
const tab_screens: Dictionary = {1: 1}
const progress_buttons: Dictionary = {"Upgrades": Utils.menus.UPGRADES, "Storage": Utils.menus.STORAGE, 
"Tokens": Utils.menus.TOKENS, "Portal": Utils.menus.PORTAL}
const extras_buttons: Dictionary = {"Support": Utils.menus.SUPPORT, "Guide": Utils.menus.GUIDE, 
"Achievements": Utils.menus.ACHIEVEMENTS, "Settings": Utils.menus.SETTINGS}
const windows_buttons: Dictionary = {"CPU": "cpu", "Network": "network", "GPU": "gpu", 
"Research": "research", "Hacking": "hacking", "Coding": "coding", "Utilities": "utility"}

@onready var main: = $Main
@onready var offline_bar: = $Main / MainContainer / Overlay / TopLeftContainer / RestPanel / RestContainer / TimeContainer / ProgressBar
@onready var offline_timer: = $Main / MainContainer / Overlay / TopLeftContainer / RestPanel / RestContainer / TimeContainer / Label
@onready var storage_bar: = $Main / MainContainer / Overlay / TopLeftContainer / StoragePanel / StorageContainer / InfoContainer / ProgressBar
@onready var storage_label: = $Main / MainContainer / Overlay / TopLeftContainer / StoragePanel / StorageContainer / InfoContainer / Label

var cur_menu: int
var cur_bottom_bar: int = bottom_bars.WINDOWS
var available_windows: Array[String]
var transitioning: bool
var storage_str: String
var mobile_ui: Dictionary = {}


func _enter_tree() -> void :
	get_viewport().size_changed.connect(update_size)


func _ready() -> void :
	Signals.screen_transition_started.connect(_on_screen_transition_started)
	Signals.screen_transition_finished.connect(_on_screen_transition_finished)
	Signals.setting_set.connect(_on_setting_set)
	Signals.tutorial_step.connect(_on_tutorial_step)
	Signals.set_menu.connect(_on_set_menu)
	Signals.menu_set.connect(_on_menu_set)
	Signals.selection_set.connect(_on_selection_set)
	Signals.new_level.connect(_on_new_level)
	Signals.new_unlock.connect(_on_new_unlock)
	Signals.new_perk.connect(_on_new_perk)
	Signals.new_achievement.connect(_on_new_achievement)
	Signals.achievement_claimed.connect(_on_achievement_claimed)
	Signals.new_request.connect(_on_new_request)
	Signals.request_claimed.connect(_on_request_claimed)
	Signals.notify.connect(_on_notify)
	Signals.fixed_notify.connect(_on_fixed_notify)
	Signals.offline_multiplier_set.connect(_on_offline_multiplier_set)
	Signals.create_pointer.connect(_on_create_pointer)
	Signals.tokens_claimed.connect(_on_tokens_claimed)
	Signals.spawn_ui_particle.connect(_on_spawn_ui_particle)
	Signals.spawn_placer.connect(_on_spawn_placer)
	update_unlockables()

	$ColorRect.visible = true
	var tween: Tween = create_tween()
	tween.tween_property($ColorRect, "color:a", 1, 0.3)
	tween.tween_property($ColorRect, "color:a", 0, 0.7)
	tween.step_finished.connect( func(step: int) -> void : Signals.boot.emit())
	tween.finished.connect( func() -> void : $ColorRect.visible = false)

	available_windows = get_new_windows()

	Sound.play("boot")
	update_size()
	update_offline_multiplier()
	update_claimables()
	update_tutorial()


func _process(delta: float) -> void :
	Globals.ui_mouse_pos = main.get_global_mouse_position()
	offline_bar.value = Globals.offline_time
	offline_timer.text = "∞"
	storage_bar.value = Globals.storage_size / Attributes.get_attribute("storage_size")
	storage_label.text = Utils.print_metric(Globals.storage_size) + "b/" + Utils.print_metric(Attributes.get_attribute("storage_size")) + "b"


func _input(event: InputEvent) -> void :
	if event is InputEventKey and event.is_released():
		if event.keycode == KEY_F10:
			visible = !visible


func set_menu(menu: int, tab: int = 0, pressed: bool = false) -> void :
	if cur_menu == menu and menu == Utils.menu_types.NONE: return
	match menu:
		Utils.menu_types.NONE:
			if $Main / MainContainer / Overlay / Menus.open:
				$Main / MainContainer / Overlay / Menus.toggle(false)
			if $Main / MainContainer / Overlay / WindowsMenu.open:
				$Main / MainContainer / Overlay / WindowsMenu.toggle(false)
			if $Main / MainContainer / Overlay / SchematicsMenu.open:
				$Main / MainContainer / Overlay / SchematicsMenu.toggle(false)
			Sound.play("menu_close")
		Utils.menu_types.SIDE:
			if $Main / MainContainer / Overlay / Menus.open and $Main / MainContainer / Overlay / Menus.cur_tab == tab:
				if pressed:
					set_menu(0)
				return

			$Main / MainContainer / Overlay / Menus.toggle(true, tab)
			Sound.play("menu_open")

			if $Main / MainContainer / Overlay / WindowsMenu.open:
				$Main / MainContainer / Overlay / WindowsMenu.toggle(false)
			if $Main / MainContainer / Overlay / SchematicsMenu.open:
				$Main / MainContainer / Overlay / SchematicsMenu.toggle(false)
		Utils.menu_types.WINDOWS:
			if $Main / MainContainer / Overlay / WindowsMenu.open and $Main / MainContainer / Overlay / WindowsMenu.cur_tab == tab:
				if pressed:
					set_menu(0)
				return

			if !$Main / MainContainer / Overlay / WindowsMenu.open:
				Sound.play("menu_open")
			$Main / MainContainer / Overlay / WindowsMenu.toggle(true, tab)

			if $Main / MainContainer / Overlay / Menus.open:
				$Main / MainContainer / Overlay / Menus.toggle(false)
			if $Main / MainContainer / Overlay / SchematicsMenu.open:
				$Main / MainContainer / Overlay / SchematicsMenu.toggle(false)
		Utils.menu_types.SCHEMATICS:
			if $Main / MainContainer / Overlay / SchematicsMenu.open:
				if pressed:
					set_menu(0)
				return

			if !$Main / MainContainer / Overlay / SchematicsMenu.open:
				Sound.play("menu_open")
			$Main / MainContainer / Overlay / SchematicsMenu.toggle(true)

			if $Main / MainContainer / Overlay / Menus.open:
				$Main / MainContainer / Overlay / Menus.toggle(false)
			if $Main / MainContainer / Overlay / WindowsMenu.open:
				$Main / MainContainer / Overlay / WindowsMenu.toggle(false)
	cur_menu = menu
	if Globals.is_mobile():
		# Menus are full-width sheets on phones: hide the resource card and the
		# action rails while one is open (they were drawn over the sheet and cut
		# off the price buttons) and bring them back when it closes.
		_refresh_mobile_chrome()
	Signals.menu_set.emit(cur_menu, tab)


# MenuButtons is moved under a ScrollContainer by the mobile layout, so look it
# up here instead of hard-coding the desktop node path.
func _menu_buttons() -> Control:
	var windows_panel: Control = $Main / MainContainer / Overlay / BottomButtons / WindowsButtons
	var scroller: Node = windows_panel.get_node_or_null("MobileScroll")
	if scroller != null:
		return scroller.get_node("MenuButtons")
	return windows_panel.get_node("MenuButtons")


func update_buttons() -> void :
	for i: String in progress_buttons:
		var button: Button = $Main / MainContainer / Overlay / ProgressButtons / Container.get_node(i)
		button.button_pressed = $Main / MainContainer / Overlay / Menus.open and $Main / MainContainer / Overlay / Menus.cur_tab == progress_buttons[i]
	for i: String in extras_buttons:
		var button: Button = $Main / MainContainer / Overlay / ExtrasButtons / Container.get_node(i)
		button.button_pressed = $Main / MainContainer / Overlay / Menus.open and $Main / MainContainer / Overlay / Menus.cur_tab == extras_buttons[i]
	for i: Button in _menu_buttons().get_children():
		i.button_pressed = $Main / MainContainer / Overlay / WindowsMenu.open and windows_buttons[i.name] == $Main / MainContainer / Overlay / WindowsMenu.cur_category
	$Main / MainContainer / Overlay / BottomButtons / SchematicsButton / Schematics.button_pressed = $Main / MainContainer / Overlay / SchematicsMenu.open

	if transitioning:
		$Main / MainContainer / Overlay / ScreenButtons / Container / Desktop.button_mask = 0
		$Main / MainContainer / Overlay / ScreenButtons / Container / Research.button_mask = 0
	else:
		$Main / MainContainer / Overlay / ScreenButtons / Container / Desktop.button_mask = 1
		$Main / MainContainer / Overlay / ScreenButtons / Container / Research.button_mask = 1


func update_unlockables() -> void :
	for i: NodePath in level_unlocks:
		var new_visible: bool = Globals.money_level >= level_unlocks[i]
		if !get_node(i).visible and new_visible:
			var tween: Tween = create_tween()
			tween.set_loops(3)
			tween.tween_property(get_node(i), "modulate", Color(2, 2, 2), 1)
			tween.tween_property(get_node(i), "modulate", Color(1, 1, 1), 1)
		get_node(i).visible = new_visible

	for i: NodePath in research_unlocks:
		var new_visible: bool = Globals.unlocks[research_unlocks[i]]
		if !get_node(i).visible and new_visible:
			var tween: Tween = create_tween()
			tween.set_loops(3)
			tween.tween_property(get_node(i), "modulate", Color(2, 2, 2), 1)
			tween.tween_property(get_node(i), "modulate", Color(1, 1, 1), 1)
		get_node(i).visible = new_visible

	_menu_buttons().get_node("CPU").disabled = !Globals.unlocks["upgrade.processor"]
	_menu_buttons().get_node("GPU").disabled = !Globals.unlocks["upgrade.gpu"]
	_menu_buttons().get_node("Research").disabled = !Globals.unlocks["upgrade.research"]
	_menu_buttons().get_node("Hacking").visible = Globals.unlocks["research.hacking"]
	_menu_buttons().get_node("Coding").visible = Globals.unlocks["research.coding"]
	$Main / MainContainer / Overlay / ProgressButtons.visible = Globals.money_level >= 3
	$Main / MainContainer / Overlay / ScreenButtons.visible = Globals.money_level >= 9
	$Main / MainContainer / Overlay / BottomButtons / SchematicsButton.visible = Globals.money_level >= 6
	$Main / MainContainer / Overlay / TopLeftContainer / Currency / Hack.visible = Globals.unlocks["research.hacking"]
	$Main / MainContainer / Overlay / TopLeftContainer / StoragePanel.visible = Globals.unlocks["upgrade.server"]

	if Globals.tutorial_done:
		_menu_buttons().get_node("Network").disabled = false
		_menu_buttons().get_node("Utilities").disabled = false
	else:
		var step_network: Array[int] = [Utils.tutorial_steps.OPEN_MENU]
		var step_utils: Array[int] = [Utils.tutorial_steps.OPEN_MENU2]
		_menu_buttons().get_node("Network").disabled = !step_network.has(Globals.tutorial_step)
		_menu_buttons().get_node("Utilities").disabled = !step_utils.has(Globals.tutorial_step)

	if Globals.is_mobile():
		_apply_mobile_layout.call_deferred()


func update_safe_area() -> void :
	var container: Control = $Main / MainContainer
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var scr: Vector2i = DisplayServer.screen_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var left: float = 0.0
	var top: float = 0.0
	var right: float = 0.0
	var bottom: float = 0.0

	# Convert the platform safe area (physical pixels) into the logical canvas.
	# Fullscreen games report the same size as the screen, but windowed and
	# split-screen sessions still need the real ratio conversion.
	if scr.x > 0 and scr.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var sx: float = vp.x / float(scr.x)
		var sy: float = vp.y / float(scr.y)
		left = maxf(0.0, float(safe.position.x) * sx)
		top = maxf(0.0, float(safe.position.y) * sy)
		right = maxf(0.0, float(scr.x - safe.end.x) * sx)
		bottom = maxf(0.0, float(scr.y - safe.end.y) * sy)

	# Never let a bogus platform value squeeze the HUD into a tiny box.
	left = minf(left, vp.x * 0.12)
	right = minf(right, vp.x * 0.12)
	top = minf(top, vp.y * 0.12)
	bottom = minf(bottom, vp.y * 0.12)

	var pad: float = 8.0
	var ml: int = int(round(left + pad))
	var mt: int = int(round(top + pad))
	var mr: int = int(round(right + pad))
	var mb: int = int(round(bottom + pad))
	container.add_theme_constant_override("margin_left", ml)
	container.add_theme_constant_override("margin_top", mt)
	container.add_theme_constant_override("margin_right", mr)
	container.add_theme_constant_override("margin_bottom", mb)
	mobile_ui["margin_left"] = float(ml)
	mobile_ui["margin_top"] = float(mt)
	mobile_ui["margin_right"] = float(mr)
	mobile_ui["margin_bottom"] = float(mb)


# The logical canvas is normalised to a ~443 px short side by content_scale_factor,
# so the same layout constants work on every phone while fonts and icons keep
# their physical size on high-density screens. The factor is derived from the
# real window size, never from a guessed resolution.
func update_size() -> void :
	if Globals.is_mobile():
		if bool(mobile_ui.get("applying", false)):
			return
		var win: Vector2i = DisplayServer.window_get_size()
		var base: float = float(mini(win.x, win.y))
		if base <= 0.0:
			base = float(mini(get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y))
		var density: float = clampf(base / 443.0, 0.72, 3.0)
		density *= clampf(Data.scale, 0.8, 1.3)
		mobile_ui["applying"] = true
		if !is_equal_approx(get_tree().root.content_scale_factor, density):
			get_tree().root.content_scale_factor = density
		mobile_ui["applying"] = false
		mobile_ui["density"] = density
		main.scale = Vector2.ONE
		main.size = get_viewport().get_visible_rect().size
		update_safe_area()
		_apply_mobile_layout()
		_layout_mobile_popups()
		return
	var ui_scale: float = Data.scale

	main.scale = Vector2.ONE * ui_scale
	main.size = get_viewport().size / ui_scale


# Mobile-first layout built from the real viewport and safe-area size instead
# of hard-coded desktop offsets. Every region is placed in a single pass so the
# result is deterministic after rotation, resizing or a scale change.
func _apply_mobile_layout() -> void :
	var overlay: Control = $Main / MainContainer / Overlay
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var ml: float = float(mobile_ui.get("margin_left", 8.0))
	var mr: float = float(mobile_ui.get("margin_right", 8.0))
	var mt: float = float(mobile_ui.get("margin_top", 8.0))
	var mb: float = float(mobile_ui.get("margin_bottom", 8.0))
	var w: float = maxf(280.0, vp.x - ml - mr)
	var h: float = maxf(320.0, vp.y - mt - mb)
	var short: float = minf(w, h)
	var side: float = 6.0
	var gap: float = 5.0 if w < 520.0 else 7.0
	var button: float = clampf(short * 0.105, 40.0, 54.0)
	var rail: float = clampf(button * 0.92, 42.0, 50.0)
	var nav_h: float = button + 10.0
	var tools_h: float = button + 10.0
	var portrait: bool = h >= w
	var tall: bool = h >= 560.0
	var screen_w: float = button * 2.0 + gap + 20.0
	var screen_h: float = button + 20.0
	var rail_vertical: bool = tall or (portrait and h >= 620.0)

	mobile_ui["w"] = w
	mobile_ui["h"] = h
	mobile_ui["side"] = side
	mobile_ui["gap"] = gap
	mobile_ui["button"] = button
	mobile_ui["rail"] = rail
	mobile_ui["nav_h"] = nav_h
	mobile_ui["tools_h"] = tools_h
	mobile_ui["rail_vertical"] = rail_vertical

	# --- Top-left status card ------------------------------------------------
	var top: Control = overlay.get_node("TopLeftContainer")
	top.anchor_left = 0.0
	top.anchor_top = 0.0
	top.anchor_right = 0.0
	top.anchor_bottom = 0.0
	var right_reserve: float = maxf(screen_w, rail + 20.0)
	var top_w: float = minf(clampf(w * 0.48, 160.0, 250.0), w - right_reserve - side * 2.0 - gap)
	top_w = maxf(top_w, minf(175.0, w * 0.52))
	top.position = Vector2(side, side)
	top.custom_minimum_size = Vector2(top_w, 0)
	top.size = Vector2(top_w, top.size.y)
	top.add_theme_constant_override("separation", gap)

	var storage: Control = top.get_node("StoragePanel")
	storage.custom_minimum_size = Vector2(0, clampf(button * 0.88, 38.0, 52.0))
	var storage_icon: Control = storage.get_node("StorageContainer/TextureRect")
	storage_icon.custom_minimum_size = Vector2(rail * 0.78, rail * 0.78)
	var storage_info: Control = storage.get_node("StorageContainer/InfoContainer")
	storage_info.get_node("Label").add_theme_font_size_override("font_size", int(clampf(button * 0.32, 13.0, 17.0)))
	storage_info.get_node("ProgressBar").custom_minimum_size = Vector2(0, 5)

	var currency: Control = top.get_node("Currency")
	currency.add_theme_constant_override("separation", maxi(2, int(gap * 0.6)))
	for item in currency.get_children():
		if item is Control:
			item.custom_minimum_size.y = clampf(button * 0.58, 28.0, 36.0)
	var rest: Control = top.get_node_or_null("RestPanel")
	if rest != null:
		rest.custom_minimum_size.y = clampf(button * 0.58, 28.0, 36.0)

	var top_h: float = maxf(1.0, _visible_stack_height(top, gap))
	top.size = Vector2(top_w, top_h)

	# --- Screen switch (desktop / research) ----------------------------------
	var screens: Control = overlay.get_node("ScreenButtons")
	screens.custom_minimum_size = Vector2.ZERO
	screens.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	screens.anchor_left = 1.0
	screens.anchor_right = 1.0
	screens.anchor_top = 0.0
	screens.anchor_bottom = 0.0
	screens.offset_left = -screen_w - side
	screens.offset_right = -side
	screens.offset_top = side
	screens.offset_bottom = side + screen_h
	var screen_row: Control = screens.get_node("Container")
	screen_row.add_theme_constant_override("separation", gap)
	for item in screen_row.get_children():
		if item is Button:
			item.custom_minimum_size = Vector2(button, button)

	# --- Settings / extras rail ---------------------------------------------
	var extras: Control = overlay.get_node("ExtrasButtons")
	extras.custom_minimum_size = Vector2.ZERO
	var extras_box: BoxContainer = extras.get_node("Container") as BoxContainer
	var extras_count: int = extras_box.get_child_count()
	extras_box.add_theme_constant_override("separation", gap)
	for item in extras_box.get_children():
		if item is Button:
			item.custom_minimum_size = Vector2(rail, rail)
			item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var extras_w: float = maxf(rail, extras.get_combined_minimum_size().x)
	var extras_h: float = maxf(extras_count * (rail + gap) - gap, extras.get_combined_minimum_size().y)
	extras.anchor_left = 1.0
	extras.anchor_right = 1.0
	extras.anchor_top = 0.0
	extras.anchor_bottom = 0.0
	extras.offset_left = -extras_w - side
	extras.offset_right = -side
	extras.offset_top = side + screen_h + gap
	extras.offset_bottom = extras.offset_top + extras_h

	# --- Progress rail -------------------------------------------------------
	var progress: Control = overlay.get_node("ProgressButtons")
	progress.custom_minimum_size = Vector2.ZERO
	progress.grow_horizontal = Control.GROW_DIRECTION_END
	progress.grow_vertical = Control.GROW_DIRECTION_END
	var nav_top: float = h - nav_h - side
	var progress_box: BoxContainer = progress.get_node("Container") as BoxContainer
	var progress_count: int = maxi(1, progress_box.get_child_count())
	var progress_top: float = side + top_h + gap
	var progress_left: float = side
	var progress_space: float = nav_top - gap - progress_top
	var progress_min: float = 36.0 * float(progress_count) + gap * float(progress_count - 1)
	var progress_rail: float = clampf((progress_space - gap * float(progress_count - 1)) / float(progress_count), 28.0, rail)
	if progress_space < progress_min:
		# Short/landscape screens: park the rail beside the resource card at the
		# top-left instead of letting it run under the bottom navigation.
		progress_top = side
		progress_left = side + top_w + gap
		progress_rail = rail
	progress_box.add_theme_constant_override("separation", gap)
	for item in progress_box.get_children():
		if item is Button:
			item.custom_minimum_size = Vector2(progress_rail, progress_rail)
			item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var progress_w: float = maxf(progress_rail, progress.get_combined_minimum_size().x)
	var progress_h: float = maxf(progress_count * (progress_rail + gap) - gap, progress.get_combined_minimum_size().y)
	progress.anchor_left = 0.0
	progress.anchor_right = 0.0
	progress.anchor_top = 0.0
	progress.anchor_bottom = 0.0
	progress.offset_left = progress_left
	progress.offset_right = progress_left + progress_w
	progress.offset_top = progress_top
	progress.offset_bottom = progress_top + progress_h

	# --- Bottom navigation ---------------------------------------------------
	var bottom: Control = overlay.get_node("BottomButtons")
	bottom.custom_minimum_size = Vector2.ZERO
	bottom.anchor_left = 0.0
	bottom.anchor_right = 1.0
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_left = side
	bottom.offset_right = -side
	bottom.offset_top = -nav_h - side
	bottom.offset_bottom = -side
	bottom.add_theme_constant_override("separation", gap)
	bottom.alignment = BoxContainer.ALIGNMENT_BEGIN

	var windows_panel: Control = bottom.get_node("WindowsButtons")
	var scroller: ScrollContainer = windows_panel.get_node_or_null("MobileScroll") as ScrollContainer
	var menu_buttons: Control
	if scroller == null:
		menu_buttons = windows_panel.get_node("MenuButtons")
		scroller = ScrollContainer.new()
		scroller.name = "MobileScroll"
		scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroller.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
		windows_panel.remove_child(menu_buttons)
		windows_panel.add_child(scroller)
		scroller.add_child(menu_buttons)
		windows_panel.move_child(scroller, 0)
	else:
		menu_buttons = scroller.get_node("MenuButtons")
	windows_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	windows_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	windows_panel.custom_minimum_size = Vector2(0, nav_h)
	scroller.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroller.custom_minimum_size = Vector2(0, button)
	menu_buttons.add_theme_constant_override("separation", gap)
	var menu_count: int = menu_buttons.get_child_count()
	var nav_available: float = w - side * 2.0 - button - 20.0 - gap
	var nav_button: float = clampf((nav_available - gap * float(menu_count - 1)) / float(maxi(1, menu_count)), 34.0, button)
	menu_buttons.custom_minimum_size = Vector2(menu_count * (nav_button + gap) - gap, nav_button)
	for item in menu_buttons.get_children():
		if item is Button:
			item.custom_minimum_size = Vector2(nav_button, nav_button)
			item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var schematics_panel: Control = bottom.get_node("SchematicsButton")
	schematics_panel.custom_minimum_size = Vector2(button, button)
	var schematics: Button = schematics_panel.get_node("Schematics")
	schematics.custom_minimum_size = Vector2(button, button)
	# The theme adds padding, so the real bar is taller than the raw button.
	# Use the measured height everywhere else to keep the tools and sheets clear.
	nav_h = maxf(nav_h, bottom.get_combined_minimum_size().y)
	bottom.offset_top = -nav_h - side
	bottom.offset_bottom = -side
	mobile_ui["nav_h"] = nav_h

	# --- Tool palette --------------------------------------------------------
	var tools: Control = overlay.get_node("ToolsBar")
	var tool_row: Control = tools.get_node("Tools")
	var tool_count: int = tool_row.get_child_count()
	var tools_w: float = minf(w, tool_count * (button + gap) - gap + 12.0)
	tools.anchor_left = 0.5
	tools.anchor_right = 0.5
	tools.anchor_top = 1.0
	tools.anchor_bottom = 1.0
	tools.offset_left = -tools_w * 0.5
	tools.offset_right = tools_w * 0.5
	tools.offset_top = -nav_h - side - gap - tools_h - mb
	tools.offset_bottom = -nav_h - side - gap - mb
	tool_row.add_theme_constant_override("separation", gap)
	for item in tool_row.get_children():
		if item is Button:
			item.custom_minimum_size = Vector2(button, button)
			item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	# --- Selection actions (replace the nav while a window is selected) ------
	var options: Control = overlay.get_node("OptionsBar")
	options.anchor_left = 0.0
	options.anchor_right = 1.0
	options.anchor_top = 1.0
	options.anchor_bottom = 1.0
	options.offset_left = side
	options.offset_right = -side
	options.offset_top = -nav_h - side
	options.offset_bottom = -side
	var option_row: Control = options.get_node_or_null("WindowOptions") as Control
	var option_scroll: ScrollContainer = options.get_node_or_null("MobileScroll") as ScrollContainer
	if option_row == null and option_scroll != null:
		option_row = option_scroll.get_node("WindowOptions") as Control
	if option_row != null and option_scroll == null:
		options.remove_child(option_row)
		option_scroll = ScrollContainer.new()
		option_scroll.name = "MobileScroll"
		option_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		option_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		option_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		options.add_child(option_scroll)
		option_scroll.add_child(option_row)
	if option_row != null:
		option_row.add_theme_constant_override("separation", gap)
		option_row.custom_minimum_size = Vector2(option_row.get_child_count() * (button + gap) - gap, button)
		for item in option_row.get_children():
			if item is Button:
				item.custom_minimum_size = Vector2(button, button)
				item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	# --- Full-height side menus ---------------------------------------------
	var menus: Control = overlay.get_node("Menus")
	menus.anchor_left = 0.0
	menus.anchor_right = 1.0
	menus.anchor_top = 0.0
	menus.anchor_bottom = 1.0
	menus.offset_left = side
	menus.offset_right = -side
	menus.offset_top = side
	menus.offset_bottom = -nav_h - side - gap - mb
	for panel in menus.get_children():
		if panel is Control:
			panel.anchor_left = 0.0
			panel.anchor_right = 1.0
			panel.anchor_top = 0.0
			panel.anchor_bottom = 1.0
			panel.offset_left = 0.0
			panel.offset_right = 0.0
			panel.offset_top = 0.0
			panel.offset_bottom = 0.0

	# --- Category picker bottom sheet ---------------------------------------
	var win_menu: Control = overlay.get_node("WindowsMenu")
	win_menu.anchor_left = 0.0
	win_menu.anchor_right = 1.0
	win_menu.anchor_top = 1.0
	win_menu.anchor_bottom = 1.0
	# The sheet sits ABOVE the bottom navigation. offset_top used to be measured
	# from the screen bottom without adding the navigation height, so the sheet
	# was ~70 px too short and the detail card's Add button was drawn underneath
	# the device list.
	var sheet_bottom_gap: float = nav_h + side + gap + mb
	var sheet_h: float = clampf(h * 0.62, 300.0, 520.0)
	sheet_h = minf(sheet_h, maxf(240.0, h - sheet_bottom_gap - side))
	win_menu.offset_left = side
	win_menu.offset_right = -side
	win_menu.offset_top = -sheet_bottom_gap - sheet_h
	win_menu.offset_bottom = -sheet_bottom_gap
	var detail_panel: Control = win_menu.get_node("WindowPanel")
	# Desktop minimum sizes (70 + 120 + 80 px) do not fit a phone sheet.
	var detail_rows: String = "PanelContainer/"
	var detail_title: Control = detail_panel.get_node_or_null(detail_rows + "TitlePanel") as Control
	if detail_title != null:
		detail_title.custom_minimum_size.y = 56.0
	var detail_desc: Control = detail_panel.get_node_or_null(detail_rows + "InfoPanel/InfoContainer/Description") as Control
	if detail_desc != null:
		detail_desc.custom_minimum_size.y = 56.0
	var detail_add: Control = detail_panel.get_node_or_null(detail_rows + "InfoPanel/InfoContainer/Add") as Control
	if detail_add != null:
		detail_add.custom_minimum_size.y = clampf(button, 44.0, 56.0)
	detail_panel.anchor_left = 0.0
	detail_panel.anchor_right = 1.0
	detail_panel.anchor_top = 0.0
	detail_panel.anchor_bottom = 1.0
	detail_panel.offset_left = 0.0
	detail_panel.offset_right = 0.0
	detail_panel.offset_top = 0.0
	detail_panel.offset_bottom = -nav_h - 12.0
	var win_panel: Control = win_menu.get_node("WindowsPanel")
	win_panel.anchor_left = 0.0
	win_panel.anchor_right = 1.0
	win_panel.anchor_top = 1.0
	win_panel.anchor_bottom = 1.0
	win_panel.offset_left = 0.0
	win_panel.offset_right = 0.0
	win_panel.offset_top = -nav_h - 12.0
	win_panel.offset_bottom = 0.0

	var schematics_menu: Control = overlay.get_node("SchematicsMenu")
	schematics_menu.anchor_left = 0.0
	schematics_menu.anchor_right = 1.0
	schematics_menu.anchor_top = 1.0
	schematics_menu.anchor_bottom = 1.0
	schematics_menu.offset_left = side
	schematics_menu.offset_right = -side
	schematics_menu.offset_top = -sheet_bottom_gap - minf(sheet_h, 520.0)
	schematics_menu.offset_bottom = -sheet_bottom_gap

	# --- Tutorial card -------------------------------------------------------
	var tutorial: Control = overlay.get_node_or_null("TutorialPanel")
	if tutorial != null:
		var tutorial_w: float = minf(w - side * 2.0, 560.0)
		var tutorial_h: float = clampf(h * 0.28, 150.0, 240.0)
		tutorial.anchor_left = 0.5
		tutorial.anchor_right = 0.5
		tutorial.anchor_top = 1.0
		tutorial.anchor_bottom = 1.0
		tutorial.offset_left = -tutorial_w * 0.5
		tutorial.offset_right = tutorial_w * 0.5
		tutorial.offset_top = -nav_h - side - gap - tutorial_h - mb
		tutorial.offset_bottom = -nav_h - side - gap - mb
		var tutorial_box: Control = tutorial.get_node_or_null("TutorialContainer")
		if tutorial_box != null:
			tutorial_box.custom_minimum_size.x = 0
		for item in tutorial.find_children("*", "Label", true, false):
			var label: Label = item as Label
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# --- Notifications (below the resource card, never on top of it) --------
	var notifications: Control = overlay.get_node_or_null("Notifications")
	if notifications != null:
		var notice_w: float = minf(w * 0.62, 300.0)
		notifications.custom_minimum_size = Vector2.ZERO
		for item in notifications.find_children("*", "Label", true, false):
			var notice_label: Label = item as Label
			notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			notice_label.custom_minimum_size.x = 0.0
		notifications.anchor_left = 0.5
		notifications.anchor_right = 0.5
		notifications.anchor_top = 0.0
		notifications.anchor_bottom = 0.0
		notifications.offset_left = -notice_w * 0.5
		notifications.offset_right = notice_w * 0.5
		notifications.offset_top = side + top_h + gap
		notifications.offset_bottom = notifications.offset_top + 60.0

	# Touch polish: no hover-only focus rings and a little breathing room
	# between icon and label inside buttons.
	for control in overlay.find_children("*", "Button", true, false):
		var item_button := control as Button
		item_button.add_theme_constant_override("h_separation", 6)
		item_button.focus_mode = Control.FOCUS_NONE

	_refresh_mobile_chrome()


# Height of the visible children of a VBoxContainer. get_combined_minimum_size()
# can be one frame stale right after a panel is hidden, which used to leave a
# tall empty resource card and push the lower HUD into the navigation bar.
func _visible_stack_height(box: Control, separation: float) -> float:
	var total: float = 0.0
	var count: int = 0
	for child in box.get_children():
		if child is Control and child.visible:
			total += (child as Control).get_combined_minimum_size().y
			count += 1
	if count > 1:
		total += separation * float(count - 1)
	return total


# Hide the persistent chrome while a full-screen sheet is open so the sheet
# never draws underneath the resource card or the action rails.
func _refresh_mobile_chrome() -> void:
	var overlay: Control = $Main / MainContainer / Overlay
	var menus: Control = overlay.get_node("Menus")
	var win_menu: Control = overlay.get_node("WindowsMenu")
	var schematics_menu: Control = overlay.get_node("SchematicsMenu")
	var open: bool = menus.open or win_menu.open or schematics_menu.open
	var was_open: Variant = mobile_ui.get("menu_open", null)
	if was_open != null and open == bool(was_open):
		if open:
			overlay.get_node("ToolsBar").visible = false
		return
	mobile_ui["menu_open"] = open
	overlay.get_node("TopLeftContainer").visible = !open
	overlay.get_node("ProgressButtons").visible = !open
	overlay.get_node("ExtrasButtons").visible = !open
	overlay.get_node("ScreenButtons").visible = !open
	overlay.get_node("ToolsBar").visible = !open and Globals.tutorial_done and Globals.cur_screen == 0
	if !open:
		update_unlockables()


# Keep every modal dialog inside the usable phone viewport, above the bottom
# navigation and clear of the safe-area insets.
func _layout_mobile_popups() -> void :
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var popups: Control = $Main / Popups
	var nav_h: float = float(mobile_ui.get("nav_h", 64.0))
	var side: float = 12.0
	var max_width: float = maxf(240.0, vp.x - side * 2.0)
	var max_height: float = maxf(220.0, vp.y - nav_h - side * 2.0)
	for child in popups.get_children():
		if not child is Control:
			continue
		var panel: Control = child as Control
		if !panel.has_meta("mobile_original_size"):
			panel.set_meta("mobile_original_size", panel.size)
		var original_size: Vector2 = panel.get_meta("mobile_original_size")
		var target_width: float = minf(max_width, maxf(280.0, original_size.x))
		var target_height: float = minf(max_height, maxf(180.0, original_size.y))
		panel.anchor_left = 0.5
		panel.anchor_right = 0.5
		panel.anchor_top = 0.5
		panel.anchor_bottom = 0.5
		panel.offset_left = -target_width * 0.5
		panel.offset_right = target_width * 0.5
		panel.offset_top = -target_height * 0.5 - nav_h * 0.5
		panel.offset_bottom = target_height * 0.5 - nav_h * 0.5
		panel.custom_minimum_size = Vector2(minf(280.0, max_width), 0.0)
		panel.clip_contents = true
		for item in panel.find_children("*", "Button", true, false):
			var action_button: Button = item as Button
			action_button.custom_minimum_size.x = minf(action_button.custom_minimum_size.x, max_width * 0.42)
			action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for item in panel.find_children("*", "Label", true, false):
			var dialog_label: Label = item as Label
			dialog_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func update_offline_multiplier() -> void :
	$Main / MainContainer / Overlay / TopLeftContainer / RestPanel.visible = floori(Globals.offline_time) > 0
	$Main / MainContainer / Overlay / TopLeftContainer / RestPanel / RestContainer / RestButton.button_pressed = Globals.offline_multiplier > 1
	$Main / MainContainer / Overlay / TopLeftContainer / RestPanel / RestContainer / TimeContainer / ProgressBar.max_value = Attributes.get_attribute("max_rest_time")


func update_claimables() -> void :
	var is_new: bool = Globals.achievements.values().count(1) > 0 or Globals.requests.values().count(1) > 0
	$Main / MainContainer / Overlay / ExtrasButtons / Container / Achievements / New.visible = is_new

func update_tutorial() -> void :
	if Globals.tutorial_step == Utils.tutorial_steps.OPEN_MENU:
		Signals.desktop_point_to.emit(null)
		Signals.interface_point_to.emit(_menu_buttons().get_node("Network"))
	elif Globals.tutorial_step == Utils.tutorial_steps.OPEN_MENU2:
		Signals.desktop_point_to.emit(null)
		Signals.interface_point_to.emit(_menu_buttons().get_node("Utilities"))


func check_new_windows() -> void :
	var new: Array[String] = get_new_windows()
	if new.size() > 0:
		var categories: Array
		for i: String in new:
			if categories.has(Data.windows[i].category): continue
			categories.append(Data.windows[i].category)

		for i: String in categories:
			match i:
				"cpu":
					Signals.notify.emit("processor", "new_windows_processor")
				"network":
					Signals.notify.emit("web", "new_windows_network")
				"gpu":
					Signals.notify.emit("gpu", "new_windows_gpu")
				"research":
					Signals.notify.emit("research", "new_windows_research")
				"hacking":
					Signals.notify.emit("hacker", "new_windows_hacking")
				"coding":
					Signals.notify.emit("code", "new_windows_coding")
				"utility":
					Signals.notify.emit("tools", "new_windows_utilities")
		available_windows.append_array(new)


func set_bottom_bar(bar: int) -> void :
	if bar == cur_bottom_bar: return

	if cur_bottom_bar != bottom_bars.NONE:
		var tween: Tween = create_tween()
		tween.set_parallel()
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var panel: Control = get_bottom_bar(cur_bottom_bar)

		tween.tween_property(panel, "modulate:a", 0, 0.15)
		var nav_h: float = float(mobile_ui.get("nav_h", 64.0))
		var side: float = float(mobile_ui.get("side", 8.0))
		var hidden_bottom: float = 124.0 if !Globals.is_mobile() else nav_h + side
		var hidden_height: float = 104.0 if !Globals.is_mobile() else nav_h
		tween.tween_property(panel, "offset_bottom", hidden_bottom, 0.25)
		tween.tween_property(panel, "offset_top", hidden_bottom - hidden_height, 0.25)
		tween.finished.connect( func() -> void : panel.visible = get_bottom_bar(cur_bottom_bar) == panel)

	if bar != bottom_bars.NONE:
		var tween: Tween = create_tween()
		tween.set_parallel()
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var panel: Control = get_bottom_bar(bar)

		tween.tween_property(panel, "modulate:a", 1, 0.15)
		var bar_height: float = 104.0 if !Globals.is_mobile() else float(mobile_ui.get("nav_h", 64.0))
		tween.tween_property(panel, "offset_bottom", -float(mobile_ui.get("side", 8.0)) if Globals.is_mobile() else 0.0, 0.25)
		tween.tween_property(panel, "offset_top", -bar_height - float(mobile_ui.get("side", 8.0)) if Globals.is_mobile() else -104.0, 0.25)
		panel.visible = true

	cur_bottom_bar = bar


func toggle_tools_bar(on: bool) -> void :
	var tween: Tween = create_tween()
	tween.set_parallel()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var nav_h: float = float(mobile_ui.get("nav_h", 64.0))
	var side: float = float(mobile_ui.get("side", 8.0))
	var gap: float = float(mobile_ui.get("gap", 6.0))
	var tools_h: float = float(mobile_ui.get("tools_h", 64.0))
	var shown_bottom: float = -nav_h - side - gap
	var shown_top: float = shown_bottom - tools_h
	var hidden_top: float = nav_h + side
	if on:
		tween.tween_property($Main / MainContainer / Overlay / ToolsBar, "modulate:a", 1, 0.15)
		tween.tween_property($Main / MainContainer / Overlay / ToolsBar, "offset_bottom", shown_bottom if Globals.is_mobile() else 0.0, 0.25)
		tween.tween_property($Main / MainContainer / Overlay / ToolsBar, "offset_top", shown_top if Globals.is_mobile() else -104.0, 0.25)
		$Main / MainContainer / Overlay / ToolsBar.visible = true
	else:
		tween.tween_property($Main / MainContainer / Overlay / ToolsBar, "modulate:a", 0, 0.15)
		tween.tween_property($Main / MainContainer / Overlay / ToolsBar, "offset_bottom", hidden_top if Globals.is_mobile() else 124.0, 0.25)
		tween.tween_property($Main / MainContainer / Overlay / ToolsBar, "offset_top", hidden_top - tools_h if Globals.is_mobile() else 20.0, 0.25)
		tween.finished.connect( func() -> void : $Main / MainContainer / Overlay / ToolsBar.visible = false)


func get_new_windows() -> Array[String]:
	var new: Array[String]
	for i: String in Data.windows:
		if available_windows.has(i): continue
		if !Data.windows[i].requirement.is_empty() and !Globals.unlocks[Data.windows[i].requirement]: continue
		new.append(i)

	return new


func get_bottom_bar(bar: int) -> Control:
	match bar:
		bottom_bars.WINDOWS:
			return $Main / MainContainer / Overlay / BottomButtons
		bottom_bars.OPTIONS:
			return $Main / MainContainer / Overlay / OptionsBar

	return null


func _on_desktop_pressed() -> void :
	if Globals.cur_screen != 0:
		Signals.set_screen.emit(0, Globals.camera_center)
		$Main / MainContainer / Overlay / ScreenButtons / Container / Research.button_pressed = false
	$Main / MainContainer / Overlay / ScreenButtons / Container / Desktop.button_pressed = true

	Sound.play("click_toggle")


func _on_research_pressed() -> void :
	if Globals.cur_screen != 1:
		Signals.set_screen.emit(1, Globals.camera_center)
		$Main / MainContainer / Overlay / ScreenButtons / Container / Desktop.button_pressed = false
	$Main / MainContainer / Overlay / ScreenButtons / Container / Research.button_pressed = true

	Sound.play("click_toggle")


func _on_upgrades_pressed() -> void :
	set_menu(Utils.menu_types.SIDE, Utils.menus.UPGRADES, true)
	$Main / MainContainer / Overlay / ProgressButtons / Container / Upgrades / New.visible = false

	Sound.play("click_toggle")


func _on_storage_pressed() -> void :
	set_menu(Utils.menu_types.SIDE, Utils.menus.STORAGE, true)
	Sound.play("click_toggle")


func _on_tasks_pressed() -> void :
	set_menu(Utils.menu_types.SIDE, Utils.menus.TOKENS, true)
	Sound.play("click_toggle")


func _on_portal_pressed() -> void :
	set_menu(Utils.menu_types.SIDE, Utils.menus.PORTAL, true)
	Sound.play("click_toggle")


func _on_support_pressed() -> void :
	set_menu(Utils.menu_types.SIDE, Utils.menus.SUPPORT, true)
	Sound.play("click_toggle")


func _on_guide_pressed() -> void :
	set_menu(Utils.menu_types.SIDE, Utils.menus.GUIDE, true)
	Sound.play("click_toggle")


func _on_achievements_pressed() -> void :
	set_menu(Utils.menu_types.SIDE, Utils.menus.ACHIEVEMENTS, true)
	Sound.play("click_toggle")


func _on_settings_pressed() -> void :
	set_menu(Utils.menu_types.SIDE, Utils.menus.SETTINGS, true)
	Sound.play("click_toggle")


func _on_window_network_pressed() -> void :
	set_menu(Utils.menu_types.WINDOWS, Utils.window_menus.NETWORK, true)
	Sound.play("click_toggle")


func _on_window_cpu_pressed() -> void :
	set_menu(Utils.menu_types.WINDOWS, Utils.window_menus.CPU, true)
	Sound.play("click_toggle")


func _on_window_gpu_pressed() -> void :
	set_menu(Utils.menu_types.WINDOWS, Utils.window_menus.GPU, true)
	Sound.play("click_toggle")


func _on_window_research_pressed() -> void :
	set_menu(Utils.menu_types.WINDOWS, Utils.window_menus.RESEARCH, true)
	Sound.play("click_toggle")


func _on_window_hacking_pressed() -> void :
	set_menu(Utils.menu_types.WINDOWS, Utils.window_menus.HACKING, true)
	Sound.play("click_toggle")


func _on_window_coding_pressed() -> void :
	set_menu(Utils.menu_types.WINDOWS, Utils.window_menus.CODING, true)
	Sound.play("click_toggle")


func _on_window_utilities_pressed() -> void :
	set_menu(Utils.menu_types.WINDOWS, Utils.window_menus.UTILITY, true)
	Sound.play("click_toggle")


func _on_schematics_pressed() -> void :
	set_menu(Utils.menu_types.SCHEMATICS, 0, true)
	Sound.play("click_toggle")


func _on_rest_button_pressed() -> void :
	Signals.popup.emit("RestTime")
	$Main / MainContainer / Overlay / TopLeftContainer / RestPanel / RestContainer / RestButton.button_pressed = Globals.offline_multiplier > 1

	Sound.play("click_toggle")


func _on_screen_transition_started() -> void :
	transitioning = true
	if Globals.cur_screen == 0:
		set_bottom_bar(bottom_bars.NONE)
		toggle_tools_bar(false)
	set_menu(0, 0, false)

	update_buttons()


func _on_screen_transition_finished() -> void :
	transitioning = false
	if Globals.cur_screen == 0:
		if Globals.selections.size() == 0:
			set_bottom_bar(bottom_bars.WINDOWS)
		else:
			set_bottom_bar(bottom_bars.OPTIONS)
		toggle_tools_bar(true)

	update_buttons()
	$Main / MainContainer / Overlay / Pointers.visible = Globals.cur_screen == 0


func _on_tutorial_step() -> void :
	update_tutorial()
	update_unlockables()


func _on_selection_set() -> void :
	if Globals.selections.size() == 0:
		set_bottom_bar(bottom_bars.WINDOWS)
	else:
		set_bottom_bar(bottom_bars.OPTIONS)


func _on_set_menu(menu: int, tab: int) -> void :
	set_menu(menu, tab)


func _on_menu_set(toggled: bool, tab: int) -> void :
	update_buttons()


func _on_setting_set(setting: String) -> void :
	if setting == "scale":
		update_size()


func _on_new_level() -> void :
	update_unlockables()

	var has_new: bool
	for i: String in Data.upgrades:
		if !Data.upgrades[i].category == "main": continue
		if int(Data.upgrades[i].level) == Globals.money_level:
			has_new = true

	if has_new:
		$Main / MainContainer / Overlay / ProgressButtons / Container / Upgrades / New.visible = true
		Signals.notify.emit("up_arrow", tr("new_upgrades_available"))


func _on_notify(icon: String, text: String) -> void :
	var instance: PanelContainer = load("res://scenes/notification_container.tscn").instantiate()
	instance.icon = icon
	instance.text = text
	$Main / MainContainer / Overlay / Notifications / Container.add_child(instance)


func _on_fixed_notify(icon: String, text: String) -> void :
	$Main / MainContainer / Overlay / Notifications / FixedNotification.visible = true
	$Main / MainContainer / Overlay / Notifications / FixedNotification / NotificationContainer / Icon.texture = load("res://textures/icons/" + icon + ".png")
	$Main / MainContainer / Overlay / Notifications / FixedNotification / NotificationContainer / Label.text = text
	$Main / MainContainer / Overlay / Notifications / FixedNotification / AnimationPlayer.play("notify")
	$Main / MainContainer / Overlay / Notifications / FixedNotification / AnimationPlayer.seek(0, true)

func _on_new_achievement(achievement: String) -> void :
	var instance: PanelContainer = load("res://scenes/achievement_notification.tscn").instantiate()
	instance.achievement = achievement
	$Main / MainContainer / Overlay / Notifications / Container.add_child(instance)
	Sound.play("new_achievement")
	update_claimables()

func _on_achievement_claimed(achievement: String) -> void :
	update_claimables()

func _on_new_request(request: String) -> void :
	var instance: PanelContainer = load("res://scenes/request_notification.tscn").instantiate()
	instance.request = request
	$Main / MainContainer / Overlay / Notifications / Container.add_child(instance)
	Sound.play("new_achievement")
	update_claimables()

func _on_request_claimed(request: String) -> void :
	update_claimables()

func _on_new_unlock(unlock: String) -> void :
	check_new_windows()
	update_unlockables()

func _on_new_perk(perk: String, levels: int) -> void :
	update_offline_multiplier()

func _on_offline_multiplier_set() -> void :
	update_offline_multiplier()

func _on_create_pointer(visibility_notifier: VisibleOnScreenNotifier2D) -> void :
	var pointer: Sprite2D = load("res://scenes/offscreen_pointer.tscn").instantiate()
	pointer.pointing = visibility_notifier
	$Main / MainContainer / Overlay / Pointers.add_child(pointer)

func _on_tokens_claimed() -> void :
	if ResourceLoader.exists("res://scenes/premium_notification.tscn"):
		var instance: PanelContainer = load("res://scenes/premium_notification.tscn").instantiate()
		$Main / MainContainer / Overlay / Notifications / Container.add_child(instance)
	Sound.play("new_achievement")

func _on_spawn_ui_particle(particle: GPUParticles2D, pos: Vector2) -> void :
	$Main / Particles.add_child(particle)
	particle.global_position = pos

func _on_windows_buttons_category_set() -> void :
	update_buttons()


func _on_spawn_placer(placer: Button) -> void :
	$Main / DragControl.add_child(placer)
