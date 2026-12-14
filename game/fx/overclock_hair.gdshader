shader_type spatial;

uniform vec3 dye : source_color;

uniform vec3 swing;

void vertex() {
	VERTEX += swing * COLOR.r * COLOR.r * 0.28;
}

void fragment() {
	float strand = COLOR.g * 110.0;
	float detail = 1.0 - smoothstep(1.0, 3.0, fwidth(strand));
	float lightness = smoothstep(0.12, 0.99, COLOR.r);
	vec3 tip = mix(dye * 0.7, vec3(0.29, 0.035, 0.73), COLOR.b);
	ALBEDO = mix(vec3(0.018, 0.013, 0.042), tip, lightness) * (1.0 + 0.2 * detail * sin(strand));
	ROUGHNESS = 0.53;
	SPECULAR = 0.3;
	RIM = 0.28;
	RIM_TINT = 0.8;
}
