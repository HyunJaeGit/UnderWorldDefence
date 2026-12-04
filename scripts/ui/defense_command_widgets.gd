extends RefCounted

class ResourceIcon extends Control:
	var sapphire := false

	func _draw() -> void:
		var center = size * 0.5
		if sapphire:
			var outline = PackedVector2Array([Vector2(-7, -7), Vector2(7, -7), Vector2(11, -2), Vector2(0, 10), Vector2(-11, -2)])
			for index in range(outline.size()):
				outline[index] += center
			draw_colored_polygon(outline, Color("318eff"))
			draw_colored_polygon(PackedVector2Array([outline[0], outline[1], center + Vector2(4, -2), center + Vector2(-4, -2)]), Color("8cdeff"))
			draw_colored_polygon(PackedVector2Array([outline[2], outline[3], center + Vector2(4, -2)]), Color("2058b8"))
			outline.append(outline[0])
			draw_polyline(outline, Color("abddff"), 1.1, true)
		else:
			draw_circle(center, 10.0, Color("a46d21"), true, -1.0, true)
			draw_circle(center + Vector2(0, -1), 8.7, Color("ffd050"), true, -1.0, true)
			draw_arc(center + Vector2(0, -1), 6.1, 0, TAU, 28, Color("b57b26"), 1.3, true)
			draw_line(center + Vector2(0, -4), center + Vector2(0, 2), Color("fff0a4"), 2.0, true)

class CommandIconButton extends Button:
	var tip_amount := ""
	var tip_sapphire := false
	var tip_status := ""

	func set_action_tip(caption: String, amount := "", sapphire := false, status := "") -> void:
		tooltip_text = caption
		tip_amount = amount
		tip_sapphire = sapphire
		tip_status = status

	func _make_custom_tooltip(for_text: String) -> Object:
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 3)
		var title := Label.new()
		title.text = for_text
		title.add_theme_font_size_override("font_size", 15)
		title.add_theme_color_override("font_color", Color("efe5d1"))
		lines.add_child(title)
		if not tip_amount.is_empty():
			var cost := HBoxContainer.new()
			cost.add_theme_constant_override("separation", 4)
			var resource_icon := ResourceIcon.new()
			resource_icon.sapphire = tip_sapphire
			resource_icon.custom_minimum_size = Vector2(24, 22)
			cost.add_child(resource_icon)
			var count := Label.new()
			count.text = tip_amount
			count.add_theme_font_size_override("font_size", 14)
			count.add_theme_color_override("font_color", Color("a8e7ff") if tip_sapphire else Color("ffe0a1"))
			cost.add_child(count)
			lines.add_child(cost)
		if not tip_status.is_empty():
			var status := Label.new()
			status.text = tip_status
			status.add_theme_font_size_override("font_size", 13)
			status.add_theme_color_override("font_color", Color("aebec4"))
			lines.add_child(status)
		return lines

