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

#ifdef GEAR
// Where the seams run that every shirt has: distances to the shoulder seam, to the row of buttons and to
// the end of the sleeve.
vec3 shirt_seams(vec3 p, float arm) {
	float shoulder = dot(vec3(abs(p.x), p.yz) - vec3(0.226, 0.03, 1.50), vec3(0.9285, 0.0, -0.3714));
	return vec3(arm > 0.0 ? shoulder : -1.0, p.y < 0.0 ? abs(p.x) : 1.0, SLEEVE - along_arm(p).x);
}

// A sewn-on button with four holes; q is measured from its middle.
vec3 shirt_button(vec2 q, vec3 shade, float px, inout float height) {
	float hole = length(abs(q) - 0.0011) - 0.0005;
	float thread = min(segment(abs(q), vec2(0.0), vec2(0.0011)), 1.0) - 0.0003;
	height -= 0.0004 * fill(hole, px);
	return mix(mix(shade, shade * 0.12, fill(hole, px)), vec3(0.75), 0.6 * fill(thread, px));
}

float shirt_blood(vec3 p, float px) {
	float blood = max(blood_spot(p.xz - vec2(-0.091, 1.446), vec2(0.021, 0.043), px),
		blood_spot(p.xz - vec2(0.06, 1.232), vec2(0.033, 0.014), px));
	blood = max(blood, blood_spot(p.xz - vec2(0.249, 1.473), vec2(0.022, 0.032), px));
	return max(blood, blood_spot(p.xz - vec2(-0.119, 1.458), vec2(0.020, 0.022), px)) * step(p.y, 0.0);
}

// Night-shift cotton: buttoned all the way down, a pocket, turned-up sleeves and what doesn't wash out.
vec3 porter_shirt(vec3 p, vec2 m, float px, float arm, float finish, inout float height) {
	if (finish == BUTTON) {
		return shirt_button(m, vec3(0.052, 0.036, 0.029), px, height);
	}
	vec3 cotton = shirt_color * 0.80;
	if (finish == COLLAR) {
		cotton *= 1.04;
	} else {
		vec3 seam = shirt_seams(p, arm);
		float cuff = arm * fill(seam.z - 0.032, px);
		cotton *= 1.0 - 0.20 * cuff;
		height += 0.0012 * cuff;
		// the placket is a double strip of cloth, stitched down along both sides
		float placket = fill(seam.y - 0.0165, px) * (1.0 - arm);
		height += 0.0011 * placket - 0.0007 * stroke(seam.x, 0.0010, px);
		cotton *= 1.0 - 0.30 * placket * stitches(seam.y - 0.0135, p.z, px);
		cotton *= 1.0 - 0.25 * stroke(seam.y - 0.0172, 0.0008, px) * (1.0 - arm) - 0.22 * stroke(seam.x, 0.0008, px);
		if (p.y < 0.0) {
			vec2 q = p.xz - vec2(0.107, 1.352);
			float pocket = max(abs(q.x) - 0.046, max(q.y - 0.048, -q.y - 0.050 + 0.22 * abs(q.x)));
			height += 0.0010 * fill(pocket, px);
			cotton *= 1.0 - 0.28 * stroke(pocket, 0.0008, px) - 0.25 * stitches(pocket + 0.003, q.x + q.y, px) * step(pocket, 0.0);
			cotton *= 1.0 - 0.2 * stroke(q.y - 0.030, 0.0008, px) * fill(pocket, px);
		}
	}
	float blood = shirt_blood(p, px);
	return mix(cotton, vec3(0.25, 0.006, 0.009), blood);
}

// The referee's: vertical stripes with a plain collar, cuffs and a short row of buttons.
vec3 striped_shirt(vec3 p, vec2 m, float px, float arm, float finish, inout float height) {
	vec3 dark = stripes > 0.0 ? stripe_color : shirt_color * 0.8;
	if (finish == BUTTON) {
		return shirt_button(m, mix(vec3(0.75), dark, 0.0), px, height);
	}
	if (finish == COLLAR) {
		return dark;
	}
	vec3 seam = shirt_seams(p, arm);
	// How far round the chest this is (measured by blender/sources/drape_shirt.py), or round the sleeve.
	float ang = atan(p.x, -p.y - 0.01);
	float across = 0.2017 * ang + 0.0025 * sin(ang) - 0.0216 * sin(2.0 * ang) + 0.0059 * sin(3.0 * ang) - 0.0047 * sin(4.0 * ang);
	float wide = TAU * 0.2017 / max(stripes, 1.0);
	vec2 sleeve = along_arm(p);
	across = mix(across, sleeve.y, step(0.0, seam.x));
	float stripe = stripes > 0.0 ? fill((abs(fract(across / wide + 0.5) - 0.5) - 0.25) * wide, px) : 0.0;
	vec3 cloth = mix(shirt_color * 0.80, dark, stripe);
	float cuff = arm * fill(seam.z - 0.026, px);
	cloth = mix(cloth, dark, cuff);
	float placket = max(seam.y - 0.0155, VEE - 0.115 - p.z);
	float strip = fill(placket, px) * (1.0 - arm);
	cloth = mix(cloth, dark, strip);
	height += 0.0010 * max(strip, cuff) - 0.0007 * stroke(seam.x, 0.0010, px);
	cloth *= 1.0 - 0.25 * stroke(seam.x, 0.0008, px);
	return cloth;
}
#endif
