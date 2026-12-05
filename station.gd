extends Node3D

const LOBBY_SCENE := "res://lobby.tscn"

var board := DefenseBoard.new()
var effects := DefenseEffects.new()
var battle := DefenseBattle.new()
var controls := DefenseControls.new()
var hud := DefenseHud.new()
var settings := DefenseSettings.new()
var audio := DefenseAudio.new()
var returning_to_lobby := false

func _ready() -> void:
	connect_components()
	battle.rng.randomize()
	board.build_world()
	battle.initialize_board()
	board.build_drop_preview()
	board.build_selection_outline()
	settings.load_game_settings()
	hud.build_ui()
	hud.show_first_tower_tutorial(board.tile_positions[battle.first_tower_tutorial_tile])
	battle.first_tower_built.connect(hud.finish_first_tower_tutorial)
	controls.tower_relocated.connect(hud.on_tower_relocated_for_tutorial)
	battle.tower_sold.connect(hud.on_tower_sold_for_tutorial)
	battle.tower_merged.connect(hud.on_tower_merged)
	battle.concluded.connect(show_battle_result)
	battle.changed.connect(hud.update_ui)
	battle.alert_requested.connect(hud.push_alert)
	battle.tower_created.connect(controls.on_tower_created)
	battle.tower_created.connect(hud.on_tower_created_for_tutorial)
	battle.upgrade_purchased.connect(hud.on_upgrade_purchased_for_tutorial)
	battle.tower_created.connect(show_tower_constructed)
	battle.legend_created.connect(show_legend_created)
	battle.construction_queued.connect(controls.on_construction_queued)
	audio.build_sound_players()
	hud.update_ui()


func show_tower_constructed(tile_index: int) -> void:
	var tower := battle.tower_at(tile_index)
	var title: String = TowerCatalog.TOWERS[tower.kind].title
	hud.push_alert("%s 설치 완료" % title, DefenseHud.HUD_MINT, 1.5)


func show_legend_created(tile_index: int, tower_kind: int) -> void:
	var tint: Color = TowerCatalog.COLORS[DefenseBattle.MAX_TOWER_LEVEL]
	var title: String = TowerCatalog.TOWERS[tower_kind].title
	effects.play_legend_reveal(board.tile_positions[tile_index], tint)
	hud.push_alert("LEGEND · %s 완성" % title, tint, 3.0, true)


func restart_game() -> void:
	get_tree().reload_current_scene()


func return_to_lobby() -> void:
	if returning_to_lobby:
		return
	returning_to_lobby = true
	get_tree().change_scene_to_file(LOBBY_SCENE)


func quit_game() -> void:
	get_tree().quit()


func _process(delta: float) -> void:
	if battle.game_over:
		board.highlight_hover(-1)
		board.update_facility_hover(Vector2.ZERO, false)
		board.update_selection_outline([])
		battle.clear_projectiles()
		return
	if hud.is_modal_open():
		board.highlight_hover(-1)
		board.update_facility_hover(Vector2.ZERO, false)
		board.update_selection_outline(hud.selection_models())
		return
	if get_window().has_focus():
		controls.pan_camera(get_viewport().get_mouse_position(), delta / hud.game_speed)
	var viewport := get_viewport()
	var pointer := viewport.get_mouse_position()
	var hovering_world := get_window().has_focus() and viewport.get_visible_rect().has_point(pointer) and viewport.gui_get_hovered_control() == null
	board.highlight_hover(board.pick_screen_tile(pointer) if hovering_world else -1)
	board.update_facility_hover(pointer, hovering_world)
	board.pulse_portals()
	hud.advance_play_time(delta / hud.game_speed)
	battle.advance_battle(delta, hud.play_time_seconds)
	hud.update_ui(delta)


func show_battle_result(victory: bool) -> void:
	hud.set_game_speed(1)
	controls.clear_selection()
	hud.update_ui()
	var headline := "승리" if victory else "패배"
	get_tree().set_meta(&"last_defense_result", "지난 전투 · %s · %d라운드 도달" % [headline, battle.wave])
	if not victory:
		audio.play_sound(&"lose")
		battle.shatter_units()

	hud.show_result_panel(victory, return_to_lobby)


func _input(event: InputEvent) -> void:
	controls.handle_input(event)


func _unhandled_input(event: InputEvent) -> void:
	controls.handle_world_input(event)


func connect_components() -> void:
	board.effects = effects
	effects.board = board
	battle.audio = audio
	battle.effects = effects
	battle.board = board
	controls.settings = settings
	controls.hud = hud
	controls.board = board
	controls.battle = battle
	controls.effects = effects
	controls.audio = audio
	hud.settings = settings
	hud.battle = battle
	hud.controls = controls
	hud.effects = effects
	hud.board = board
	hud.restart_game = restart_game
	hud.return_to_lobby = return_to_lobby
	hud.quit_game = quit_game
	settings.board = board
	settings.hud = hud
	board.name = "DefenseBoard"
	add_child(board)
	effects.name = "DefenseEffects"
	add_child(effects)
	battle.name = "DefenseBattle"
	add_child(battle)
	controls.name = "DefenseControls"
	add_child(controls)
	hud.name = "DefenseHud"
	add_child(hud)
	settings.name = "DefenseSettings"
	add_child(settings)
	audio.name = "DefenseAudio"
	add_child(audio)
