class_name DefenseStatusCard
extends RefCounted


const HUD_PORTRAITS = preload("res://assets/hud/underworld-portraits.png")
const ATTACK_UPGRADE_ICON = preload("res://assets/hud/attack-power-blade.png")
const NEW_TOWER_PORTRAITS = [
	preload("res://assets/hud/gumiho-portrait.png"),
	preload("res://assets/hud/dokkaebi-portrait.png"),
]
const FACILITY_PORTRAITS = preload("res://assets/hud/underworld-facility-portraits.png")


enum StatusField { HP, TYPE, ATTACK, DEFENSE, RANGE, SPEED }
const STATUS_SIZE := Vector2(344.0, 160.0)
const PORTRAIT_FOIL := preload("res://scripts/ui/status_portrait_foil.gdshader")
const FRAME_NEUTRAL := Color("67717a")
const LEGEND_GOLD := Color("f0d59a")


var battle: DefenseBattle
var effects: DefenseEffects
var portrait_image: TextureRect
var bottom_hud: PanelContainer
var detail_label: Label
var status_rank: Label
var health_row: HBoxContainer
var defense_panel: PanelContainer
var defense_content: VBoxContainer
var attack_caption: Label
var attack_icon: TextureRect
var attack_stage_badge: Label
var attack_bonus_label: Label
var status_health: ProgressBar
var status_health_fill: StyleBoxFlat
var status_values: Array[Label] = []
var portrait_view: SubViewport
var portrait_camera: Camera3D
var portrait_model: Node3D
var portrait_key := Vector2i(-2, -2)
var card_frame: StyleBoxFlat
var portrait_frame: StyleBoxFlat
var portrait_foil: ShaderMaterial
var foil_motion: Tween
var displayed_rank := -2
var displayed_tower_id := 0


func build_status_card(layer: CanvasLayer, command_frame: StyleBoxFlat) -> void:
	bottom_hud = PanelContainer.new()
	var frame := command_frame.duplicate() as StyleBoxFlat
	frame.bg_color = Color("101c24")
	frame.content_margin_top = 6
	frame.content_margin_bottom = 6
	frame.content_margin_left = 10
	frame.content_margin_right = 10
	frame.shadow_color = Color(0.015, 0.025, 0.04, 0.65)
	frame.shadow_size = 4
	frame.shadow_offset = Vector2(0, 2)
	card_frame = frame
	bottom_hud.add_theme_stylebox_override("panel", frame)
	bottom_hud.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bottom_hud.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_hud.offset_left = DefenseHud.BOTTOM_HUD_MARGIN
	bottom_hud.offset_right = DefenseHud.BOTTOM_HUD_MARGIN + STATUS_SIZE.x
	bottom_hud.offset_top = -DefenseHud.BOTTOM_HUD_INSET - STATUS_SIZE.y
	bottom_hud.offset_bottom = -DefenseHud.BOTTOM_HUD_INSET
	layer.add_child(bottom_hud)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bottom_hud.add_child(row)
	var portrait_column := VBoxContainer.new()
	portrait_column.add_theme_constant_override("separation", 4)
	row.add_child(portrait_column)
	var header := make_status_label("상태창", 11, DefenseHud.HUD_MUTED)
	portrait_column.add_child(header)
	build_portrait(portrait_column)

	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 3)
	row.add_child(details)
	status_values.resize(StatusField.SPEED + 1)
	var identity := HBoxContainer.new()
	details.add_child(identity)
	status_rank = make_status_label("", 11, DefenseHud.HUD_MUTED)
	status_rank.custom_minimum_size.y = 15
	status_rank.add_theme_font_override("font", DefenseHud.hud_title_font())
	status_rank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_child(status_rank)
	var category := make_status_label("", 12, DefenseHud.HUD_MUTED)
	category.tooltip_text = "유닛 타입"
	category.mouse_filter = Control.MOUSE_FILTER_PASS
	identity.add_child(category)
	status_values[StatusField.TYPE] = category

	detail_label = make_status_label("", 21, DefenseHud.HUD_PAPER)
	detail_label.custom_minimum_size.y = 29
	detail_label.add_theme_font_override("font", DefenseHud.hud_title_font())
	detail_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail_label.mouse_filter = Control.MOUSE_FILTER_PASS
	details.add_child(detail_label)

	health_row = HBoxContainer.new()
	health_row.add_theme_constant_override("separation", 5)
	details.add_child(health_row)
	health_row.add_child(make_status_label("HP", 11, DefenseHud.HUD_MUTED))
	status_health = ProgressBar.new()
	status_health.min_value = 0.0
	status_health.max_value = 1.0
	status_health.step = 0.0
	status_health.show_percentage = false
	status_health.custom_minimum_size.y = 8
	status_health.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_health.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var health_track := StyleBoxFlat.new()
	health_track.bg_color = DefenseHud.HP_TRACK
	health_track.set_corner_radius_all(2)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		health_track.set_content_margin(side, 0)
	status_health_fill = health_track.duplicate() as StyleBoxFlat
	status_health_fill.bg_color = DefenseHud.HP_FILL
	status_health_fill.border_width_top = 1
	status_health_fill.border_color = DefenseHud.HP_HIGHLIGHT
	status_health.add_theme_stylebox_override("background", health_track)
	status_health.add_theme_stylebox_override("fill", status_health_fill)
	health_row.add_child(status_health)
	var health_text := make_status_label("", 12, DefenseHud.HUD_PAPER)
	health_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	health_row.add_child(health_text)
	status_values[StatusField.HP] = health_text

	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 5)
	stats.add_theme_constant_override("v_separation", 3)
	details.add_child(stats)
	var stat_frame := StyleBoxFlat.new()
	stat_frame.bg_color = Color("182732")
	stat_frame.set_corner_radius_all(3)
	stat_frame.content_margin_left = 6
	stat_frame.content_margin_right = 6
	stat_frame.content_margin_top = 1
	stat_frame.content_margin_bottom = 1
	add_status_stat(stats, stat_frame, StatusField.ATTACK, "공격력")
	add_status_stat(stats, stat_frame, StatusField.DEFENSE, "방어력")
	add_status_stat(stats, stat_frame, StatusField.RANGE, "사거리")
	add_status_stat(stats, stat_frame, StatusField.SPEED, "공격속도")


func make_status_label(caption: String, font_size: int, tint: Color) -> Label:
	var item := Label.new()
	item.text = caption
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", tint)
	return item


func add_status_stat(grid: GridContainer, frame: StyleBoxFlat, field: int, caption: String) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", frame)
	grid.add_child(panel)
	var stat := VBoxContainer.new()
	stat.add_theme_constant_override("separation", -1)
	if field == StatusField.DEFENSE:
		defense_panel = panel
		defense_content = stat
	if field == StatusField.ATTACK:
		var attack_layout := HBoxContainer.new()
		attack_layout.add_theme_constant_override("separation", 5)
		panel.add_child(attack_layout)
		var weapon_column := VBoxContainer.new()
		weapon_column.add_theme_constant_override("separation", 0)
		attack_layout.add_child(weapon_column)
		attack_icon = TextureRect.new()
		attack_icon.texture = ATTACK_UPGRADE_ICON
		attack_icon.custom_minimum_size = Vector2(20, 18)
		attack_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		attack_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		attack_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		weapon_column.add_child(attack_icon)
		attack_stage_badge = make_status_label("", 10, Color("ffe0a1"))
		attack_stage_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var badge_style := StyleBoxFlat.new()
		badge_style.bg_color = Color("3c3121")
		badge_style.set_corner_radius_all(3)
		badge_style.content_margin_left = 4
		badge_style.content_margin_right = 4
		attack_stage_badge.add_theme_stylebox_override("normal", badge_style)
		attack_stage_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		attack_stage_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		weapon_column.add_child(attack_stage_badge)
		stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		attack_layout.add_child(stat)
		attack_caption = make_status_label(caption, 10, DefenseHud.HUD_MUTED)
		attack_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		attack_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		stat.add_child(attack_caption)
	else:
		panel.add_child(stat)
		stat.add_child(make_status_label(caption, 10, DefenseHud.HUD_MUTED))
	var value := make_status_label("", 12 if field == StatusField.ATTACK else 14, DefenseHud.HUD_PAPER)
	if field == StatusField.ATTACK:
		var damage_row := HBoxContainer.new()
		damage_row.add_theme_constant_override("separation", 4)
		stat.add_child(damage_row)
		damage_row.add_child(value)
		attack_bonus_label = make_status_label("", 12, Color("ffe0a1"))
		damage_row.add_child(attack_bonus_label)
	else:
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		stat.add_child(value)
	status_values[field] = value


func build_portrait(row: Container) -> void:
	var panel = PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var frame := DefenseHud.compact_hud_style()
	frame.border_color = Color("9c8358")
	portrait_frame = frame
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_content_margin(side, 4)
	panel.add_theme_stylebox_override("panel", frame)
	row.add_child(panel)
	var image = TextureRect.new()
	portrait_image = image
	image.custom_minimum_size = Vector2(94, 94)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(image)
	var foil := ColorRect.new()
	foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_foil = ShaderMaterial.new()
	portrait_foil.shader = PORTRAIT_FOIL
	foil.material = portrait_foil
	image.add_child(foil)
	foil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait_view = SubViewport.new()
	portrait_view.size = Vector2i(192, 192)
	portrait_view.own_world_3d = true
	portrait_view.transparent_bg = true
	portrait_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	panel.add_child(portrait_view)
	image.texture = portrait_view.get_texture()
	var env = WorldEnvironment.new()
	var lighting = Environment.new()
	lighting.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lighting.ambient_light_color = Color("d2e2ff")
	lighting.ambient_light_energy = 0.88
	env.environment = lighting
	portrait_view.add_child(env)
	var key_light = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-40, -35, 0)
	key_light.light_energy = 1.55
	portrait_view.add_child(key_light)
	portrait_camera = Camera3D.new()
	portrait_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	portrait_view.add_child(portrait_camera)
	portrait_camera.current = true


func update_portrait(key: Vector2i) -> void:
	if key == portrait_key:
		return
	portrait_key = key
	if is_instance_valid(portrait_model):
		portrait_view.remove_child(portrait_model)
		portrait_model.queue_free()
		portrait_model = null
	if key.x == 3:
		var cell := FACILITY_PORTRAITS.get_size() / Vector2(2, 1)
		var portrait := AtlasTexture.new()
		portrait.atlas = FACILITY_PORTRAITS
		portrait.region = Rect2(Vector2(key.y * cell.x, 0.0), cell)
		portrait.filter_clip = true
		portrait_image.texture = portrait
		return
	if key.x == 0 and key.y >= TowerCatalog.GUMIHO_TOWER:
		portrait_image.texture = NEW_TOWER_PORTRAITS[key.y - TowerCatalog.GUMIHO_TOWER]
		return
	if key.x == 0 or key.x == 2:
		var index := key.y if key.x == 0 else 5
		var cell := HUD_PORTRAITS.get_size() / Vector2(3, 2)
		var portrait := AtlasTexture.new()
		portrait.atlas = HUD_PORTRAITS
		portrait.region = Rect2(Vector2(index % 3, floori(index / 3.0)) * cell, cell)
		portrait.filter_clip = true
		portrait_image.texture = portrait
		return
	portrait_image.texture = portrait_view.get_texture() if key.x == 1 else null
	if key.x != 1:
		return
	portrait_model = Node3D.new()
	portrait_view.add_child(portrait_model)
	effects.build_enemy_body(portrait_model, key.y)
	var bounds := DefenseEffects.model_bounds(portrait_model)
	var middle := bounds.get_center()
	portrait_camera.position = middle + Vector3(1.2, 0.55, -3.8)
	portrait_camera.size = maxf(0.5, maxf(bounds.size.x, bounds.size.y) * 1.18)
	portrait_camera.look_at(middle)
	portrait_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func update_selection(unit: Dictionary, enemy: Dictionary, facility: int, hero_selected: bool,
		group_size: int, has_tile: bool) -> void:
	var title := "선택 없음"
	var rank := ""
	var rank_tint := DefenseHud.HUD_MUTED
	var type_tint := DefenseHud.HUD_MUTED
	var hp := "—"
	var health_ratio := 0.0
	var category := "—"
	var attack := "—"
	var defense := "—"
	var reach := "—"
	var rate := "—"
	var portrait := Vector2i(-1, -1)
	var tier := -1
	var tower_id := 0
	var tower_definition: Dictionary = {}
	var upgrade_stage := 0
	var base_damage := 0
	var upgrade_damage := 0
	if facility >= 0:
		title = "강화소" if facility == 0 else "전당포"
		category = "건물"
		portrait = Vector2i(3, 0 if facility == 0 else 1)
	elif hero_selected:
		title = "나백수"
		category = "영웅 · 설치"
		portrait = Vector2i(2, 0)
	elif not enemy.is_empty():
		var family: int = enemy.family
		title = TowerCatalog.ENEMY_NAMES[family]
		if enemy.bounty > 0:
			title = DefenseBattle.BOUNTY_CONTRACTS[enemy.bounty - 1].title
		elif enemy.boss:
			title = TowerCatalog.ENEMY_TYPES[family] + " 보스"
		type_tint = TowerCatalog.FAMILY_COLORS[family]
		hp = "%d / %d" % [ceili(enemy.hp), ceili(enemy.max_hp)]
		health_ratio = clampf(enemy.hp / maxf(1.0, enemy.max_hp), 0.0, 1.0)
		category = "%s · %s" % [TowerCatalog.ENEMY_TYPES[family], "보스" if enemy.boss or enemy.bounty > 0 else "적"]
		defense = "%d%%" % roundi(enemy.armor * 100.0)
		portrait = Vector2i(1, family)
	elif not unit.is_empty():
		tier = unit.level
		tower_id = unit.node.get_instance_id()
		tower_definition = TowerCatalog.TOWERS[unit.kind]
		title = tower_definition.title
		rank = TowerCatalog.TOWER_RANK_NAMES[unit.level]
		rank_tint = TowerCatalog.COLORS[unit.level]
		var attack_type: int = tower_definition.attack_type
		category = TowerCatalog.ATTACK_TYPE_NAMES[attack_type]
		upgrade_stage = battle.upgrades[battle.attack_upgrade_category(attack_type)]
		base_damage = roundi(tower_definition.damage * pow(2.1, unit.level))
		upgrade_damage = roundi(battle.attack_upgrade_bonus(unit.kind))
		attack = str(base_damage)
		reach = str(roundi(battle.tower_range(unit)))
		rate = "%.2f회/초" % (1.0 / battle.tower_attack_cooldown(unit.kind))
		portrait = Vector2i(0, unit.kind)
	elif group_size > 0:
		title = "오브젝트 %d개 선택" % group_size
		category = "다중 선택"
	# Empty pads are placement targets, not selectable units. Keep the card blank.
	detail_label.text = title
	detail_label.add_theme_font_size_override("font_size", 17 if title.length() > 10 else 21)
	status_rank.text = rank
	status_rank.add_theme_color_override("font_color", rank_tint)
	status_health.value = health_ratio
	health_row.visible = hp != "—"
	defense_content.visible = defense != "—"
	defense_panel.self_modulate.a = 1.0 if defense_content.visible else 0.0
	attack_caption.text = tower_definition.get("attack_name", "공격력")
	attack_icon.visible = not tower_definition.is_empty()
	attack_stage_badge.visible = upgrade_stage > 0
	attack_stage_badge.text = str(upgrade_stage)
	attack_bonus_label.visible = upgrade_stage > 0
	attack_bonus_label.text = "(+%d)" % upgrade_damage
	var stats := [hp, category, attack, defense, reach, rate]
	for i in range(status_values.size()):
		var value := status_values[i]
		value.text = stats[i]
		var tint := Color("6d808c") if stats[i] == "—" else DefenseHud.HUD_PAPER
		value.add_theme_color_override("font_color", type_tint if i == StatusField.TYPE else tint)
	var has_selection := facility >= 0 or hero_selected or not enemy.is_empty() or not unit.is_empty() or group_size > 0
	bottom_hud.visible = has_selection
	if has_selection:
		update_portrait(portrait)
		update_rank_frame(tier, tower_id, rank_tint)


func update_rank_frame(tier: int, tower_id: int, tint: Color) -> void:
	if tier == displayed_rank and tower_id == displayed_tower_id:
		return
	displayed_rank = tier
	displayed_tower_id = tower_id
	var frame_tint := tint if tier > 0 else FRAME_NEUTRAL
	card_frame.border_color = frame_tint.darkened(0.18)
	card_frame.border_width_top = 2 if tier >= 2 else 1
	portrait_frame.border_color = frame_tint.lerp(LEGEND_GOLD, 0.46) if tier == 4 else frame_tint
	portrait_foil.set_shader_parameter(&"rank", tier)
	portrait_foil.set_shader_parameter(&"accent", tint)
	if is_instance_valid(foil_motion):
		foil_motion.kill()
	portrait_foil.set_shader_parameter(&"sweep", -1.0)
	if tier == 4:
		foil_motion = bottom_hud.create_tween().set_ignore_time_scale(true)
		foil_motion.tween_property(portrait_foil, "shader_parameter/sweep", 1.65, 0.7).from(-0.28)
