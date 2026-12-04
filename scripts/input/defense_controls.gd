class_name DefenseControls
extends Node

signal tower_relocated(source: int, destination: int)

class SelectionOverlay extends Control:
	var box_rect := Rect2()

	func _draw() -> void:
		var tint := Color("9cbfc5")
		if box_rect.has_area():
			draw_rect(box_rect, Color(tint, 0.08))
			draw_rect(box_rect, Color(tint, 0.72), false, 1.0)

const DRAG_THRESHOLD := 7.0

var settings: DefenseSettings
var hud: DefenseHud
var board: DefenseBoard
var battle: DefenseBattle
var effects: DefenseEffects
var audio: DefenseAudio
var selection_overlay: SelectionOverlay
var selection_pressed := false
var selection_dragging := false
var unit_selected_on_press := false
var selection_origin := Vector2.ZERO
var box_selection: Array[Node3D] = []
var drag_tower_from := -1
var dragged_visual: Node3D
var drag_ground_origin := Vector3.ZERO
var selected = -1
var hero_selected := false
var selected_enemy: Dictionary = {}

func handle_control_input(event: InputEventKey) -> bool:
	var key := event.keycode
	if settings.rebinding_action >= 0 and settings.settings_panel.visible:
		settings.capture_control_key(key)
		return true
	if key == KEY_ESCAPE:
		if settings.settings_panel.visible:
			settings.settings_panel.hide()
		elif hud.help_panel.visible:
			hud.help_panel.hide()
		else:
			return false
		return true
	var action := settings.control_keys.find(key)
	if action == -1 and key == KEY_KP_1 and settings.control_keys[DefenseSettings.ControlAction.FORGE] == KEY_1:
		action = DefenseSettings.ControlAction.FORGE
	if action == -1 and key == KEY_KP_2 and settings.control_keys[DefenseSettings.ControlAction.PAWN] == KEY_2:
		action = DefenseSettings.ControlAction.PAWN
	if action == DefenseSettings.ControlAction.FULLSCREEN:
		settings.set_fullscreen(not settings.fullscreen_check.button_pressed)
		return true
	if action == DefenseSettings.ControlAction.CAMERA_HOME and not selection_pressed:
		board.camera_size = DefenseBoard.CAMERA_DEFAULT_SIZE
		board.camera_pitch = DefenseBoard.CAMERA_DEFAULT_PITCH
		board.camera_focus = DefenseBoard.CAMERA_DEFAULT_FOCUS
		board.update_camera_view()
		return true
	if action < 0 or battle.game_over or hud.menu_panel.visible or hud.help_panel.visible or settings.settings_panel.visible:
		return false
	if action == DefenseSettings.ControlAction.FORGE or action == DefenseSettings.ControlAction.PAWN:
		reset_selection_drag()
		select_facility(action == DefenseSettings.ControlAction.FORGE)
		return true
	if selection_pressed:
		return true
	if action == DefenseSettings.ControlAction.WAVE:
		if not battle.wave_active:
			battle.start_wave()
		return true
	if hud.forge_panel.visible:
		if action == DefenseSettings.ControlAction.PLACE:
			battle.upgrade_kind(0)
		elif action == DefenseSettings.ControlAction.MERGE:
			battle.upgrade_kind(1)
		elif action == DefenseSettings.ControlAction.FACILITY_THIRD:
			battle.upgrade_attack_speed()
		elif action == DefenseSettings.ControlAction.SELL:
			battle.buy_diamond()
		return true
	if hud.pawn_panel.visible:
		if action == DefenseSettings.ControlAction.SELL:
			hud.pawn_panel.hide()
		elif action <= DefenseSettings.ControlAction.FACILITY_THIRD:
			battle.accept_bounty(action + 1)
		return true
	match action:
		DefenseSettings.ControlAction.PLACE: summon_selected_tile()
		DefenseSettings.ControlAction.MERGE: merge_selected()
		DefenseSettings.ControlAction.SELL: sell_selected()
	return true


func issue_move_order(screen_position: Vector2) -> void:
	var point := board.camera_ground_point(screen_position)
	var half := DefenseBoard.BOARD_SIZE * 0.5
	if absf(point.x) <= half.x and absf(point.z) <= half.y:
		battle.pending_build_tile = -1
		battle.hero_target = Vector3(clampf(point.x, -half.x + 0.2, half.x - 0.2), 0.0, clampf(point.z, -half.y + 0.2, half.y - 0.2))
		hud.forge_panel.hide()
		hud.pawn_panel.hide()
		select_hero()
		effects.impact_ring(battle.hero_target, DefenseHud.HUD_MINT, 0.45)


func reset_selection_drag() -> void:
	if is_instance_valid(dragged_visual):
		dragged_visual.top_level = false
		dragged_visual.transform = Transform3D.IDENTITY
	dragged_visual = null
	drag_tower_from = -1
	board.drag_preview.hide()
	selection_pressed = false
	selection_dragging = false
	unit_selected_on_press = false
	selection_overlay.box_rect = Rect2()
	selection_overlay.queue_redraw()


func drop_tile_at(screen_position: Vector2) -> int:
	if not get_viewport().get_visible_rect().has_point(screen_position) or get_viewport().gui_get_hovered_control() != null:
		return -1
	var tile := board.pick_screen_tile(screen_position)
	return tile if tile >= 0 else pick_tower(screen_position)


func update_drop_preview(screen_position: Vector2) -> void:
	var tower := battle.tower_at(drag_tower_from)
	if tower.is_empty():
		reset_selection_drag()
		return
	if tower.level < DefenseBattle.MAX_TOWER_LEVEL:
		if not is_instance_valid(dragged_visual):
			dragged_visual = tower.node.get_child(0) as Node3D
			# Attack facing rotates the tower root while the model follows the pointer.
			var world_transform := dragged_visual.global_transform
			dragged_visual.top_level = true
			dragged_visual.global_transform = world_transform
		var offset := board.camera_ground_point(screen_position) - drag_ground_origin
		dragged_visual.global_position = tower.node.global_position + offset
	var destination := drop_tile_at(screen_position)
	board.drag_preview.visible = destination >= 0 and destination != drag_tower_from
	if board.drag_preview.visible:
		board.drag_preview.position = board.tile_positions[destination] + Vector3.UP * (DefenseBoard.PAD_RING_Y + 0.02)
		board.drag_preview.material_override = board.drop_valid_material if battle.tower_move_error(drag_tower_from, destination).is_empty() else board.drop_invalid_material


func select_in_rectangle(rectangle: Rect2) -> void:
	hud.help_panel.hide()
	hud.menu_panel.hide()
	hud.forge_panel.hide()
	hud.pawn_panel.hide()
	box_selection.clear()
	selected = -1
	selected_enemy = {}
	hero_selected = false
	var tower_tile := -1
	var enemy_unit: Dictionary = {}
	if rectangle.has_point(selection_point(board.hero)):
		box_selection.append(board.hero)
	for tower in battle.towers:
		if tower != null and rectangle.has_point(selection_point(tower.node)):
			box_selection.append(tower.node)
			tower_tile = tower.tile
	for enemy in battle.enemies:
		if rectangle.has_point(selection_point(enemy.node)):
			box_selection.append(enemy.node)
			enemy_unit = enemy
	if box_selection.size() == 1:
		hero_selected = box_selection[0] == board.hero
		selected = tower_tile
		selected_enemy = enemy_unit
	hud.update_ui()


func selection_point(unit: Node3D) -> Vector2:
	return board.camera.unproject_position(unit.global_position + Vector3.UP * 0.35)


func prune_box_selection() -> void:
	for index in range(box_selection.size() - 1, -1, -1):
		var unit := box_selection[index]
		if not is_instance_valid(unit) or unit.is_queued_for_deletion():
			box_selection.remove_at(index)


func select_facility(forge: bool, toggle := false) -> void:
	var panel := hud.forge_panel if forge else hud.pawn_panel
	var show_panel := not toggle or not panel.visible
	box_selection.clear()
	selected = -1
	selected_enemy = {}
	hero_selected = false
	hud.forge_panel.visible = forge and show_panel
	hud.pawn_panel.visible = not forge and show_panel
	hud.update_ui()


func handle_world_click(screen_position: Vector2, target := {}) -> void:
	if settings.settings_panel.visible:
		return
	box_selection.clear()
	hud.help_panel.hide()
	hud.menu_panel.hide()
	if board.facility_hit(screen_position, board.forge_bounds):
		select_facility(true, true)
		return
	if board.facility_hit(screen_position, board.pawn_bounds):
		select_facility(false, true)
		return
	hud.forge_panel.hide()
	hud.pawn_panel.hide()
	if target.is_empty():
		target = pick_world_target(screen_position)
	if target.has("hero"):
		select_hero()
		return
	if target.has("enemy"):
		var picked_enemy: Dictionary = target.enemy
		if selected_enemy != picked_enemy:
			audio.play_sound(&"select")
		selected_enemy = picked_enemy
		selected = -1
		hero_selected = false
		hud.update_ui()
		return
	var tile: int = target.get("tile", -1)
	if tile >= 0:
		select_tile(tile)
	else:
		select_hero()


func pick_world_target(screen_position: Vector2) -> Dictionary:
	var tile := board.pick_screen_tile(screen_position)
	# Match the same pad hit used by hover and tower placement.
	if tile >= 0:
		return {"tile": tile}
	if hero_clicked(screen_position):
		return {"hero": true}
	var enemy := pick_enemy(screen_position)
	if not enemy.is_empty():
		return {"enemy": enemy}
	return {"tile": pick_tower(screen_position)}


func select_hero(play_selection_sound := true) -> void:
	if play_selection_sound and not hero_selected:
		audio.play_sound(&"select")
	hero_selected = true
	box_selection.clear()
	selected_enemy = {}
	selected = -1
	hud.update_ui()


func hero_clicked(screen_position: Vector2) -> bool:
	var base = board.hero.global_position
	var bottom = board.camera.unproject_position(base + Vector3.UP * 0.12)
	var top = board.camera.unproject_position(base + Vector3.UP * 1.09)
	var edge = board.camera.unproject_position(base + board.camera.global_transform.basis.x * 0.36)
	var plane_point = board.camera.unproject_position(base)
	var nearest = Geometry2D.get_closest_point_to_segment(screen_position, bottom, top)
	return nearest.distance_to(screen_position) <= maxf(9.0, plane_point.distance_to(edge))


func pick_enemy(screen_position: Vector2) -> Dictionary:
	var closest: Dictionary = {}
	var closest_distance = INF
	for enemy in battle.enemies:
		var center: Vector3 = enemy.node.global_position
		var body: Node3D = enemy.body
		var radius = 0.62 * body.scale.x
		var center_screen = board.camera.unproject_position(center)
		var edge_screen = board.camera.unproject_position(center + board.camera.global_transform.basis.x * radius)
		var distance = center_screen.distance_to(screen_position)
		if distance <= maxf(9.0, center_screen.distance_to(edge_screen)) and distance < closest_distance:
			closest = enemy
			closest_distance = distance
	return closest


func pick_tower(screen_position: Vector2) -> int:
	var closest := -1
	var closest_distance := INF
	for tower in battle.towers:
		if tower == null:
			continue
		var base: Vector3 = tower.node.global_position
		var bottom = board.camera.unproject_position(base)
		var top = board.camera.unproject_position(base + Vector3.UP * DefenseBoard.TOWER_MODEL_HEIGHT * tower.node.scale.y)
		var side = board.camera.unproject_position(base + board.camera.global_transform.basis.x * 0.67 * tower.node.scale.x)
		var centerline = Geometry2D.get_closest_point_to_segment(screen_position, bottom, top)
		var distance = screen_position.distance_to(centerline)
		var hit_radius := maxf(11.0, bottom.distance_to(side))
		if distance <= hit_radius and distance < closest_distance:
			closest = tower.tile
			closest_distance = distance
	return closest


func select_tile(index: int) -> void:
	if selected != index:
		audio.play_sound(&"select")
	hero_selected = hero_selected and battle.tower_at(index).is_empty()
	selected_enemy = {}
	selected = index
	hud.update_ui()


func handle_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if handle_control_input(event):
			get_viewport().set_input_as_handled()
		return
	if not selection_pressed:
		return
	if event is InputEventMouseMotion:
		if not selection_dragging and selection_origin.distance_to(event.position) >= DRAG_THRESHOLD:
			selection_dragging = true
			hud.update_tile_actions()
		if selection_dragging:
			if drag_tower_from >= 0:
				update_drop_preview(event.position)
			else:
				selection_overlay.box_rect = Rect2(selection_origin, event.position - selection_origin).abs()
				selection_overlay.queue_redraw()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var was_dragging := selection_dragging
		var source := drag_tower_from
		var was_selected_on_press := unit_selected_on_press
		reset_selection_drag()
		get_viewport().set_input_as_handled()
		if battle.game_over:
			return
		if was_dragging and source >= 0:
			var destination := drop_tile_at(event.position)
			if battle.relocate_tower(source, destination):
				selected = destination
				hud.update_ui()
				tower_relocated.emit(source, destination)
		elif was_dragging:
			select_in_rectangle(Rect2(selection_origin, event.position - selection_origin).abs())
		elif not was_selected_on_press:
			handle_world_click(selection_origin)
		hud.update_tile_actions()


func handle_world_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not selection_pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var step := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
			if event.shift_pressed:
				board.camera_pitch = clampf(board.camera_pitch + step * 4.0, 36.0, 67.0)
				board.update_camera_view()
			else:
				var before := board.camera_ground_point(event.position)
				board.camera_size = clampf(board.camera_size * pow(0.9, step), 5.0, 43.0)
				board.update_camera_view()
				board.camera_focus += before - board.camera_ground_point(event.position)
				board.clamp_camera_focus()
				board.update_camera_view()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if not (selection_pressed or battle.game_over or settings.settings_panel.visible or hud.help_panel.visible or hud.menu_panel.visible):
			issue_move_order(event.position)
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not battle.game_over and not settings.settings_panel.visible:
		selection_pressed = true
		selection_dragging = false
		selection_origin = event.position
		var target := pick_world_target(event.position)
		var tower_tile: int = target.get("tile", -1)
		var has_tower: bool = not battle.tower_at(tower_tile).is_empty()
		if has_tower or target.has("hero") or target.has("enemy"):
			handle_world_click(event.position, target)
			unit_selected_on_press = true
			if has_tower and selected == tower_tile and not hud.forge_panel.visible and not hud.pawn_panel.visible:
				drag_tower_from = tower_tile
				drag_ground_origin = board.camera_ground_point(event.position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(selection_overlay):
		reset_selection_drag()


func selected_tower() -> Dictionary:
	return battle.tower_at(selected)


func summon_selected_tile() -> void:
	battle.request_tower(selected)


func merge_selected() -> void:
	battle.merge_tower(selected)


func sell_selected() -> void:
	battle.sell_tower(selected)


func on_tower_created(tile_index: int) -> void:
	if selected == tile_index:
		select_hero(false)


func on_construction_queued() -> void:
	hero_selected = true


func clear_selection() -> void:
	reset_selection_drag()
	box_selection.clear()
	selected_enemy = {}
	selected = -1
	hero_selected = false


func pan_camera(mouse: Vector2, delta: float) -> void:
	if selection_pressed and drag_tower_from < 0:
		return
	if board.pan_camera_at_edge(mouse, delta) and selection_dragging:
		update_drop_preview(mouse)
