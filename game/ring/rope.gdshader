shader_type spatial;
// A ring rope: a steel cable in a hose, wound with vinyl tape. UV = metres along it and once round it.

uniform vec3 color : source_color = vec3(0.8, 0.1, 0.1);
uniform sampler2D scuffs : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // leather_detail

const float PITCH = 0.034;      // each turn of the tape moves on this far

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void fragment() {
	float turn = UV.x / PITCH + UV.y;
	float f = fract(turn);
	float px = fwidth(UV.x) / PITCH;
	float seen = 1.0 - smoothstep(0.25, 0.8, px);
	// every turn lies over the edge of the one before it
	float lip = smoothstep(0.90, 0.96, f) * (1.0 - smoothstep(0.985, 1.0, f));
	float shade = 1.0 - 0.45 * seen * (1.0 - smoothstep(0.0, 0.10, f)) - 0.05 * seen * f;
	vec4 d = texture(scuffs, vec2(UV.x * 4.0, UV.y));
	float dirt = texture(scuffs, vec2(UV.x * 0.55, UV.y * 0.5)).a;
	NORMAL = normalize(NORMAL + TANGENT * ((0.10 - 1.1 * lip) * seen + (d.r - 0.5) * 0.5) + BINORMAL * (d.g - 0.5) * 0.5);
	ALBEDO = color * shade * mix(0.72, 1.05, dirt) * (0.92 + 0.16 * hash(floor(turn)));
	ROUGHNESS = 0.36 + 0.30 * (1.0 - dirt) + 0.15 * lip;
	SPECULAR = 0.5;
}
