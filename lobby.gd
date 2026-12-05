extends Control

const BATTLE_SCENE := "res://main.tscn"
const SETTINGS_FILE := "user://defense_settings.cfg"
const INK := Color("102329")
const PAPER := Color("e9e0c7")
const JADE := Color("a6e8cb")
const GOLD := Color("b99058")

var guide: PanelContainer
var start_button: Button
var fullscreen_key := KEY_F11
var lobby_rail: VBoxContainer
var logo: TextureRect
var guide_tabs: TabContainer
var music_button: Button
var lobby_menu: PanelContainer

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		var settings := ConfigFile.new()
		settings.load(SETTINGS_FILE)
		fullscreen_key = int(settings.get_value("controls", "fullscreen", KEY_F11))
		get_window().mode = Window.MODE_FULLSCREEN if settings.get_value("display", "fullscreen", false) else Window.MODE_WINDOWED
	var background := TextureRect.new()
	background.texture = load("res://assets/hud/underworld-lobby.png")
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shade := TextureRect.new()
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
	ramp.colors = PackedColorArray([Color(0.01, 0.04, 0.06, 0.67), Color(0.01, 0.04, 0.06, 0.24), Color.TRANSPARENT])
	var fade := GradientTexture2D.new()
	fade.gradient = ramp
	shade.texture = fade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	lobby_rail = VBoxContainer.new()
	lobby_rail.add_theme_constant_override("separation", 14)
	add_child(lobby_rail)
	lobby_rail.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	lobby_rail.grow_vertical = Control.GROW_DIRECTION_BOTH
	lobby_rail.offset_top = 0
	lobby_rail.offset_bottom = 0

	logo = TextureRect.new()
	logo.texture = load("res://assets/hud/jeosesang-defense-wordmark.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.tooltip_text = "저세상 디펜스"
	lobby_rail.add_child(logo)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	lobby_rail.add_child(actions)
	start_button = menu_button(actions, "START", "전투 시작", "play", Color("255948"), start_battle)
	music_button = menu_button(actions, "BGM", "배경음악 켜기", "music_off", INK, toggle_music)
	music_button.toggle_mode = true
	refresh_music_button()
	var menu_toggle := menu_button(self, "", "메뉴", "menu", INK, toggle_lobby_menu)
	menu_toggle.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu_toggle.offset_left = -60
	menu_toggle.offset_right = -14
	menu_toggle.offset_top = 14
	menu_toggle.offset_bottom = 60
	lobby_menu = PanelContainer.new()
	lobby_menu.add_theme_stylebox_override("panel", frame(INK, GOLD, 10))
	add_child(lobby_menu)
	lobby_menu.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	lobby_menu.offset_left = -190
	lobby_menu.offset_right = -14
	lobby_menu.offset_top = 66
	lobby_menu.offset_bottom = 178
	var menu_items := VBoxContainer.new()
	menu_items.add_theme_constant_override("separation", 6)
	lobby_menu.add_child(menu_items)
	menu_button(menu_items, "도움말", "게임 도움말", "guide", INK, show_guide)
	menu_button(menu_items, "게임 종료", "게임 종료", "exit", INK, get_tree().quit)
	lobby_menu.hide()
	var previous: String = get_tree().get_meta(&"last_defense_result", "")
	if not previous.is_empty():
		start_button.tooltip_text += "\n" + previous

	var veil := ColorRect.new()
	veil.color = Color(0.01, 0.04, 0.06, 0.76)
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	guide = PanelContainer.new()
	guide.add_theme_stylebox_override("panel", frame(INK, GOLD, 14))
	veil.add_child(guide)
	guide.set_anchors_preset(Control.PRESET_CENTER)
	guide.grow_horizontal = Control.GROW_DIRECTION_BOTH
	guide.grow_vertical = Control.GROW_DIRECTION_BOTH
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	guide.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	var title := Label.new()
	title.text = "도움말"
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	menu_button(header, "", "닫기 (Esc)", "close", INK, close_guide)
	guide_tabs = preload("res://defense_guide.gd").new()
	body.add_child(guide_tabs)
	resized.connect(resize_lobby)
	resize_lobby()
	close_guide()

func resize_lobby() -> void:
	var rail_width := clampf(size.x * 0.39, 228.0, 426.0)
	var margin := clampf(size.x * 0.055, 14.0, 86.0)
	lobby_rail.offset_left = margin
	lobby_rail.offset_right = margin + rail_width
	logo.custom_minimum_size = Vector2(rail_width, clampf(rail_width * 0.52, 100.0, 222.0))
	var half := Vector2(minf(292.0, size.x * 0.5 - 14.0), minf(207.0, size.y * 0.5 - 14.0))
	guide.offset_left = -half.x
	guide.offset_right = half.x
	guide.offset_top = -half.y
	guide.offset_bottom = half.y

func _unhandled_key_input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE and guide.is_visible_in_tree():
		close_guide()
	elif event.keycode == KEY_ESCAPE and lobby_menu.visible:
		lobby_menu.hide()
	if event.keycode == fullscreen_key and DisplayServer.get_name() != "headless":
		var fullscreen := get_window().mode != Window.MODE_FULLSCREEN
		get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
		var settings := ConfigFile.new()
		settings.load(SETTINGS_FILE)
		settings.set_value("display", "fullscreen", fullscreen)
		settings.save(SETTINGS_FILE)

func frame(fill: Color, border: Color, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style

func menu_button(parent: Node, caption: String, description: String, glyph: String, fill: Color, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.tooltip_text = description
	button.icon = menu_icon(glyph)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 22)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if caption.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(46 if caption.is_empty() else 112, 46)
	button.add_theme_stylebox_override("normal", frame(fill, GOLD.darkened(0.27), 8))
	button.add_theme_stylebox_override("hover", frame(fill.lightened(0.14), GOLD, 8))
	button.add_theme_stylebox_override("pressed", frame(fill.darkened(0.12), JADE, 8))
	var focus := frame(Color.TRANSPARENT, JADE, 8)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", PAPER)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func menu_icon(glyph: String) -> ImageTexture:
	var paths := {
		"play": "M8 5l12 7-12 7z",
		"guide": "M12 6v14M3 5q5-1 9 2 4-3 9-2v13q-5-1-9 2-4-3-9-2z",
		"exit": "M11 4H5v16h6m3-12 5 4-5 4m-5-4h10",
		"close": "m6 6 12 12M18 6 6 18",
		"menu": "M4 6h16M4 12h16M4 18h16",
		"music_on": "M3 9h4l4-3v12l-4-3H3zM14 9q4 3 0 6m2-8q7 5 0 10",
		"music_off": "M3 9h4l4-3v12l-4-3H3zM15 10l5 5m0-5-5 5",
	}
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#e9e0c7" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>' % paths[glyph]
	var bitmap := Image.new()
	bitmap.load_svg_from_string(svg)
	return ImageTexture.create_from_image(bitmap)

func show_guide() -> void:
	lobby_menu.hide()
	guide.get_parent().show()
	guide.find_children("*", "Button", true, false)[0].grab_focus()

func close_guide() -> void:
	guide.get_parent().hide()
	start_button.grab_focus()

func start_battle() -> void:
	get_tree().change_scene_to_file(BATTLE_SCENE)

func toggle_music() -> void:
	DefenseMusic.toggle_music()
	refresh_music_button()

func refresh_music_button() -> void:
	var enabled: bool = DefenseMusic.enabled
	music_button.set_pressed_no_signal(enabled)
	music_button.icon = menu_icon("music_on" if enabled else "music_off")
	music_button.tooltip_text = "배경음악 끄기" if enabled else "배경음악 켜기"
	music_button.add_theme_color_override("font_color", JADE if enabled else PAPER)

func toggle_lobby_menu() -> void:
	lobby_menu.visible = not lobby_menu.visible
