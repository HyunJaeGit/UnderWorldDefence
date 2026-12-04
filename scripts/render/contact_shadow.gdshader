shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float edge = 1.0 - smoothstep(0.14, 1.0, dot(p, p));
	ALBEDO = vec3(0.016, 0.024, 0.036);
	ALPHA = edge * 0.56;
}
