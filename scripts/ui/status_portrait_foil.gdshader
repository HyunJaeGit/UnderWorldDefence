shader_type canvas_item;

uniform int rank = -1;
uniform vec4 accent : source_color = vec4(0.7, 0.8, 1.0, 1.0);
uniform float sweep = -1.0;

void fragment() {
	vec2 edge = min(UV, 1.0 - UV);
	float inset = min(edge.x, edge.y);
	vec3 color = accent.rgb;
	float opacity = 0.0;
	if (rank >= 1) {
		opacity = (1.0 - smoothstep(0.008, 0.022, abs(inset - 0.024))) * 0.56;
	}
	if (rank >= 2) {
		float gem = abs(UV.x - 0.5) + abs(UV.y - 0.052);
		opacity = max(opacity, (1.0 - smoothstep(0.029, 0.044, gem)) * 0.90);
	}
	if (rank >= 3) {
		opacity = max(opacity, exp(-16.0 * length(edge)) * 0.88);
	}
	if (rank == 4) {
		vec3 gold = vec3(1.0, 0.89, 0.59);
		color = mix(color, gold, 0.25 + 0.35 * (1.0 - UV.x));
		float band = UV.x + 0.32 * UV.y - sweep;
		float foil = exp(-520.0 * band * band) * 0.51;
		color = mix(color, mix(vec3(0.70, 0.95, 1.0), gold, UV.y), foil);
		opacity = max(opacity, foil);
	}
	COLOR = vec4(color, opacity);
}
