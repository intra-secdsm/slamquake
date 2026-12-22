shader_type spatial;
// Eyeballs with a raised cornea over a recessed iris (see build_eyes in blender/wrestle_gen/body.py).
// UV = position across the eye from its axis, UV2 = (angle from the axis / 90 degrees, which eye).

uniform vec3 iris_color : source_color = vec3(0.25, 0.4, 0.6);
uniform float blink = 0.0;
uniform vec2 gaze = vec2(0.0);      // turn of the eyes to the character's left, and up (radians)
uniform float iris_size = 0.34;     // angles / 90 degrees
uniform float pupil_size = 0.14;

float hash1(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// Smooth noise round the eye: `n` cells to a turn.
float rays(float a, float n, float seed) {
	float x = a * n;
	float i = floor(x);
	return mix(hash1(mod(i, n) + seed), hash1(mod(i + 1.0, n) + seed), smoothstep(0.0, 1.0, fract(x)));
}

// A shut eye draws back behind its lids, which lie closer on some faces than its cornea stands out.
void vertex() {
	VERTEX -= NORMAL * 0.0016 * smoothstep(0.3, 0.85, blink);
}

void fragment() {
	vec2 seat = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	vec2 q = seat - sin(gaze) * vec2(UV2.y < 0.5 ? 1.0 : -1.0, 1.0);
	float px = max(length(dFdx(q)), length(dFdy(q))) + 1e-5;
	float rim = sin(iris_size * PI * 0.5);
	float hole = sin(pupil_size * PI * 0.5);

	// The eye's own axes in view space, from how the surface runs across the screen.
	vec2 qx = dFdx(q);
	vec2 qy = dFdy(q);
	float det = qx.x * qy.y - qx.y * qy.x;
	det = abs(det) < 1e-9 ? 1e-9 : det;
	vec3 tx = (dFdx(VERTEX) * qy.y - dFdy(VERTEX) * qx.y) / det;
	vec3 ty = (dFdy(VERTEX) * qx.x - dFdx(VERTEX) * qy.x) / det;
	float size = max(length(tx), 1e-5);
	vec3 right = tx / size;
	vec3 up = normalize(ty - right * dot(ty, right));
	vec3 ahead = normalize(cross(right, up));
	ahead *= sign(dot(ahead, NORMAL) + 1e-5);

	// Look through the cornea at the iris lying behind it.
	vec3 ray = refract(-VIEW, NORMAL, 0.75);
	vec2 shift = vec2(dot(ray, right), dot(ray, up)) / max(-dot(ray, ahead), 0.35);
	float inside = 1.0 - smoothstep(rim * 0.96, rim * 1.12, length(q));
	vec2 p = q + shift * 0.17 * inside * (1.0 - smoothstep(0.02, 0.10, px));
	float r = length(p);
	float a = atan(p.y, p.x) / TAU + 0.5;

	// fibres, a paler ring round the pupil and a dark edge
	float t = clamp((r - hole) / (rim - hole), 0.0, 1.0);
	float fibre = 0.55 * rays(a + 0.012 * sin(t * 9.0), 74.0, 3.0) + 0.45 * rays(a, 31.0, 11.0);
	fibre = mix(fibre, 0.5, smoothstep(0.01, 0.05, px));
	vec3 iris = iris_color * (0.62 + 0.95 * fibre * (0.5 + 0.7 * t));
	iris = mix(iris, iris_color * 1.35 + vec3(0.05, 0.035, 0.01), (1.0 - smoothstep(0.12, 0.42, t)) * (0.35 + 0.5 * fibre));
	iris *= 1.0 - 0.80 * smoothstep(0.70, 1.0, t);
	// light gathers on the far side of the iris from where it enters
	iris *= 1.0 + 0.35 * clamp(-p.y / rim, -1.0, 1.0);

	// the white: warmer and veined towards the corners
	float out_ = smoothstep(rim, 1.0, length(q));
	float vein = pow(1.0 - abs(2.0 * rays(a + 0.02 * sin(length(q) * 23.0), 38.0, 5.0) - 1.0), 7.0) * smoothstep(0.55, 0.95, length(q));
	vec3 white = mix(vec3(0.80, 0.77, 0.73), vec3(0.72, 0.56, 0.50), out_ * out_);
	white = mix(white, vec3(0.62, 0.22, 0.18), 0.30 * vein * (1.0 - smoothstep(0.01, 0.04, px)));

	float aa = max(1.5 * px, 0.006);
	vec3 col = mix(iris, white, smoothstep(rim - 0.05 - aa, rim + aa, r));
	col = mix(vec3(0.006), col, smoothstep(hole - aa, hole + aa + 0.012, r));

	// The lids and lashes shade the eye from above; the shade follows them down.
	float top = mix(0.42, -0.42, blink);
	float shade = mix(1.0, 0.34, smoothstep(top - 0.42, top + 0.02, seat.y));
	shade *= mix(1.0, 0.62, smoothstep(0.52, 0.98, abs(seat.x)));
	shade *= mix(1.0, 0.7, smoothstep(0.28, 0.6, -seat.y));
	ALBEDO = col * shade;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = 0.07;
	SPECULAR = 0.55 * mix(0.45, 1.0, shade);
}
