shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

// Two separated fronts race across the canvas. Stop at its physical edges.
instance uniform float progress = 0.0;
instance uniform vec4 accent : source_color = vec4(0.0, 0.9, 1.0, 1.0);
instance uniform float half_width = 3.45;
varying vec2 mat_pos;

void vertex() {
	mat_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float t = progress;
	float front = 0.16 + 0.8 * (1.0 - pow(1.0 - t, 3.0));
	float ripple = sin(9.0 * a + 5.0 * t) * 0.006 + sin(21.0 * a - 2.0 * t) * 0.004;
	float d = r - front + ripple;
	float aa = max(0.006, fwidth(r));
	float rim = 1.0 - smoothstep(0.008, 0.008 + aa, abs(d));
	float halo = exp(-abs(d) * 29.0);
	float trail = exp(-abs(d + 0.105) * 78.0) * smoothstep(-0.4, 0.5, sin(7.0 * a + 6.0 * t));
	ALBEDO = vec3(2.6, 1.8, 0.58) * rim + vec3(1.0, 0.25, 0.04) * halo + (accent.rgb * 2.0 + 0.12) * trail;
	float edge = max(abs(mat_pos.x), abs(mat_pos.y));
	ALPHA = (1.0 - smoothstep(0.03, 1.0, t)) * (1.0 - smoothstep(half_width - 0.08, half_width, edge));
}
