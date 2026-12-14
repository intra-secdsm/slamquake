shader_type spatial;
// Woven mat, edge binding and two inks on the existing Blender logo surfaces.
// Ring space keeps the cloth grain continuous across the printed shapes.
uniform float half_width = 3.45;
uniform int print_layer = 0;
uniform vec4 pulses[2]; // centre x/z, signed depth, spread
varying vec2 mat_pos;
varying float depression;

void vertex() {
	mat_pos = VERTEX.xz;
	float edge = half_width - max(abs(mat_pos.x), abs(mat_pos.y));
	float weight = smoothstep(0.08, 0.65, edge);
	float height = 0.0;
	vec2 slope = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		vec4 pulse = pulses[i];
		if (pulse.w > 0.0) {
			vec2 d = mat_pos - pulse.xy;
			float k = 1.0 / (pulse.w * pulse.w);
			float h = pulse.z * exp(-dot(d, d) * k);
			height += h;
			slope -= 2.0 * k * h * d;
		}
	}
	depression = clamp(height, -0.12, 0.06) * weight;
	if (weight > 0.0 && NORMAL.y > 0.9) {
		VERTEX.y += depression;
		NORMAL = normalize(vec3(-slope.x * weight, 1.0, -slope.y * weight));
	}
}

float line(float d, float width, float px) {
	return 1.0 - smoothstep(width - px, width + px, abs(d));
}

void fragment() {
	vec2 p = mat_pos;
	vec2 a = abs(p);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.65;
	float edge = half_width - max(a.x, a.y);
	float r = length(p);
	vec3 navy = vec3(0.012, 0.021, 0.062);
	vec3 turquoise = vec3(0.005, 0.19, 0.31);
	vec3 pink = vec3(0.42, 0.006, 0.092);
	vec3 cloth = vec3(0.216, 0.24, 0.29);
	vec3 col = cloth;
	if (print_layer == 0) {
		// Double-stitched midnight binding with pink and cyan corner flashes.
		float corner = min(a.x, a.y);
		float seam = edge - 0.17;
		vec3 stripe = mix(turquoise, pink, step(0.0, p.x * p.y));
		col = mix(navy, col, smoothstep(-px, px, seam));
		col = mix(col, stripe, line(seam + 0.085, 0.024, px));
		col = mix(col, navy, line(seam - 0.041, 0.009, px));
		float stitch = line(mod(corner, 0.034) - 0.017, 0.01, px) * line(seam + 0.021, 0.003, px);
		col = mix(col, cloth, stitch * (1.0 - smoothstep(0.005, 0.014, px)));
		float diagonal = 2.0 * half_width - a.x - a.y - 1.0;
		col = mix(col, stripe, line(diagonal, 0.041, px) * smoothstep(0.19, 0.26, edge));
		col = mix(col, navy, line(diagonal - 0.129, 0.016, px) * smoothstep(0.19, 0.26, edge));
		// Subtle radial screen print inside the centre medallion.
		float angle = atan(p.y, p.x);
		float spoke = cos(angle * 30.0);
		col *= 1.0 - 0.14 * smoothstep(0.48, 0.93, r) * step(r, 1.31) * smoothstep(-0.1, 0.1, spoke);
		col = mix(col, navy, max(line(r - 1.273, 0.015, px), line(r - 1.43, 0.018, px)));
	} else if (print_layer == 1) {
		col = pink * mix(0.68, 1.0, smoothstep(-0.5, 0.7, p.y));
	} else {
		col = turquoise;
		float tick = abs(fract(atan(p.y, p.x) * 60.0 / TAU + 0.5) - 0.5);
		col = mix(col, cloth, line(tick * 0.14, 0.009, px) * line(r - 1.35, 0.033, px));
	}
	float grain = sin(1080.0 * p.x) * sin(1080.0 * p.y);
	float ripple = sin(23.0 * min(a.x, a.y) + 2.0 * sin(6.1 * edge)) * exp(-3.0 * abs(edge));
	ALBEDO = col * (1.0 + 0.11 * grain * (1.0 - smoothstep(0.001, 0.003, px)) + 0.05 * ripple);
	// The fold catches less arena fill on the way down.
	ALBEDO *= 1.0 + 2.4 * depression;
	ROUGHNESS = 0.92;
	SPECULAR = 0.17;
}
