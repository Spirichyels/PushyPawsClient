extends Button
func _make_custom_tooltip(text: String) -> Object:
    var panel:=PanelContainer.new()
    var style:=StyleBoxFlat.new();style.bg_color=Color("#0d1c2a")
    style.content_margin_left=14;style.content_margin_right=14;style.content_margin_top=12;style.content_margin_bottom=12
    style.border_width_left=1;style.border_width_right=1;style.border_width_top=1;style.border_width_bottom=1
    style.border_color=Color("#5d8fa8")
    panel.add_theme_stylebox_override("panel",style)
    var label:=Label.new();label.text=text;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    label.custom_minimum_size=Vector2(minf(500,get_viewport().get_visible_rect().size.x-64),0)
    label.add_theme_font_size_override("font_size",14)
    panel.add_child(label)
    return panel
