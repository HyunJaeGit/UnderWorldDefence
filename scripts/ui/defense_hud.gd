class_name DefenseHud
extends Node

const CommandWidgets = preload("res://scripts/ui/defense_command_widgets.gd")
const ResourceIcon = CommandWidgets.ResourceIcon
const CommandIconButton = CommandWidgets.CommandIconButton

class TutorialDragGuide extends Control:
	var drag_from := Vector2.ZERO
	var drag_to := Vector2.ZERO
	var elapsed := 0.0

	func _process(delta: float) -> void:
		elapsed += delta * 0.48
		queue_redraw()

	func set_drag_points(origin: Vector2, destination: Vector2) -> void:
		drag_from = origin
		drag_to = destination
		queue_redraw()

	func _draw() -> void:
		if drag_from == Vector2.ZERO or drag_to == Vector2.ZERO:
			return
		draw_line(drag_from, drag_to, Color(0.47, 0.85, 0.93, 0.42), 2.0, true)
		var pointer := drag_from.lerp(drag_to, pingpong(elapsed, 1.0))
		draw_circle(pointer, 15.0, Color(0.47, 0.85, 0.93, 0.12))
		draw_arc(pointer, 12.0, 0.0, TAU, 40, Color(0.66, 0.94, 1.0, 0.9), 2.0, true)
		var cursor := PackedVector2Array([
			pointer + Vector2(-5, -9), pointer + Vector2(7, 5),
			pointer + Vector2(1, 5), pointer + Vector2(0, 11),
			pointer + Vector2(-3, 10), pointer + Vector2(-4, 4),
		])
		draw_colored_polygon(cursor, Color("f6fbfa"))
		cursor.append(cursor[0])
		draw_polyline(cursor, Color("10202a"), 1.4, true)

class MergeTutorialGuide extends Control:
	var hud: DefenseHud
	var elapsed := 0.0

	func _process(delta: float) -> void:
		elapsed += delta
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(hud) or not hud.merge_tutorial_active or hud.merge_tutorial_towers.size() != 2:
			return
		var has_selected_pair := false
		if hud.controls.selected >= 0:
			var selected := hud.battle.tower_at(hud.controls.selected)
			has_selected_pair = not selected.is_empty() and hud.battle.find_merge_partner(selected) >= 0
		for tower in hud.merge_tutorial_towers:
			var point := hud.board.camera.unproject_position(tower.global_position + Vector3.UP * DefenseBoard.TOWER_MODEL_HEIGHT)
			draw_arc(point, 36.0, 0.0, TAU, 48, Color("f0ca78", 0.9), 3.0, true)
		if not has_selected_pair:
			var drag_from := hud.board.camera.unproject_position(hud.merge_tutorial_towers[0].global_position + Vector3.UP * DefenseBoard.TOWER_MODEL_HEIGHT)
			var drag_to := hud.board.camera.unproject_position(hud.merge_tutorial_towers[1].global_position + Vector3.UP * DefenseBoard.TOWER_MODEL_HEIGHT)
			draw_line(drag_from, drag_to, Color("f0ca78", 0.55), 2.0, true)
			var drag_point := drag_from.lerp(drag_to, pingpong(elapsed * 0.45, 1.0))
			draw_circle(drag_point, 7.0, Color("fff0b8"))
		elif hud.controls.selected >= 0:
			var selected := hud.battle.tower_at(hud.controls.selected)
			if not selected.is_empty() and hud.battle.find_merge_partner(selected) >= 0:
				var from := hud.board.camera.unproject_position(selected.node.global_position + Vector3.UP * DefenseBoard.TOWER_MODEL_HEIGHT)
				var to := hud.merge_tutorial_merge_button.get_global_rect().get_center()
				draw_line(from, to, Color("f0ca78", 0.65), 2.0, true)
				var point := from.lerp(to, pingpong(elapsed * 0.55, 1.0))
				draw_circle(point, 7.0, Color("fff0b8"))

class SelectedTargetHealthBar extends Control:
	var hud: DefenseHud

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(hud):
			return
		var selected_nodes: Dictionary = {}
		if not hud.controls.selected_enemy.is_empty():
			var selected_enemy: Dictionary = hud.controls.selected_enemy
			if selected_enemy.has("node") and is_instance_valid(selected_enemy.node):
				selected_nodes[selected_enemy.node.get_instance_id()] = true
		for selected_node in hud.controls.box_selection:
			if is_instance_valid(selected_node):
				selected_nodes[selected_node.get_instance_id()] = true
		for enemy in hud.battle.enemies:
			if not is_instance_valid(enemy.node) or not selected_nodes.has(enemy.node.get_instance_id()):
				continue
			draw_enemy_bar(enemy)

	func draw_enemy_bar(enemy: Dictionary) -> void:
		var rest_scale: Vector3 = enemy.get("rest_scale", enemy.body.scale)
		var head_height: float = maxf(2.15, rest_scale.y * 2.25)
		var screen := hud.board.camera.unproject_position(enemy.node.global_position + Vector3.UP * head_height)
		if not get_viewport_rect().has_point(screen):
			return
		var ratio := clampf(enemy.hp / maxf(1.0, enemy.max_hp), 0.0, 1.0)
		var is_boss: bool = enemy.boss or enemy.bounty > 0
		var bar_size := Vector2(74, 8) if is_boss else Vector2(44, 6)
		var track := Rect2((screen + Vector2(-bar_size.x * 0.5, -10)).round(), bar_size)
		draw_rect(track.grow(1.0), Color("101218"))
		draw_rect(track, HP_TRACK)
		var fill_width := roundf(track.size.x * ratio)
		if fill_width > 0.0:
			draw_rect(Rect2(track.position, Vector2(fill_width, track.size.y)), HP_FILL)
			draw_rect(Rect2(track.position, Vector2(fill_width, 1)), HP_HIGHLIGHT)
		if is_boss:
			for segment in range(1, 4):
				var x := roundf(track.position.x + track.size.x * segment / 4.0)
				draw_rect(Rect2(Vector2(x, track.position.y), Vector2(1, track.size.y)), Color("151019", 0.75))

class SpeedTutorialGuide extends Control:
	var button: Button
	var elapsed := 0.0

	func _process(delta: float) -> void:
		elapsed += delta
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(button) or not button.is_visible_in_tree():
			return
		var rect := button.get_global_rect().grow(5.0)
		var pulse := 0.5 + 0.5 * sin(elapsed * 5.0)
		draw_rect(rect, Color("ffd77b", 0.12 + pulse * 0.10), true)
		draw_rect(rect, Color("ffd77b", 0.68 + pulse * 0.30), false, 2.0, true)

class ForgeTutorialGuide extends Control:
	var hud: DefenseHud
	var elapsed := 0.0

	func _process(delta: float) -> void:
		elapsed += delta
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(hud) or not hud.forge_tutorial_active:
			return
		var targets: Array[Control] = []
		if hud.forge_tutorial_stage == 0:
			targets.append(hud.exchange_button)
		else:
			targets.append_array(hud.forge_buttons)
		var pulse := 0.5 + 0.5 * sin(elapsed * 5.0)
		for target in targets:
			if not is_instance_valid(target) or not target.is_visible_in_tree():
				continue
			var rect := target.get_global_rect().grow(5.0)
			draw_rect(rect, Color("ffd77b", 0.10 + pulse * 0.10), true)
			draw_rect(rect, Color("ffd77b", 0.75 + pulse * 0.25), false, 2.0, true)


const HUD_INK = Color("111b24")
const HUD_BORDER = Color("3a4a54")
const HUD_MUTED = Color("b5c1c8")
const HUD_PAPER = Color("efe5d1")
const HUD_MINT = Color("85e4bd")
const HP_TRACK := Color("302027")
const HP_FILL := Color("d54652")
const HP_HIGHLIGHT := Color("ff8790")
const BOTTOM_HUD_MARGIN := 12.0
const BOTTOM_HUD_GAP := 12.0
const BOTTOM_HUD_INSET := 14.0
const MAX_ALERTS := 5

var settings: DefenseSettings
var battle: DefenseBattle
var status_card := DefenseStatusCard.new()
var controls: DefenseControls
var effects: DefenseEffects
var board: DefenseBoard
var restart_game: Callable
var return_to_lobby: Callable
var quit_game: Callable
var music_button: Button
var playback_panel: PanelContainer
var music_on_icon: Texture2D
var music_off_icon: Texture2D
var speed_icon: Texture2D
var speed_button: Button
var game_speed := 1
var command_hud: PanelContainer
var tile_actions_popup: PanelContainer
var tutorial_panel: PanelContainer
var tutorial_hologram: Node3D
var tutorial_pulse: Tween
var tutorial_drag_guide: Control
var movement_tutorial_active := false
var tutorial_corner_hologram: Node3D
var merge_tutorial_active := false
var merge_tutorial_panel: PanelContainer
var merge_tutorial_layer: CanvasLayer
var merge_tutorial_towers: Array[Node3D] = []
var merge_tutorial_elapsed := 0.0
var merge_tutorial_pair_elapsed := 0.0
var merge_tutorial_merge_button: CommandIconButton
var merge_tutorial_guide: MergeTutorialGuide
var selected_target_health_bar: SelectedTargetHealthBar
var merge_tutorial_shown := false
var speed_tutorial_active := false
var speed_tutorial_panel: PanelContainer
var speed_tutorial_layer: CanvasLayer
var speed_tutorial_guide: SpeedTutorialGuide
var forge_tutorial_active := false
var forge_tutorial_shown := false
var forge_tutorial_stage := 0
var forge_tutorial_layer: CanvasLayer
var forge_tutorial_panel: PanelContainer
var forge_tutorial_guide: ForgeTutorialGuide
var command_icons: Texture2D
var attack_speed_icon: Texture2D
var status_label: Label
var play_time_label: Label
var play_time_seconds := 0.0
var displayed_play_time := -1
var life_label: Label
var summon_button: CommandIconButton
var alert_stack: VBoxContainer
var active_alerts: Array[PanelContainer] = []
# Stream, gain (dB), minimum interval (ms), and simultaneous voices per cue.
var resource_label: Label
var diamond_label: Label
var menu_panel: PanelContainer
var merge_button: CommandIconButton
var sell_button: CommandIconButton
var speed_upgrade_button: CommandIconButton
var forge_panel: PanelContainer
var exchange_button: CommandIconButton
var forge_buttons: Array[CommandIconButton] = []
var pawn_panel: PanelContainer
var pawn_buttons: Array[CommandIconButton] = []
var pawn_close_button: CommandIconButton
var help_panel: PanelContainer

func build_ui() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)
	var top = HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 10
	top.offset_right = -10
	top.offset_top = 8
	top.offset_bottom = 8
	top.add_theme_constant_override("separation", 8)
	layer.add_child(top)

	var compact_row := HBoxContainer.new()
	compact_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compact_row.alignment = BoxContainer.ALIGNMENT_END
	compact_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	compact_row.offset_left = 10
	compact_row.offset_right = -10
	compact_row.offset_top = 49
	compact_row.offset_bottom = 49
	layer.add_child(compact_row)

	var timer_panel := PanelContainer.new()
	timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_panel.add_theme_stylebox_override("panel", compact_hud_style())
	layer.add_child(timer_panel)
	timer_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	timer_panel.offset_left = -47
	timer_panel.offset_right = 47
	timer_panel.offset_top = 8
	timer_panel.offset_bottom = 38
	play_time_label = Label.new()
	play_time_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	play_time_label.add_theme_font_size_override("font_size", 15)
	play_time_label.add_theme_color_override("font_color", HUD_PAPER)
	timer_panel.add_child(play_time_label)
	advance_play_time(0.0)

	var wave_group := add_hud_group(top)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 16)
	status_label.add_theme_font_override("font", hud_title_font())
	status_label.add_theme_color_override("font_color", HUD_PAPER)
	wave_group.add_child(status_label)

	var space = Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(space)

	var resources := add_hud_group(top)
	resources.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	life_label = Label.new()
	life_label.tooltip_text = "남은 라이프"
	resources.add_child(life_label)
	resource_label = Label.new()
	resource_label.tooltip_text = "금화"
	resource_label.add_theme_color_override("font_color", Color("ffe0a1"))
	add_resource_counter(resources, resource_label, false)
	diamond_label = Label.new()
	diamond_label.tooltip_text = "다이아"
	diamond_label.add_theme_color_override("font_color", Color("8be9ff"))
	add_resource_counter(resources, diamond_label, true)
	var menu_button = add_command(resources, "☰", toggle_menu)
	menu_button.tooltip_text = "메뉴"
	build_menu(layer)
	build_help(layer)
	settings.build_settings(layer)
	var command_frame := hud_style(Color("0d1720"), Color("6c694d"))
	command_frame.border_width_top = 2
	command_frame.corner_radius_top_left = 4
	command_frame.corner_radius_top_right = 4
	status_card.battle = battle
	status_card.effects = effects
	status_card.build_status_card(layer, command_frame)
	selected_target_health_bar = SelectedTargetHealthBar.new()
	selected_target_health_bar.hud = self
	selected_target_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selected_target_health_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(selected_target_health_bar)
	command_icons = load("res://assets/hud/underworld-command-icons.png")
	attack_speed_icon = load("res://assets/hud/attack-speed-upgrade.png")
	command_hud = PanelContainer.new()
	command_hud.add_theme_stylebox_override("panel", command_frame)
	command_hud.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	command_hud.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var command_theme := Theme.new()
	command_theme.set_stylebox("panel", "TooltipPanel", hud_style(Color("101921"), Color("9c8358")))
	command_theme.set_color("font_color", "TooltipLabel", HUD_PAPER)
	command_hud.theme = command_theme
	layer.add_child(command_hud)
	var command_column := VBoxContainer.new()
	command_hud.add_child(command_column)
	tile_actions_popup = PanelContainer.new()
	tile_actions_popup.theme = command_theme
	tile_actions_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tile_frame := command_frame.duplicate() as StyleBoxFlat
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		tile_frame.set_content_margin(side, 3)
	tile_actions_popup.add_theme_stylebox_override("panel", tile_frame)
	tile_actions_popup.hide()
	layer.add_child(tile_actions_popup)
	var tile_actions := HBoxContainer.new()
	tile_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile_actions.add_theme_constant_override("separation", 4)
	tile_actions_popup.add_child(tile_actions)
	summon_button = add_icon_command(tile_actions, 0, controls.summon_selected_tile)
	merge_button = add_icon_command(tile_actions, 1, controls.merge_selected)
	sell_button = add_icon_command(tile_actions, 3, controls.sell_selected)
	for action in [summon_button, merge_button, sell_button]:
		action.custom_minimum_size = Vector2(38, 38)
		action.add_theme_constant_override("icon_max_width", 30)
		action.focus_mode = Control.FOCUS_NONE
	build_forge_panel(command_column)
	build_pawn_panel(command_column)
	forge_panel.visibility_changed.connect(update_ui)
	pawn_panel.visibility_changed.connect(update_ui)
	build_playback_controls(layer)
	resize_bottom_hud()
	get_viewport().size_changed.connect(resize_bottom_hud)
	get_viewport().size_changed.connect(update_tile_actions)
	for panel in [menu_panel, help_panel, settings.settings_panel]:
		panel.visibility_changed.connect(update_tile_actions)
	alert_stack = VBoxContainer.new()
	alert_stack.position = Vector2(10, 64)
	alert_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.selection_overlay = DefenseControls.SelectionOverlay.new()
	controls.selection_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(controls.selection_overlay)
	controls.selection_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	alert_stack.add_theme_constant_override("separation", 4)
	layer.add_child(alert_stack)
	var resize_header := resize_top_hud.bind(top, compact_row, resources.get_parent())
	resize_header.call()
	get_viewport().size_changed.connect(resize_header)


func build_playback_controls(layer: CanvasLayer) -> void:
	playback_panel = PanelContainer.new()
	playback_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	playback_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	playback_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var frame := compact_hud_style()
	frame.bg_color = Color("0c1821")
	frame.border_color = Color("527070")
	frame.set_corner_radius_all(7)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		frame.set_content_margin(side, 3)
	frame.content_margin_left = 2
	frame.content_margin_right = 2
	playback_panel.add_theme_stylebox_override("panel", frame)
	layer.add_child(playback_panel)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 3)
	playback_panel.add_child(buttons)

	music_on_icon = playback_icon("M3 9h4l4-3v12l-4-3H3zM14 9q4 3 0 6m2-8q7 5 0 10", "9ce6ca")
	music_off_icon = playback_icon("M3 9h4l4-3v12l-4-3H3zM15 10l5 5m0-5-5 5", "9eafb7")
	speed_icon = playback_icon("M5 7l5 5-5 5m7-10 5 5-5 5", "e2c886")
	music_button = add_playback_button(buttons, "BGM", settings.toggle_music)
	music_button.toggle_mode = true
	var enabled := music_button.get_theme_stylebox("pressed") as StyleBoxFlat
	enabled.bg_color = Color("1c443b")
	enabled.border_color = Color("639d89")
	music_button.add_theme_stylebox_override("hover_pressed", enabled)
	refresh_music_button()
	speed_button = add_playback_button(buttons, "배속 x1", cycle_game_speed)
	speed_button.icon = speed_icon
	speed_button.pressed.connect(finish_speed_tutorial)


func add_playback_button(parent: Container, caption: String, callback: Callable) -> Button:
	var button := add_command(parent, caption, callback)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_constant_override("icon_max_width", 15)
	button.add_theme_constant_override("h_separation", 4)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.expand_icon = true
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := button.get_theme_stylebox(style_name)
		style.content_margin_left = 3
		style.content_margin_right = 3
	return button


func playback_icon(path: String, color: String) -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="36" height="36" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#%s" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>' % [path, color]
	var bitmap := Image.new()
	bitmap.load_svg_from_string(svg)
	return ImageTexture.create_from_image(bitmap)


func resize_top_hud(primary: HBoxContainer, compact: HBoxContainer, resource_panel: Control) -> void:
	var narrow := get_viewport().get_visible_rect().size.x < 580.0
	var destination := compact if narrow else primary
	if resource_panel.get_parent() != destination:
		resource_panel.reparent(destination, false)
	compact.visible = narrow
	menu_panel.offset_top = 94.0 if narrow else 82.0
	help_panel.offset_top = 94.0 if narrow else 62.0
	alert_stack.position.y = 94.0 if narrow else 64.0


func push_alert(text: String, tint: Color, hold_seconds := 0.0, featured := false) -> void:
	if active_alerts.size() >= MAX_ALERTS:
		remove_alert(active_alerts[0])
	var item = PanelContainer.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := hud_style(HUD_INK, tint.darkened(0.32))
	if featured:
		frame.bg_color = HUD_INK.lerp(tint, 0.13)
		frame.border_color = tint
		frame.border_width_left = 3
	item.add_theme_stylebox_override("panel", frame)
	var label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	label.add_theme_color_override("font_color", tint)
	if featured:
		label.add_theme_font_override("font", hud_title_font())
		label.add_theme_font_size_override("font_size", 18)
	item.add_child(label)
	alert_stack.add_child(item)
	active_alerts.append(item)
	var expiry = create_tween().bind_node(item)
	if hold_seconds > 0.0:
		expiry.set_ignore_time_scale(true)
	expiry.tween_interval(hold_seconds if hold_seconds > 0.0 else 2.35)
	expiry.tween_property(item, "modulate:a", 0.0, 0.24)
	expiry.tween_callback(remove_alert.bind(item))


func remove_alert(item: PanelContainer) -> void:
	active_alerts.erase(item)
	if item.get_parent() == alert_stack:
		alert_stack.remove_child(item)
	item.queue_free()


func add_resource_counter(row: HBoxContainer, amount: Label, sapphire: bool) -> void:
	var counter = HBoxContainer.new()
	counter.add_theme_constant_override("separation", 4)
	var icon = ResourceIcon.new()
	icon.sapphire = sapphire
	icon.custom_minimum_size = Vector2(24, 24)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_PASS
	icon.tooltip_text = "다이아" if sapphire else "골드"
	counter.add_child(icon)
	amount.custom_minimum_size.x = 28
	amount.tooltip_text = icon.tooltip_text
	counter.add_child(amount)
	row.add_child(counter)


func build_help(layer: CanvasLayer) -> void:
	help_panel = PanelContainer.new()
	help_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	help_panel.offset_right = -12
	help_panel.offset_top = 62
	help_panel.add_theme_stylebox_override("panel", hud_style(HUD_INK, HUD_BORDER))
	layer.add_child(help_panel)
	resize_help()
	get_viewport().size_changed.connect(resize_help)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	help_panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "도움말"
	title.add_theme_font_override("font", hud_title_font())
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	add_command(header, "닫기 (Esc)", help_panel.hide)
	column.add_child(preload("res://defense_guide.gd").new())
	help_panel.hide()


func resize_help() -> void:
	var screen := get_viewport().get_visible_rect().size
	help_panel.offset_left = -minf(480.0, screen.x - 12.0)
	help_panel.offset_bottom = minf(710.0, screen.y - 12.0)


func build_menu(layer: CanvasLayer) -> void:
	menu_panel = PanelContainer.new()
	menu_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu_panel.offset_left = -160
	menu_panel.offset_right = -18
	menu_panel.offset_top = 82
	menu_panel.add_theme_stylebox_override("panel", hud_style(HUD_INK, HUD_BORDER))
	layer.add_child(menu_panel)
	var items = VBoxContainer.new()
	menu_panel.add_child(items)
	add_command(items, "설정", settings_panel_open)
	add_command(items, "도움말", toggle_help)
	add_command(items, "처음부터", restart_game)
	add_command(items, "로비로", return_to_lobby)
	add_command(items, "종료", quit_game)
	menu_panel.hide()


func refresh_music_button() -> void:
	music_button.set_pressed_no_signal(settings.music_enabled)
	music_button.icon = music_on_icon if settings.music_enabled else music_off_icon
	var tint := HUD_MINT if settings.music_enabled else HUD_MUTED
	music_button.add_theme_color_override("font_color", tint)
	music_button.add_theme_color_override("font_pressed_color", tint)
	music_button.tooltip_text = "배경음악 끄기" if settings.music_enabled else "배경음악 켜기"


func cycle_game_speed() -> void:
	if battle.game_over:
		return
	set_game_speed(game_speed % 3 + 1)


func set_game_speed(speed: int) -> void:
	game_speed = speed
	Engine.time_scale = float(speed)
	speed_button.text = "배속 x%d" % speed


func _exit_tree() -> void:
	if game_speed != 1:
		Engine.time_scale = 1.0


func settings_panel_open() -> void:
	menu_panel.hide()
	help_panel.hide()
	settings.settings_panel.show()


func toggle_menu() -> void:
	settings.settings_panel.hide()
	forge_panel.hide()
	pawn_panel.hide()
	help_panel.hide()
	menu_panel.visible = not menu_panel.visible


func toggle_help() -> void:
	menu_panel.hide()
	forge_panel.hide()
	pawn_panel.hide()
	help_panel.visible = not help_panel.visible


func build_forge_panel(parent: Container) -> void:
	forge_panel = PanelContainer.new()
	var actions := make_facility_command_row(parent, forge_panel)
	for category in range(TowerCatalog.UPGRADE_NAMES.size()):
		forge_buttons.append(add_icon_command(actions, 5 + category, battle.upgrade_kind.bind(category)))
	speed_upgrade_button = add_icon_command(actions, 5, battle.upgrade_attack_speed)
	speed_upgrade_button.icon = attack_speed_icon
	exchange_button = add_icon_command(actions, 4, battle.buy_diamond)
	var close_button := add_icon_command(actions, 11, forge_panel.hide)
	close_button.tooltip_text = "강화소 닫기"
	forge_panel.hide()


func build_pawn_panel(parent: Container) -> void:
	pawn_panel = PanelContainer.new()
	var contracts := make_facility_command_row(parent, pawn_panel)
	for stage in range(1, 4):
		pawn_buttons.append(add_icon_command(contracts, 7 + stage, battle.accept_bounty.bind(stage)))
	pawn_close_button = add_icon_command(contracts, 11, pawn_panel.hide)
	pawn_panel.hide()


func make_facility_command_row(parent: Container, panel: PanelContainer) -> HBoxContainer:
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)
	return row


func resize_bottom_hud() -> void:
	var width := get_viewport().get_visible_rect().size.x
	var command_width := 0.0
	if forge_panel.visible:
		command_width = forge_panel.get_combined_minimum_size().x
	elif pawn_panel.visible:
		command_width = pawn_panel.get_combined_minimum_size().x
	command_width += command_hud.get_theme_stylebox("panel").get_minimum_size().x
	var status_right := BOTTOM_HUD_MARGIN + DefenseStatusCard.STATUS_SIZE.x
	var beside_left := status_right + BOTTOM_HUD_GAP
	var playback_width := clampf(width - status_right - BOTTOM_HUD_MARGIN, 50.0, 104.0)
	var playback_left := width - BOTTOM_HUD_MARGIN - playback_width
	var compact_playback := playback_width < 68.0
	speed_button.icon = null if compact_playback else speed_icon
	music_button.text = "" if compact_playback else "BGM"
	music_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if compact_playback else HORIZONTAL_ALIGNMENT_LEFT
	var caption_size := 12 if compact_playback else 14
	if speed_button.get_theme_font_size("font_size") != caption_size:
		speed_button.add_theme_font_size_override("font_size", caption_size)
		music_button.add_theme_font_size_override("font_size", caption_size)
	var fits_beside := beside_left + command_width + BOTTOM_HUD_GAP <= playback_left
	var stacked_left := maxf(BOTTOM_HUD_MARGIN, minf(status_right, width - BOTTOM_HUD_MARGIN) - command_width)
	var playback_stacked := status_card.bottom_hud.visible and playback_left < status_right
	if playback_stacked and command_width + BOTTOM_HUD_GAP <= playback_left - BOTTOM_HUD_MARGIN:
		stacked_left = minf(stacked_left, playback_left - BOTTOM_HUD_GAP - command_width)
	var left := beside_left if fits_beside else stacked_left
	command_hud.offset_left = left
	command_hud.offset_right = left + command_width
	var bottom := -BOTTOM_HUD_INSET if fits_beside else -BOTTOM_HUD_INSET - DefenseStatusCard.STATUS_SIZE.y - BOTTOM_HUD_GAP
	command_hud.offset_top = bottom
	command_hud.offset_bottom = bottom
	var playback_bottom := -BOTTOM_HUD_INSET
	if playback_stacked:
		playback_bottom = -BOTTOM_HUD_INSET - DefenseStatusCard.STATUS_SIZE.y - BOTTOM_HUD_GAP
		if command_hud.visible and left + command_width > playback_left:
			playback_bottom -= command_hud.get_combined_minimum_size().y + BOTTOM_HUD_GAP
	playback_panel.offset_left = -BOTTOM_HUD_MARGIN - playback_width
	playback_panel.offset_right = -BOTTOM_HUD_MARGIN
	playback_panel.offset_top = playback_bottom - playback_panel.get_combined_minimum_size().y
	playback_panel.offset_bottom = playback_bottom


func add_hud_group(parent: Container) -> HBoxContainer:
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", compact_hud_style())
	parent.add_child(panel)
	var content = HBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	return content


static func hud_title_font() -> FontVariation:
	var title_font := FontVariation.new()
	title_font.base_font = ThemeDB.fallback_font
	title_font.variation_embolden = 0.28
	return title_font


static func compact_hud_style() -> StyleBoxFlat:
	var style := hud_style(Color(HUD_INK, 0.96), HUD_BORDER)
	style.set_border_width_all(1)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style


static func hud_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.border_width_bottom = 3
	style.set_corner_radius_all(9)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style


func style_action(button: Button, fill: Color) -> void:
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 14)
	button.custom_minimum_size.y = 31
	var normal := compact_hud_style()
	normal.bg_color = fill
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.darkened(0.15)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("1c2930")
	var focus := normal.duplicate() as StyleBoxFlat
	focus.draw_center = false
	focus.border_color = HUD_MINT
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", focus)


func add_icon_command(parent: Container, cell: int, callback: Callable) -> CommandIconButton:
	var button := CommandIconButton.new()
	style_action(button, Color("273943"))
	button.pressed.connect(callback)
	parent.add_child(button)
	var texture := AtlasTexture.new()
	texture.atlas = command_icons
	var cell_size := command_icons.get_size() / 4.0
	texture.region = Rect2(Vector2(cell % 4, floori(cell / 4.0)) * cell_size, cell_size)
	texture.filter_clip = true
	button.icon = texture
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 38)
	button.custom_minimum_size = Vector2(46, 46)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := button.get_theme_stylebox(style_name)
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			style.set_content_margin(side, 4)
	return button


func add_command(container: Container, caption: String, callback: Callable) -> Button:
	var button = Button.new()
	button.text = caption
	style_action(button, Color("273943"))
	button.pressed.connect(callback)
	container.add_child(button)
	return button


func advance_play_time(real_delta: float) -> void:
	play_time_seconds += real_delta
	var seconds := floori(play_time_seconds)
	if seconds == displayed_play_time:
		return
	displayed_play_time = seconds
	play_time_label.text = "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]


func update_ui(delta: float = 0.016) -> void:
	controls.prune_box_selection()
	var displayed_wave: int = battle.wave + 1 if not battle.wave_active and not battle.game_over else battle.wave
	status_label.text = "ROUND %d" % displayed_wave
	life_label.text = "♥ %d" % battle.lives
	life_label.add_theme_color_override("font_color", Color("ffa89e") if battle.lives <= 5 else HUD_PAPER)
	resource_label.text = str(battle.gold)
	diamond_label.text = str(battle.diamonds)
	var unit = controls.selected_tower()
	update_tile_actions()
	if merge_tutorial_active:
		update_merge_tutorial(delta)
	if forge_panel.visible and not forge_tutorial_shown and not battle.game_over:
		start_forge_tutorial()
	if forge_tutorial_active:
		update_forge_tutorial()
	for index in range(pawn_buttons.size()):
		var seconds := ceili(battle.bounty_cooldowns[index])
		var button := pawn_buttons[index]
		button.disabled = battle.game_over or seconds > 0
		var cooldown := "%d:%02d" % [floori(seconds / 60.0), seconds % 60] if seconds > 0 else ""
		button.set_action_tip("%s [%s]" % [DefenseBattle.BOUNTY_CONTRACTS[index].title, settings.key_label(index)], "", false, cooldown)
	pawn_close_button.set_action_tip("닫기 [%s]" % settings.key_label(DefenseSettings.ControlAction.SELL))
	exchange_button.disabled = battle.game_over
	exchange_button.set_action_tip("다이아 구매 [%s]" % settings.key_label(DefenseSettings.ControlAction.SELL), str(DefenseBattle.DIAMOND_PRICE))
	for kind in range(forge_buttons.size()):
		var cost: int = 2 + battle.upgrades[kind]
		var button := forge_buttons[kind]
		button.disabled = battle.game_over
		var title := "%s 공격력 강화 [%s]" % [TowerCatalog.UPGRADE_NAMES[kind], settings.key_label(kind + 1)]
		var single_damage := int(battle.next_attack_upgrade_bonus(kind))
		var area_damage := int(battle.next_attack_upgrade_bonus(kind, true))
		var status := "단일 +%d · 범위 +%d" % [single_damage, area_damage]
		button.set_action_tip(title, str(cost), true, status)
	var speed_cost := 2 + battle.attack_speed_upgrade
	speed_upgrade_button.disabled = battle.game_over
	speed_upgrade_button.set_action_tip(
		"공격속도 강화 [%s]" % settings.key_label(DefenseSettings.ControlAction.FACILITY_THIRD),
		str(speed_cost), true, "전체 타워 공격속도 +10%")
	if not controls.selected_enemy.is_empty() and not battle.enemies.has(controls.selected_enemy):
		controls.selected_enemy = {}
	var facility := 0 if forge_panel.visible else (1 if pawn_panel.visible else -1)
	status_card.update_selection(unit, controls.selected_enemy, facility, controls.hero_selected,
		controls.box_selection.size(), controls.selected >= 0)
	board.update_selection_outline(selection_models())
	command_hud.visible = forge_panel.visible or pawn_panel.visible
	resize_bottom_hud()
	board.highlight_selection(controls.selected)


func update_tile_actions() -> void:
	var tile_index: int = controls.selected
	if tile_index < 0 or battle.game_over or controls.selection_dragging or is_modal_open() or forge_panel.visible or pawn_panel.visible:
		tile_actions_popup.hide()
		return
	var viewport_rect := get_viewport().get_visible_rect()
	var tile := board.tile_positions[tile_index] + Vector3.UP * DefenseBoard.PAD_TOP
	var center := board.camera.unproject_position(tile)
	if not viewport_rect.has_point(center):
		tile_actions_popup.hide()
		return
	var unit := controls.selected_tower()
	var occupied := not unit.is_empty()
	summon_button.visible = not occupied
	merge_button.visible = occupied
	sell_button.visible = occupied
	if occupied:
		merge_button.disabled = unit.level >= DefenseBattle.MAX_TOWER_LEVEL or battle.find_merge_partner(unit) < 0
		merge_button.set_action_tip("타워 합성 [%s]" % settings.key_label(DefenseSettings.ControlAction.MERGE))
		sell_button.set_action_tip("타워 판매 [%s]" % settings.key_label(DefenseSettings.ControlAction.SELL), "+%d" % battle.refund(unit))
	else:
		summon_button.disabled = battle.gold < DefenseBattle.BUILD_COST or battle.pending_build_tile == tile_index
		summon_button.set_action_tip("타워 소환 [%s]" % settings.key_label(DefenseSettings.ControlAction.PLACE),
			str(DefenseBattle.BUILD_COST))
	var anchor_offset := Vector3(DefenseBoard.PAD_SIZE.x * 0.42, 0.0, -DefenseBoard.PAD_SIZE.y * 0.48)
	var anchor := board.camera.unproject_position(tile + anchor_offset)
	var popup_size := tile_actions_popup.get_combined_minimum_size()
	var bounds := viewport_rect.grow(-8.0)
	# Keep the whole action strip above and right of the selected unit's tile.
	var top_left := anchor + Vector2(10.0, -popup_size.y - 8.0)
	tile_actions_popup.size = popup_size
	tile_actions_popup.position = top_left.clamp(bounds.position, (bounds.end - popup_size).max(bounds.position))
	tile_actions_popup.show()


func is_modal_open() -> bool:
	return menu_panel.visible or help_panel.visible or settings.settings_panel.visible


func start_forge_tutorial() -> void:
	if forge_tutorial_active or forge_tutorial_shown:
		return
	forge_tutorial_shown = true
	forge_tutorial_active = true
	forge_tutorial_stage = 0 if battle.diamonds < 2 else 1
	forge_tutorial_layer = CanvasLayer.new()
	forge_tutorial_layer.layer = 3
	add_child(forge_tutorial_layer)
	forge_tutorial_panel = PanelContainer.new()
	forge_tutorial_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	forge_tutorial_panel.add_theme_stylebox_override("panel", hud_style(Color("0d1c26", 0.96), Color("f0ca78")))
	forge_tutorial_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	forge_tutorial_panel.offset_left = -250
	forge_tutorial_panel.offset_right = 250
	forge_tutorial_panel.offset_top = 56
	forge_tutorial_panel.offset_bottom = 112
	forge_tutorial_layer.add_child(forge_tutorial_panel)
	var message := Label.new()
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 15)
	message.add_theme_color_override("font_color", HUD_PAPER)
	forge_tutorial_panel.add_child(message)
	forge_tutorial_guide = ForgeTutorialGuide.new()
	forge_tutorial_guide.hud = self
	forge_tutorial_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	forge_tutorial_guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	forge_tutorial_layer.add_child(forge_tutorial_guide)
	update_forge_tutorial()


func update_forge_tutorial() -> void:
	if not forge_tutorial_active:
		return
	if forge_tutorial_stage == 0 and battle.diamonds >= 2:
		forge_tutorial_stage = 1
	var message := forge_tutorial_panel.get_child(0) as Label
	if forge_tutorial_stage == 0:
		message.text = "금화 100개를 다이아 1개로 바꿔요 · 공격력 강화는 다이아 2개부터"
	else:
		message.text = "타워 구성을 보고 공격 유형을 골라 강화해 보세요 · 버튼을 누르면 안내가 끝나요"
	forge_tutorial_guide.queue_redraw()


func on_upgrade_purchased_for_tutorial() -> void:
	if not forge_tutorial_active:
		return
	forge_tutorial_active = false
	if is_instance_valid(forge_tutorial_layer):
		forge_tutorial_layer.queue_free()
	forge_tutorial_layer = null
	forge_tutorial_panel = null
	forge_tutorial_guide = null


func show_first_tower_tutorial(tile_position: Vector3) -> void:
	if is_instance_valid(tutorial_panel):
		return
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	tutorial_panel = PanelContainer.new()
	tutorial_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_panel.add_theme_stylebox_override("panel", hud_style(Color("0d1c26", 0.94), Color("79d9ed")))
	tutorial_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tutorial_panel.offset_left = -210
	tutorial_panel.offset_right = 210
	tutorial_panel.offset_top = 56
	tutorial_panel.offset_bottom = 112
	layer.add_child(tutorial_panel)
	var instruction := Label.new()
	instruction.text = "첫 타워를 설치하세요   ·   타일 선택 후 Q 또는 소환 아이콘"
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.add_theme_font_size_override("font_size", 15)
	instruction.add_theme_color_override("font_color", HUD_PAPER)
	tutorial_panel.add_child(instruction)
	var ghost := effects.create_tower_visual(0, tile_position)
	tutorial_hologram = ghost.node
	ghost.ring.queue_free()
	tutorial_hologram.name = "FirstTowerHologram"
	var hologram_material := StandardMaterial3D.new()
	hologram_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hologram_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hologram_material.albedo_color = Color("79d9ed", 0.34)
	hologram_material.emission_enabled = true
	hologram_material.emission = Color("48c8e8")
	hologram_material.emission_energy_multiplier = 0.45
	for mesh in tutorial_hologram.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.material_overlay = hologram_material
	tutorial_pulse = tutorial_hologram.create_tween().set_loops()
	tutorial_pulse.tween_property(tutorial_hologram, "scale", ghost.node.scale * 1.06, 0.8)
	tutorial_pulse.tween_property(tutorial_hologram, "scale", ghost.node.scale, 0.8)


func finish_first_tower_tutorial(tile_index: int) -> void:
	if is_instance_valid(tutorial_panel):
		tutorial_panel.get_parent().queue_free()
		tutorial_panel = null
	if is_instance_valid(tutorial_hologram):
		tutorial_hologram.queue_free()
		tutorial_hologram = null


func start_movement_tutorial(source_tile: int) -> void:
	if movement_tutorial_active:
		return
	var destination_tile := -1
	for candidate in [0, 5, 42, 47]:
		if candidate != source_tile and battle.tile_occupancy[candidate] < 0:
			destination_tile = candidate
			break
	if destination_tile < 0:
		return
	movement_tutorial_active = true
	var tutorial_layer := CanvasLayer.new()
	tutorial_layer.layer = 2
	add_child(tutorial_layer)
	var instruction := PanelContainer.new()
	instruction.mouse_filter = Control.MOUSE_FILTER_IGNORE
	instruction.add_theme_stylebox_override("panel", hud_style(Color("0d1c26", 0.94), Color("79d9ed")))
	instruction.set_anchors_preset(Control.PRESET_CENTER_TOP)
	instruction.offset_left = -220
	instruction.offset_right = 220
	instruction.offset_top = 56
	instruction.offset_bottom = 112
	tutorial_layer.add_child(instruction)
	var message := Label.new()
	message.text = "타워를 클릭하고 모서리 위치까지 드래그하세요"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 15)
	message.add_theme_color_override("font_color", HUD_PAPER)
	instruction.add_child(message)
	tutorial_drag_guide = TutorialDragGuide.new()
	tutorial_drag_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_layer.add_child(tutorial_drag_guide)
	tutorial_drag_guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tutorial_corner_hologram = build_hologram(board.tile_positions[destination_tile], "MovementTargetHologram")
	var from := board.camera.unproject_position(board.tile_positions[source_tile] + Vector3.UP * DefenseBoard.TOWER_MODEL_HEIGHT)
	var to := board.camera.unproject_position(board.tile_positions[destination_tile] + Vector3.UP * DefenseBoard.TOWER_MODEL_HEIGHT)
	tutorial_drag_guide.set_drag_points(from, to)
	get_tree().create_timer(5.0).timeout.connect(finish_movement_tutorial)


func build_hologram(tile_position: Vector3, hologram_name: String) -> Node3D:
	var ghost := effects.create_tower_visual(0, tile_position)
	ghost.ring.queue_free()
	var hologram: Node3D = ghost.node
	hologram.name = hologram_name
	var hologram_material := StandardMaterial3D.new()
	hologram_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hologram_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hologram_material.albedo_color = Color("79d9ed", 0.34)
	hologram_material.emission_enabled = true
	hologram_material.emission = Color("48c8e8")
	hologram_material.emission_energy_multiplier = 0.45
	for mesh in hologram.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.material_overlay = hologram_material
	var pulse: Tween = hologram.create_tween().set_loops()
	pulse.tween_property(hologram, "scale", hologram.scale * 1.06, 0.8)
	pulse.tween_property(hologram, "scale", hologram.scale, 0.8)
	return hologram


func finish_movement_tutorial(_source_tile := -1, _destination_tile := -1) -> void:
	if not movement_tutorial_active:
		return
	movement_tutorial_active = false
	if is_instance_valid(tutorial_drag_guide):
		tutorial_drag_guide.get_parent().queue_free()
		tutorial_drag_guide = null
	if is_instance_valid(tutorial_corner_hologram):
		tutorial_corner_hologram.queue_free()
		tutorial_corner_hologram = null


func start_merge_tutorial() -> void:
	if merge_tutorial_shown or merge_tutorial_active or battle.game_over:
		return
	if find_matching_tutorial_pair().is_empty():
		return
	# Consume the one-time tutorial before creating UI so duplicate callbacks cannot replay it.
	merge_tutorial_shown = true
	merge_tutorial_active = true
	merge_tutorial_layer = CanvasLayer.new()
	merge_tutorial_layer.layer = 3
	add_child(merge_tutorial_layer)
	merge_tutorial_panel = PanelContainer.new()
	merge_tutorial_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	merge_tutorial_panel.add_theme_stylebox_override("panel", hud_style(Color("0d1c26", 0.96), Color("f0ca78")))
	merge_tutorial_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	merge_tutorial_panel.offset_left = -245
	merge_tutorial_panel.offset_right = 245
	merge_tutorial_panel.offset_top = 56
	merge_tutorial_panel.offset_bottom = 112
	merge_tutorial_layer.add_child(merge_tutorial_panel)
	var message := Label.new()
	message.text = "같은 타워 2기를 선택하고 합성해 등급을 올리세요"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 15)
	message.add_theme_color_override("font_color", HUD_PAPER)
	merge_tutorial_panel.add_child(message)
	merge_tutorial_merge_button = merge_button
	var guide := MergeTutorialGuide.new()
	guide.hud = self
	guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	merge_tutorial_layer.add_child(guide)
	merge_tutorial_guide = guide
	update_merge_tutorial()


func update_merge_tutorial(delta: float = 0.016) -> void:
	if not merge_tutorial_active:
		return
	merge_tutorial_elapsed += delta
	var matching := find_matching_tutorial_pair()
	merge_tutorial_towers.clear()
	if not matching.is_empty():
		merge_tutorial_towers.assign(matching)
		merge_tutorial_pair_elapsed += delta
	else:
		merge_tutorial_towers.clear()
		merge_tutorial_pair_elapsed = 0.0
	if is_instance_valid(merge_tutorial_panel):
		var label := merge_tutorial_panel.get_child(0) as Label
		if matching.is_empty():
			label.text = "같은 종류·같은 등급 타워 2기를 설치하세요"
		else:
			label.text = "같은 타워 2기 중 하나를 선택하고 합성하세요"
		if controls.selected >= 0:
			var selected := battle.tower_at(controls.selected)
			if not selected.is_empty() and battle.find_merge_partner(selected) >= 0:
				label.text = "[합성]을 누르거나 %s 키를 누르세요" % settings.key_label(DefenseSettings.ControlAction.MERGE)
		if merge_tutorial_pair_elapsed >= 7.0:
			finish_merge_tutorial()
	if is_instance_valid(merge_tutorial_guide):
		merge_tutorial_guide.queue_redraw()


func find_matching_tutorial_pair() -> Array[Node3D]:
	for index in range(battle.tile_occupancy.size()):
		var tower := battle.tower_at(index)
		if tower.is_empty() or tower.level >= DefenseBattle.MAX_TOWER_LEVEL:
			continue
		var partner := battle.find_merge_partner(tower)
		if partner >= 0:
			return [tower.node, battle.tower_at(partner).node]
	return []


func on_tower_merged(_tile_index: int, _partner_tile: int) -> void:
	dismiss_action_tutorials()
	if merge_tutorial_shown:
		start_speed_tutorial()


func finish_merge_tutorial() -> void:
	if not merge_tutorial_active:
		return
	merge_tutorial_active = false
	merge_tutorial_towers.clear()
	if is_instance_valid(merge_tutorial_layer):
		merge_tutorial_layer.queue_free()
	merge_tutorial_layer = null
	merge_tutorial_panel = null
	merge_tutorial_merge_button = null
	merge_tutorial_guide = null


func on_tower_created_for_tutorial(_tile_index: int) -> void:
	dismiss_action_tutorials()
	if find_matching_tutorial_pair().is_empty():
		return
	start_merge_tutorial()


func on_tower_sold_for_tutorial(_tile_index: int) -> void:
	dismiss_action_tutorials()


func on_tower_relocated_for_tutorial(_source_tile: int, _destination_tile: int) -> void:
	dismiss_action_tutorials()


func dismiss_action_tutorials() -> void:
	finish_first_tower_tutorial_overlay()
	finish_movement_tutorial()
	finish_merge_tutorial()
	finish_speed_tutorial()


func finish_first_tower_tutorial_overlay() -> void:
	if is_instance_valid(tutorial_panel):
		tutorial_panel.get_parent().queue_free()
		tutorial_panel = null
	if is_instance_valid(tutorial_hologram):
		tutorial_hologram.queue_free()
		tutorial_hologram = null


func start_speed_tutorial() -> void:
	if speed_tutorial_active or battle.game_over:
		return
	speed_tutorial_active = true
	speed_tutorial_layer = CanvasLayer.new()
	speed_tutorial_layer.layer = 3
	add_child(speed_tutorial_layer)
	speed_tutorial_panel = PanelContainer.new()
	speed_tutorial_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_tutorial_panel.add_theme_stylebox_override("panel", hud_style(Color("0d1c26", 0.96), Color("f0ca78")))
	speed_tutorial_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	speed_tutorial_panel.offset_left = -220
	speed_tutorial_panel.offset_right = 220
	speed_tutorial_panel.offset_top = 56
	speed_tutorial_panel.offset_bottom = 108
	speed_tutorial_layer.add_child(speed_tutorial_panel)
	var message := Label.new()
	message.text = "배속 버튼으로 진행 속도를 x1 · x2 · x3 조절할 수 있어요"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 15)
	message.add_theme_color_override("font_color", HUD_PAPER)
	speed_tutorial_panel.add_child(message)
	speed_tutorial_guide = SpeedTutorialGuide.new()
	speed_tutorial_guide.button = speed_button
	speed_tutorial_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_tutorial_guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	speed_tutorial_layer.add_child(speed_tutorial_guide)
	get_tree().create_timer(5.0).timeout.connect(finish_speed_tutorial)


func finish_speed_tutorial() -> void:
	if not speed_tutorial_active:
		return
	speed_tutorial_active = false
	if is_instance_valid(speed_tutorial_layer):
		speed_tutorial_layer.queue_free()
	speed_tutorial_layer = null
	speed_tutorial_panel = null
	speed_tutorial_guide = null


func show_result_panel(victory: bool, leave_battle: Callable) -> void:
	var headline := "승리" if victory else "패배"
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.02, 0.04, 0.52)
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", hud_style(HUD_INK, Color("a67463") if not victory else HUD_MINT))
	shade.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_left = 0
	panel.offset_right = 0
	panel.offset_top = 0
	panel.offset_bottom = 0
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var title := Label.new()
	title.text = headline
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", hud_title_font())
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", HUD_MINT if victory else Color("ffb09d"))
	column.add_child(title)
	add_command(column, "LOBBY", leave_battle)
	shade.modulate.a = 0.0
	create_tween().tween_property(shade, "modulate:a", 1.0, 0.45).set_delay(0.35)


func selection_models() -> Array[Node3D]:
	var models: Array[Node3D] = []
	if forge_panel.visible and not battle.game_over:
		models.append(board.forge_building)
	elif pawn_panel.visible and not battle.game_over:
		models.append(board.pawn_building)
	elif not controls.box_selection.is_empty():
		models.assign(controls.box_selection)
	elif controls.hero_selected:
		models.append(board.hero)
	elif not controls.selected_enemy.is_empty():
		models.append(controls.selected_enemy.body)
	else:
		var tower := controls.selected_tower()
		if not tower.is_empty():
			models.append(tower.node)
	if is_instance_valid(board.hovered_facility) and not models.has(board.hovered_facility):
		models.append(board.hovered_facility)
	return models
