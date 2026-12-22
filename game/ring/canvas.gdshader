shader_type spatial;
// The cloth over the ring: pulled tight round the edge, sewn into a bound border, printed in the middle
// and scuffed by boots. It sinks under a landing (`pulses`). The pictures come from
// blender/wrestle_gen/surfaces.py (ring_canvas) and artwork.py (ring_print).

uniform float half_width = 3.45;
uniform float post_half = 3.0;
uniform float top = 1.15;           // height of the mat
uniform vec4 pulses[2];             // centre x/z, signed depth, spread
uniform vec3 cloth : source_color = vec3(0.565, 0.580, 0.615);
uniform float print_size = 3.3;     // metres that the print covers
uniform sampler2D ink : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D life : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable; // normal, clean, open
uniform sampler2D weave : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

const float WEAVE_TILE = 0.03;

varying vec3 rest;
varying float depression;

void vertex() {
	rest = VERTEX;
	vec2 at = VERTEX.xz;
	float edge = half_width - max(abs(at.x), abs(at.y));
	float weight = smoothstep(0.08, 0.65, edge);
	float height = 0.0;
	vec2 slope = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		vec4 pulse = pulses[i];
		if (pulse.w > 0.0) {
			vec2 d = at - pulse.xy;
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
	return (1.0 - smoothstep(width - px, width + px, abs(d))) * min(1.0, width / px);
}

// A row of stitches `along` a seam; `d` is the distance across it.
float stitches(float along, float d, float px) {
	float gap = abs(fract(along / 0.013) - 0.5) * 0.013;
	return line(d, 0.0011, px) * mix(1.0 - smoothstep(0.0045 - px, 0.0045 + px, gap), 0.7, smoothstep(0.002, 0.006, px));
}

void fragment() {
	vec2 p = rest.xz;
	vec2 a = abs(p);
	float drop = max(top - rest.y, 0.0);
	float px = max(length(dFdx(rest)), length(dFdy(rest))) * 0.65;
	float edge = half_width - max(a.x, a.y) + drop;     // measured over the edge: 0 at the bend, more below it
	float below = smoothstep(0.02, 0.05, drop);
	float along = a.x > a.y ? p.y : p.x;
	vec2 cloth_uv = mix(p, vec2(along, rest.y), step(0.5, below));

	vec3 navy = vec3(0.010, 0.017, 0.062);
	vec3 turquoise = vec3(0.004, 0.20, 0.33);
	vec3 pink = vec3(0.50, 0.006, 0.115);
	vec4 thread = texture(weave, cloth_uv / WEAVE_TILE);
	vec4 use = texture(life, p / (2.0 * half_width) + 0.5);
	float clean = mix(use.b, 0.92, below);

	// screen print: it has worn off the crowns of the threads and wherever boots drag
	vec4 dye = texture(ink, p / print_size + 0.5);
	float lost = smoothstep(0.30, 0.95, (1.0 - clean) * 1.6 + 0.30 * (thread.b - 0.5) + 0.12 * thread.a);
	vec3 col = mix(cloth, dye.rgb * 0.92, dye.a * (0.97 - 0.62 * lost));
	float coated = dye.a * (1.0 - lost);

	// a bound border with a stripe in it, sewn down twice, and a flash across each corner
	float seam = edge - 0.170;
	vec3 stripe = mix(turquoise, pink, step(0.0, p.x * p.y));
	vec3 bound = mix(navy, stripe, line(seam + 0.086, 0.023, px));
	float border = max(1.0 - smoothstep(-px, px, seam), below);
	col = mix(col, bound, border * (1.0 - 0.25 * lost));
	col = mix(col, vec3(0.42, 0.44, 0.50), 0.85 * stitches(along, seam + 0.007, px) * (1.0 - below));
	col = mix(col, vec3(0.42, 0.44, 0.50), 0.85 * stitches(along, seam + 0.014, px) * (1.0 - below));
	float diagonal = 2.0 * half_width - a.x - a.y - 1.0;
	float inside = smoothstep(0.19, 0.20, edge);
	col = mix(col, stripe, line(diagonal, 0.041, px) * inside * (1.0 - 0.5 * lost));
	col = mix(col, navy, line(diagonal - 0.080, 0.012, px) * inside * (1.0 - 0.5 * lost));
	// a patch keeps the hole for each post from tearing
	float hole = length(a - vec2(post_half));
	float patch_ = (1.0 - smoothstep(0.185 - px, 0.185 + px, hole)) * (1.0 - below);
	col = mix(col, navy, patch_);
	col = mix(col, vec3(0.42, 0.44, 0.50), 0.85 * patch_ * stitches(atan(a.y - post_half, a.x - post_half) * 0.176, hole - 0.176, px));

	col *= mix(vec3(0.42, 0.40, 0.40), vec3(1.0), clean);
	col *= 0.86 + 0.28 * thread.b;
	ALBEDO = col * (1.0 + 2.4 * depression) * mix(0.55, 1.0, use.a);
	AO = use.a;

	// lie the folds and the threads over the surface
	vec2 fold = (use.rg * 2.0 - 1.0) * 1.35 * (1.0 - below);
	vec2 bump = (thread.rg * 2.0 - 1.0) * mix(0.85, 0.45, max(coated, border));
	mat3 view = mat3(VIEW_MATRIX * MODEL_MATRIX);
	vec3 across = view * (below > 0.5 ? (a.x > a.y ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0)) : vec3(1.0, 0.0, 0.0));
	vec3 up = view * (below > 0.5 ? vec3(0.0, -1.0, 0.0) : vec3(0.0, 0.0, -1.0));     // the pictures' up
	NORMAL = normalize(NORMAL + across * (fold.x + bump.x) + up * (fold.y + bump.y));
	ROUGHNESS = mix(0.90, 0.62, max(coated * 0.8, border)) - 0.10 * (1.0 - clean);
	SPECULAR = mix(0.22, 0.40, max(coated, border));
}
