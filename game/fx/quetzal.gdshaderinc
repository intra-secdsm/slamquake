// Rest-space appliqué for the Quetzal mask and plumage set. Distances in metres.
// Return a fabric colour and a separate foil coverage for the raised metallic trim.
const vec3 INK = vec3(0.002, 0.006, 0.017);
const vec3 RUBY = vec3(0.83, 0.006, 0.044);

// Alternating diagonal threads. Fade out before a repeat gets smaller than two pixels.
float weave(vec2 uv, float px) {
	float visibility = 1.0 - smoothstep(0.0004, 0.0015, px);
	return 1.0 + 0.12 * visibility * sin(uv.x * 2050.0) * sin(uv.y * 2050.0);
}

// Diamond cabochon with a stepped gold setting.
vec3 jewel(vec2 q, float r, float px, vec3 base, inout float foil) {
	float d = abs(q.x) + abs(q.y) * 0.72;
	base = mix(base, INK, fill(d - r, px));
	base = mix(base, RUBY * (0.6 + 0.6 * step(abs(q.x), q.y)), fill(d - 0.43 * r, px));
	foil = mix(foil, stroke(d - 0.72 * r, 0.13 * r, px), fill(d - r, px));
	return base;
}

// Cross-lacing through pairs of eyelets, with a recessed tongue and bound edges.
vec3 laces(vec2 q, float px, vec3 base, inout float foil) {
	float edge = q.x - 0.018;
	float row = abs(mod(q.y, 0.019) - 0.0095);
	float hole = length(vec2(edge, row));
	float cord = stroke(row - q.x * 0.53, 0.0016, px) * fill(edge, px);
	base = mix(base, INK, fill(edge, px));
	base = mix(base, vec3(0.86), cord);
	foil = mix(foil, max(stroke(edge - 0.007, 0.0015, px), stroke(hole - 0.003, 0.001, px)),
		fill(edge - 0.01, px));
	return base;
}

vec3 quetzal_mask(vec2 h, float px, out float foil) {
	float u = h.x;
	float z = h.y;
	vec3 base = mask_color * (0.25 + 0.45 * smoothstep(1.71, 1.87, z));
	foil = 0.0;
	// A sweeping black eye panel framed by a double gold brow and swept cheek stripes.
	float brow = z - 1.806 - 0.63 * u;
	float cheek = z - 1.743 - 0.46 * u;
	float panel = max(brow, -cheek);
	base = mix(base, INK, fill(panel, px));
	foil = max(stroke(panel, 0.0043, px), stroke(panel - 0.011, 0.0012, px));
	float vane = min(feather(h, vec2(0.049, 1.798), 0.57, 0.103, 0.007),
		feather(h, vec2(0.054, 1.790), 0.36, 0.085, 0.006));
	base = mix(base, mask_color, fill(vane, px));

	// Pointed eye sockets and a hooked gold bridge. The mouth stays under dark fabric.
	float eye = ellipse(rot(h - vec2(0.034, 1.792), -0.31), vec2(0.026, 0.014));
	foil = max(foil, stroke(eye, 0.002, px));
	float bridge = max(u - 0.010 + abs(z - 1.765) * 0.24, z - 1.806);
	foil = max(foil, fill(bridge, px));
	float jaw = max(z - 1.739 + 0.64 * u, u - 0.057);
	base = mix(base, INK, fill(jaw, px));
	foil = max(foil, stroke(jaw, 0.0025, px));
	float slits = abs(mod(u, 0.008) - 0.004);
	base = mix(base, mask_color, stroke(slits, 0.0014, px) * fill(jaw + 0.008, px)
		* fill(1.698 + 0.35 * u - z, px));
	// Pointed inlays that follow the jawline up towards the ear.
	vec2 cheek_tip = vec2(0.049, 1.735);
	float slash = min(feather(h, cheek_tip, 0.21, 0.091, 0.008),
		feather(h, cheek_tip - vec2(-0.009, 0.019), 0.28, 0.063, 0.006));
	base = mix(base, INK, fill(slash, px));
	foil = max(foil, stroke(slash, 0.0011, px));
	float chin = z - 1.676 - 0.48 * u;
	foil = max(foil, stroke(chin, 0.003, px) * fill(jaw, px));

	// Layered nape panels. Stop the angular coordinates short of the scalp pole.
	float side = smoothstep(0.11, 0.165, u);
	float arch = z - 1.806 - 0.052 * cos(18.0 * (u - 0.15));
	base = mix(base, mix(INK, mask_color * 0.46, fill(-arch, px)), side);
	foil = mix(foil, max(stroke(arch, 0.0035, px), stroke(arch + 0.011, 0.0014, px)), side);
	if (u > 0.26) {
		base = laces(vec2(PI * 0.1 - u, z), px, base, foil);
	}
	float cap = smoothstep(1.875, 1.89, z);
	base = mix(base, mask_color * 0.24, cap);
	foil *= 1.0 - cap;
	return base * weave(h, px);
}

// Three tapered flight feathers. Used at several scales across the kit.
float flight(vec2 q) {
	return min(feather(q, vec2(0.0), 0.21, 0.17, 0.019),
		min(feather(q, vec2(0.0, -0.029), 0.18, 0.14, 0.016),
			feather(q, vec2(0.0, -0.055), 0.13, 0.105, 0.012)));
}

// Paired wings fan out from a stone at the centre of a V.
vec3 insignia(vec2 q, float px, vec3 base, vec3 dye, inout float foil) {
	float f = flight(q - vec2(0.021, 0.012));
	base = mix(base, INK, fill(f - 0.005, px));
	base = mix(base, dye, fill(f, px));
	foil = max(foil, stroke(f, 0.0024, px));
	return jewel(q, 0.042, px, base, foil);
}

vec3 plumage_tights(vec3 p, float px, out float foil) {
	float x = abs(p.x);
	float z = p.z;
	// Deep V at the waist, with a dark waistband and a winged brooch on both sides.
	float hem = z - waist + 0.17 - 0.45 * x;
	vec3 base = mix(tights_color, trunks_color, fill(-hem, px));
	foil = max(stroke(hem, 0.006, px), stroke(hem + 0.018, 0.002, px));
	if (z > waist - 0.27) {
		float band_d = waist - z;
		base = mix(INK, base, fill(0.035 - band_d, px));
		foil = max(foil, max(stroke(band_d - 0.007, 0.005, px), stroke(band_d - 0.034, 0.003, px)));
		base = insignia(vec2(x, z - waist + 0.105), px, base, pattern_color, foil);
	}
	// A long tapered fan down the outside of each thigh.
	vec2 q = vec2(0.97 - z, abs(p.y - 0.012));
	float vane = min(feather(q, vec2(0), -0.16, 0.335, 0.032),
		min(feather(q, vec2(0, 0.037), -0.07, 0.292, 0.021),
			feather(q, vec2(0, 0.065), 0.03, 0.235, 0.017)));
	float side = smoothstep(0.105, 0.15, x) * fill(hem + 0.013, px);
	base = mix(base, INK, side * fill(vane - 0.007, px));
	base = mix(base, pattern_color, side * fill(vane, px));
	foil = mix(foil, stroke(vane, 0.003, px), side * fill(vane - 0.007, px));
	return base * weave(vec2(x + p.y, z), px);
}

vec3 plumage_boot(vec3 p, float px, out float foil) {
	float z = p.z;
	float u = abs(atan(abs(p.x) - 0.14, 0.02 - p.y)) * 0.065;
	float cuff = boot_top - z;
	float panel = u - 0.038 - 0.13 * cuff;
	vec3 base = mix(boots_color, pattern_color * 0.65, fill(panel, px));
	foil = max(stroke(panel, 0.003, px), stroke(cuff - 0.012, 0.007, px));
	if (z > 0.105 && z < boot_top - 0.027) {
		base = laces(vec2(u, z), px, base, foil);
	}
	// Heel strap, contrasting toe box, welt and rubber outsole.
	float strap = abs(z - 0.106) - 0.016;
	float toe = p.y + 0.123;
	base = mix(base, INK, fill(strap, px));
	base = mix(base, pattern_color * 0.65, fill(toe, px));
	foil = max(foil, max(stroke(strap, 0.002, px), stroke(toe, 0.003, px)));
	foil = mix(stroke(z - 0.033, 0.004, px), foil, fill(0.04 - z, px));
	return mix(INK, base, fill(0.029 - z, px));
}

vec3 plumage_pad(vec3 p, float px, out float foil) {
	float x = abs(abs(p.x) - 0.13);
	float y = p.z - 0.54;
	float edge = abs(y) + 0.4 * x;
	vec3 base = mix(pads_color, INK, fill(0.063 - edge, px));
	foil = max(stroke(edge - 0.065, 0.004, px), stroke(abs(y) - 0.073, 0.003, px));
	if (p.y < -0.02) {
		// Stacked, stitched chevrons over the kneecap.
		float v = y - 0.45 * x;
		float stitch = max(stroke(v + 0.028, 0.002, px), stroke(v - 0.019, 0.002, px));
		base = mix(base, pattern_color, fill(abs(v + 0.005) - 0.016, px));
		foil = max(foil, stitch * fill(edge - 0.053, px));
	}
	return base;
}

// Bound forearm guards and upper-arm bands.
vec3 plumage_cuff(vec3 p, float t, float px, out float foil) {
	float edge = min(abs(t - 0.656) - 0.103, abs(t - 0.23) - 0.04);
	vec3 base = mix(pads_color, INK, fill(-0.033 - edge, px));
	base = mix(base, pattern_color, fill(edge + 0.057, px));
	foil = max(stroke(edge + 0.011, 0.007, px), stroke(edge + 0.032, 0.003, px));
	if (t > 0.55) {
		// Repeat lozenges around the forearm axis.
		vec3 q = vec3(abs(p.x), p.y, p.z) - vec3(0.447, 0.03, 1.321);
		float angle = atan(dot(q, vec3(0.643, 0.0, 0.766)), dot(q, vec3(0.076, 0.995, -0.064)));
		float tile = abs(fract(angle / TAU * 6.0) - 0.5) * 0.052;
		float diamond = tile + abs(t - 0.656) * 0.44;
		base = mix(base, INK, fill(diamond - 0.022, px));
		foil = max(foil, stroke(diamond - 0.012, 0.003, px));
	}
	return base;
}

// Mask with a winged collar, front and back.
float apply_quetzal_mask(vec2 hp, float ax, float arm, float px, inout vec3 col, inout float foil) {
	float z = hp.y;
	float eye = ellipse(rot(hp - vec2(0.033, 1.792), -0.28), vec2(0.016, 0.006));
	float hem = 1.39 + 0.70 * ax;
	float mask_m = (1.0 - arm) * fill(max(hem - z, -eye), px);
	float gold;
	vec3 fabric = quetzal_mask(hp, px, gold);
	if (z < 1.63) {
		vec2 bib = vec2(ax, z - 1.489);
		float collar = z - 1.55 - 0.32 * ax;
		float inset = z - hem;
		vec3 yoke = mix(INK, mask_color * 0.24, fill(0.022 - inset, px));
		float piping = stroke(inset - 0.019, 0.003, px);
		yoke = insignia(bib, px, yoke, mask_color, piping);
		fabric = mix(fabric, yoke, fill(collar, px));
		gold = mix(gold, piping, fill(collar, px));
		gold = max(gold, stroke(collar, 0.004, px));
	}
	gold = max(gold, stroke(z - hem - 0.005, 0.004, px));
	col = mix(col, mix(fabric, mask_trim, gold), mask_m);
	foil = mix(foil, gold, mask_m);
	return mask_m;
}
