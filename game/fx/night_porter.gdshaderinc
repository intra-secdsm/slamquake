// A split leather eye guard. One half is cut from a darker hide and
// laced to the other across the nose. Leave the jaw and scalp open.
float patchwork_mask(vec2 q, float px, inout vec3 col, inout float foil) {
	float u = abs(q.x);
	float z = q.y;
	float left = step(0.0, q.x);
	float seam = q.x - 0.005 - 0.14 * (z - 1.79);
	vec2 eye = vec2(u, z) - vec2(0.032, 1.793);
	float hole = ellipse(rot(eye, -0.19), mix(vec2(0.023, 0.014), vec2(0.020, 0.021), left));
	float jaw = 1.759 - 0.021 * left + 0.42 * abs(u - 0.045);
	float face = max(max(jaw - z, z - 1.856 + 0.29 * u), u - 0.109);
	float straps = min(abs(z - 1.808), abs(z - 1.775 + u * 0.08)) - 0.009;
	float edge = max(min(face, max(0.071 - u, straps)), -hole);
	float cover = fill(edge, px);
	vec3 hide = mask_color * mix(1.0, 0.28, step(0.0, seam));
	hide *= 0.85 + 0.3 * hash2(floor(q * 600.0));
	hide *= 1.0 - 0.8 * max(stroke(seam, 0.002, px), stroke(edge, 0.004, px));
	float rim = stroke(hole - 0.005, 0.002, px);
	float rivet = length(vec2(u - 0.084, min(abs(z - 1.808), abs(z - 1.768))));
	float metal = max(fill(rivet - 0.005, px), rim * left);
	vec2 lace = vec2(seam, mod(z + 0.005, 0.016) - 0.008);
	float stitch = stroke(lace.y - lace.x * 0.4, 0.0018, px) * fill(abs(seam) - 0.010, px);
	col = mix(col, mix(hide, mask_trim, max(metal, stitch)), cover);
	foil = max(foil, metal * cover);
	return cover;
}

// Soaked centre, uneven edges, scattered drops and a narrow run below.
float blood_spot(vec2 q, vec2 radius, float px) {
	float grain = hash2(floor(q * 680.0));
	vec2 warp = sin(q.yx * 156.0 + sin(q * 232.0)) * 0.005 + (grain - 0.5) * 0.005;
	float d = ellipse(q + warp, radius);
	float run = segment(q, vec2(0.0), vec2(0.004, -radius.y * 2.6)) - 0.0023;
	float drip = segment(q, vec2(-0.012, 0.0), vec2(-0.011, -radius.y * 1.76)) - 0.0014;
	vec2 cell = q / 0.017;
	vec2 centre = 0.25 + 0.5 * vec2(hash2(floor(cell)), hash2(floor(cell) + 2.0));
	float drop = length(fract(cell) - centre) * 0.017 - 0.004 * hash2(floor(cell) + 8.0);
	float spray = fill(drop, px) * step(0.65, hash2(floor(cell) + 4.0)) * fill(length(q) - radius.y * 2.6, px);
	float soak = fill(min(min(run, drip), d), px + 0.001);
	return max(spray, soak) * (0.96 + 0.04 * grain);
}

vec3 porter_shirt(vec3 p, float px, float arm, float sleeve) {
	vec3 cotton = shirt_color;
	float cuff = smoothstep(0.273, 0.28, sleeve) * arm;
	cotton *= 1.0 - 0.32 * cuff;
	if (p.y < 0.0) {
		float x = abs(p.x);
		float z = p.z;
		float placket = stroke(x - 0.014, 0.0018, px);
		float button = length(vec2(p.x, mod(z - 1.08, 0.069) - 0.0345));
		cotton *= 1.0 - 0.36 * placket;
		cotton = mix(cotton, vec3(0.052, 0.036, 0.029), fill(button - 0.007, px));
		// Open neck and two pointed collar leaves.
		float neck = z - 1.46 - x * 1.68;
		cotton = mix(cotton, skin_color, fill(-neck, px));
		float fold = max(max(neck, 1.46 - z - x * 0.57), x - 0.055 - (z - 1.43) * 0.46);
		cotton *= 1.0 - 0.52 * stroke(fold, 0.004, px);
		cotton = mix(cotton, shirt_color * 1.15, fill(fold, px));
		float pocket = max(abs(p.x - 0.107) - 0.047, abs(z - 1.36) - 0.046);
		cotton *= 1.0 - 0.32 * stroke(pocket, 0.002, px);
		float blood = max(blood_spot(p.xz - vec2(-0.091, 1.446), vec2(0.021, 0.043), px),
			blood_spot(p.xz - vec2(0.06, 1.232), vec2(0.033, 0.014), px));
		blood = max(blood, blood_spot(p.xz - vec2(0.249, 1.473), vec2(0.022, 0.032), px));
		blood = max(blood, blood_spot(p.xz - vec2(-0.119, 1.458), vec2(0.020, 0.022), px));
		cotton = mix(cotton, vec3(0.25, 0.006, 0.009), blood);
	}
	return cotton;
}
