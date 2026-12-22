shader_type spatial;
// The sea behind the beach: long swells and short chop, with the low sun glittering on them.

uniform vec3 albedo : source_color = vec3(0.01, 0.085, 0.12);
uniform float roughness = 0.1;
uniform float clock = 0.0;

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 wave(vec2 p, vec2 way, float size, float speed, float steep) {
	return way * cos(dot(p, way) / size + clock * speed) * steep;
}

void fragment() {
	vec2 p = place.xz;
	float away = length(place - (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	vec2 bent = p + 1.7 * vec2(sin(p.y * 0.19 + clock * 0.4), sin(p.x * 0.23 - clock * 0.3));
	float fine = 1.0 - smoothstep(25.0, 140.0, away);       // too small to see further out
	float swell = 1.0 - 0.85 * smoothstep(50.0, 260.0, away);
	vec2 slope = (wave(bent, vec2(0.10, 0.99), 2.4, 1.1, 0.10) + wave(bent, vec2(-0.52, 0.85), 1.1, 1.6, 0.09)) * swell;
	slope += fine * (wave(bent, vec2(0.80, 0.60), 0.37, 2.6, 0.10) + wave(bent, vec2(-0.94, 0.34), 0.21, 3.4, 0.08));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x, 1.0, -slope.y)), 0.0)).xyz);
	// foam where the swell runs up the sand
	float edge = -24.0 - place.z;
	float surf = smoothstep(0.55, 0.95, sin(edge * 1.1 - clock * 0.9 + sin(p.x * 0.35) * 0.9) * 0.5 + 0.5) * (1.0 - smoothstep(2.0, 11.0, edge));
	ALBEDO = mix(albedo, vec3(0.80, 0.72, 0.70), surf * 0.7);
	ROUGHNESS = mix(roughness + 0.12 * (1.0 - fine), 0.8, surf);
	SPECULAR = 0.6;
}
