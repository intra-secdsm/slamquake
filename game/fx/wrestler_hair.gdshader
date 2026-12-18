shader_type spatial;
// Hair and facial hair share coordinates baked before jaw and head motion.

uniform vec3 hair_color : source_color = vec3(0.15, 0.1, 0.06);
uniform vec3 swing;

void vertex() {
	VERTEX += swing * COLOR.r * COLOR.r;
}

void fragment() {
	// Bend fine strands around broader locks. Fade each frequency at
	// distance so the broadcast camera sees a stable silhouette.
	float x = UV.x - 0.5;
	float h = 1.0 - UV.y;
	float lock = x * 295.0 + 0.75 * sin(h * 54.0 + x * 28.0);
	float strand = 4.3 * lock + sin(h * 105.0);
	float broad = sin(lock) * (1.0 - smoothstep(1.0, 3.0, fwidth(lock)));
	float fine = sin(strand) * (1.0 - smoothstep(1.0, 3.0, fwidth(strand)));
	float fibres = 0.19 * broad + 0.12 * fine;
	ALBEDO = hair_color * (0.92 + fibres);
	ROUGHNESS = 0.62 - 0.08 * broad - 0.04 * fine;
	SPECULAR = 0.22 + 0.08 * fibres;
	RIM = 0.19;
	RIM_TINT = 0.78;
}
