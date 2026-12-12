// Overclock's circuit gear, in metres in the rig's rest pose. The same finishes
// are used on the arm, the harness and the smaller articulated leg panels.
const vec3 CARBON = vec3(0.006, 0.007, 0.016);
const vec3 ICE = vec3(0.035, 0.74, 1.0);

float hexagon(vec2 q) {
	q = abs(q);
	return max(q.y, dot(q, vec2(0.866025, 0.5)));
}

// Hexagonal casing with a luminous ring, dark gasket and recessed fasteners.
void module_ring(vec2 q, float r, float px, inout vec3 base, inout float metal, inout vec3 lights) {
	float h = hexagon(q);
	float d = length(q);
	float inside = fill(h - r, px);
	float rim = stroke(h - r * 0.87, r * 0.08, px);
	// Broken dial with a bright index at twelve o'clock.
	float angle = atan(q.x, q.y);
	float ticks = stroke((fract(angle / TAU * 16.0 + 0.5) - 0.5) * 0.25 * r, r * 0.029, px);
	float inner = stroke(d - r * 0.47, r * 0.055, px) * fill(0.42 - abs(angle), px / r);
	inner = max(inner, stroke(q.x, r * 0.042, px) * fill(abs(q.y - r * 0.43) - r * 0.18, px));
	rim = max(rim, ticks * stroke(d - 0.66 * r, r * 0.064, px));
	float dot_led = fill(d - r * 0.14, px);
	vec2 stud = abs(q) - vec2(0.48, 0.86) * r;
	rim *= 1.0 - fill(length(stud) - 0.047 * r, px);
	base = mix(base, mix(CARBON, trim_color, rim), inside);
	metal = mix(metal, rim, inside);
	lights = mix(lights, pattern_color * inner + ICE * dot_led, inside);
}

void circuit_sleeve(vec3 p, float px, out vec3 base, out float metal, out vec3 lights) {
	// Cylindrical coordinates from the shoulder to the wrist. Fold around
	// the outer ridge so panel boundaries meet on the inside of the arm.
	vec3 q = vec3(abs(p.x), p.y, p.z) - vec3(0.21, 0.03, 1.52);
	float s = dot(q, vec3(0.765, -0.048, -0.642));
	float radial = dot(q, vec3(0.643, 0.0, 0.766));
	float u = abs(atan(q.y + 0.048 * s, radial)) * 0.067;
	float elbow = abs(s - 0.31);
	float rib = stroke(mod(s, 0.014) - 0.007, 0.0028, px);
	float gap = min(elbow - 0.048, 0.574 - s);
	float panel = max(u - 0.095, -gap);
	float seam = abs(u - 0.053) - 0.008;
	float cut = abs(mod(s + 0.46 * u, 0.113) - 0.0565) - 0.003;
	float joint = min(cut, seam);
	metal = fill(max(panel, -joint), px);
	base = mix(CARBON * (1.0 + rib * 2.0), trim_color * mix(0.37, 0.92, fill(u - 0.052, px)), metal);
	lights = pattern_color * stroke(seam + 0.008, 0.0035, px) * fill(panel, px);
	lights += ICE * stroke(gap - 0.01, 0.0025, px) * fill(u - 0.095, px);
	// A shoulder bearing and nested knuckle plates.
	if (s < 0.11 && radial > 0.0) {
		module_ring(vec2(q.y, s - 0.027), 0.061, px, base, metal, lights);
	}
	if (s > 0.59) {
		float knuckle = max(abs(s - 0.655) - 0.043, u - 0.095);
		metal = fill(knuckle, px);
		base = mix(base, trim_color * 0.42, metal);
		lights = pattern_color * stroke(knuckle + 0.009, 0.003, px);
	}
}

// Right chest and shoulder blade. Point toward the sternum and wrap the
// full-width end round the shoulder to join the sleeve.
float circuit_harness(vec3 p, float px, out vec3 base, out float metal, out vec3 lights) {
	float x = -p.x;
	float z = p.z;
	float hem = 1.415 - (x - 0.075) * 0.65 - z;
	float edge = max(max(hem, 0.007 - x), z - 1.594);
	float rail = z - 1.422 + 0.41 * (x - 0.11);
	float line = min(abs(rail), abs(rail - 0.025));
	float seam = abs(x - 0.149 - 0.27 * (z - 1.45));
	metal = fill(edge + 0.014, px) * fill(0.007 - line, px) * fill(0.004 - seam, px);
	base = mix(CARBON, trim_color * mix(0.27, 0.72, step(1.47, z)), metal);
	lights = pattern_color * stroke(edge + 0.009, 0.003, px);
	lights += pattern_color * stroke(line, 0.003, px) * fill(0.096 - x, px);
	module_ring(vec2(x - 0.09, z - 1.487), 0.063, px, base, metal, lights);
	return fill(edge, px);
}

void circuit_legs(vec3 p, float px, out vec3 base, out float metal, out vec3 lights) {
	float x = abs(p.x);
	float z = p.z;
	float depth = abs(p.y - 0.012);
	float arc = abs(atan(p.y - 0.005, x - 0.122)) * 0.086;
	float y = waist - z;
	// Woven tights with a diagonal saddle panel and branching power traces.
	float side = arc - 0.069;
	float turn = clamp((y - 0.23) * 0.64, 0.0, 0.05);
	float bus = arc - 0.029 - turn;
	float seam = y - 0.174 + 0.32 * x;
	float panel = min(side, seam);
	float cell = hexagon(mod(vec2(x + depth, z), 0.017) - 0.0085);
	float mesh = stroke(cell - 0.0067, 0.0007, px) * (1.0 - smoothstep(0.002, 0.005, px));
	base = mix(tights_color, trunks_color, fill(panel, px)) * (1.0 + 0.35 * mesh);
	metal = stroke(seam, 0.005, px);
	float channel = stroke(bus, 0.007, px) + stroke(bus + 0.018, 0.002, px);
	lights = pattern_color * (channel * fill(0.079 - y, px) + stroke(seam - 0.013, 0.003, px));
	// Vented thigh insets and a pair of illuminated status marks.
	float vent = max(abs(y - 0.325) - 0.065, arc - 0.042);
	float slat = abs(mod(y - 0.26 * arc, 0.023) - 0.0115);
	base = mix(base, CARBON, fill(vent, px));
	metal = max(metal, fill(vent, px) * stroke(slat, 0.003, px));
	lights += ICE * stroke(arc - 0.04, 0.0025, px) * fill(vent, px);
	// Waist clasp, metal links and a segmented status bar.
	if (y < 0.086) {
		float belt_edge = y - 0.077;
		float plate = max(abs(y - 0.038) - 0.025, abs(mod(x, 0.062) - 0.031) - 0.026);
		metal = max(fill(plate, px), stroke(belt_edge + 0.005, 0.003, px));
		base = CARBON;
		lights = ICE * stroke(y - 0.04, 0.003, px) * fill(plate, px);
	}
	base = mix(base, trim_color * 0.58, metal);
	float clasp = max(abs(y - 0.046) - 0.029, x - 0.051 + 0.5 * abs(y - 0.046));
	base = mix(base, CARBON, fill(clasp - 0.007, px));
	metal = mix(metal, stroke(clasp, 0.003, px), fill(clasp - 0.007, px));
	float mark = stroke(x + 0.66 * (y - 0.046) - 0.019, 0.006, px);
	lights = mix(lights, pattern_color * mark, fill(clasp, px));
}

void circuit_boot(vec3 p, float px, out vec3 base, out float metal, out vec3 lights) {
	float u = abs(atan(abs(p.x) - 0.14, 0.018 - p.y)) * 0.064;
	float z = p.z;
	float guard = max(u - 0.052, 0.122 - z);
	float ridge = abs(mod(z + u * 0.42, 0.056) - 0.028);
	float toe = max(p.y + 0.111, 0.036 - z);
	float strap = min(abs(z - 0.11), abs(z - boot_top + 0.023));
	metal = max(fill(max(guard, 0.005 - ridge), px), fill(toe, px));
	base = mix(boots_color, trim_color * (0.4 + 0.43 * fill(u - 0.029, px)), metal);
	base = mix(base, CARBON, max(fill(z - 0.034, px), fill(strap - 0.019, px)));
	lights = pattern_color * max(stroke(guard - 0.005, 0.004, px), stroke(z - 0.03, 0.004, px));
	lights = mix(lights, ICE * stroke(strap, 0.002, px), fill(strap - 0.019, px));
}

// Mechanical cheek and a black liner around the uncovered eye.
void optic_paint(vec2 q, float px, inout vec3 col, out float plate, out vec3 glow) {
	float edge = max(0.026 - q.x + 0.45 * abs(q.y - 1.771), q.x - 0.159);
	edge = max(edge, max(1.756 - 0.39 * q.x - q.y, q.y - 1.837));
	float notch = q.y + 0.39 * q.x - 1.77;
	plate = fill(edge, px);
	float trim = stroke(notch, 0.002, px);
	float groove = stroke(notch - 0.01, 0.002, px);
	vec3 alloy = mix(paint_color * 0.42, CARBON, max(fill(notch, px), groove));
	col = mix(col, alloy, plate);
	glow = paint_color2 * trim * plate * 1.8;
	// A pair of diagonal traces set into the cheek.
	float link = segment(q, vec2(0.069, 1.741), vec2(0.089, 1.709));
	float twin = segment(q, vec2(0.085, 1.734), vec2(0.098, 1.714));
	float pin = length(q - vec2(0.089, 1.709));
	float cut = min(link, twin);
	col = mix(col, CARBON, fill(min(cut - 0.003, pin - 0.006), px));
	glow += paint_color2 * max(stroke(cut, 0.001, px), fill(pin - 0.003, px));
	float socket = ellipse(rot(q - vec2(-0.033, 1.793), 0.18), vec2(0.024, 0.014));
	col = mix(col, CARBON, fill(socket, px + 0.009) * 0.87);
	float slash = segment(q, vec2(-0.047, 1.782), vec2(-0.081, 1.795));
	col = mix(col, CARBON, stroke(slash, 0.004, px));
	glow += paint_color2 * stroke(slash, 0.001, px);
}

// Resolve gear in rest space before the title belt, mask and aura are composited.
float apply_circuit(vec3 p, float px, float arm, float lower, float shirt_m, float boot_m,
		float knee_m, inout vec3 col, out float foil, out vec3 diodes) {
	float ax = abs(p.x);
	float z = p.z;
	float w = max(0.003, 0.5 * px);
	float gear = 0.0;
	diodes = vec3(0.0);
	float metal = 0.0;
	vec3 base = col;
	if (arm >= 0.5 && p.x < 0.0) {
		circuit_sleeve(p, px, base, metal, diodes);
		gear = 1.0 - shirt_m;
	} else if (arm > 0.0 && p.x > 0.0) {
		float t = dot(p - vec3(0.21, 0.03, 1.52), vec3(0.765, -0.048, -0.642));
		float edge = min(abs(t - 0.31) - 0.065, abs(t - 0.55) - 0.055);
		gear = arm * fill(edge, px) * (t > 0.4 ? wristbands : elbowpads);
		metal = stroke(edge + 0.012, 0.007, px);
		base = mix(pads_color, trim_color, metal);
		diodes = pattern_color * stroke(edge + 0.029, 0.003, px);
	} else if (z > 1.22 && z < 1.6 && p.x < 0.0) {
		gear = circuit_harness(p, px, base, metal, diodes) * (1.0 - shirt_m);
	} else if (z < waist + w) {
		gear = lower * band(z, tights > 0.5 ? boot_top : trunks_bottom, waist, w);
		circuit_legs(p, px, base, metal, diodes);
		if (boot_m > 0.0) {
			circuit_boot(p, px, base, metal, diodes);
			gear = max(gear, boot_m);
		}
		if (knee_m > 0.0) {
			float v = abs(z - 0.54) + 0.35 * abs(ax - 0.13);
			metal = stroke(v - 0.066, 0.006, px);
			base = mix(pads_color, trim_color, metal);
			diodes = pattern_color * stroke(v - 0.051, 0.004, px);
			if (p.y < -0.02) {
				float slit = abs(mod(z + 0.3 * abs(ax - 0.13), 0.025) - 0.0125);
				float center = fill(v - 0.043, px);
				metal = max(metal, center);
				base = mix(base, trim_color * mix(0.88, 0.08, fill(slit - 0.004, px)), center);
			}
			gear = max(gear, knee_m);
		}
	}
	foil = gear * metal;
	col = mix(col, base, gear);
	return gear;
}
