shader_type canvas_item;
// The band of a face cut-in: ink-dark at both ends, lit behind the general, streaks of wind running through it.
uniform float seconds = 0.0;
uniform float flash = 0.0;
uniform float flow = -1.0; // which way the wind runs
uniform vec4 dark : source_color = vec4(0.04, 0.1, 0.2, 1.0);
uniform vec4 lit : source_color = vec4(0.18, 0.4, 0.72, 1.0);
uniform vec4 spark : source_color = vec4(0.56, 0.75, 1.0, 1.0);

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	float a = i.x + i.y * 57.0;
	return mix(mix(hash(a), hash(a + 1.0), f.x), mix(hash(a + 57.0), hash(a + 58.0), f.x), f.y);
}

float streaks(vec2 uv, float rows, float speed, float length_of, float share) {
	float y = uv.y * rows;
	float row = floor(y);
	float r = hash(row + rows * 3.1);
	float x = fract(uv.x * length_of + r * 9.0 + flow * seconds * speed * (0.6 + r));
	float body = smoothstep(0.0, 0.55, x) * smoothstep(1.0, 0.92, x); // a tail and a sharp head
	body = flow < 0.0 ? body : smoothstep(1.0, 0.45, x) * smoothstep(0.0, 0.08, x);
	float across = 1.0 - abs(fract(y) - 0.5) * 2.0;
	return body * smoothstep(0.0, 0.7, across) * step(1.0 - share, hash(row * 1.7 + rows));
}

void fragment() {
	if (COLOR.r > 0.5) {
		float centre = flow < 0.0 ? 0.27 : 0.73;
		float glow = exp(-pow((UV.x - centre) * 2.3, 2.0)) * (1.0 - 0.55 * abs(UV.y - 0.45));
		float cloud = noise(vec2(UV.x * 7.0 + flow * seconds * 1.4, UV.y * 3.0)) * 0.6 + noise(vec2(UV.x * 19.0 + flow * seconds * 2.6, UV.y * 9.0)) * 0.4;
		vec3 c = mix(dark.rgb, lit.rgb, clamp(glow * 0.85 + (cloud - 0.5) * 0.35, 0.0, 1.0));
		c += spark.rgb * (streaks(UV, 23.0, 2.6, 1.2, 0.45) * 0.20 + streaks(UV, 61.0, 4.2, 1.8, 0.35) * 0.26);
		c *= 0.62 + 0.38 * smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.80, UV.y);
		c = mix(c, vec3(1.0), flash * 0.62);
		COLOR = vec4(c, COLOR.a);
	}
}
