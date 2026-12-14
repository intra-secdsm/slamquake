shader_type spatial;

// Vertex RG runs along/across a lock, band or lens. B selects its material.
uniform vec3 dye : source_color;
uniform vec3 band_color : source_color;
uniform vec3 edging : source_color;
uniform vec3 lens : source_color;
uniform vec3 frame : source_color;

uniform vec3 swing;

void vertex() {
	int finish = int(round(COLOR.b * 7.0));
	float t = COLOR.r;
	if (finish <= 1 || finish == 7) {
		// Free ends trail the head. Close-cropped locks move less than tails.
		float length_weight = smoothstep(0.07, 0.18, -VERTEX.z);
		float flex = finish == 7 ? 1.0 : mix(0.2, 0.84, length_weight);
		VERTEX += swing * flex * t*t;
	}
}

void fragment() {
	float u = COLOR.r;
	float v = COLOR.g;
	int finish = int(round(COLOR.b * 7.0));
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float strand = v * 102.0 + sin(17.0 * u);
	float detail = 1.0 - smoothstep(1.0, 3.0, fwidth(strand));
	float aa = max(fwidth(v), 0.005);
	if (finish == 7) {
		float trim = smoothstep(0.33, 0.41, abs(v - 0.5));
		ALBEDO = mix(band_color, edging, trim);
		ROUGHNESS = 0.6;
	} else if (finish <= 1) {
		float streak = 1.0 + 0.21 * sin(strand) * detail + 0.14 * sin(22.0 * v);
		vec3 shade = mix(dye * 0.19, dye, smoothstep(0.02, 0.76, u));
		if (finish == 1) {
			shade = mix(shade, edging, smoothstep(0.15, 0.94, u) * 0.82);
		}
		ALBEDO = shade * streak;
		ROUGHNESS = 0.48;
		SPECULAR = 0.32;
		RIM = 0.28;
		RIM_TINT = 0.8;
	} else if (finish == 2) {
		float rim = smoothstep(0.34 - aa, 0.34 + aa, abs(v - 0.5));
		// Diagonal embroidery on the front of the sweatband.
		float flash = abs(u - 0.15 * (v - 0.5) - 0.11);
		float logo = 1.0 - smoothstep(0.018, 0.022, flash);
		ALBEDO = mix(band_color, edging, max(rim, logo));
		METALLIC = rim * 0.43;
		ROUGHNESS = 0.54 - rim * 0.23;
	} else if (finish == 3 || finish == 6) {
		ALBEDO = finish == 3 ? frame : edging;
		METALLIC = 0.58;
		ROUGHNESS = 0.23;
		EMISSION = ALBEDO * 0.12;
	} else if (finish == 4) {
		ALBEDO = vec3(0.009, 0.008, 0.022);
		ROUGHNESS = 0.48;
	} else {
		// Mirrored wraparound shield with diagonal reflections and a bright upper lip.
		float reflection = abs(fract(2.6 * u - 0.37 * v) - 0.46);
		float gloss = 1.0 - smoothstep(0.03, 0.065, reflection);
		vec3 glass = mix(vec3(0.008, 0.003, 0.034), lens, pow(v, 2.0));
		ALBEDO = glass + gloss * 0.24;
		EMISSION = glass * (0.45 + edge) + lens * smoothstep(0.82, 0.91, v);
		METALLIC = 0.44;
		ROUGHNESS = 0.15;
	}
}
