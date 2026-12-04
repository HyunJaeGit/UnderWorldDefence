class_name DefenseEffects
extends Node3D

const CONTACT_SHADOW := preload("res://scripts/render/contact_shadow.gdshader")
var contact_material: ShaderMaterial

func add_contact_shadow(actor: Node3D, footprint: Vector2, local_height: float) -> MeshInstance3D:
	if contact_material == null:
		contact_material = ShaderMaterial.new()
		contact_material.shader = CONTACT_SHADOW
	var plane := QuadMesh.new()
	plane.size = footprint
	var shadow := MeshInstance3D.new()
	shadow.name = "ContactShadow"
	shadow.mesh = plane
	shadow.material_override = contact_material
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.rotation.x = -PI * 0.5
	shadow.position.y = local_height
	actor.add_child(shadow)
	return shadow

const ENEMY_MODELS = [
	preload("res://assets/combat_enemies/enemy_animal.glb"),
	preload("res://assets/combat_enemies/enemy_human.glb"),
	preload("res://assets/combat_enemies/enemy_divine.glb"),
]

var board: DefenseBoard
var effect_rng := RandomNumberGenerator.new()

func apply_rank(tower: Dictionary) -> void:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = TowerCatalog.COLORS[tower.level]
	mat.emission_enabled = true
	mat.emission = TowerCatalog.COLORS[tower.level]
	mat.emission_energy_multiplier = 0.20
	tower.ring.material_override = mat
	tower.node.scale = Vector3.ONE * (DefenseBoard.TOWER_BASE_SCALE + tower.level * 0.08)


func play_boxing_streak(tower: Dictionary, target: Vector3, tint: Color) -> void:
	var toward: Vector3 = (target - tower.node.position).normalized()
	var streak := BoxMesh.new()
	streak.size = Vector3(0.08, 0.08, 0.62) if tower.follow_up else Vector3(0.045, 0.045, 0.38)
	var flash := effect_mesh(self, streak, tint)
	flash.position = target - toward * (streak.size.z * 0.52)
	flash.look_at(target)
	var fade := create_tween().bind_node(flash)
	fade.tween_property(flash, "scale", Vector3(0.05, 0.05, 0.6), 0.13)
	fade.tween_callback(flash.queue_free)


func play_hit_feedback(enemy: Dictionary) -> void:
	var body: Node3D = enemy.body
	if enemy.has("hit_motion"):
		enemy.hit_motion.kill()
	if not enemy.has("hit_original_overlays"):
		var original_overlays: Array[Dictionary] = []
		for mesh_node in body.find_children("*", "GeometryInstance3D", true, false):
			var mesh := mesh_node as GeometryInstance3D
			original_overlays.append({"mesh": mesh, "material": mesh.material_overlay})
		enemy.hit_original_overlays = original_overlays
	var flash_material := StandardMaterial3D.new()
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_material.albedo_color = Color("fff0df", 0.62)
	flash_material.emission_enabled = true
	flash_material.emission = Color("ff9a66")
	flash_material.emission_energy_multiplier = 0.6
	for saved_overlay in enemy.hit_original_overlays:
		var mesh: GeometryInstance3D = saved_overlay.mesh
		if is_instance_valid(mesh):
			mesh.material_overlay = flash_material
	var flash_motion := create_tween().bind_node(body)
	enemy.hit_motion = flash_motion
	flash_motion.tween_property(flash_material, "albedo_color:a", 0.0, 0.13).set_ease(Tween.EASE_OUT)
	flash_motion.tween_callback(func() -> void:
		for saved_overlay in enemy.hit_original_overlays:
			var mesh: GeometryInstance3D = saved_overlay.mesh
			if is_instance_valid(mesh):
				mesh.material_overlay = saved_overlay.material
		enemy.erase("hit_motion")
	)
	var burst := Node3D.new()
	burst.name = "EnemyHitBurst"
	burst.position = body.global_position + Vector3.UP * 0.82
	add_child(burst)
	var core := effect_mesh(burst, SphereMesh.new(), Color("fff0df"))
	core.scale = Vector3.ONE * 0.12
	var core_material := core.material_override as StandardMaterial3D
	core_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_material.emission_energy_multiplier = 1.1
	var burst_motion := create_tween().bind_node(burst).set_parallel()
	burst_motion.tween_property(core, "scale", Vector3.ONE * 0.38, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	burst_motion.tween_property(core_material, "albedo_color:a", 0.0, 0.14)
	var shard_mesh := BoxMesh.new()
	shard_mesh.size = Vector3(0.055, 0.055, 0.16)
	var shard_tint: Color = TowerCatalog.FAMILY_COLORS[enemy.family].lightened(0.35)
	for index in range(3):
		var angle := TAU * index / 3.0 + effect_rng.randf_range(-0.3, 0.3)
		var direction := Vector3(cos(angle), effect_rng.randf_range(0.2, 0.8), sin(angle)).normalized()
		var shard := effect_mesh(burst, shard_mesh, shard_tint)
		var shard_material := shard.material_override as StandardMaterial3D
		shard_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shard.position = direction * 0.08
		shard.look_at(shard.position + direction, Vector3.UP)
		burst_motion.tween_property(shard, "position", direction * effect_rng.randf_range(0.34, 0.52), 0.19).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		burst_motion.tween_property(shard, "scale", Vector3.ZERO, 0.18).set_ease(Tween.EASE_IN)
		burst_motion.tween_property(shard_material, "albedo_color:a", 0.0, 0.18)
	burst_motion.chain().tween_callback(burst.queue_free)


func play_enemy_defeat(enemy: Dictionary) -> void:
	var position: Vector3 = enemy.defeat_position + Vector3.UP * 0.36
	var tint: Color = TowerCatalog.FAMILY_COLORS[enemy.family]
	impact_ring(position, tint, 0.92, 0.3, 0.13)
	var burst := Node3D.new()
	burst.name = "EnemyDefeat"
	burst.position = position
	add_child(burst)
	var glow := effect_mesh(burst, SphereMesh.new(), tint.lightened(0.35))
	glow.scale = Vector3(0.2, 0.26, 0.2)
	var tween := create_tween().bind_node(burst).set_parallel()
	tween.tween_property(glow, "scale", Vector3(0.72, 0.84, 0.72), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var glow_material := glow.material_override as StandardMaterial3D
	glow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tween.tween_property(glow_material, "albedo_color:a", 0.0, 0.26)
	for index in range(6):
		var angle := TAU * index / 6.0 + effect_rng.randf_range(-0.12, 0.12)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var mote := effect_mesh(burst, SphereMesh.new(), tint.lightened(0.42))
		mote.scale = Vector3.ONE * 0.12
		var destination := direction * effect_rng.randf_range(0.65, 1.05) + Vector3.UP * effect_rng.randf_range(0.62, 1.15)
		tween.tween_property(mote, "position", destination, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(mote, "scale", Vector3.ZERO, 0.28).set_delay(0.14)
	tween.chain().tween_callback(burst.queue_free)


func effect_mesh(parent: Node3D, mesh: Mesh, tint: Color) -> MeshInstance3D:
	var part = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = board.make_material(tint, true)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func build_enemy_body(enemy: Node3D, family: int, boss: bool = false, bounty: int = 0) -> Node3D:
	var body: Node3D = ENEMY_MODELS[family].instantiate()
	body.name = ["동물계_뿔짐승", "인간계_망자병사", "신계_성물정령"][family]
	enemy.add_child(body)
	if boss:
		add_enemy_rank_crown(body, Color("ffc65a"), 0.62, 0.92)
	if bounty > 0:
		var bounty_color: Color = [Color("ff9c53"), Color("f178d8"), Color("8fe9ff")][bounty - 1]
		add_enemy_rank_crown(body, bounty_color, 0.83 + bounty * 0.08, 1.12 + bounty * 0.08)
		var star := effect_mesh(body, make_star_mesh(0.25, 0.12, 5), bounty_color)
		star.position = Vector3(0, 0.92 + bounty * 0.08, 0)
		star.rotation_degrees.x = 90.0
	return body


func add_enemy_rank_crown(body: Node3D, tint: Color, radius: float, height: float) -> void:
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = radius * 0.88
	ring_mesh.outer_radius = radius
	var ring := effect_mesh(body, ring_mesh, tint)
	ring.position.y = -0.39
	ring.rotation_degrees.x = 90.0
	var halo_mesh := TorusMesh.new()
	halo_mesh.inner_radius = radius * 0.50
	halo_mesh.outer_radius = radius * 0.58
	var halo := effect_mesh(body, halo_mesh, tint.lightened(0.3))
	halo.rotation_degrees.x = 90.0
	halo.position.y = height
	for side in [-1.0, 1.0]:
		var spike := CylinderMesh.new()
		spike.top_radius = 0.015
		spike.bottom_radius = 0.105
		spike.height = 0.30
		var horn := effect_mesh(body, spike, tint)
		horn.position = Vector3(side * radius * 0.68, height - 0.11, 0)
		horn.rotation_degrees.z = -side * 30.0


func make_star_mesh(outer_radius: float, inner_radius: float, points: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for index in range(points * 2):
		var angle := -PI * 0.5 + PI * index / points
		var radius := outer_radius if index % 2 == 0 else inner_radius
		vertices.append(Vector3(cos(angle) * radius, sin(angle) * radius, 0.0))
	for index in range(vertices.size()):
		indices.append(0)
		indices.append(index)
		indices.append((index + 1) % vertices.size())
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func play_sale_effect(position: Vector3) -> void:
	var tint = Color("ffd087")
	impact_ring(position, tint, 0.95)
	var spark_mesh = BoxMesh.new()
	spark_mesh.size = Vector3(0.1, 0.1, 0.1)
	for index in range(8):
		var angle = TAU * index / 8.0
		var direction = Vector3(cos(angle), 0, sin(angle))
		var spark = effect_mesh(self, spark_mesh, tint)
		spark.position = position + Vector3(0, 0.42, 0)
		spark.rotation.y = angle
		var path = create_tween().bind_node(spark)
		path.tween_property(spark, "position", position + direction * 0.58 + Vector3(0, 0.74, 0), 0.10).set_ease(Tween.EASE_OUT)
		path.tween_property(spark, "position", position + direction * 0.98 + Vector3(0, 0.16, 0), 0.18)
		path.parallel().tween_property(spark, "scale", Vector3.ONE * 0.05, 0.18)
		path.tween_callback(spark.queue_free)


func play_rank_effect(tower: Dictionary, material_position: Vector3) -> void:
	var model: Node3D = tower.node
	var tint: Color = TowerCatalog.COLORS[tower.level]
	var rank_scale = Vector3.ONE * (DefenseBoard.TOWER_BASE_SCALE + tower.level * 0.08)
	if tower.has("rank_motion"):
		tower.rank_motion.kill()
	var motion = create_tween().bind_node(model)
	tower.rank_motion = motion
	var center: Vector3 = tower.node.position
	model.position = center
	motion.tween_property(model, "position:y", center.y + 0.28, 0.14).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_property(model, "scale", rank_scale * 1.15, 0.14)
	motion.tween_property(model, "position:y", center.y, 0.18).set_ease(Tween.EASE_IN)
	motion.parallel().tween_property(model, "scale", rank_scale, 0.18)
	var essence_mesh = SphereMesh.new()
	essence_mesh.radius = 0.15
	essence_mesh.height = 0.30
	var essence = effect_mesh(self, essence_mesh, tint)
	essence.position = material_position + Vector3(0, 0.46, 0)
	var travel = create_tween().bind_node(essence)
	travel.tween_property(essence, "position", center + Vector3(0, 0.7, 0), 0.21).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	travel.tween_callback(impact_ring.bind(center, tint, 1.28))
	travel.tween_callback(essence.queue_free)


func shatter_at(position: Vector3, tint: Color) -> void:
	impact_ring(position, tint, 0.82)
	var burst := Node3D.new()
	add_child(burst)
	burst.position = position
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.13, 0.21, 0.13)
	var motion := create_tween().bind_node(burst).set_parallel()
	for i in range(5):
		var shard := effect_mesh(burst, mesh, tint)
		var angle := TAU * i / 5.0 + effect_rng.randf_range(-0.2, 0.2)
		var destination := Vector3(cos(angle), effect_rng.randf_range(0.3, 0.85), sin(angle)) * effect_rng.randf_range(0.75, 1.55)
		motion.tween_property(shard, "position", destination, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motion.tween_property(shard, "scale", Vector3.ZERO, 0.38).set_delay(0.16)
		motion.tween_property(shard, "rotation", Vector3(1.8, angle, 2.2), 0.52)
	motion.chain().tween_callback(burst.queue_free)


func impact_ring(world_position: Vector3, color: Color, radius: float, duration := 0.22, height := 0.19) -> void:
	var mesh = TorusMesh.new()
	mesh.inner_radius = 0.90
	mesh.outer_radius = 1.0
	var ring = effect_mesh(self, mesh, color)
	ring.position = Vector3(world_position.x, height, world_position.z)
	ring.scale = Vector3.ONE * 0.12
	var material = ring.material_override as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tween = create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(radius, 0.1, radius), duration)
	tween.tween_property(material, "albedo_color:a", 0.0, duration)
	tween.chain().tween_callback(ring.queue_free)


func play_legend_reveal(tile_position: Vector3, tint: Color) -> void:
	var burst := Node3D.new()
	burst.name = "LegendReveal"
	burst.position = tile_position + Vector3.UP * DefenseBoard.PAD_RING_Y
	add_child(burst)
	var motion := create_tween().bind_node(burst).set_parallel().set_ignore_time_scale(true)
	for index in range(2):
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.92
		mesh.outer_radius = 1.0
		var ring := effect_mesh(burst, mesh, tint.lightened(0.25 * index))
		ring.scale = Vector3(0.36, 0.05, 0.36)
		var material := ring.material_override as StandardMaterial3D
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var delay := 0.16 * index
		ring.hide()
		motion.tween_callback(ring.show).set_delay(delay)
		motion.tween_property(ring, "scale", Vector3(1.42, 0.05, 1.42), 0.66).set_delay(delay)
		motion.tween_property(material, "albedo_color:a", 0.0, 0.66).set_delay(delay)
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.09, 0.23, 0.09)
	for index in range(8):
		var angle := TAU * index / 8.0
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var spark := effect_mesh(burst, spark_mesh, tint.lightened(0.35))
		spark.position = direction * 0.54 + Vector3.UP * 0.12
		spark.rotation.z = 0.38
		var destination := direction * 1.15 + Vector3.UP * (1.55 + 0.18 * (index % 3))
		motion.tween_property(spark, "position", destination, 0.82).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		motion.tween_property(spark, "scale", Vector3.ZERO, 0.55).set_delay(0.27)
	motion.chain().tween_callback(burst.queue_free)


func find_animation(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer: return node
	for child in node.get_children():
		var found = find_animation(child)
		if found: return found
	return null


func create_tower_visual(kind: int, tile_position: Vector3) -> Dictionary:
	var model := Node3D.new()
	var visual_pivot := Node3D.new()
	visual_pivot.name = "VisualPivot"
	model.add_child(visual_pivot)
	var visual: Node3D = TowerCatalog.TOWERS[kind].model.instantiate()
	visual_pivot.add_child(visual)
	add_child(model)
	var bounds := model_bounds(visual)
	var visual_scale := DefenseBoard.TOWER_MODEL_HEIGHT / maxf(bounds.size.y, 0.01)
	visual.scale = Vector3.ONE * visual_scale
	visual.position.y = -bounds.position.y * visual_scale
	model.position = tile_position + Vector3.UP * DefenseBoard.PAD_TOP
	model.scale = Vector3.ONE * DefenseBoard.TOWER_BASE_SCALE
	var rank_mesh := TorusMesh.new()
	rank_mesh.inner_radius = 0.58
	rank_mesh.outer_radius = 0.64
	var ring := effect_mesh(self, rank_mesh, Color("688581"))
	ring.position = tile_position + Vector3.UP * DefenseBoard.PAD_RING_Y
	ring.scale.y = 0.18
	add_contact_shadow(ring, Vector2(1.85, 1.55), -0.05)
	var animator := find_animation(model)
	if animator and animator.has_animation(&"idle"):
		animator.get_animation(&"idle").loop_mode = Animation.LOOP_LINEAR
		animator.play(&"idle")
	return {"node": model, "ring": ring, "animator": animator}


func create_projectile_visual(profile: Dictionary, origin: Vector3, aim: Vector3, color: Color) -> Dictionary:
	var node: Node3D = profile.scene.instantiate()
	node.position = origin + aim.normalized() * 0.62
	if profile.get("grounded", false):
		node.position.y = DefenseBoard.PAD_TOP + 0.07
	var model_scale: float = profile.scale
	node.scale = Vector3.ONE * model_scale
	node.rotation.y = atan2(-aim.normalized().z, aim.normalized().x)
	add_child(node)
	var wakes: Array[MeshInstance3D] = []
	for trail_index in range(3):
		var mote_mesh := SphereMesh.new()
		mote_mesh.radius = profile.trail_radius * model_scale * (1.0 - trail_index * 0.22)
		mote_mesh.height = mote_mesh.radius * 2.0
		var mote := effect_mesh(self, mote_mesh, color.lightened(0.22))
		mote.position = node.position
		mote.scale = Vector3.ZERO
		wakes.append(mote)
	return {"node": node, "wakes": wakes}


func animate_projectile(shot: Dictionary, destination: Vector3, step: float, delta: float, grounded: bool) -> void:
	var previous_position: Vector3 = shot.node.position
	shot.node.position = shot.node.position.move_toward(destination, step)
	var direction := (destination - previous_position).normalized()
	shot.node.rotation.y = atan2(-direction.z, direction.x)
	if not grounded:
		shot.node.rotation.x += delta * 3.8
		shot.node.rotation.z = sin(Time.get_ticks_msec() * 0.018 + shot.phase) * 0.10
	for trail_index in range(shot.wakes.size()):
		var mote: MeshInstance3D = shot.wakes[trail_index]
		var tail_position: Vector3 = shot.node.position - direction * (0.31 + trail_index * 0.23) + Vector3.UP * (0.04 + trail_index * 0.025)
		mote.position = mote.position.lerp(tail_position, minf(1.0, delta * 18.0))
		var pulse := 0.78 + sin(Time.get_ticks_msec() * 0.025 + shot.phase + trail_index) * 0.18
		mote.scale = Vector3.ONE * pulse * (1.0 - trail_index * 0.16)


func animate_enemy(enemy: Dictionary, direction: Vector3, delta: float) -> void:
	if enemy.family == TowerCatalog.EnemyFamily.DIVINE:
		enemy.body.position.y = sin(Time.get_ticks_msec() * 0.004 + enemy.progress) * 0.09
		enemy.body.rotation.y += delta * 0.42
	enemy.node.rotation.y = atan2(direction.x, direction.z)


static func model_bounds(model: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance = mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var mesh_bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
		bounds = mesh_bounds if first else bounds.merge(mesh_bounds)
		first = false
	return bounds


func place_tower(tower: Dictionary, position: Vector3) -> void:
	if tower.animator and tower.animator.has_animation(&"idle"):
		tower.animator.clear_queue()
		tower.animator.play(&"idle", 0.08)
	if tower.has("rank_motion"):
		tower.rank_motion.kill()
		tower.erase("rank_motion")
		tower.node.scale = Vector3.ONE * (DefenseBoard.TOWER_BASE_SCALE + tower.level * 0.08)
	tower.node.position = position + Vector3.UP * DefenseBoard.PAD_TOP
	tower.ring.position = position + Vector3.UP * DefenseBoard.PAD_RING_Y


func play_tower_attack(tower: Dictionary, target: Vector3, clip: StringName) -> void:
	var direction: Vector3 = target - tower.node.position
	tower.node.rotation.y = atan2(direction.x, direction.z)
	if tower.kind != TowerCatalog.BOXING_TOWER:
		tower.node.rotation.y += PI
	var animator: AnimationPlayer = tower.animator
	if animator and animator.has_animation(clip):
		animator.play(clip, 0.025)
		if animator.has_animation(&"idle"):
			animator.queue(&"idle")


func shatter_defenders(hero: Node3D, towers: Array) -> void:
	shatter_at(hero.position + Vector3.UP * 0.7, Color("85e4bd"))
	hero.hide()
	for tower in towers:
		if tower != null:
			shatter_at(tower.node.position + Vector3.UP * 0.8, TowerCatalog.COLORS[tower.level])
			tower.node.hide()
			tower.ring.hide()


func shatter_enemy(enemy: Dictionary) -> void:
	shatter_at(enemy.node.position, TowerCatalog.FAMILY_COLORS[enemy.family])
	enemy.node.hide()
