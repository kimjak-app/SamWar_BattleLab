// EASTWAR WorldMap3D — screen vignette (frames the map, hides far-zoom map edges)
shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.0) = 0.6;
uniform vec3 tint : source_color = vec3(0.018, 0.065, 0.075);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float dx = smoothstep(0.56, 0.96, abs(p.x));
	float dy = smoothstep(0.70, 1.05, abs(p.y));
	float r = smoothstep(0.75, 1.55, length(p * vec2(1.0, 0.9)));
	float a = clamp(max(max(dx, dy) * 0.95, r), 0.0, 1.0) * strength;
	float top = (1.0 - smoothstep(0.0, 0.20, UV.y)) * 0.70;
	float lower_left = smoothstep(0.48, 1.0, UV.y) * (1.0 - smoothstep(0.20, 0.65, UV.x)) * 0.72;
	float warm = smoothstep(0.58, 1.0, UV.x) * (1.0 - smoothstep(0.08, 0.70, UV.y)) * 0.09;
	float dark = max(a, max(top, lower_left));
	COLOR = vec4(mix(tint, vec3(0.76, 0.63, 0.39), warm / max(dark + warm, 0.001)), clamp(dark + warm,0.0,0.95));
}
