shader_type spatial;

// Packed by belts.py. RG is the unrolled strap, B selects the surface finish.
uniform bool tag;
uniform vec3 build; // body morphs: mass, gut, feminine

void vertex() {
	// Follow the waist cross-section at the spine pivot, including the flare
	// over the hips. Leave room behind the medallion for the abdominal muscles.
	float heavy = max(build.x, 0.0);
	float slim = max(-build.x, 0.0);
	float hip = clamp(0.17 - 11.0 * VERTEX.y, 0.0, 1.0);
	float front = smoothstep(-0.12, 0.12, VERTEX.z);
	float width = 0.032 * heavy - 0.021 * slim + 0.022 * build.y
		- 0.018 * build.z + hip * (0.018 + 0.033 * build.z);
	float depth = mix(0.010, 0.005, front) + mix(0.027, 0.017, front) * heavy - 0.014 * slim - 0.006 * build.z;
	VERTEX.x *= 1.0 + width / 0.166;
	VERTEX.z *= 1.0 + depth / 0.129;
	VERTEX.z += 0.007 * front * smoothstep(0.025, 0.075, VERTEX.y);
	VERTEX.z += build.y * (0.073 + 0.069 * cos((COLOR.r - 0.5) * TAU * 1.2));
}

void fragment() {
	int finish = int(round(COLOR.b * 8.0));
	vec3 metal = tag ? vec3(0.76, 0.86, 1.0) : vec3(1.0, 0.54, 0.082);
	vec3 stone = tag ? vec3(0.015, 0.36, 1.0) : vec3(0.94, 0.008, 0.048);
	vec3 enamel = tag ? vec3(0.008, 0.035, 0.17) : vec3(0.008, 0.03, 0.055);
	if (finish < 2) {
		vec2 cell = floor(COLOR.rg * vec2(670.0, 140.0));
		float grain = fract(sin(dot(cell, vec2(41.33, 7.37))) * 43758.5453);
		vec3 hide = tag ? vec3(0.01, 0.016, 0.04) : vec3(0.021, 0.011, 0.009);
		ALBEDO = hide * (0.75 + 0.55 * grain);
		ROUGHNESS = finish == 1 ? 0.35 : 0.64 + grain * 0.18;
	} else if (finish == 2) {
		ALBEDO = metal * 0.56;
		ROUGHNESS = 0.78;
	} else if (finish == 5 || finish == 8) {
		ALBEDO = finish == 5 ? enamel : vec3(0.008, 0.004, 0.012);
		ROUGHNESS = 0.28;
	} else {
		// Broad reflected softboxes keep the bevels legible in a dark house.
		vec3 r = reflect(-VIEW, NORMAL);
		float sweep = pow(max(0.0, 1.0 - abs(r.x + 0.46*r.y - 0.22)), 6.0);
		float rim = pow(max(0.0, 1.0 - abs(r.y - 0.62)), 5.0);
		float polish = 0.31 + 0.68 * sweep + 0.46 * rim;
		vec3 tint = finish == 6 ? stone : metal;
		if (finish == 4) {
			tint *= 0.16;
		} else if (finish == 7) {
			tint = mix(metal, vec3(1.0), 0.23);
			polish *= 1.55;
		}
		ALBEDO = tint;
		EMISSION = tint * polish;
		METALLIC = finish == 6 ? 0.38 : 0.86;
		ROUGHNESS = finish == 4 ? 0.43 : 0.24;
	}
}
