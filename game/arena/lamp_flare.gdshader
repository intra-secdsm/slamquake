shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, ambient_light_disabled;
// The glare of a lamp: brightest when it points at the camera. One instance per lamp (lamps.gd), looking along +Z.
//   COLOR = colour and power, INSTANCE_CUSTOM = size, length and width of the beam, swing

uniform float level = 1.0;
uniform float clock = 0.0;
#include "res://arena/lamp_swing.gdshaderinc"

varying flat vec3 tint;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to_camera = INV_VIEW_MATRIX[3].xyz - at;
	float away = length(to_camera);
	to_camera /= max(away, 0.001);
	float ahead = dot(swung(MODEL_MATRIX, INSTANCE_CUSTOM.w, clock), to_camera);
	float glare = 0.10 + 0.32 * smoothstep(-0.05, 0.75, ahead) + 0.95 * pow(max(ahead, 0.0), 14.0);
	glare *= smoothstep(-0.25, 0.05, ahead);
	tint = COLOR.rgb * COLOR.a * glare * level;
	// never quite a dot, however far away
	float size = INSTANCE_CUSTOM.x * (0.42 + 0.020 * away) * (0.6 + 0.4 * glare);
	vec3 place = at + to_camera * 0.12 + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float inside = 1.0 - smoothstep(0.75, 1.0, r);
	float core = exp(-r * r * 90.0) * 2.4;
	float halo = exp(-r * 5.5) * 0.42;
	float streak = exp(-abs(p.y) * 60.0) * exp(-abs(p.x) * 3.6) * 0.45;
	ALBEDO = (mix(tint, vec3(dot(tint, vec3(0.34))), 0.45) * core + tint * (halo + streak)) * inside;
}
