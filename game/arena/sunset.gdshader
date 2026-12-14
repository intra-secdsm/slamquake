shader_type sky;

// Painted dusk, with a low sun just to the right of the entrance towers.
void sky() {
	vec3 d = EYEDIR;
	vec3 horizon = vec3(2.1, 0.59, 0.18);
	vec3 dusk = mix(horizon, vec3(0.98, 0.17, 0.35), smoothstep(0.0, 0.34, d.y));
	dusk = mix(dusk, vec3(0.087, 0.055, 0.28), smoothstep(0.16, 0.67, d.y));
	float radius = distance(d, normalize(vec3(0.57, 0.17, -1.0)));
	dusk += vec3(1.9, 0.57, 0.12) * exp(-radius * 8.0);
	float sun = 1.0 - smoothstep(0.106, 0.109, radius);
	float stripes = smoothstep(-0.15, 0.1, sin(d.y * 320.0)) + smoothstep(0.14, 0.16, d.y);
	dusk += vec3(6.0, 3.7, 0.87) * sun * min(stripes, 1.0);
	float ridge = 0.023 + 0.014 * sin(18.0 * d.x) + 0.009 * sin(39.0 * d.z);
	dusk = mix(vec3(0.23, 0.07, 0.17), dusk, smoothstep(ridge, ridge + 0.002, d.y));
	vec3 sea = mix(vec3(0.015, 0.22, 0.3), vec3(0.91, 0.29, 0.32), exp(d.y * 18.0));
	COLOR = d.y < 0.0 ? sea : dusk;
}
