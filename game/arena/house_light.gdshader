shader_type sky;
// What gloss and shade pick up from the arena: the lamps hung over the ring, the glow of the stands in
// the venue's colours and the light that the canvas throws back up. It is only ever seen as reflections
// and ambient light, never as a background.

uniform vec3 stage_color : source_color = vec3(1.0, 0.17, 0.84);
uniform vec3 rim_color : source_color = vec3(0.0, 0.9, 1.0);
uniform vec3 house_color : source_color = vec3(0.35, 0.30, 0.50);
uniform float house = 1.0;     // how bright the hall itself is

// A soft patch of light round a direction.
float patch_of(vec3 d, vec3 at, float size) {
	return exp(-pow(distance(d, normalize(at)) / size, 2.0));
}

void sky() {
	vec3 d = EYEDIR;
	vec3 col = house_color * house * (0.10 + 0.30 * exp(-abs(d.y - 0.12) * 4.5));
	col += stage_color * 1.5 * patch_of(d, vec3(0.80, 0.34, -0.62), 0.42);
	col += rim_color * 1.5 * patch_of(d, vec3(-0.80, 0.34, -0.62), 0.42);
	if (d.y > 0.04) {
		// rows of lamps on the grid
		vec2 p = d.xz / d.y;
		vec2 q = abs(fract(p * vec2(0.95, 1.25) + 0.5) - 0.5);
		float lamp = (1.0 - smoothstep(0.24, 0.31, q.x)) * (1.0 - smoothstep(0.16, 0.23, q.y));
		lamp *= 1.0 - smoothstep(1.45, 1.65, max(abs(p.x), abs(p.y)));
		col += vec3(1.0, 0.96, 0.90) * lamp * 7.5;
	}
	float below = smoothstep(0.02, 0.65, -d.y);
	col += vec3(0.60, 0.63, 0.74) * 0.62 * below;
	COLOR = col;
}
