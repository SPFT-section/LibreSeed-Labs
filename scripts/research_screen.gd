extends Node2D

@onready var research_tree: = $Tree
@onready var research_button: = $ResearchPanel / InfoContainer / Button

var selected_research: String
var level: int
var cost: float
var maxed: bool


func _ready() -> void :
    Signals.research_selected.connect(_on_research_selected)
    Signals.new_research.connect(_on_new_research)
    get_viewport().size_changed.connect(_on_viewport_size_changed)

    set_process(false)


func _process(delta: float) -> void :
    research_button.disabled = !can_research()


func _draw() -> void :
    for i: Button in research_tree.get_children():
        if !Data.research[i.name].requirement.is_empty():
            for research: String in Data.research[i.name].requirement:
                if !research_tree.has_node(research): continue

                var target: Control = research_tree.get_node(research)
                var color: Color = Color("91b1e61a")

                if i.name == selected_research:
                    color = Color("ff8500")
                elif Globals.research[research] > 0:
                    color = Color("91b1e6")

                draw_line(i.global_position + (i.size / 2), target.global_position + (target.size / 2), color, 2, true)


func can_research() -> bool:
    if selected_research.is_empty(): return false
    if maxed: return false
    if cost > Globals.currencies[Data.research[selected_research].currency]: return false

    return true























func update_research() -> void :
    level = Globals.research[selected_research]
    var max_level: int = Data.research[selected_research].limit
    maxed = level >= max_level
    cost = Data.research[selected_research].cost * 10 ** Data.research[selected_research].cost_e

    $ResearchPanel / InfoContainer / Name.text = tr(Data.research[selected_research].name)
    $ResearchPanel / InfoContainer / Description.text = tr(Data.research[selected_research].description)

    if cost > 0.0:
        $ResearchPanel / InfoContainer / Button / CostContainer / Icon.visible = true
        $ResearchPanel / InfoContainer / Button / CostContainer / Label.text = Utils.print_string(cost, true)
    else:
        $ResearchPanel / InfoContainer / Button / CostContainer / Icon.visible = false
        $ResearchPanel / InfoContainer / Button / CostContainer / Label.text = "free"


# On phones, research details become a docked sheet instead of a floating
# card beside a node (which can be outside the visible camera area).
func _layout_mobile_research_panel() -> void:
    if !Globals.is_mobile():
        return
    var panel: Control = $ResearchPanel
    var viewport_size: Vector2 = get_viewport_rect().size
    var usable_width: float = maxf(240.0, viewport_size.x - 24.0)
    var usable_height: float = clampf(viewport_size.y * 0.30, 176.0, 250.0)
    var screen_top_left: Vector2 = Vector2((viewport_size.x - usable_width) * 0.5, viewport_size.y - usable_height - 14.0)
    var screen_bottom_right: Vector2 = screen_top_left + Vector2(usable_width, usable_height)
    var screen_to_local: Transform2D = get_global_transform_with_canvas().affine_inverse()
    var local_top_left: Vector2 = screen_to_local * screen_top_left
    var local_bottom_right: Vector2 = screen_to_local * screen_bottom_right
    panel.position = local_top_left
    panel.size = Vector2(maxf(240.0, local_bottom_right.x - local_top_left.x), maxf(176.0, local_bottom_right.y - local_top_left.y))
    panel.custom_minimum_size = Vector2(0.0, 0.0)
    panel.clip_contents = true


func _on_viewport_size_changed() -> void:
    if Globals.is_mobile() and !selected_research.is_empty():
        _layout_mobile_research_panel()


func set_research(research: String) -> void :
    selected_research = research
    if !selected_research.is_empty():
        update_research()
        var research_button: Button = research_tree.get_node(research)
        if Globals.is_mobile():
            _layout_mobile_research_panel()
            $ResearchPanel.visible = true
            $ResearchPanel.modulate.a = 1.0
            $ResearchPanel.scale = Vector2.ONE
        else:
            $ResearchPanel.position = research_button.position + Vector2(research_button.size.x + 20, 0)
            $ResearchPanel / AnimationPlayer.play("Popup")
            $ResearchPanel / AnimationPlayer.seek(0, true)
    elif $ResearchPanel.visible:
        if Globals.is_mobile():
            $ResearchPanel.visible = false
        else:
            $ResearchPanel / AnimationPlayer.play("Close")

    for i: Button in research_tree.get_children():
        i.button_pressed = i.name == selected_research

    set_process( !selected_research.is_empty())


func _on_new_research(research: String, levels: int) -> void :
    if !selected_research.is_empty():
        update_research()
    queue_redraw()


func _on_research_selected(research: String) -> void :
    if research == selected_research:
        set_research("")
    else:
        set_research(research)
    queue_redraw()


func _on_research_button_pressed() -> void :
    if can_research():
        Globals.currencies[Data.research[selected_research].currency] -= cost


        var particle: GPUParticles2D = load("res://particles/upgrade.tscn").instantiate()
        Signals.spawn_particle.emit(particle, $ResearchPanel.position + $ResearchPanel.size / 2)

        Globals.add_research(selected_research, 1)
        Sound.play("research")
