shader_type spatial;
// Level meters beside the big screen, which jump as high as the crowd is loud.
// UV2: x = 0..1 across the left one and 2..3 across the right one, y = 0..1 downwards.

uniform vec3 colour_a : source_color = vec3(1.0, 0.17, 0.84);
uniform vec3 colour_b : source_color = vec3(0.0, 0.9, 1.0);
uniform float level = 1.0;
uniform float heat = 0.3;
uniform float clock = 0.0;

const float BARS = 4.0;
const float STEPS = 44.0;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	float right = step(1.5, UV2.x);
	float x = UV2.x - 2.0 * right;
	x = mix(x, 1.0 - x, right);                             // the two mirror each other
	float bar = floor(x * BARS);
	float up = 1.0 - UV2.y;
	float beat = clock * 5.0 + bar * 3.7;
	float jump = mix(hash(floor(beat) + bar * 17.0), hash(floor(beat) + 1.0 + bar * 17.0), smoothstep(0.0, 1.0, fract(beat)));
	float height = clamp(0.10 + heat * 0.72 + (jump - 0.5) * (0.20 + 0.35 * heat), 0.04, 1.0);
	float row = floor(up * STEPS);
	vec2 inside = vec2(fract(x * BARS), fract(up * STEPS));
	vec2 soft = fwidth(vec2(x * BARS, up * STEPS));
	float lamp = smoothstep(0.10 - soft.x, 0.10 + soft.x, inside.x) * (1.0 - smoothstep(0.90 - soft.x, 0.90 + soft.x, inside.x));
	lamp *= smoothstep(0.16 - soft.y, 0.16 + soft.y, inside.y) * (1.0 - smoothstep(0.84 - soft.y, 0.84 + soft.y, inside.y));
	float on = step((row + 0.5) / STEPS, height);
	vec3 colour = mix(colour_b, colour_a, smoothstep(0.30, 0.72, up));
	colour = mix(colour, vec3(1.0, 0.75, 0.12), smoothstep(0.80, 0.90, up));
	ALBEDO = vec3(0.012);
	ROUGHNESS = 0.4;
	EMISSION = colour * lamp * mix(0.035, 1.9, on) * level;
}
