shader_type spatial;

uniform vec3 shell : source_color;
uniform vec3 light_color : source_color;

void fragment() {
	// Red marks the alloy surfaces, green the light strips, blue the optical glass.
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = vec3(0.006, 0.009, 0.019) + shell * COLOR.r + COLOR.b * light_color * 0.12;
	METALLIC = 0.4 + 0.32 * COLOR.r;
	ROUGHNESS = 0.34 - 0.09 * COLOR.r - 0.25 * COLOR.b;
	EMISSION = light_color * (4.5 * COLOR.g + COLOR.b * (0.18 + fresnel)) + shell * COLOR.r * 0.09;
	EMISSION += vec3(0.14, 0.34, 0.7) * COLOR.g;
}
