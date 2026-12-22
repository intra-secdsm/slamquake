shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// Tongues of fire on torches and burning drums. Each is a soft-edged body that holes and ragged edges climb through.

uniform vec3 emission : source_color = vec3(1.0, 0.36, 0.05);
uniform float glow = 6.0;
uniform float clock = 0.0;

varying vec3 at;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 low = vec4(hash(i), hash(i + vec3(1, 0, 0)), hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)));
	vec4 high = vec4(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)));
	vec4 level = mix(low, high, f.y);
	vec2 row = mix(level.xz, level.yw, f.x);
	return mix(row.x, row.y, f.z);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// each piece carries its own shade in COLOR.b
	float beat = clock * 9.0 + COLOR.b * 40.0;
	float loose = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	VERTEX.x += sin(beat + at.y * 7.0) * 0.030 * loose;
	VERTEX.z += cos(beat * 0.83 + at.y * 6.0) * 0.030 * loose;
	VERTEX.y += sin(beat * 1.31 + at.x * 3.0) * 0.050 * loose;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float ragged = 0.62 * noise(vec3(at.x * 19.0, at.y * 9.0 - clock * 6.0, at.z * 19.0))
			+ 0.38 * noise(vec3(at.x * 43.0, at.y * 20.0 - clock * 11.0, at.z * 43.0));
	float body = facing * facing * 1.30 - 1.25 * ragged;
	float heat = smoothstep(0.10, 0.80, body);
	ALBEDO = mix(vec3(0.80, 0.045, 0.002), mix(emission, vec3(1.0, 0.44, 0.05), heat), smoothstep(-0.25, 0.25, body)) * glow * mix(0.4, 1.3, heat);
	ALPHA = smoothstep(-0.38, 0.12, body);
}
