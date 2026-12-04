extends Node

# Re-lays out the fixed-size desktop card panels (upgrades, perks, boosts,
# services, achievements, requests, milestones, optimizations, hack skills) for
# narrow phone screens.
#
# The desktop cards are absolutely positioned: a 130 px icon on the left and a
# 160 px button on the right leave only ~100 px for the description on a phone,
# so the text was clipped or drawn on top of the icon. On phones the card is
# rebuilt as: small icon + text on the first row, full-width action button
# underneath, and the card height follows the wrapped text.
#
# Usage (inside the card's _ready):
#     preload("res://scripts/mobile_card.gd").attach(self)

const PAD: float = 10.0
const ICON_W: float = 64.0
const BUTTON_H: float = 44.0
const NAME_SIZE: int = 21
const BODY_SIZE: int = 17
const SMALL_SIZE: int = 15

var card: Control
var _busy: bool = false


static func attach(target: Control) -> void :
	if !Globals.is_mobile():
		return
	if target.has_node("MobileCardLayout"):
		return
	var layout: Node = (load("res://scripts/mobile_card.gd") as GDScript).new()
	layout.name = "MobileCardLayout"
	target.add_child(layout)


func _ready() -> void :
	card = get_parent() as Control
	if card == null:
		return
	card.resized.connect(_relayout)
	card.visibility_changed.connect(_relayout)
	var info: Control = card.get_node_or_null("InfoContainer") as Control
	if info != null:
		info.minimum_size_changed.connect(_relayout)
	_relayout.call_deferred()


func _relayout() -> void :
	if _busy or card == null or !is_instance_valid(card) or !card.is_inside_tree():
		return
	# The upgrade card collapses itself with an animation after the last level.
	var animating: Variant = card.get("animating")
	if animating != null and bool(animating):
		return
	var w: float = card.size.x
	if w < 160.0:
		return
	_busy = true
	if card.has_node("RequirementPanel"):
		_layout_hack(w)
	else:
		_layout_standard(w)
	_busy = false


func _set_rect(control: Control, left: float, top: float, right: float, bottom: float, anchor_right: float = 0.0) -> void :
	control.anchor_left = anchor_right
	control.anchor_right = anchor_right
	control.anchor_top = 0.0
	control.anchor_bottom = 0.0
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom


func _font(node: Node, path: String, size: int) -> void :
	var label: Label = node.get_node_or_null(path) as Label
	if label != null:
		label.add_theme_font_size_override("font_size", size)


func _layout_standard(w: float) -> void :
	var icon_panel: Control = card.get_node_or_null("IconPanel") as Control
	var info: Control = card.get_node_or_null("InfoContainer") as Control
	if info == null:
		return

	# --- Icon ----------------------------------------------------------------
	var icon_h: float = 0.0
	var left: float = PAD
	if icon_panel != null:
		var caption: Label = icon_panel.get_node_or_null("Count") as Label
		if caption == null:
			caption = icon_panel.get_node_or_null("Duration") as Label
		var icon: Control = icon_panel.get_node_or_null("Icon") as Control
		icon_h = 78.0 if caption != null else ICON_W
		_set_rect(icon_panel, PAD, PAD, PAD + ICON_W, PAD + icon_h)
		if icon != null:
			icon.pivot_offset = Vector2(22, 22)
			if caption != null:
				icon.anchor_left = 0.5
				icon.anchor_right = 0.5
				icon.anchor_top = 0.0
				icon.anchor_bottom = 0.0
				icon.offset_left = -22.0
				icon.offset_right = 22.0
				icon.offset_top = 8.0
				icon.offset_bottom = 52.0
			else:
				icon.anchor_left = 0.0
				icon.anchor_right = 1.0
				icon.anchor_top = 0.0
				icon.anchor_bottom = 1.0
				icon.offset_left = 10.0
				icon.offset_right = -10.0
				icon.offset_top = 10.0
				icon.offset_bottom = -10.0
		if caption != null:
			caption.anchor_left = 0.0
			caption.anchor_right = 1.0
			caption.anchor_top = 1.0
			caption.anchor_bottom = 1.0
			caption.offset_left = 0.0
			caption.offset_right = 0.0
			caption.offset_top = -28.0
			caption.offset_bottom = -2.0
			caption.add_theme_font_size_override("font_size", SMALL_SIZE)
		left = PAD * 2.0 + ICON_W

	# --- Text ----------------------------------------------------------------
	_set_rect(info, left, PAD - 2.0, -PAD, PAD + 8.0, 0.0)
	info.anchor_right = 1.0
	info.offset_right = -PAD
	info.alignment = BoxContainer.ALIGNMENT_BEGIN
	info.add_theme_constant_override("separation", 2)
	_font(info, "Name", NAME_SIZE)
	_font(info, "NameContainer/Name", NAME_SIZE)
	_font(info, "NameContainer/Count", SMALL_SIZE)
	_font(info, "NameContainer/QueueCount", SMALL_SIZE)
	var description: Label = info.get_node_or_null("Description") as Label
	if description != null:
		description.add_theme_font_size_override("font_size", BODY_SIZE)
		description.custom_minimum_size.y = 0.0
		description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label: Label = info.get_node_or_null("Name") as Label
	if name_label != null:
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var info_h: float = maxf(info.get_combined_minimum_size().y, 24.0)
	info.offset_bottom = info.offset_top + info_h

	var bottom: float = maxf(PAD + icon_h, info.offset_bottom)

	# --- Progress bar and cost (milestone cards) -----------------------------
	var cost_row: Control = card.get_node_or_null("CostContainer") as Control
	var progress: Control = card.get_node_or_null("ProgressBar") as Control
	if cost_row != null:
		_font(cost_row, "Label", BODY_SIZE)
		var cost_icon: Control = cost_row.get_node_or_null("TextureRect") as Control
		if cost_icon != null:
			cost_icon.custom_minimum_size = Vector2(26, 26)
		_set_rect(cost_row, -96.0, bottom + 4.0, -PAD, bottom + 34.0, 1.0)
		cost_row.alignment = BoxContainer.ALIGNMENT_END
		bottom += 36.0
	if progress != null:
		_set_rect(progress, PAD, bottom + 8.0, -PAD, bottom + 16.0, 0.0)
		progress.anchor_right = 1.0
		bottom += 16.0

	# --- Action buttons ------------------------------------------------------
	var buttons: Array[Button] = []
	for button_name: String in ["Pause", "Purchase", "Claim"]:
		var button: Button = card.get_node_or_null(button_name) as Button
		if button != null and button.visible:
			buttons.append(button)
	var y: float = bottom + 8.0
	for button: Button in buttons:
		var tall: bool = button.has_node("MainCostContainer")
		var height: float = 62.0 if tall else BUTTON_H
		_set_rect(button, PAD, y, -PAD, y + height, 0.0)
		button.anchor_right = 1.0
		button.offset_right = -PAD
		button.custom_minimum_size = Vector2(0, height)
		for label_path: String in ["CostContainer/Label", "RewardContainer/Label", "MainCostContainer/Label", "MainCostContainer/CostContainer/Label"]:
			_font(button, label_path, BODY_SIZE + 1)
		for icon_path: String in ["CostContainer/Icon", "RewardContainer/Icon", "MainCostContainer/CostContainer/Icon"]:
			var button_icon: Control = button.get_node_or_null(icon_path) as Control
			if button_icon != null:
				button_icon.custom_minimum_size = Vector2(26, 26)
		y += height + 6.0
	if !buttons.is_empty():
		bottom = y - 6.0

	var wanted: float = ceilf(bottom + PAD)
	if absf(card.custom_minimum_size.y - wanted) > 0.5:
		card.custom_minimum_size.y = wanted


func _layout_hack(w: float) -> void :
	var requirement: Control = card.get_node_or_null("RequirementPanel") as Control
	var info: Control = card.get_node_or_null("InfoContainer") as Control
	if requirement == null or info == null:
		return
	var req_w: float = 76.0
	requirement.custom_minimum_size = Vector2(req_w, 0)
	_set_rect(requirement, PAD, PAD, PAD + req_w, 0.0, 0.0)
	requirement.anchor_bottom = 1.0
	requirement.offset_bottom = -PAD
	var req_icon: Control = requirement.get_node_or_null("RequirementContainer/Icon") as Control
	if req_icon != null:
		req_icon.custom_minimum_size = Vector2(40, 40)
	_font(requirement, "RequirementContainer/Level", SMALL_SIZE)

	_set_rect(info, PAD * 2.0 + req_w, PAD, -PAD, PAD + 8.0, 0.0)
	info.anchor_right = 1.0
	info.offset_right = -PAD
	info.alignment = BoxContainer.ALIGNMENT_BEGIN
	_font(info, "MainInfoContainer/Name", NAME_SIZE)
	var main_icon: Control = info.get_node_or_null("MainInfoContainer/Icon") as Control
	if main_icon != null:
		main_icon.custom_minimum_size = Vector2(28, 28)
	var name_label: Label = info.get_node_or_null("MainInfoContainer/Name") as Label
	if name_label != null:
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var description: Label = info.get_node_or_null("Description") as Label
	if description != null:
		description.add_theme_font_size_override("font_size", BODY_SIZE)
		description.custom_minimum_size.y = 0.0
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var info_h: float = maxf(info.get_combined_minimum_size().y, 24.0)
	info.offset_bottom = info.offset_top + info_h
	var wanted: float = ceilf(maxf(info.offset_bottom, 96.0) + PAD)
	if absf(card.custom_minimum_size.y - wanted) > 0.5:
		card.custom_minimum_size.y = wanted
