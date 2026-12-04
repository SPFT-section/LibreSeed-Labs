extends Panel

var selected_resource: ResourceContainer
var offset: float


func _ready() -> void :
    Signals.resource_selected.connect(_on_resource_selected)

    set_process(false)


func _process(delta: float) -> void :
    if selected_resource:
        _position_popup()


func _position_popup() -> void:
    # Work in the parent's local canvas coordinates so the bounds remain
    # correct when the 2D camera zooms or the phone rotates.
    var parent_control: Control = get_parent() as Control
    if parent_control == null:
        return

    var viewport_size: Vector2 = get_viewport_rect().size
    var safe_bottom: float = 0.0
    if Globals.is_mobile():
        safe_bottom = minf(150.0, viewport_size.y * 0.19)

    var to_local_view: Transform2D = parent_control.get_global_transform_with_canvas().affine_inverse()
    var safe_top_left: Vector2 = to_local_view * Vector2(8.0, 8.0)
    var safe_bottom_right: Vector2 = to_local_view * Vector2(viewport_size.x - 8.0, viewport_size.y - safe_bottom - 8.0)
    var anchor: Vector2 = parent_control.to_local(selected_resource.global_position)

    var min_x: float = minf(safe_top_left.x, safe_bottom_right.x)
    var max_x: float = maxf(min_x, maxf(safe_top_left.x, safe_bottom_right.x) - size.x)
    var min_y: float = minf(safe_top_left.y, safe_bottom_right.y)
    var max_y: float = maxf(min_y, maxf(safe_top_left.y, safe_bottom_right.y) - size.y)

    var right_x: float = anchor.x + selected_resource.size.x + 16.0
    var left_x: float = anchor.x - size.x - 16.0
    var right_space: float = maxf(0.0, safe_bottom_right.x - right_x)
    var left_space: float = maxf(0.0, anchor.x - safe_top_left.x)
    if right_space >= size.x or right_space >= left_space:
        position.x = clampf(right_x, min_x, max_x)
    else:
        position.x = clampf(left_x, min_x, max_x)

    var centered_y: float = anchor.y + (selected_resource.size.y - size.y) * 0.5
    position.y = clampf(centered_y, min_y, max_y)


func set_resource(resource: ResourceContainer) -> void :
    if selected_resource:
        selected_resource.closing.disconnect(_on_resource_closing)

    selected_resource = resource
    if selected_resource:
        update_resource()
        offset = - size.x - 20
        if selected_resource.has_node("InputConnector"):
            offset = resource.size.x + 20

        _position_popup()
        $AnimationPlayer.play("Popup")
        $AnimationPlayer.seek(0, true)
        selected_resource.closing.connect(_on_resource_closing)
    elif visible:
        $AnimationPlayer.play("Close")


func update_resource() -> void :
    var resource: String = selected_resource.resource
    var variation: int = selected_resource.variation

    $InfoContainer / Name.text = tr(Data.resources[resource].name)
    $InfoContainer / Variations.visible = variation > 0
    if !Data.resources[resource].symbols.is_empty():
        $InfoContainer / Variations.text = Utils.get_resource_symbols(Data.resources[resource].symbols, variation)
    $InfoContainer / Description.text = tr(Data.resources[resource].description)

    $InfoContainer / FileInfoContainer.visible = Data.files.has(resource)
    if Data.files.has(resource):
        $InfoContainer / FileInfoContainer / Quality.text = tr("quality") + ": %.0f" % Utils.get_variation_quality_multiplier(variation)
        $InfoContainer / FileInfoContainer / Value.text = tr("value") + ": " + Utils.print_string(Utils.get_file_value(resource, variation), true)
        $InfoContainer / FileInfoContainer / Size.text = tr("size") + ": " + Utils.print_metric(Utils.get_file_size(resource, variation), true) + "b"
        $InfoContainer / FileInfoContainer / Research.text = tr("research") + ": " + Utils.print_string(Utils.get_file_research(resource, variation), true)


func _on_resource_selected(resource: ResourceContainer) -> void :
    if resource == selected_resource:
        set_resource(null)
    else:
        set_resource(resource)
    set_process(is_instance_valid(selected_resource))


func _on_resource_closing() -> void :
    Signals.resource_selected.emit(null)
