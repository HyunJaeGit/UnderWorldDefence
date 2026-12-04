class_name DefenseSettings
extends Node

enum ControlAction { PLACE, MERGE, FACILITY_THIRD, SELL, WAVE, FORGE, PAWN, CAMERA_HOME, FULLSCREEN }

const MUSIC_STREAM = preload("res://assets/audio/저세상 디펜스.mp3")
const SETTINGS_FILE := "user://defense_settings.cfg"
const MUSIC_BUS := &"Music"
const EFFECTS_BUS := &"Effects"
const AUDIO_OUTPUT_GAIN := 0.5
const DEFAULT_CONTROL_KEYS: Array[int] = [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_S, KEY_1, KEY_2, KEY_HOME, KEY_F11]
const CONTROL_IDS = ["place", "merge", "move", "sell", "wave", "forge", "pawn", "camera_home", "fullscreen"]
const CONTROL_NAMES = ["설치 / 시설 명령 1", "합성 / 시설 명령 2", "공격속도 강화 / 시설 명령 3", "판매 / 다이아 구매", "라운드 시작", "강화소 선택", "전당포 선택", "카메라 초기화", "전체화면 전환"]

var board: DefenseBoard
var hud: DefenseHud
var settings_panel: PanelContainer
var settings_config := ConfigFile.new()
var fullscreen_check: CheckButton
var music_enabled := false
var music_player: AudioStreamPlayer
var camera_pan_slider: HSlider
var camera_pan_readout: Label
var control_keys: Array[int] = DEFAULT_CONTROL_KEYS.duplicate()
var control_buttons: Array[Button] = []
var control_hint: Label
var rebinding_action := -1

func load_game_settings() -> void:
	settings_config.load(SETTINGS_FILE)
	load_control_keys()
	var saved_pan_speed := int(settings_config.get_value("controls", "pan_speed_percent", DefenseBoard.CAMERA_PAN_DEFAULT_PERCENT))
	board.camera_pan_percent = clampi(saved_pan_speed, 50, 600)
	# Lower old saved defaults once while preserving quieter user-selected values.
	if not bool(settings_config.get_value("audio", "volume_trim_applied", false)):
		var saved_music := float(settings_config.get_value("audio", "music", 30.0))
		var saved_effects := float(settings_config.get_value("audio", "effects", 30.0))
		settings_config.set_value("audio", "music", minf(saved_music, 30.0))
		settings_config.set_value("audio", "effects", minf(saved_effects, 30.0))
		settings_config.set_value("audio", "volume_trim_applied", true)
		settings_config.save(SETTINGS_FILE)
	prepare_audio_bus(MUSIC_BUS, "music", 30.0)
	prepare_audio_bus(EFFECTS_BUS, "effects", 30.0)
	apply_display_mode(bool(settings_config.get_value("display", "fullscreen", false)))


func prepare_audio_bus(bus_name: StringName, key: String, default_value: float) -> void:
	if AudioServer.get_bus_index(bus_name) < 0:
		var index := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, bus_name)
	var value := clampf(float(settings_config.get_value("audio", key, default_value)), 0.0, 100.0)
	settings_config.set_value("audio", key, value)
	apply_volume(bus_name, value)


func apply_volume(bus_name: StringName, value: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_mute(index, value <= 0.0 or (bus_name == MUSIC_BUS and not music_enabled))
	var gain := maxf(0.001, value / 100.0) * AUDIO_OUTPUT_GAIN
	AudioServer.set_bus_volume_db(index, linear_to_db(gain))


func toggle_music() -> void:
	music_enabled = not music_enabled
	apply_volume(MUSIC_BUS, float(settings_config.get_value("audio", "music")))
	if music_enabled and music_player == null:
		start_music()
	elif music_player != null:
		music_player.stream_paused = not music_enabled
	hud.refresh_music_button()


func start_music() -> void:
	music_player = AudioStreamPlayer.new()
	var music := MUSIC_STREAM.duplicate() as AudioStreamMP3
	music.loop = true
	music_player.stream = music
	music_player.bus = MUSIC_BUS
	add_child(music_player)
	music_player.play()


func build_settings(layer: CanvasLayer) -> void:
	settings_panel = PanelContainer.new()
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	settings_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	settings_panel.offset_left = -170
	settings_panel.offset_right = 170
	resize_settings()
	settings_panel.add_theme_stylebox_override("panel", hud.hud_style(DefenseHud.HUD_INK, Color("9c8358")))
	layer.add_child(settings_panel)
	get_viewport().size_changed.connect(resize_settings)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 11)
	settings_panel.add_child(content)
	var title := Label.new()
	title.text = "설정"
	title.add_theme_font_override("font", hud.hud_title_font())
	content.add_child(title)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(tabs)
	var general := VBoxContainer.new()
	general.name = "일반"
	general.add_theme_constant_override("separation", 10)
	tabs.add_child(general)
	add_volume_control(general, "배경음악", MUSIC_BUS, "music")
	add_volume_control(general, "효과음", EFFECTS_BUS, "effects")
	fullscreen_check = CheckButton.new()
	fullscreen_check.set_pressed_no_signal(bool(settings_config.get_value("display", "fullscreen", false)))
	fullscreen_check.toggled.connect(set_fullscreen)
	general.add_child(fullscreen_check)
	build_controls_tab(tabs)
	refresh_control_buttons()
	hud.add_command(content, "닫기 (Esc)", settings_panel.hide)
	settings_panel.visibility_changed.connect(cancel_rebind_when_hidden)
	settings_panel.hide()


func resize_settings() -> void:
	var half_height := minf(202.0, get_viewport().get_visible_rect().size.y * 0.5 - 12.0)
	settings_panel.offset_top = -half_height
	settings_panel.offset_bottom = half_height


func build_controls_tab(tabs: TabContainer) -> void:
	var panel := VBoxContainer.new()
	panel.name = "조작"
	tabs.add_child(panel)
	var summary := Label.new()
	summary.text = "좌클릭 선택 · 드래그   /   우클릭 나백수 이동"
	summary.add_theme_font_size_override("font_size", 13)
	panel.add_child(summary)
	var camera_row := HBoxContainer.new()
	panel.add_child(camera_row)
	var pan_label := Label.new()
	pan_label.text = "화면 이동 속도"
	pan_label.add_theme_font_size_override("font_size", 13)
	camera_row.add_child(pan_label)
	camera_pan_slider = HSlider.new()
	camera_pan_slider.min_value = 50
	camera_pan_slider.max_value = 600
	camera_pan_slider.step = 25
	camera_pan_slider.value = board.camera_pan_percent
	camera_pan_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camera_pan_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	camera_pan_slider.tooltip_text = "마우스를 화면 가장자리로 옮길 때의 속도입니다. 100%는 기존 속도입니다."
	camera_row.add_child(camera_pan_slider)
	camera_pan_readout = Label.new()
	camera_pan_readout.custom_minimum_size.x = 52
	camera_pan_readout.text = "%d%%" % board.camera_pan_percent
	camera_row.add_child(camera_pan_readout)
	camera_pan_slider.value_changed.connect(set_camera_pan_speed)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 122
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for action in range(CONTROL_NAMES.size()):
		var row := HBoxContainer.new()
		rows.add_child(row)
		var caption := Label.new()
		caption.text = CONTROL_NAMES[action]
		caption.add_theme_font_size_override("font_size", 13)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		var button := hud.add_command(row, "", begin_rebind.bind(action))
		button.custom_minimum_size.x = 90
		control_buttons.append(button)
	control_hint = Label.new()
	control_hint.add_theme_font_size_override("font_size", 12)
	control_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(control_hint)
	hud.add_command(panel, "기본값 복원", reset_control_keys)
	tabs.tab_changed.connect(func(_tab: int) -> void: cancel_control_rebind())


func key_label(action: int) -> String:
	return OS.get_keycode_string(control_keys[action])


func load_control_keys() -> void:
	var loaded: Array[int] = []
	for action in range(CONTROL_IDS.size()):
		var key: int = int(settings_config.get_value("controls", CONTROL_IDS[action], DEFAULT_CONTROL_KEYS[action]))
		if not can_bind_key(key) or key in loaded:
			control_keys = DEFAULT_CONTROL_KEYS.duplicate()
			return
		loaded.append(key)
	control_keys = loaded


func can_bind_key(key: int) -> bool:
	return key > 0 and key not in [KEY_ESCAPE, KEY_TAB, KEY_BACKTAB, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META] and not OS.get_keycode_string(key).is_empty()


func refresh_control_buttons(message := "키를 클릭해 변경하세요.") -> void:
	for action in range(control_buttons.size()):
		control_buttons[action].text = "입력 대기…" if action == rebinding_action else key_label(action)
	control_hint.text = message
	fullscreen_check.text = "전체화면 [%s]" % key_label(ControlAction.FULLSCREEN)


func begin_rebind(action: int) -> void:
	rebinding_action = action
	refresh_control_buttons("새 키를 누르세요. Esc로 취소합니다.")


func cancel_control_rebind() -> void:
	if rebinding_action >= 0:
		rebinding_action = -1
		refresh_control_buttons()


func cancel_rebind_when_hidden() -> void:
	if not settings_panel.visible:
		cancel_control_rebind()


func capture_control_key(key: int) -> void:
	if key == KEY_ESCAPE:
		cancel_control_rebind()
		return
	if not can_bind_key(key):
		refresh_control_buttons("다른 키를 눌러 주세요.")
		return
	var used_by := control_keys.find(key)
	if used_by >= 0 and used_by != rebinding_action:
		refresh_control_buttons("'%s'에 지정된 키입니다." % CONTROL_NAMES[used_by])
		return
	control_keys[rebinding_action] = key
	rebinding_action = -1
	save_control_keys()
	refresh_control_buttons("단축키를 저장했습니다.")


func reset_control_keys() -> void:
	rebinding_action = -1
	control_keys = DEFAULT_CONTROL_KEYS.duplicate()
	board.camera_pan_percent = DefenseBoard.CAMERA_PAN_DEFAULT_PERCENT
	camera_pan_slider.set_value_no_signal(DefenseBoard.CAMERA_PAN_DEFAULT_PERCENT)
	camera_pan_readout.text = "%d%%" % board.camera_pan_percent
	settings_config.set_value("controls", "pan_speed_percent", board.camera_pan_percent)
	save_control_keys()
	refresh_control_buttons("기본 단축키와 화면 이동 속도를 복원했습니다.")


func set_camera_pan_speed(value: float) -> void:
	board.camera_pan_percent = roundi(value)
	camera_pan_readout.text = "%d%%" % board.camera_pan_percent
	settings_config.set_value("controls", "pan_speed_percent", board.camera_pan_percent)
	settings_config.save(SETTINGS_FILE)


func save_control_keys() -> void:
	for action in range(CONTROL_IDS.size()):
		settings_config.set_value("controls", CONTROL_IDS[action], control_keys[action])
	settings_config.save(SETTINGS_FILE)
	hud.update_ui()


func add_volume_control(parent: Container, caption: String, bus_name: StringName, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var title := Label.new()
	title.text = caption
	title.custom_minimum_size.x = 73
	row.add_child(title)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = float(settings_config.get_value("audio", key))
	row.add_child(slider)
	var amount := Label.new()
	amount.custom_minimum_size.x = 42
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	amount.text = "%d%%" % roundi(slider.value)
	row.add_child(amount)
	slider.value_changed.connect(change_volume.bind(bus_name, key, amount))


func change_volume(value: float, bus_name: StringName, key: String, amount: Label) -> void:
	apply_volume(bus_name, value)
	amount.text = "%d%%" % roundi(value)
	settings_config.set_value("audio", key, value)
	settings_config.save(SETTINGS_FILE)


func apply_display_mode(enabled: bool) -> void:
	if DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED


func set_fullscreen(enabled: bool) -> void:
	apply_display_mode(enabled)
	fullscreen_check.set_pressed_no_signal(enabled)
	settings_config.set_value("display", "fullscreen", enabled)
	settings_config.save(SETTINGS_FILE)
