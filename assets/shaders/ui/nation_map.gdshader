shader_type canvas_item;
// The map of the country page. relief: R land, G glow of the coast, B relief. ids: the province of every point.
// colours: one pixel a province - rgb the country's colour, a 0 for land nobody holds. chosen: the country picked, as the colour index.
uniform sampler2D ids : filter_nearest, repeat_disable;
uniform sampler2D colours : filter_nearest, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap, repeat_disable;
uniform float chosen = -1.0;
uniform float glow = 1.0;

ivec2 owner_at(vec2 uv, vec2 size) {
	int id = int(texelFetch(ids, ivec2(clamp(uv * size, vec2(0.0), size - 1.0)), 0).r * 255.0 + 0.5);
	return ivec2(id, int(texelFetch(colours, ivec2(id, 1), 0).r * 255.0 + 0.5));
}

void fragment() {
	vec2 size = vec2(textureSize(ids, 0));
	vec3 ground = texture(relief, UV).rgb;
	vec2 at = UV * size - 0.5;
	vec2 part = fract(at);
	vec4 tint = vec4(0.0);
	float mine = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 corner = vec2(float(i % 2), float(i / 2));
		ivec2 who = owner_at((floor(at) + corner + 0.5) / size, size);
		float weight = mix(1.0 - part.x, part.x, corner.x) * mix(1.0 - part.y, part.y, corner.y);
		vec4 colour = texelFetch(colours, ivec2(who.x, 0), 0);
		tint += vec4(colour.rgb * colour.a, colour.a) * weight;
		mine += (float(who.y) == chosen && who.y > 0 ? 1.0 : 0.0) * weight;
	}
	// The border: another country within about a pixel and a half of the screen.
	vec2 reach = max(fwidth(UV) * 1.5, 0.9 / size);
	int here = owner_at(UV, size).y;
	float edge = 0.0, own_edge = 0.0;
	for (int i = 0; i < 8; i++) {
		float turn = float(i) * 0.7854;
		vec2 there = UV + vec2(cos(turn), sin(turn)) * reach;
		ivec2 who = owner_at(there, size);
		if (who.y != here) {
			edge += 0.125;
			if (float(who.y) == chosen || float(here) == chosen) own_edge += 0.125;
		}
	}
	float land = smoothstep(0.35, 0.65, ground.r);
	float height = pow(ground.b, 1.25) * 1.5;
	vec3 bare = vec3(0.155, 0.165, 0.16) * height;
	vec3 held = tint.rgb / max(tint.a, 0.001);
	float grey = dot(held, vec3(0.3, 0.59, 0.11));
	held = mix(vec3(grey), held, 0.62) * 0.66;
	vec3 colour = mix(bare, held * height, tint.a);
	colour = mix(colour, colour * 1.55 + vec3(0.02, 0.03, 0.05), clamp(mine, 0.0, 1.0));
	vec3 sea = mix(vec3(0.022, 0.050, 0.082), vec3(0.075, 0.205, 0.31), smoothstep(0.02, 0.62, ground.g) * glow);
	colour = mix(sea, colour, land);
	colour = mix(colour, vec3(0.80, 0.74, 0.56), clamp(edge * 1.8, 0.0, 0.8) * land);
	colour = mix(colour, vec3(1.0, 0.98, 0.90), clamp(own_edge * 2.4, 0.0, 1.0) * land);
	vec2 rim = smoothstep(vec2(0.0), vec2(0.05, 0.08), UV) * smoothstep(vec2(0.0), vec2(0.05, 0.08), 1.0 - UV);
	COLOR = vec4(mix(vec3(0.022, 0.050, 0.082), colour, rim.x * rim.y), 1.0); // the map ends softly
}
