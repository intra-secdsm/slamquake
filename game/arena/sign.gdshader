shader_type spatial;
render_mode cull_disabled;
#include "res://arena/fan_motion.gdshaderinc"
// Placards, lettered by hand in two colours of marker. The lettering is blender/wrestle_gen/artwork.py's.

uniform sampler2D lettering : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float spill = 1.0;

varying flat vec3 seat;
const ivec2 SHEET = ivec2(4, 7);

void vertex() {
	custom = INSTANCE_CUSTOM;
	seat = MODEL_MATRIX[3].xyz;
	float rows[4];
	float parts[4];
	choose(custom.a, seat.y, rows, parts);
	// cardboard sags a little between the hands
	VERTEX.z += 0.10 * (VERTEX.x * VERTEX.x - 0.05);
	bend(VERTEX, NORMAL, BOARD, BOARD, 0.0, rows, parts);
}

void fragment() {
	int text = int(hash(custom.a * 51.7) * 27.999);
	vec2 cell = vec2(1.0 / float(SHEET.x), 146.0 / 1024.0);
	vec2 at = clamp(UV, 0.004, 0.996);
	vec4 ink = textureGrad(lettering, (at + vec2(float(text % SHEET.x), float(text / SHEET.x))) * cell, dFdx(UV) * cell, dFdy(UV) * cell);
	float kind = hash(custom.a * 39.0);
	vec3 bright = custom.rgb * custom.rgb;
	vec3 board = kind < 0.45 ? vec3(0.78, 0.77, 0.72) : mix(bright, vec3(0.80), 0.18);
	vec3 one = vec3(0.012, 0.010, 0.040);
	// the second marker is one that shows up on the board
	bool pale = dot(board, vec3(0.3, 0.6, 0.1)) > 0.30;
	vec3 two = pale ? mix(vec3(0.62, 0.012, 0.050), vec3(0.012, 0.080, 0.45), step(0.5, hash(custom.a * 23.0))) : vec3(0.88);
	if (kind > 0.82) {
		board = vec3(0.020, 0.012, 0.045);
		one = vec3(0.80);
		two = mix(bright, vec3(1.0), 0.15);
	}
	// gold placards for the champions
	board = mix(board, vec3(0.90, 0.52, 0.06), reaction.z);
	one = mix(one, vec3(0.012, 0.010, 0.040), reaction.z);
	vec3 col = mix(mix(board, one, ink.r), two, ink.g);
	if (!FRONT_FACING) {
		col = vec3(0.36, 0.25, 0.14);
	}
	float edge = min(min(UV.x, 1.0 - UV.x) * 1.71, min(UV.y, 1.0 - UV.y));
	col *= 0.80 + 0.20 * smoothstep(0.0, 0.02, edge);
	ALBEDO = col;
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	vec3 normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 ring = vec3(0.0, 3.4, 0.0) - seat;
	float falls = spill * 0.62 / (1.0 + pow(max(length(ring.xz) - 7.5, 0.0) / 6.5, 2.0));
	EMISSION = col * vec3(1.0, 0.95, 0.88) * falls * max(0.0, (dot(normal, normalize(ring)) + 0.3) / 1.3);
}
