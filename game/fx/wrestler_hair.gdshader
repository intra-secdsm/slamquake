shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Hair and beards: ribbons of painted strands (blender/wrestle_gen/hair.py, textures.build_strands).
// UV = the strand sheet, UV2 = (how far along the hair, how freely it swings), CUSTOM0 = the hair's
// direction, COLOR = (tone, streak, how near the top of the hair it lies, kind: strands, curls or band).
// Each light draws two highlights across the strands, one of them tinted, and shines through thin hair.

uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 hair_color : source_color = vec3(0.15, 0.1, 0.06);
uniform vec3 streak_color : source_color = vec3(0.9, 0.8, 0.4);
uniform vec3 band_color : source_color = vec3(0.03);
uniform vec3 swing;
uniform float wet = 0.0;            // sweat darkens the hair and makes it shine

varying vec3 along;
varying float kind;

vec3 unpack(vec2 e) {
	vec3 v = vec3(e, 1.0 - abs(e.x) - abs(e.y));
	if (v.z < 0.0) {
		v.xy = (1.0 - abs(v.yx)) * vec2(v.x >= 0.0 ? 1.0 : -1.0, v.y >= 0.0 ? 1.0 : -1.0);
	}
	return normalize(v);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	VERTEX += swing * UV2.y * (1.0 - step(0.2, COLOR.a));
	along = (MODELVIEW_MATRIX * vec4(unpack(CUSTOM0.xy * 2.0 - 1.0), 0.0)).xyz;
	kind = COLOR.a;
}

void fragment() {
	float t = UV2.x;
	vec3 dye = mix(hair_color, streak_color, COLOR.g * (0.25 + 0.6 * smoothstep(0.05, 0.7, t)));
	if (kind > 0.85) {
		// the tie round a ponytail
		ALBEDO = band_color;
		ROUGHNESS = 0.85;
	} else if (kind > 0.2) {
		// Shells. Each is cut into spots, one to a cell, that shrink towards the outermost and wind about:
		// tight curls.
		float h = COLOR.b;
		vec2 cell = UV * 210.0;
		cell += 0.55 * vec2(sin(h * 17.0 + cell.y * 1.7), cos(h * 17.0 + cell.x * 1.7));
		float px = max(length(dFdx(cell)), length(dFdy(cell)));
		vec2 at = floor(cell);
		float nearest = 9.0;
		float tall = 0.0;
		for (int i = -1; i <= 1; i++) {
			for (int j = -1; j <= 1; j++) {
				vec2 c = at + vec2(float(i), float(j));
				float d = length(cell - c - 0.2 - 0.6 * vec2(hash2(c), hash2(c + 7.3)));
				if (d < nearest) {
					nearest = d;
					tall = hash2(c + 3.1);
				}
			}
		}
		float body = mix(0.95, 0.36, smoothstep(0.25, 1.0, h)) * step(h, 0.66 + 0.40 * tall);
		float hair = smoothstep(body + 0.10, body - 0.10, nearest) * step(0.02, body);
		ALPHA = mix(hair, 1.2 * (1.0 - 0.5 * h), smoothstep(0.6, 1.6, px)) * smoothstep(0.02, 0.35, COLOR.r);
		ALPHA_SCISSOR_THRESHOLD = 0.4;
		ALPHA_ANTIALIASING_EDGE = 0.3;
		ALPHA_TEXTURE_COORDINATE = cell * 8.0;
		ALBEDO = dye * mix(0.20, 1.55, h * h) * (0.7 + 0.6 * tall) * (1.2 - 0.9 * nearest);
		AO = 0.12 + 0.88 * h * h;
		AO_LIGHT_AFFECT = 0.6;
		ROUGHNESS = 0.6;
		SPECULAR = 0.3;
	} else {
		vec4 hair = texture(strands, UV);
		vec2 texel = UV * vec2(textureSize(strands, 0));
		float mip = max(0.0, 0.5 * log2(max(dot(dFdx(texel), dFdx(texel)), dot(dFdy(texel), dFdy(texel)))));
		// smaller copies of the sheet average the gaps away; keep the hair as full from afar
		ALPHA = hair.a * (1.0 + 0.22 * mip);
		ALPHA_SCISSOR_THRESHOLD = 0.42;
		ALPHA_ANTIALIASING_EDGE = 0.3;
		ALPHA_TEXTURE_COORDINATE = texel;
		float deep = COLOR.b * mix(1.0, 0.55 + 0.45 * hair.g, 0.8);
		float tone = 0.68 + 0.30 * COLOR.r + 0.95 * (hair.r - 0.5);
		// darker at the roots, a little sun-bleached at the ends
		vec3 col = dye * tone * mix(0.55, 1.08, smoothstep(0.0, 0.45, t));
		col = mix(col, pow(col, vec3(1.18)) * 0.85, wet);
		ALBEDO = col * (0.35 + 0.65 * deep);
		AO = 0.25 + 0.75 * deep;
		AO_LIGHT_AFFECT = 0.55;
		// light the strands of a ribbon a little differently from each other
		vec3 across = normalize(cross(along, NORMAL) + 1e-5);
		NORMAL = normalize(NORMAL + across * (hair.b - 0.5) * 1.3);
		ROUGHNESS = mix(0.46, 0.30, wet);
		SPECULAR = 0.35;
	}
}

void light() {
	float shade = ATTENUATION;
	float facing = dot(NORMAL, LIGHT);
	// Coloured lights only tint hair a little, and those from behind just catch its edges.
	vec3 beam = mix(vec3(dot(LIGHT_COLOR, vec3(0.3, 0.5, 0.2))), LIGHT_COLOR, 0.6) * mix(0.30, 1.0, smoothstep(-0.5, 0.3, dot(LIGHT, VIEW)));
	if (kind > 0.2) {
		DIFFUSE_LIGHT += clamp((facing + 0.2) / 1.2, 0.0, 1.0) * shade * beam / PI;
	} else {
		vec3 strand = normalize(along);
		float tl = dot(strand, LIGHT);
		float round_ = sqrt(max(0.0, 1.0 - tl * tl));
		float lit = clamp((facing + 0.35) / 1.35, 0.0, 1.0);
		DIFFUSE_LIGHT += mix(lit, lit * round_, 0.6) * shade * beam / PI;
		// the clear highlight sits nearer the tips, the coloured one nearer the roots
		vec3 half_ = normalize(LIGHT + VIEW);
		float a = dot(normalize(strand - NORMAL * 0.10), half_);
		float b = dot(normalize(strand + NORMAL * 0.16), half_);
		float sharp = pow(max(0.0, 1.0 - a * a), mix(70.0, 160.0, wet * 0.5));
		float wide = pow(max(0.0, 1.0 - b * b), 14.0);
		float front = smoothstep(-0.15, 0.35, facing);
		vec3 tint = ALBEDO / max(max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)), 0.02);
		SPECULAR_LIGHT += (sharp * 0.030 * mix(vec3(1.0), tint, 0.45) + wide * 0.20 * ALBEDO) * front * shade * beam * SPECULAR_AMOUNT;
		// shining through from behind
		float through = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 5.0) * round_;
		SPECULAR_LIGHT += ALBEDO * tint * through * 0.10 * shade * LIGHT_COLOR;
	}
}
