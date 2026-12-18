shader_type spatial;
render_mode cull_disabled;
#include "res://arena/fan_motion.gdshaderinc"

void vertex() {
	custom = INSTANCE_CUSTOM;
	tier_light = tier_brightness(MODEL_MATRIX[3].y);
	float tilt;
	cheer(VERTEX, custom.a, 0.0, true, MODEL_MATRIX[3].y, tilt);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.71, 1.0);
	float variant = hash(custom.a * 51.7);
	float d;
	if (variant < 0.33) {
		// Heart.
		p.x = abs(p.x);
		d = min(length(p - vec2(0.162, -0.13)) - 0.196, max(p.x * 0.83 + p.y * 0.74 - 0.28, -p.y));
	} else if (variant < 0.66) {
		// Double lightning.
		p.x = p.x - 0.352 * sign(p.x) + p.y * 0.55;
		d = max(abs(p.x - sign(p.y) * 0.069) - 0.144 + abs(p.y) * 0.32, abs(p.y) - 0.353);
	} else {
		// Star.
		float a = mod(atan(p.x, -p.y) + PI / 5.0, TAU / 5.0) - PI / 5.0;
		d = length(p) * (cos(a) + 2.1 * abs(sin(a))) - 0.38;
	}
	float border = max(abs(UV.x - 0.5) * 1.71 - 0.768, abs(UV.y - 0.5) - 0.43);
	vec3 board = mix(custom.rgb, vec3(1.0), 0.22);
	// Gold placards for the champions.
	board = mix(board, vec3(1.0, 0.69, 0.10), reaction.z);
	float aa = max(fwidth(UV.y), fwidth(UV.x));
	vec3 col = mix(vec3(0.015, 0.009, 0.05), board, smoothstep(-aa, aa, min(d, abs(border) - 0.018)));
	col *= tier_light;
	ALBEDO = col;
	EMISSION = col * 0.14;
}
