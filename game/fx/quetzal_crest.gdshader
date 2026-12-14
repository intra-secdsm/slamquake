shader_type spatial;

// Blender stores dye, metal and stone weights in the three colour channels.
uniform vec3 dye : source_color;
uniform vec3 gold : source_color;

uniform vec3 swing;

void vertex() {
	float t = 1.0 - UV.y;
	VERTEX += swing * t*t * 0.48;
}

void fragment() {
	vec3 ruby = vec3(0.85, 0.008, 0.055);
	vec3 ink = vec3(0.003, 0.009, 0.021);
	ALBEDO = ink + dye * COLOR.r * 0.7 + gold * COLOR.g + ruby * COLOR.b;
	// Oblique barbs running away from the spine. Non-feather parts have zero UVs.
	float t = 1.0 - UV.y;
	float u = abs(UV.x * 2.0 - 1.0);
	float phase = (t - 0.085 * u) * 43.0;
	float detail = 1.0 - smoothstep(0.18, 0.5, fwidth(phase));
	if (t > 0.001) {
		float grain = 1.0 + 0.21 * detail * sin(TAU * phase);
		float shade = 0.28 + 0.72 * smoothstep(0.08, 0.83, t);
		ALBEDO *= mix(shade * grain, 1.0, COLOR.g);
	}
	METALLIC = 0.58 * COLOR.g + 0.2 * COLOR.r;
	ROUGHNESS = 0.38 - 0.11 * COLOR.g - 0.18 * COLOR.b;
	EMISSION = ruby * COLOR.b * 0.3 + gold * COLOR.g * 0.17 + dye * COLOR.r * 0.24;
}
