shader_type spatial;

uniform sampler2D slate : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform float slab_variant = 0.0;
instance uniform float selected_glow = 0.0;
instance uniform float hover_glow = 0.0;

void fragment() {
	vec2 grain_uv = UV;
	if (slab_variant > 0.5) {
		grain_uv.x = 1.0 - grain_uv.x;
	}
	grain_uv = grain_uv * 0.84 + vec2(0.08, 0.03 + slab_variant * 0.10);
	vec3 stone = texture(slate, grain_uv).rgb;
	float variation = mix(0.90, 1.14, slab_variant);

	// Vertex red stores the face family: 0 skirt, 0.5 bevel, 1 top.
	float bevel = 1.0 - min(1.0, abs(COLOR.r - 0.5) * 2.0);
	float top = step(0.75, COLOR.r);
	vec3 shade = stone * variation * mix(0.62, 1.13, top);
	shade += bevel * (stone * 0.72 + vec3(0.025, 0.031, 0.047));
	shade += top * vec3(0.009, 0.012, 0.021);

	vec3 pale_teal = vec3(0.15, 0.34, 0.36);
	vec3 selected_shade = mix(shade, shade * 0.84 + pale_teal * 0.30, selected_glow * 0.5);
	ALBEDO = mix(selected_shade, shade * 0.65 + vec3(0.20, 0.48, 0.46), hover_glow * 0.65);
	ROUGHNESS = mix(0.91, 0.58, bevel);
	SPECULAR = 0.28;
}
