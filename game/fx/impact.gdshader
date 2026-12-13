shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

// A fan of tapered hot streaks. The instance's X axis points along the blow.
// Project it into the view plane so even a side-on strike keeps a sharp silhouette.
instance uniform float progress = 0.0;
instance uniform float directional = 1.0;
instance uniform float power = 1.0;

void vertex() {
	vec2 axis = MODELVIEW_MATRIX[0].xy;
	float len = length(axis);
	axis = len > 0.01 ? axis / len : vec2(1.0, 0.0);
	vec2 p = mat2(axis, vec2(-axis.y, axis.x)) * VERTEX.xy;
	VERTEX = MODELVIEW_MATRIX[3].xyz + vec3(p * power, 0.16) * length(MODELVIEW_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

float hash(float x) {
	return fract(sin(x * 127.1 + 47.0) * 43758.5);
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0;
	float r = max(length(p), 0.0001);
	float t = progress;
	float angle = atan(p.y, p.x) / TAU;
	float sector = floor(angle * 24.0);
	float seed = hash(sector);
	float ray = (sector + 0.18 + 0.64 * hash(sector + 32.0)) * TAU / 24.0;
	float forward = smoothstep(-0.65, 0.85, cos(ray));
	float weight = mix(1.0, 0.28 + 0.72 * forward, directional);
	float reach = (0.4 + 0.59 * seed) * weight;
	float travel = 1.0 - (1.0 - t) * (1.0 - t);
	float tip = reach * (0.48 + 0.52 * travel);
	float tail = reach * (0.04 + 0.94 * t);
	float along = clamp((r - tail) / max(0.001, tip - tail), 0.0, 1.0);
	float width = (0.009 + 0.025 * seed) * (1.0 - t) * sin(along * PI);
	float distance_to_ray = abs(dot(p, vec2(-sin(ray), cos(ray))));
	float aa = max(fwidth(r), 0.002);
	float line = (1.0 - smoothstep(width, width + aa, distance_to_ray)) * smoothstep(0.0, aa, width);
	float glint = exp(-length(p - vec2(cos(ray), sin(ray)) * tip) * 85.0);
	float glow = exp(-r * 9.0) * (1.0 - smoothstep(0.03, 0.53, t));
	vec3 gold = mix(vec3(1.0, 0.18, 0.018), vec3(1.0, 0.91, 0.4), along);
	ALBEDO = gold * (line * 3.8 + glint * 5.0) * weight + vec3(4.8, 2.0, 0.42) * glow;
	ALPHA = 1.0 - smoothstep(0.22, 1.0, t);
}
