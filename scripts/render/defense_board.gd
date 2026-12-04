class_name DefenseBoard
extends Node3D

const HERO = preload("res://assets/NaBaeksu_Rigged.glb")
const BOARD_SIZE := Vector2(48.0, 26.0)
const PAD_SIZE := Vector2(2.08, 2.20)
const GRID_COLUMNS_PER_ZONE := 6
const GRID_COLUMNS := GRID_COLUMNS_PER_ZONE * 2
const BANK_SIZE := Vector2(GRID_COLUMNS * PAD_SIZE.x, 2.0 * PAD_SIZE.y)
const ROAD_SURFACE_WIDTH := 1.76
const ROAD_BASE_WIDTH := 2.08
const ROAD_PAD_CLEARANCE := 0.06
const ROAD_BASE_HALF_WIDTH := ROAD_BASE_WIDTH * 0.5
const OUTER_LANE_X := BANK_SIZE.x * 0.5 + ROAD_BASE_HALF_WIDTH + ROAD_PAD_CLEARANCE
const OUTER_LANE_Z := BANK_SIZE.y + ROAD_BASE_WIDTH + 2.0 * ROAD_PAD_CLEARANCE
const BANK_CENTER := OUTER_LANE_Z * 0.5
const GRID_ROWS: Array[float] = [
	-BANK_CENTER - PAD_SIZE.y * 0.5, -BANK_CENTER + PAD_SIZE.y * 0.5,
	BANK_CENTER - PAD_SIZE.y * 0.5, BANK_CENTER + PAD_SIZE.y * 0.5,
]
const PATH = [
	Vector3(-OUTER_LANE_X, 0, -OUTER_LANE_Z), Vector3(OUTER_LANE_X, 0, -OUTER_LANE_Z),
	Vector3(OUTER_LANE_X, 0, 0), Vector3(-OUTER_LANE_X, 0, 0),
	Vector3(-OUTER_LANE_X, 0, OUTER_LANE_Z), Vector3(OUTER_LANE_X, 0, OUTER_LANE_Z),
]
const PAD_TOP := 0.232
const PAD_RING_Y := PAD_TOP + 0.018
const TOWER_MODEL_HEIGHT := 2.12
const TOWER_BASE_SCALE := 1.04
const CAMERA_DEFAULT_SIZE := 24.0
const CAMERA_DEFAULT_FOCUS := Vector3(3.25, 0.0, 0.0)
const CAMERA_DEFAULT_PITCH := 46.0
const CAMERA_DISTANCE := 44.0
const CAMERA_EDGE_MARGIN := 18.0
const CAMERA_PAN_SPEED := 12.0
const CAMERA_PAN_DEFAULT_PERCENT := 400
const CAMERA_PAN_LIMIT := BOARD_SIZE * 0.5
const FORGE_POSITION := Vector3(19.5, 0, -4.6)
const PAWN_POSITION := Vector3(19.5, 0, 4.6)
const FACILITY_SCALE := 1.26
const STONE_ATLAS = preload("res://assets/environment/underworld-stone-atlas.png")
const STONE_SHADER = preload("res://assets/environment/underworld-stone.gdshader")
const ROAD_STONE_TEXTURE = preload("res://assets/environment/afterlife-road-stone.png")
const PORTAL_SEAL_TEXTURE = preload("res://assets/environment/underworld-portal-seal.png")
const PATH_ARROW_TEXTURE = preload("res://assets/environment/underworld-path-arrow.png")

var tile_positions: Array[Vector3] = []
var tile_meshes: Array[MeshInstance3D] = []
var effects: DefenseEffects
var drag_preview: MeshInstance3D
var outline_material: ShaderMaterial
var outlined_meshes: Array[MeshInstance3D] = []
var outlined_models: Array[Node3D] = []
var drop_valid_material: StandardMaterial3D
var drop_invalid_material: StandardMaterial3D
var hero: Node3D
var hero_shadow: MeshInstance3D
var hero_anim: AnimationPlayer
var camera: Camera3D
var camera_size := CAMERA_DEFAULT_SIZE
var camera_pitch := CAMERA_DEFAULT_PITCH
var camera_focus := CAMERA_DEFAULT_FOCUS
var forge_bounds: AABB
var pawn_bounds: AABB
var hovered_facility: Node3D
var facility_hover_label: Label3D
var camera_pan_percent := CAMERA_PAN_DEFAULT_PERCENT
var forge_building: Node3D
var portal_art: Array[MeshInstance3D] = []
var pawn_building: Node3D
var highlighted_pad := -1
var hovered_pad := -1

func build_world() -> void:
	var env = WorldEnvironment.new()
	var environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("162737")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d1e8e8")
	environment.ambient_light_energy = 0.57
	environment.ssao_enabled = true
	environment.ssao_radius = 0.95
	environment.ssao_intensity = 1.6
	environment.ssao_light_affect = 0.25
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = environment
	add_child(env)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47, -35, 0)
	sun.light_energy = 1.04
	sun.light_color = Color("ffe9c4")
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 78.0
	sun.shadow_normal_bias = 0.32
	sun.shadow_blur = 1.35
	add_child(sun)
	build_river()
	var floor_stone := stone_material(Vector2(0, 0), Vector2(6.4, 6.4), Vector3(0.62, 0.77, 0.78))
	var wall_stone := stone_material(Vector2(1, 1), Vector2(3.2, 1.65), Vector3(0.74, 0.88, 0.99))
	var footing_stone := stone_material(Vector2(1, 1), Vector2(2.4, 1.4), Vector3(0.58, 0.82, 0.76))
	var road_surface := road_material()
	var half := BOARD_SIZE * 0.5
	box(Vector3(BOARD_SIZE.x + 1.1, 0.48, BOARD_SIZE.y + 1.0), Vector3(0,-0.79,0), Color("0c151b")).material_override = footing_stone
	box(Vector3(BOARD_SIZE.x + 0.5, 0.35, BOARD_SIZE.y + 0.5), Vector3(0,-0.41,0), Color("263740")).material_override = wall_stone
	box(Vector3(BOARD_SIZE.x, 0.13, BOARD_SIZE.y), Vector3(0,-0.18,0), Color("1c2a32")).material_override = floor_stone
	for bank in [-BANK_CENTER, BANK_CENTER]:
		box(Vector3(BANK_SIZE.x, 0.16, BANK_SIZE.y), Vector3(0, 0.007, bank), Color("192530"))
	for i in range(PATH.size() - 1):
		var a: Vector3 = PATH[i]
		var b: Vector3 = PATH[i + 1]
		var length = a.distance_to(b)
		var center = (a + b) / 2.0
		var span := (b - a).abs()
		var base_size := Vector3(span.x + ROAD_BASE_WIDTH, 0.09, span.z + ROAD_BASE_WIDTH)
		var surface_size := Vector3(span.x + ROAD_SURFACE_WIDTH, 0.10, span.z + ROAD_SURFACE_WIDTH)
		box(base_size, center + Vector3(0,-0.05,0), Color("192530")).material_override = footing_stone
		box(surface_size, center + Vector3(0,-0.033,0), Color("443a32")).material_override = road_surface
		var count = maxi(1, floori(length / 6.0))
		for j in range(count):
			var point = a.lerp(b, (j + 0.5) / count)
			add_lane_arrow(point, (b - a).normalized())
	var slab_mesh := build_slab_mesh()
	var slab_material := ShaderMaterial.new()
	slab_material.shader = preload("res://assets/environment/underworld-slate-slab.gdshader")
	slab_material.set_shader_parameter(&"slate", preload("res://assets/environment/underworld-cut-slate.png"))
	for column in range(GRID_COLUMNS):
		var x := (column - (GRID_COLUMNS - 1) * 0.5) * PAD_SIZE.x
		for z in GRID_ROWS:
			var pos = Vector3(x, 0, z)
			var pad := MeshInstance3D.new()
			pad.name = "설치_판석_%02d" % tile_positions.size()
			pad.mesh = slab_mesh
			pad.material_override = slab_material
			pad.position = pos
			var light_zone := (column >= GRID_COLUMNS_PER_ZONE) != (z > 0.0)
			var variation := float((tile_positions.size() * 7) % 11) * 0.026
			pad.set_instance_shader_parameter(&"slab_variant", variation + (0.62 if light_zone else 0.05))
			add_child(pad)
			tile_positions.append(pos)
			tile_meshes.append(pad)
	# Small stone bollards frame the board outside the playable lanes.
	for x in [-half.x + 0.66, half.x - 0.66]:
		for z in [-half.y + 0.66, half.y - 0.66]:
			var foot := Vector3(x, 0, z)
			box(Vector3(0.63, 0.20, 0.63), foot, Color("263941"))
			box(Vector3(0.42, 0.50, 0.42), foot + Vector3.UP * 0.25, Color("374850")).material_override = wall_stone
			box(Vector3(0.49, 0.08, 0.49), foot + Vector3.UP * 0.53, Color("52666b"))
			var lantern := BoxMesh.new()
			lantern.size = Vector3(0.22, 0.28, 0.22)
			effects.effect_mesh(self, lantern, Color("ffb763")).position = foot + Vector3.UP * 0.73
	var hero_instance = HERO.instantiate()
	hero = hero_instance
	hero.position = Vector3(-11.7, 0, -BANK_CENTER)
	hero.position.y = hero_surface_height(hero.position)
	hero.scale = Vector3.ONE * 2.15
	add_child(hero)
	hero_shadow = effects.add_contact_shadow(hero, Vector2(0.83, 0.67), 0.008)
	hero_anim = effects.find_animation(hero)
	play_hero("idle_loop")
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	add_child(camera)
	update_camera_view()
	get_viewport().size_changed.connect(update_camera_view)
	for x in [-12,12]:
		var light = OmniLight3D.new()
		light.position = Vector3(x,5,0)
		light.light_color = Color("abc9de")
		light.light_energy = 0.20
		light.omni_range = 19
		add_child(light)
	build_forge()
	build_pawn()
	add_portal(PATH[0], Color("ff968d"), false)
	add_portal(PATH[PATH.size()-1], Color("8dffdf"), true)


func build_slab_mesh() -> ArrayMesh:
	var foot := slab_outline(PAD_SIZE * 0.5 - Vector2(0.035, 0.035), 0.13, 0.075)
	var shoulder := slab_outline(PAD_SIZE * 0.5, 0.067, 0.147)
	var face := slab_outline(PAD_SIZE * 0.5 - Vector2(0.032, 0.032), 0.046, PAD_TOP)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(face.size()):
		var next := (i + 1) % face.size()
		add_slab_face(surface, PackedVector3Array([Vector3.UP * PAD_TOP, face[i], face[next]]), 1.0)
		add_slab_face(surface, PackedVector3Array([foot[i], foot[next], shoulder[next], foot[i], shoulder[next], shoulder[i]]), 0.0)
		add_slab_face(surface, PackedVector3Array([shoulder[i], shoulder[next], face[next], shoulder[i], face[next], face[i]]), 0.5)
	return surface.commit()


func slab_outline(half: Vector2, cut: float, height: float) -> PackedVector3Array:
	var x := half.x
	var z := half.y
	return PackedVector3Array([
		Vector3(-x + cut, height, -z), Vector3(x - cut, height, -z),
		Vector3(x, height, -z + cut), Vector3(x, height, z - cut),
		Vector3(x - cut, height, z), Vector3(-x + cut, height, z),
		Vector3(-x, height, z - cut), Vector3(-x, height, -z + cut),
	])


func add_slab_face(surface: SurfaceTool, vertices: PackedVector3Array, face_type: float) -> void:
	var normal := (vertices[2] - vertices[0]).cross(vertices[1] - vertices[0]).normalized()
	for point in vertices:
		surface.set_normal(normal)
		surface.set_uv(Vector2(point.x, point.z) / PAD_SIZE + Vector2(0.5, 0.5))
		surface.set_color(Color(face_type, 0, 0))
		surface.add_vertex(point)


func build_river() -> void:
	var water := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = Vector2(130.0, 130.0)
	water.mesh = surface
	water.position.y = -1.12
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float bank_edge = 13.0;
varying vec2 world_xz;
void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	float bend = sin(world_xz.x * 0.26 + TIME * 0.28);
	float stream = sin(world_xz.y * 2.8 + bend * 2.2 - TIME * 0.6);
	float shimmer = pow(0.5 + stream * 0.5, 8.0);
	float bank = 1.0 - smoothstep(bank_edge, bank_edge + 11.5, abs(world_xz.y));
	vec3 deep = vec3(0.014, 0.035, 0.060);
	vec3 jade = vec3(0.024, 0.135, 0.140);
	ALBEDO = mix(deep, jade, bank * (0.42 + bend * 0.12)) + shimmer * bank * vec3(0.012, 0.046, 0.045);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"bank_edge", BOARD_SIZE.y * 0.5)
	water.material_override = material
	add_child(water)


func update_camera_view() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
	camera.size = camera_size * maxf(1.0, 1.55 / maxf(aspect, 0.1))
	var pitch := deg_to_rad(camera_pitch)
	camera.position = camera_focus + Vector3(0.0, sin(pitch), cos(pitch)) * CAMERA_DISTANCE
	camera.look_at(camera_focus, Vector3.UP)


func camera_ground_point(screen_position: Vector2, plane_height := 0.0) -> Vector3:
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	return origin + direction * ((plane_height - origin.y) / direction.y)


func clamp_camera_focus() -> void:
	camera_focus.x = clampf(camera_focus.x, -CAMERA_PAN_LIMIT.x, CAMERA_PAN_LIMIT.x)
	camera_focus.z = clampf(camera_focus.z, -CAMERA_PAN_LIMIT.y, CAMERA_PAN_LIMIT.y)
	camera_focus.y = 0.0


func pan_camera_at_edge(mouse: Vector2, delta: float) -> bool:
	var bounds := get_viewport().get_visible_rect()
	var left := mouse.x < bounds.position.x + CAMERA_EDGE_MARGIN
	var right := mouse.x >= bounds.end.x - CAMERA_EDGE_MARGIN
	var top := mouse.y < bounds.position.y + CAMERA_EDGE_MARGIN
	var bottom := mouse.y >= bounds.end.y - CAMERA_EDGE_MARGIN
	var direction := Vector3(int(right) - int(left), 0.0, int(bottom) - int(top))
	if direction.is_zero_approx():
		return false
	var speed := CAMERA_PAN_SPEED * (camera_pan_percent / 100.0)
	camera_focus += direction.normalized() * speed * (camera_size / CAMERA_DEFAULT_SIZE) * delta
	clamp_camera_focus()
	update_camera_view()
	return true


func build_forge() -> void:
	var building_scene: PackedScene = load("res://assets/environment/soul_foundry.glb")
	var building: Node3D = building_scene.instantiate()
	building.position = FORGE_POSITION + Vector3(0.0, 0.18, 0.0)
	building.scale = Vector3.ONE * FACILITY_SCALE
	building.name = "강화소_영혼제련소"
	add_child(building)
	forge_building = building
	forge_bounds = DefenseEffects.model_bounds(building)
	build_facility_plinth(FORGE_POSITION, Color("67d9c6"))


func build_pawn() -> void:
	var building_scene: PackedScene = load("res://assets/environment/afterlife_pawnshop.glb")
	var building: Node3D = building_scene.instantiate()
	building.position = PAWN_POSITION + Vector3(0.0, 0.18, 0.0)
	building.scale = Vector3.ONE * FACILITY_SCALE
	building.name = "전당포_저승전당"
	add_child(building)
	pawn_building = building
	pawn_bounds = DefenseEffects.model_bounds(building)
	build_facility_plinth(PAWN_POSITION, Color("e7b76e"))


func build_facility_plinth(center: Vector3, accent: Color) -> void:
	box(Vector3(6.2, 0.22, 5.5), center + Vector3.UP * 0.01, Color("24343e"))
	box(Vector3(5.92, 0.08, 5.22), center + Vector3.UP * 0.14, Color("46535a"))
	var trim := box(Vector3(4.5, 0.06, 0.10), center + Vector3(0, 0.15, 2.58), accent)
	trim.material_override = make_material(accent, true)
	for side in [-1.0, 1.0]:
		var post := center + Vector3(side * 2.64, 0, 2.32)
		box(Vector3(0.24, 0.48, 0.24), post + Vector3.UP * 0.38, Color("26323a"))
		var lantern := box(Vector3(0.18, 0.20, 0.18), post + Vector3.UP * 0.70, accent)
		lantern.material_override = make_material(accent, true)
		box(Vector3(0.26, 0.08, 0.26), post + Vector3.UP * 0.84, Color("82664c"))


func facility_hit(screen_position: Vector2, bounds: AABB) -> bool:
	return bounds.grow(0.22).intersects_ray(camera.project_ray_origin(screen_position), camera.project_ray_normal(screen_position)) != null


func update_facility_hover(pointer: Vector2, enabled: bool) -> void:
	hovered_facility = null
	if enabled and facility_hit(pointer, forge_bounds):
		hovered_facility = forge_building
	elif enabled and facility_hit(pointer, pawn_bounds):
		hovered_facility = pawn_building
	if not is_instance_valid(facility_hover_label):
		facility_hover_label = Label3D.new()
		facility_hover_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		facility_hover_label.font_size = 48
		facility_hover_label.pixel_size = 0.012
		facility_hover_label.outline_size = 12
		facility_hover_label.no_depth_test = true
		add_child(facility_hover_label)
	facility_hover_label.visible = hovered_facility != null
	if hovered_facility != null:
		var is_forge := hovered_facility == forge_building
		var bounds := forge_bounds if is_forge else pawn_bounds
		facility_hover_label.text = "강화소" if is_forge else "전당포"
		facility_hover_label.modulate = Color("a8f0df") if is_forge else Color("ffdc9f")
		facility_hover_label.global_position = Vector3(bounds.get_center().x, bounds.end.y + 0.48, bounds.get_center().z)


func add_lane_arrow(pos: Vector3, forward: Vector3) -> void:
	var arrow := make_ground_art(PATH_ARROW_TEXTURE, 1.10, Color(1.0, 1.0, 1.0, 0.93))
	arrow.name = "이동_방향"
	arrow.transform = Transform3D(Basis(forward, Vector3.UP.cross(forward), Vector3.UP), pos + Vector3.UP * 0.025)


func add_portal(pos: Vector3, tint: Color, is_exit: bool) -> void:
	var radius := 1.04 if is_exit else 0.95
	var platform := CylinderMesh.new()
	platform.bottom_radius = radius
	platform.top_radius = radius * 0.94
	platform.height = 0.15
	var pedestal := effects.effect_mesh(self, platform, Color("273239"))
	pedestal.name = "출구_포털_받침" if is_exit else "입구_포털_받침"
	pedestal.position = pos + Vector3.UP * 0.073
	pedestal.material_override = make_material(Color("26323c"))

	var bezel := TorusMesh.new()
	bezel.outer_radius = radius * 0.98
	bezel.inner_radius = radius * 0.91
	var inlay := effects.effect_mesh(self, bezel, Color("be945e"))
	inlay.position = pos + Vector3.UP * 0.14
	inlay.scale.y = 0.46
	inlay.material_override = make_material(Color("be945e"))

	var art := make_ground_art(PORTAL_SEAL_TEXTURE, radius * 2.18, tint)
	art.name = "출구_포털" if is_exit else "입구_포털"
	art.rotation.x = -PI / 2.0
	art.position = pos + Vector3.UP * 0.156
	portal_art.append(art)


func make_ground_art(texture: Texture2D, width: float, tint: Color) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(width, width * float(texture.get_height()) / texture.get_width())
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = tint
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var graphic := MeshInstance3D.new()
	graphic.mesh = quad
	graphic.material_override = material
	graphic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(graphic)
	return graphic


func box(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	node.material_override = mat
	add_child(node)
	return node


func stone_material(cell: Vector2, span: Vector2, tint: Vector3, fit_slab: bool = false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = STONE_SHADER
	material.set_shader_parameter(&"stone_atlas", STONE_ATLAS)
	material.set_shader_parameter(&"atlas_cell", cell)
	material.set_shader_parameter(&"surface_size", span)
	material.set_shader_parameter(&"stone_tint", tint)
	material.set_shader_parameter(&"fit_slab", fit_slab)
	return material


func road_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = ROAD_STONE_TEXTURE
	material.albedo_color = Color("f1ddbb")
	material.uv1_scale = Vector3(0.31, 0.31, 0.31)
	material.uv1_triplanar = true
	material.uv1_triplanar_sharpness = 4.0
	material.roughness = 0.92
	material.metallic = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


func make_material(color: Color, glow: bool = false) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	material.emission_enabled = glow
	material.emission = color
	material.emission_energy_multiplier = 0.35
	return material


func pick_screen_tile(screen_position: Vector2) -> int:
	return pick_tile_at(camera_ground_point(screen_position, PAD_TOP))


func pick_tile_at(position: Vector3) -> int:
	var nearest := -1
	var nearest_distance := INF
	for i in range(tile_positions.size()):
		var offset: Vector3 = position - tile_positions[i]
		if absf(offset.x) > PAD_SIZE.x * 0.5 or absf(offset.z) > PAD_SIZE.y * 0.5:
			continue
		var distance := offset.length_squared()
		if distance < nearest_distance:
			nearest = i
			nearest_distance = distance
	return nearest


func build_selection_outline() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled;
uniform vec4 rim_tint : source_color = vec4(0.62, 0.75, 0.77, 0.68);
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 normal_xy = (PROJECTION_MATRIX * vec4(MODELVIEW_NORMAL_MATRIX * NORMAL, 0.0)).xy;
	vec2 screen_dir = normal_xy * VIEWPORT_SIZE;
	screen_dir /= max(length(screen_dir), 0.0001);
	clip.xy += screen_dir * (1.65 / VIEWPORT_SIZE) * clip.w;
	POSITION = clip;
}
void fragment() {
	ALBEDO = rim_tint.rgb;
	ALPHA = rim_tint.a;
}
"""
	outline_material = ShaderMaterial.new()
	outline_material.shader = shader
	outline_material.set_shader_parameter(&"rim_tint", Color("9cbfc5", 0.68))


func update_selection_outline(models: Array[Node3D]) -> void:
	if models == outlined_models:
		return
	outlined_models = models
	var next_meshes: Array[MeshInstance3D] = []
	for model in models:
		if not is_instance_valid(model) or model.is_queued_for_deletion():
			continue
		for child in model.find_children("*", "MeshInstance3D", true, false):
			next_meshes.append(child as MeshInstance3D)
	if next_meshes == outlined_meshes:
		return
	for mesh in outlined_meshes:
		if is_instance_valid(mesh):
			mesh.material_overlay = null
	for mesh in next_meshes:
		mesh.material_overlay = outline_material
	outlined_meshes = next_meshes


func build_drop_preview() -> void:
	drag_preview = MeshInstance3D.new()
	var preview_mesh := TorusMesh.new()
	preview_mesh.inner_radius = 0.85
	preview_mesh.outer_radius = 0.91
	drag_preview.mesh = preview_mesh
	drag_preview.scale.y = 0.16
	drag_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drop_valid_material = make_material(Color("59dcb3"), true)
	drop_invalid_material = make_material(Color("d97862"), true)
	add_child(drag_preview)
	drag_preview.hide()


func hero_surface_height(point: Vector3, occupied := false) -> float:
	var height := -0.115
	for segment in range(PATH.size() - 1):
		var a: Vector3 = PATH[segment]
		var b: Vector3 = PATH[segment + 1]
		if point.x >= minf(a.x, b.x) - ROAD_BASE_HALF_WIDTH and point.x <= maxf(a.x, b.x) + ROAD_BASE_HALF_WIDTH and point.z >= minf(a.z, b.z) - ROAD_BASE_HALF_WIDTH and point.z <= maxf(a.z, b.z) + ROAD_BASE_HALF_WIDTH:
			height = 0.017
			break
	if absf(point.x) < BANK_SIZE.x * 0.5 and absf(absf(point.z) - BANK_CENTER) < BANK_SIZE.y * 0.5:
		height = maxf(height, 0.087)
	var tile_index := pick_tile_at(point)
	if tile_index >= 0:
		var pad := tile_meshes[tile_index]
		var top := pad.position.y + pad.get_aabb().end.y
		return maxf(top, 0.2) if occupied else top
	return height


func play_hero(name: String) -> void:
	if not hero_anim:
		return
	var clip := name if hero_anim.has_animation(name) else name.trim_suffix("_loop")
	if hero_anim.has_animation(clip) and hero_anim.current_animation != clip:
		hero_anim.play(clip)


func pulse_portals() -> void:
	for gate in portal_art:
		var pulse := 1.0 + sin(Time.get_ticks_msec() / 430.0) * 0.035
		gate.scale = Vector3(pulse, pulse, 1.0)


func highlight_hover(tile_index: int) -> void:
	if hovered_pad == tile_index:
		return
	if hovered_pad >= 0:
		tile_meshes[hovered_pad].set_instance_shader_parameter(&"hover_glow", 0.0)
	hovered_pad = tile_index
	if hovered_pad >= 0:
		tile_meshes[hovered_pad].set_instance_shader_parameter(&"hover_glow", 1.0)


func highlight_selection(tile_index: int) -> void:
	if highlighted_pad != tile_index:
		if highlighted_pad >= 0:
			tile_meshes[highlighted_pad].set_instance_shader_parameter(&"selected_glow", 0.0)
		if tile_index >= 0:
			tile_meshes[tile_index].set_instance_shader_parameter(&"selected_glow", 1.0)
		highlighted_pad = tile_index
