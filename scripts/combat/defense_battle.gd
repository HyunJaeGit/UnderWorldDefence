class_name DefenseBattle
extends Node3D

signal concluded(victory: bool)
signal changed
signal alert_requested(message: String, tint: Color)
signal tower_created(tile_index: int)
signal tower_sold(tile_index: int)
signal legend_created(tile_index: int, tower_kind: int)
signal construction_queued
signal first_tower_built(tile_index: int)
signal tower_merged(tile_index: int, partner_tile: int)
signal upgrade_purchased

const BUILD_COST = 100
const ROUND_REWARD = 200
const PREP_SECONDS := 10.0
const COLLECTION_MISSIONS: Array[Dictionary] = [
	{"rank": 0, "name": "노멀 다이소", "gold": 500, "diamonds": 0},
	{"rank": 1, "name": "레어 다이소", "gold": 700, "diamonds": 1},
	{"rank": 2, "name": "유니크 다이소", "gold": 900, "diamonds": 2},
	{"rank": 3, "name": "에픽 다이소", "gold": 1200, "diamonds": 3},
	{"rank": 4, "name": "레전드 다이소", "gold": 1600, "diamonds": 5},
]
const HERO_SPEED := 10.4
const HERO_BUILD_RANGE := 3.2
const MAX_TOWER_LEVEL := 4
const DIAMOND_PRICE := 100
const MELEE_SINGLE_UPGRADE_BONUSES: Array[float] = [8.0, 4.0, 5.0, 7.0, 10.0]
const MELEE_AREA_UPGRADE_BONUSES: Array[float] = [5.0, 3.0, 4.0, 5.0, 7.0]
const RANGED_SINGLE_UPGRADE_BONUSES: Array[float] = [6.0, 3.0, 4.0, 5.0, 8.0]
const RANGED_AREA_UPGRADE_BONUSES: Array[float] = [3.0, 2.0, 2.0, 3.0, 4.0]
const FINAL_WAVE = 40
const WAVE_SIZE := 40
const WaveHealth = preload("res://scripts/combat/wave_health.gd")
const BOUNTY_COOLDOWN = 300.0
const BOUNTY_ESCAPE_PENALTY = 9
const BOUNTY_GOLD_REWARDS := [500, 1200, 2500]
const BOUNTY_CONTRACTS := [
	{"title": "흑뿔 맹수", "hp": 150.0, "armor": 0.30, "speed": 2.15, "matched_damage": 0.8},
	{"title": "망령 집행관", "hp": 1600.0, "armor": 0.20, "speed": 3.25},
	{"title": "타락한 성물 수호자", "hp": 3000.0, "armor": 0.34, "speed": 3.0},
]
const BREAK_TIME = 10.0
const ATTACK_SPEED_UPGRADE_STEP := 0.10

var audio: DefenseAudio
var effects: DefenseEffects
var board: DefenseBoard
var collected_tower_types: Dictionary = {}
var cleared_rounds := 0
var bounty_defeats := 0
var collection_mission_claimed: Array[bool] = [false, false, false, false, false]
var towers: Array = []
var enemies: Array = []
var gold = 200
var lives = 20
var wave = 0
var wave_active := false
var bounty_cooldowns := [0.0, 0.0, 0.0]
var bounty_ready_notified := [true, true, true]
var spawn_left = 0
var spawn_timer = 0.0
var wave_timer := PREP_SECONDS
var game_over = false
var first_build_tutorial_active := true
var first_tower_tutorial_tile := 25
var hero_target = Vector3.ZERO
var pending_build_tile := -1
var diamonds := 0
var upgrades := [0, 0]
var attack_speed_upgrade := 0
var projectiles: Array[Dictionary] = []
# Radial XZ ranges in world units; the boxer reaches the upper lane from z=-4
# (3.0 units to the lane center) with a 0.5-unit movement/placement margin.
var rng = RandomNumberGenerator.new()
var tile_occupancy: Array[int] = []

func check_mission_rewards() -> void:
	for mission_index in range(COLLECTION_MISSIONS.size()):
		if collection_mission_claimed[mission_index]:
			continue
		var mission: Dictionary = COLLECTION_MISSIONS[mission_index]
		if not has_all_towers_of_rank(mission.rank):
			continue
		collection_mission_claimed[mission_index] = true
		gold += mission.gold
		diamonds += mission.diamonds
		alert_requested.emit("%s 미션 완료 · %d골드%s" % [
			mission.name, mission.gold,
			" · 다이아 %d" % mission.diamonds if mission.diamonds > 0 else ""
		], TowerCatalog.COLORS[mission.rank])
		audio.play_sound(&"coin")
	changed.emit()


func has_all_towers_of_rank(rank: int) -> bool:
	for kind in range(TowerCatalog.TOWERS.size()):
		var found := false
		for tower in towers:
			if tower != null and tower.kind == kind and tower.level == rank:
				found = true
				break
		if not found:
			return false
	return true


func accept_bounty(stage: int) -> void:
	if game_over or stage < 1 or stage > bounty_cooldowns.size() or bounty_cooldowns[stage - 1] > 0.0:
		return
	bounty_cooldowns[stage - 1] = BOUNTY_COOLDOWN
	bounty_ready_notified[stage - 1] = false
	spawn_enemy(stage)
	changed.emit()


func tower_move_error(source: int, destination: int) -> String:
	if source < 0 or source >= tile_occupancy.size() or tile_occupancy[source] < 0:
		return "이동할 타워를 선택하세요."
	if towers[tile_occupancy[source]].level >= MAX_TOWER_LEVEL:
		return "최종 등급 타워는 이동할 수 없습니다."
	if destination < 0 or destination >= tile_occupancy.size():
		return "발판 위에 놓으세요."
	var occupant: int = tile_occupancy[destination]
	if occupant >= 0 and towers[occupant].level >= MAX_TOWER_LEVEL:
		return "최종 등급 타워와는 교환할 수 없습니다."
	return ""


func relocate_tower(source: int, destination: int) -> bool:
	if game_over or source == destination:
		return false
	var error := tower_move_error(source, destination)
	if not error.is_empty():
		alert_requested.emit(error, Color("ffb192"))
		return false
	var current: int = tile_occupancy[source]
	var other: int = tile_occupancy[destination]
	tile_occupancy[source] = other
	tile_occupancy[destination] = current
	position_tower(towers[current], destination)
	if other >= 0:
		position_tower(towers[other], source)
	audio.play_sound(&"move")
	return true


func position_tower(tower: Dictionary, destination: int) -> void:
	tower.tile = destination
	tower.target = {}
	tower.follow_up = false
	effects.place_tower(tower, board.tile_positions[destination])


func remove_tower(tile_index: int) -> void:
	var tower_index: int = tile_occupancy[tile_index]
	var tower: Dictionary = towers[tower_index]
	tower.node.queue_free()
	tower.ring.queue_free()
	towers[tower_index] = null
	tile_occupancy[tile_index] = -1


func find_merge_partner(tower: Dictionary) -> int:
	var best := -1
	for index in range(tile_occupancy.size()):
		if index == tower.tile or tile_occupancy[index] < 0:
			continue
		var candidate: Dictionary = towers[tile_occupancy[index]]
		if candidate.kind != tower.kind or candidate.level != tower.level:
			continue
		var tile_position: Vector3 = board.tile_positions[index]
		if best < 0:
			best = index
			continue
		var previous: Vector3 = board.tile_positions[best]
		if tile_position.z < previous.z or (is_equal_approx(tile_position.z, previous.z) and tile_position.x < previous.x):
			best = index
	return best


func merge_tower(tile_index: int) -> void:
	var tower := tower_at(tile_index)
	if game_over or tower.is_empty() or tower.level >= MAX_TOWER_LEVEL:
		return
	var partner = find_merge_partner(tower)
	if partner < 0:
		return
	var material_position: Vector3 = board.tile_positions[partner]
	remove_tower(partner)
	tower.level += 1
	effects.apply_rank(tower)
	effects.play_rank_effect(tower, material_position)
	audio.play_sound(&"upgrade")
	tower_merged.emit(tile_index, partner)
	if tower.level == MAX_TOWER_LEVEL:
		legend_created.emit(tile_index, tower.kind)
	changed.emit()


func refund(tower: Dictionary) -> int:
	var construction_cost := BUILD_COST * (1 << int(tower.level))
	return floori(construction_cost * 0.5)


func sell_tower(tile_index: int) -> void:
	var tower := tower_at(tile_index)
	if game_over or tower.is_empty():
		return
	var amount = refund(tower)
	gold += amount
	effects.play_sale_effect(board.tile_positions[tile_index])
	audio.play_sound(&"coin")
	remove_tower(tile_index)
	tower_sold.emit(tile_index)
	changed.emit()


func buy_diamond() -> void:
	if game_over:
		return
	if gold < DIAMOND_PRICE:
		notify_resource_shortage("금화")
		return
	gold -= DIAMOND_PRICE
	diamonds += 1
	audio.play_sound(&"coin")
	changed.emit()


func upgrade_kind(kind: int) -> void:
	if game_over or kind < 0 or kind >= upgrades.size():
		return
	var cost: int = 2 + upgrades[kind]
	if diamonds < cost:
		notify_resource_shortage("다이아")
		return
	diamonds -= cost
	upgrades[kind] += 1
	audio.play_sound(&"upgrade")
	upgrade_purchased.emit()
	changed.emit()


func upgrade_attack_speed() -> void:
	if game_over:
		return
	var cost := 2 + attack_speed_upgrade
	if diamonds < cost:
		notify_resource_shortage("다이아")
		return
	diamonds -= cost
	attack_speed_upgrade += 1
	audio.play_sound(&"upgrade")
	upgrade_purchased.emit()
	changed.emit()


func tower_range(tower: Dictionary) -> float:
	return TowerCatalog.TOWERS[tower.kind].reach + tower.level * 0.3


func tower_damage(tower: Dictionary) -> float:
	return TowerCatalog.TOWERS[tower.kind].damage * pow(2.1, tower.level) + attack_upgrade_bonus(tower.kind)


func tower_attack_cooldown(tower_kind: int) -> float:
	return TowerCatalog.TOWERS[tower_kind].cooldown / (1.0 + attack_speed_upgrade * ATTACK_SPEED_UPGRADE_STEP)


func attack_upgrade_bonus(tower_kind: int) -> float:
	var category := attack_upgrade_category(TowerCatalog.TOWERS[tower_kind].attack_type)
	var attack_type: int = TowerCatalog.TOWERS[tower_kind].attack_type
	var bonuses := attack_upgrade_bonuses_for(attack_type)
	var bonus := 0.0
	var upgrade_count: int = upgrades[category]
	for step in range(mini(upgrade_count, bonuses.size())):
		bonus += bonuses[step]
	bonus += maxi(0, upgrade_count - bonuses.size()) * bonuses.back()
	return bonus


func attack_upgrade_bonuses_for(attack_type: int) -> Array[float]:
	match attack_type:
		TowerCatalog.AttackType.MELEE_SINGLE:
			return MELEE_SINGLE_UPGRADE_BONUSES
		TowerCatalog.AttackType.MELEE_AREA:
			return MELEE_AREA_UPGRADE_BONUSES
		TowerCatalog.AttackType.RANGED_SINGLE:
			return RANGED_SINGLE_UPGRADE_BONUSES
		_:
			return RANGED_AREA_UPGRADE_BONUSES


func attack_upgrade_category(attack_type: int) -> int:
	return 0 if attack_type == TowerCatalog.AttackType.MELEE_SINGLE or attack_type == TowerCatalog.AttackType.MELEE_AREA else 1


func next_attack_upgrade_bonus(kind: int, area_attack := false) -> float:
	if kind < 0 or kind >= upgrades.size():
		return 0.0
	var attack_type := TowerCatalog.AttackType.MELEE_SINGLE if kind == 0 else TowerCatalog.AttackType.RANGED_SINGLE
	if area_attack:
		attack_type = TowerCatalog.AttackType.MELEE_AREA if kind == 0 else TowerCatalog.AttackType.RANGED_AREA
	var bonuses := attack_upgrade_bonuses_for(attack_type)
	return bonuses[mini(upgrades[kind], bonuses.size() - 1)]


func hero_can_build_at(tile_position: Vector3) -> bool:
	var offset = tile_position - board.hero.position
	return Vector2(offset.x, offset.z).length_squared() <= HERO_BUILD_RANGE * HERO_BUILD_RANGE


func request_tower(tile_index: int) -> void:
	if game_over:
		return
	if tile_index < 0 or tile_index >= tile_occupancy.size() or tile_occupancy[tile_index] >= 0:
		return
	if gold < BUILD_COST:
		notify_resource_shortage("금화")
		return
	var target: Vector3 = board.tile_positions[tile_index]
	if hero_can_build_at(target):
		if pending_build_tile >= 0:
			hero_target = board.hero.position
		pending_build_tile = -1
		build_tower_at(tile_index)
		return
	if pending_build_tile == tile_index:
		return
	pending_build_tile = tile_index
	hero_target = target
	construction_queued.emit()
	changed.emit()


func update_pending_build() -> void:
	if pending_build_tile < 0:
		return
	var index := pending_build_tile
	if tile_occupancy[index] >= 0:
		pending_build_tile = -1
		hero_target = board.hero.position
		alert_requested.emit("이미 타워가 있는 발판입니다.", Color("efe5d1"))
		return
	if not hero_can_build_at(board.tile_positions[index]):
		return
	pending_build_tile = -1
	hero_target = board.hero.position
	if gold < BUILD_COST:
		notify_resource_shortage("금화")
		return
	build_tower_at(index)


func build_tower_at(index: int) -> void:
	gold -= BUILD_COST
	var kind = rng.randi_range(0, TowerCatalog.TOWERS.size() - 1)
	var appearance := effects.create_tower_visual(kind, board.tile_positions[index])
	var tower = {"node":appearance.node, "ring":appearance.ring, "kind":kind, "level":0, "cooldown":0.0, "tile":index,
		"animator":appearance.animator, "target":{}, "windup":0.0, "follow_up":false}
	tile_occupancy[index] = towers.size()
	towers.append(tower)
	if first_build_tutorial_active:
		first_build_tutorial_active = false
		first_tower_built.emit(index)
	audio.play_sound(&"deploy")
	check_mission_rewards()
	tower_created.emit(index)
	changed.emit()


func is_boss_wave(round_number: int) -> bool:
	return round_number > 0 and round_number % 10 == 0


func wave_enemy_count(round_number: int) -> int:
	if is_boss_wave(round_number):
		return 1
	return WAVE_SIZE


func start_wave(play_time_seconds := 0.0) -> void:
	if game_over or wave_active or wave >= FINAL_WAVE or (wave == 0 and play_time_seconds < PREP_SECONDS):
		return
	wave += 1
	wave_active = true
	spawn_left = wave_enemy_count(wave)
	spawn_timer = 0.0 if wave == 1 else 1.0
	alert_requested.emit("%d 라운드 시작" % wave, Color("efe5d1"))
	changed.emit()


func advance_round(delta: float, play_time_seconds: float) -> void:
	if wave == 0:
		start_wave(play_time_seconds)
		if not wave_active:
			return
	elif not wave_active:
		wave_timer = maxf(0.0, wave_timer - delta)
		if wave_timer <= 0.0:
			start_wave()
		return
	spawn_timer -= delta
	while spawn_left > 0 and spawn_timer <= 0.0:
		spawn_enemy()
		spawn_left -= 1
		spawn_timer += maxf(0.55, 0.94 - wave * 0.009)


func remaining_wave_enemies() -> int:
	var remaining = spawn_left
	for enemy in enemies:
		if enemy.bounty == 0:
			remaining += 1
	return remaining


func finish_wave_if_ready() -> void:
	if not wave_active or remaining_wave_enemies() > 0:
		return
	wave_active = false
	gold += ROUND_REWARD
	cleared_rounds += 1
	check_mission_rewards()
	audio.play_sound(&"coin")
	if wave == FINAL_WAVE:
		conclude(true)
	else:
		wave_timer = BREAK_TIME
		alert_requested.emit("%d 라운드 종료 · +%d 골드" % [wave, ROUND_REWARD], Color("efe5d1"))


func wave_family(round_number: int) -> int:
	if is_boss_wave(round_number):
		return (roundi(round_number / 10.0) - 1) % TowerCatalog.ENEMY_TYPES.size()
	return posmod(round_number - 1, TowerCatalog.ENEMY_TYPES.size())


func spawn_enemy(bounty: int = 0) -> void:
	var node = Node3D.new()
	node.position = DefenseBoard.PATH[0] + Vector3(0,0.7,0)
	var boss = bounty == 0 and is_boss_wave(wave)
	var family = wave_family(wave)
	if not boss and wave >= 8 and spawn_left % 4 == 0:
		family = (family + 1 + floori(spawn_left / 4.0) % 2) % TowerCatalog.ENEMY_TYPES.size()
	if bounty > 0:
		family = bounty - 1
	var body = effects.build_enemy_body(node, family, boss, bounty)
	body.scale *= 1.15
	add_child(node)
	var hp := WaveHealth.normal(wave, family)
	var armor: float = [0.0, 0.0, 0.24][family] * minf(1.5, 0.65 + wave * 0.023)
	var speed: float = (2.9 + wave * 0.042) * [0.95, 1.45, 1.0][family]
	if boss:
		var tier = wave / 10.0
		hp = WaveHealth.round_boss(wave, family)
		armor = minf(0.65, 0.11 + tier * 0.11 + (0.07 if family == TowerCatalog.EnemyFamily.DIVINE else 0.0))
		speed = 1.90 + tier * 0.49 + (0.25 if family == TowerCatalog.EnemyFamily.HUMAN else 0.0)
		body.scale *= 2.0 + tier * 0.22
	if bounty > 0:
		var contract: Dictionary = BOUNTY_CONTRACTS[bounty - 1]
		hp = WaveHealth.bounty_boss(contract.hp)
		armor = contract.armor
		speed = contract.speed
		body.scale *= 1.25 + bounty * 0.15
	effects.add_contact_shadow(node, Vector2(1.4, 1.10) * body.scale.x, -0.67)
	enemies.append({"node":node,"body":body,"rest_scale":body.scale,"boss":boss,"hp":hp,"max_hp":hp,"bounty":bounty,"family":family,"speed":speed,"armor":armor,"segment":0,"progress":0.0})


func move_hero(delta: float) -> void:
	var position_now = board.hero.position
	var direction = hero_target - position_now
	direction.y = 0
	var distance = direction.length()
	if distance > 0.025:
		position_now += direction.normalized() * minf(delta * HERO_SPEED, distance)
		board.hero.rotation.y = atan2(direction.x, direction.z)
		board.play_hero("run_W_loop")
	else:
		board.play_hero("idle_loop")
	var surface := board.hero_surface_height(position_now, not tower_at(board.pick_tile_at(position_now)).is_empty())
	position_now.y = maxf(surface, move_toward(position_now.y, surface, delta * 3.0))
	board.hero.position = position_now
	board.hero_shadow.position.y = (surface - position_now.y + 0.014) / board.hero.scale.y


func update_tower_attack(tower: Dictionary, delta: float) -> void:
	var kind: int = tower.kind
	var definition := TowerCatalog.TOWERS[kind]
	tower.cooldown -= delta
	if not tower.target.is_empty():
		tower.windup -= delta
		if tower.windup > 0.0:
			return
		var target: Dictionary = tower.target
		if enemies.has(target):
			if definition.attack_type == TowerCatalog.AttackType.MELEE_SINGLE:
				var tint := (Color("efa65d") if tower.follow_up else Color("7ed8bb")) if kind == TowerCatalog.BOXING_TOWER else Color("c1d591")
				var radius := (0.86 if tower.follow_up else 0.43) if kind == TowerCatalog.BOXING_TOWER else 0.60
				effects.impact_ring(target.node.position, tint, radius)
				var damage := tower_damage(tower)
				if kind == TowerCatalog.BOXING_TOWER:
					damage *= 0.65 if tower.follow_up else 0.35
					effects.play_boxing_streak(tower, target.node.position, tint)
					hit(target, damage, kind, &"cross" if tower.follow_up else &"jab")
				else:
					hit(target, damage, kind)
			else:
				fire_projectile(tower, target)
		if kind == TowerCatalog.BOXING_TOWER and not tower.follow_up and enemies.has(target):
			tower.follow_up = true
			tower.windup += TowerCatalog.BOXING_FOLLOW_UP
			return
		tower.target = {}
		tower.follow_up = false
	if tower.cooldown > 0.0:
		return
	var next_target = find_tower_target(tower)
	if next_target == null:
		return
	tower.cooldown = tower_attack_cooldown(kind)
	tower.target = next_target
	tower.windup = definition.windup
	if definition.swipe_sound:
		audio.play_sound(&"swipe")
	effects.play_tower_attack(tower, next_target.node.position, definition.animation)


func find_tower_target(tower: Dictionary) -> Variant:
	var target = null
	var position_2d = Vector2(tower.node.position.x, tower.node.position.z)
	var reach: float = tower_range(tower)
	var reach_squared: float = reach * reach
	for enemy in enemies:
		var enemy_position = Vector2(enemy.node.position.x, enemy.node.position.z)
		# All tower kinds can target any direction; only radial XZ distance limits reach.
		if position_2d.distance_squared_to(enemy_position) > reach_squared:
			continue
		if target == null or enemy.family < target.family or (enemy.family == target.family and enemy.progress > target.progress):
			target = enemy
	return target


func hit(enemy: Dictionary, damage: float, tower_kind: int, cue: StringName = &"impact") -> void:
	var attack_category: int = TowerCatalog.TOWERS[tower_kind].attack_type
	var matchup := 1.0
	if attack_category == enemy.family:
		matchup = 0.5
		if enemy.bounty > 0:
			matchup = BOUNTY_CONTRACTS[enemy.bounty - 1].get("matched_damage", matchup)
	enemy.hp -= damage * (1.0 - enemy.armor) * matchup
	effects.play_hit_feedback(enemy)
	audio.play_sound(cue)
	if enemy.hp <= 0 and enemies.has(enemy):
		enemy.defeat_position = enemy.node.position
		effects.play_enemy_defeat(enemy)
		enemy.node.queue_free()
		enemies.erase(enemy)
		audio.play_sound(&"defeat_enemy")
		if enemy.bounty > 0:
			bounty_defeats += 1
			var reward: int = BOUNTY_GOLD_REWARDS[enemy.bounty - 1]
			gold += reward
			alert_requested.emit("현상금 보스 처치 · +%d 골드" % reward, Color("ffe0a1"))
			audio.play_sound(&"coin")
			check_mission_rewards()


func shatter_units() -> void:
	effects.shatter_defenders(board.hero, towers)
	for enemy in enemies:
		effects.shatter_enemy(enemy)
		enemy.node.queue_free()
	enemies.clear()
	clear_projectiles()


func fire_projectile(tower: Dictionary, enemy: Dictionary) -> void:
	var kind: int = tower.kind
	var profile: Dictionary = TowerCatalog.PROJECTILES[kind]
	var color: Color = TowerCatalog.COLORS[tower.level] if kind != 2 and tower.level > 0 else profile.color
	var aim: Vector3 = enemy.node.position - tower.node.position
	aim.y = 0.0
	var origin: Vector3 = tower.node.position + Vector3.UP * (DefenseBoard.TOWER_MODEL_HEIGHT * tower.node.scale.y * 0.55)
	var visual := effects.create_projectile_visual(profile, origin, aim, color)
	projectiles.append({"node": visual.node, "wakes": visual.wakes, "enemy": enemy, "damage": tower_damage(tower), "kind": kind, "color": color, "phase": rng.randf_range(0.0, TAU)})


func move_projectiles(delta: float) -> void:
	for index in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[index]
		var target: Dictionary = shot.enemy
		var profile: Dictionary = TowerCatalog.PROJECTILES[shot.kind]
		var grounded: bool = profile.get("grounded", false)
		var attack_type: int = TowerCatalog.TOWERS[shot.kind].attack_type
		var area_attack: bool = attack_type == TowerCatalog.AttackType.MELEE_AREA or attack_type == TowerCatalog.AttackType.RANGED_AREA
		var destination: Vector3
		if enemies.has(target):
			destination = target.node.position
		elif area_attack and target.has("defeat_position"):
			destination = target.defeat_position
		else:
			remove_projectile(index)
			continue

		if grounded:
			destination.y = DefenseBoard.PAD_TOP + 0.07
		var step: float = delta * profile.speed
		if shot.node.position.distance_to(destination) > step:
			effects.animate_projectile(shot, destination, step, delta, grounded)
			continue
		var impact_radius: float = profile.impact_radius
		if area_attack:
			effects.impact_ring(destination, shot.color, impact_radius, 0.34, DefenseBoard.PAD_TOP + 0.02)
			for nearby in enemies.duplicate():
				var offset: Vector3 = nearby.node.position - destination
				if Vector2(offset.x, offset.z).length_squared() <= impact_radius * impact_radius:
					hit(nearby, shot.damage, shot.kind)
		else:
			effects.impact_ring(destination, shot.color, impact_radius)
			hit(target, shot.damage, shot.kind)
		remove_projectile(index)


func remove_projectile(index: int) -> void:
	var shot: Dictionary = projectiles[index]
	for mote in shot.wakes:
		mote.queue_free()
	shot.node.queue_free()
	projectiles.remove_at(index)


func advance_battle(delta: float, play_time_seconds: float) -> void:
	move_hero(delta)
	update_pending_build()
	for tier in range(bounty_cooldowns.size()):
		var was_cooling_down: bool = bounty_cooldowns[tier] > 0.0
		bounty_cooldowns[tier] = maxf(0.0, bounty_cooldowns[tier] - delta)
		if was_cooling_down and bounty_cooldowns[tier] <= 0.0 and not bounty_ready_notified[tier]:
			bounty_ready_notified[tier] = true
			alert_requested.emit("현상금 보스 도전 가능", Color("ffe0a1"))
			audio.play_sound(&"bounty_ready")
	advance_round(delta, play_time_seconds)
	if game_over:
		return
	for enemy in enemies.duplicate():
		if not is_instance_valid(enemy.node): continue

		var target: Vector3 = DefenseBoard.PATH[enemy.segment+1] + Vector3(0,0.7,0)
		var direction: Vector3 = target - enemy.node.position
		effects.animate_enemy(enemy, direction, delta)
		var step = enemy.speed * delta
		enemy.progress += minf(step, direction.length())
		if direction.length() <= step:
			enemy.node.position = target
			enemy.segment += 1
			if enemy.segment >= DefenseBoard.PATH.size()-1:
				enemy.node.queue_free()
				enemies.erase(enemy)
				var penalty := 1
				if enemy.bounty > 0:
					penalty = BOUNTY_ESCAPE_PENALTY
				elif enemy.boss:
					penalty = lives if wave == FINAL_WAVE else 5
				lives = maxi(0, lives - penalty)
				if enemy.bounty > 0 or enemy.boss:
					alert_requested.emit(("현상금 보스 도주" if enemy.bounty > 0 else "보스 도주") + " · 라이프 −%d" % penalty, Color("ffab9d"))
				if lives <= 0:
					effects.shatter_enemy(enemy)
					conclude(false)
					return
		else: enemy.node.position += direction.normalized() * step
	for tower in towers:
		if tower != null:
			update_tower_attack(tower, delta)
	move_projectiles(delta)
	finish_wave_if_ready()


func clear_projectiles() -> void:
	for index in range(projectiles.size() - 1, -1, -1):
		remove_projectile(index)


func conclude(victory: bool) -> void:
	game_over = true
	pending_build_tile = -1
	concluded.emit(victory)


func notify_resource_shortage(resource: String) -> void:
	alert_requested.emit("%s 부족" % resource, Color("ffab9d"))


func tower_at(tile_index: int) -> Dictionary:
	if tile_index < 0 or tile_index >= tile_occupancy.size() or tile_occupancy[tile_index] < 0:
		return {}
	return towers[tile_occupancy[tile_index]]


func initialize_board() -> void:
	tile_occupancy.resize(board.tile_positions.size())
	tile_occupancy.fill(-1)
	hero_target = board.hero.position
