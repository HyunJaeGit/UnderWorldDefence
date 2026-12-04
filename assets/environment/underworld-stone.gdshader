shader_type spatial;

uniform sampler2D stone_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 atlas_cell;
uniform vec2 surface_size = vec2(3.0, 3.0);
uniform vec3 stone_tint = vec3(1.0);
uniform bool fit_slab = false;
uniform float selection_glow = 0.0;

varying vec3 world_point;
varying vec3 world_normal;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 axis = abs(normalize(world_normal));
	vec2 mapped = world_point.xz;
	if (axis.x > axis.y && axis.x > axis.z) {
		mapped = world_point.zy;
	} else if (axis.z > axis.y) {
		mapped = world_point.xy;
	}
	vec2 repeated = mapped / surface_size;
	// Alternate the repeat direction so the generated stone edges meet cleanly.
	vec2 sample_point = 1.0 - abs(fract(repeated * 0.5) * 2.0 - 1.0);
	vec2 gradient_x = dFdx(repeated);
	vec2 gradient_y = dFdy(repeated);
	float face_shade = 1.0;
	if (fit_slab) {
		vec2 slab_uv = local_point.xz / surface_size + vec2(0.5);
		sample_point = clamp(slab_uv, vec2(0.0), vec2(1.0));
		gradient_x = dFdx(slab_uv);
		gradient_y = dFdy(slab_uv);
		face_shade = mix(0.58, 1.0, axis.y);
	}
	float usable_cell = 0.484;
	vec2 atlas_uv = (atlas_cell * 0.5) + vec2(0.008) + sample_point * usable_cell;
	vec3 stone = textureGrad(stone_atlas, atlas_uv, gradient_x * usable_cell, gradient_y * usable_cell).rgb;
	ALBEDO = stone * stone_tint * face_shade;
	ROUGHNESS = mix(0.96, 0.76, clamp(dot(stone, vec3(0.2126, 0.7152, 0.0722)) * 2.0, 0.0, 1.0));
	SPECULAR = 0.22;
	EMISSION = stone * vec3(0.30, 1.0, 0.68) * selection_glow * axis.y;
}
