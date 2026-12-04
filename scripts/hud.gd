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


func update_safe_area() -> void :
	var container: Control = $Main / MainContainer
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var scr: Vector2i = DisplayServer.screen_get_size()
	var k: float = 1.0 / maxf(Data.scale, 0.1)

	if Globals.platform == 3:
		container.add_theme_constant_override("margin_right", safe.position.x)
		container.add_theme_constant_override("margin_left", 40)
		container.add_theme_constant_override("margin_bottom", 50)
		container.add_theme_constant_override("margin_top", 16)
	else:
		container.add_theme_constant_override("margin_left", int(safe.position.x * k) + 16)
		container.add_theme_constant_override("margin_right", int(maxi(scr.x - safe.end.x, 0) * k) + 16)
		container.add_theme_constant_override("margin_bottom", int(maxi(scr.y - safe.end.y, 0) * k) + 16)
		container.add_theme_constant_override("margin_top", int(safe.position.y * k) + 16)


func update_size() -> void :
	if Globals.is_mobile():
		get_tree().root.content_scale_factor = Data.scale
		main.scale = Vector2.ONE
		main.size = get_viewport().get_visible_rect().size
		update_safe_area()
		_apply_mobile_layout()
		return
	var ui_scale: float = Data.scale

	main.scale = Vector2.ONE * ui_scale
	main.size = get_viewport().size / ui_scale


# Mobile-first layout: change hierarchy, hit areas and positions instead of
# shrinking the desktop composition. Re-applied after rotation/resizing.
func _apply_mobile_layout() -> void:
	var overlay: Control = $Main/MainContainer/Overlay
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var w: float = viewport_size.x
	var h: float = viewport_size.y
	var compact: bool = w < 430.0
	var side: float = 10.0 if compact else 16.0
	var button_size: float = 58.0 if compact else 64.0
	var gap: int = 6 if compact else 8

	# Keep the status/resources in a compact top-left card.
	var top: Control = overlay.get_node("TopLeftContainer")
	top.position = Vector2(side, side + 24.0)
	top.size = Vector2(minf(w - side * 2.0 - ((button_size + gap) * 2.0 + 28.0), 220.0 if compact else 270.0), 0)
	top.add_theme_constant_override("separation", 5)
	var storage: Control = top.get_node("StoragePanel")
	storage.custom_minimum_size = Vector2(0, 52 if compact else 58)
	var storage_icon: Control = storage.get_node("StorageContainer/TextureRect")
	storage_icon.custom_minimum_size = Vector2(34, 34)
	var storage_info: Control = storage.get_node("StorageContainer/InfoContainer")
	storage_info.get_node("Label").add_theme_font_size_override("font_size", 17 if compact else 19)
	storage_info.get_node("ProgressBar").custom_minimum_size = Vector2(0, 5)
	var currency: Control = top.get_node("Currency")
	currency.add_theme_constant_override("separation", 3)
	for item in currency.get_children():
		if item is Control:
			item.custom_minimum_size.y = 34 if compact else 38

	# The desktop's seven-button strip becomes a horizontally scrollable
	# mobile navigation rail; buttons remain full-size touch targets.
	var bottom: Control = overlay.get_node("BottomButtons")
	var windows_panel: Control = bottom.get_node("WindowsButtons")
	var scroller: ScrollContainer = windows_panel.get_node_or_null("MobileScroll") as ScrollContainer
	var menu_buttons: Control
	if scroller == null:
		menu_buttons = windows_panel.get_node("MenuButtons")
		scroller = ScrollContainer.new()
		scroller.name = "MobileScroll"
		scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroller.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroller.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		scroller.clip_contents = true
		windows_panel.remove_child(menu_buttons)
		windows_panel.add_child(scroller)
		scroller.add_child(menu_buttons)
		windows_panel.move_child(scroller, 0)
	else:
		menu_buttons = scroller.get_node("MenuButtons")
	menu_buttons.add_theme_constant_override("separation", gap)
	menu_buttons.custom_minimum_size = Vector2(menu_buttons.get_child_count() * (button_size + gap), button_size)
	for item in menu_buttons.get_children():
		if item is Button:
			item.custom_minimum_size = Vector2(button_size, button_size)
			item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.anchor_left = 0.0
	bottom.anchor_right = 1.0
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_left = side
	bottom.offset_right = -side
	bottom.offset_top = -button_size - 14.0
	bottom.offset_bottom = -8.0
	bottom.add_theme_constant_override("separation", 6)
	windows_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	windows_panel.custom_minimum_size = Vector2(0, button_size + 8)
	scroller.custom_minimum_size = Vector2(0, button_size + 4)
	var schematics: Button = bottom.get_node("SchematicsButton/Schematics")
	schematics.custom_minimum_size = Vector2(button_size, button_size)

	# Tool controls sit above the navigation rail, not underneath it.
	var tools: Control = overlay.get_node("ToolsBar")
	tools.anchor_left = 0.5
	tools.anchor_right = 0.5
	tools.anchor_top = 1.0
	tools.anchor_bottom = 1.0
	var tool_row: Control = tools.get_node("Tools")
	tool_row.add_theme_constant_override("separation", gap)
	var tool_count: int = 0
	for item in tool_row.get_children():
		if item is Button:
			tool_count += 1
			item.custom_minimum_size = Vector2(button_size, button_size)
			item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# The previous layout reserved space for only two tools even though the
	# toolbar contains four. That clipped the right-hand controls on phones.
	var tool_width: float = minf(w - side * 2.0, tool_count * button_size + maxi(tool_count - 1, 0) * gap + 20.0)
	var tool_height: float = button_size + 18.0
	tools.offset_left = -tool_width / 2.0
	tools.offset_right = tool_width / 2.0
	tools.offset_top = -button_size - 24.0 - tool_height
	tools.offset_bottom = -button_size - 24.0
	tools.custom_minimum_size = Vector2(tool_width, tool_height)
	tool_row.custom_minimum_size = Vector2(0, button_size)

	# Selection actions become a full-width action strip with thumb-sized buttons.
	var options: Control = overlay.get_node("OptionsBar")
	options.anchor_left = 0.0
	options.anchor_right = 1.0
	options.anchor_top = 1.0
	options.anchor_bottom = 1.0
	options.offset_left = side
	options.offset_right = -side
	options.offset_top = -button_size - 20.0
	options.offset_bottom = -8.0
	options.custom_minimum_size = Vector2(0, button_size + 12.0)
	var option_row: Control = options.get_node("WindowOptions")
	option_row.add_theme_constant_override("separation", gap)
	for item in option_row.get_children():
		if item is Button:
			item.custom_minimum_size = Vector2(button_size, button_size)
			item.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Screen switching moves to the upper-right to free the main work area.
	var screens: Control = overlay.get_node("ScreenButtons")
	screens.anchor_left = 1.0
	screens.anchor_right = 1.0
	screens.anchor_top = 0.0
	screens.anchor_bottom = 0.0
	screens.offset_left = -((button_size + gap) * 2.0 + 20.0)
	screens.offset_right = -side
	screens.offset_top = side + 24.0
	screens.offset_bottom = side + button_size + 32.0
	var screen_row: Control = screens.get_node("Container")
	screen_row.add_theme_constant_override("separation", gap)
	for item in screen_row.get_children():
		if item is Button:
			item.custom_minimum_size = Vector2(button_size, button_size)

	# Menus and modal panels use a phone-sized sheet instead of a narrow desktop drawer.
	var menus: Control = overlay.get_node("Menus")
	menus.anchor_left = 0.0
	menus.anchor_top = 0.0
	menus.anchor_right = 1.0
	menus.anchor_bottom = 1.0
	menus.offset_left = side
	menus.offset_top = side + 90.0
	menus.offset_right = -side
	menus.offset_bottom = -button_size - 24.0
	for panel in menus.get_children():
		if panel is Control:
			panel.anchor_left = 0.0
			panel.anchor_top = 0.0
			panel.anchor_right = 1.0
			panel.anchor_bottom = 1.0
			panel.offset_left = 0.0
			panel.offset_top = 0.0
			panel.offset_right = 0.0
			panel.offset_bottom = 0.0

	# The category picker becomes a bottom sheet that can be reached by thumb.
	var win_menu: Control = overlay.get_node("WindowsMenu")
	win_menu.anchor_left = 0.0
	win_menu.anchor_right = 1.0
	win_menu.anchor_top = 1.0
	win_menu.anchor_bottom = 1.0
	win_menu.offset_left = side
	win_menu.offset_right = -side
	win_menu.offset_top = -minf(h * 0.58, 440.0)
	win_menu.offset_bottom = -button_size - 20.0
	var detail_panel: Control = win_menu.get_node("WindowPanel")
	detail_panel.anchor_left = 0.0
	detail_panel.anchor_right = 1.0
	detail_panel.anchor_top = 0.0
	detail_panel.anchor_bottom = 0.0
	detail_panel.offset_left = 0.0
	detail_panel.offset_right = 0.0
	detail_panel.offset_top = 0.0
	detail_panel.offset_bottom = minf(h * 0.36, 250.0)
	var win_panel: Control = win_menu.get_node("WindowsPanel")
	win_panel.anchor_left = 0.0
	win_panel.anchor_right = 1.0
	win_panel.anchor_top = 1.0
	win_panel.anchor_bottom = 1.0
	win_panel.offset_left = 0.0
	win_panel.offset_right = 0.0
	win_panel.offset_top = -button_size - 16.0
	win_panel.offset_bottom = 0.0
	var schematics_menu: Control = overlay.get_node("SchematicsMenu")
	schematics_menu.anchor_left = 0.0
	schematics_menu.anchor_right = 1.0
	schematics_menu.anchor_top = 1.0
	schematics_menu.anchor_bottom = 1.0
	schematics_menu.offset_left = side
	schematics_menu.offset_right = -side
	schematics_menu.offset_top = -minf(h * 0.7, 560.0)
	schematics_menu.offset_bottom = -button_size - 20.0

	# Increase touch target size for small controls without scaling the whole game.
	for control in overlay.find_children("*", "Button", true, false):
		var button := control as Button
		button.add_theme_constant_override("h_separation", 6)
		button.focus_mode = Control.FOCUS_NONE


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
		tween.tween_property(panel, "offset_bottom", 124, 0.25)
		tween.tween_property(panel, "offset_top", 20, 0.25)
		tween.finished.connect( func() -> void : panel.visible = get_bottom_bar(cur_bottom_bar) == panel)

	if bar != bottom_bars.NONE:
		var tween: Tween = create_tween()
		tween.set_parallel()
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var panel: Control = get_bottom_bar(bar)

		tween.tween_property(panel, "modulate:a", 1, 0.15)
		tween.tween_property(panel, "offset_bottom", 0, 0.25)
		tween.tween_property(panel, "offset_top", -104, 0.25)
		panel.visible = true

	cur_bottom_bar = bar


func toggle_tools_bar(on: bool) -> void :
	var tween: Tween = create_tween()
	tween.set_parallel()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if on:
		tween.tween_property($Main / MainContainer / Overlay / ToolsBar, "modulate:a", 1, 0.15)
		tween.tween_property($Main / MainContainer / Overlay / ToolsBar, "offset_bottom", 0, 0.25)
		tween.tween_property($Main / MainContainer / Overlay / ToolsBar, "offset_top", -104, 0.25)
		$Main / MainContainer / Overlay / ToolsBar.visible = true
	else:
		tween.tween_property($Main / MainContainer / Overlay / ToolsBar, "modulate:a", 0, 0.15)
		tween.tween_property($Main / MainContainer / Overlay / ToolsBar, "offset_bottom", 124, 0.25)
		tween.tween_property($Main / MainContainer / Overlay / ToolsBar, "offset_top", 20, 0.25)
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
