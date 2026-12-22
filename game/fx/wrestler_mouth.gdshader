shader_type spatial;
// Teeth, gums and tongue. Colour R = 0 teeth, 0.5 gums, 1 tongue; G = how far back in the mouth.

void fragment() {
	float gum = smoothstep(0.2, 0.3, COLOR.r);
	float tongue = smoothstep(0.7, 0.8, COLOR.r);
	vec3 col = mix(vec3(0.78, 0.70, 0.56), vec3(0.42, 0.13, 0.13), gum);
	col = mix(col, vec3(0.48, 0.14, 0.14), tongue);
	float dim = mix(1.0, 0.16, COLOR.g);
	ALBEDO = col * dim;
	AO = dim;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = mix(0.22, 0.32, gum);
	SPECULAR = 0.5 * dim;
}
