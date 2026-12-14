shader_type spatial;
// Eyeballs. Vertex color R = angle from the eye's forward axis / 90 degrees.

uniform vec3 iris_color : source_color = vec3(0.25, 0.4, 0.6);
uniform float blink = 0.0;
uniform vec3 lid_color : source_color;
uniform float iris_size = 0.34;
uniform float pupil_size = 0.14;

void fragment() {
	float a = COLOR.r;
	float aa = fwidth(a);
	float iris = 1.0 - smoothstep(iris_size - aa, iris_size + aa, a);
	float pupil = 1.0 - smoothstep(pupil_size - aa, pupil_size + aa, a);
	vec3 col = mix(vec3(0.92, 0.9, 0.86), iris_color * mix(0.7, 1.15, a / iris_size), iris);
	col = mix(col, vec3(0.02), pupil);
	// The socket clips the eye sphere. Sweep the top lid down to meet
	// the lower lid, darkening the lash line as the gap closes.
	float y = COLOR.g;
	float edge = max(fwidth(y), 0.022);
	float top = mix(1.0, 0.41, blink);
	float bottom = mix(0.0, 0.45, blink);
	float gap = min(top-y, y-bottom);
	float lid = (1.0 - smoothstep(-edge, edge, gap)) * smoothstep(0.0, 0.15, blink);
	float lash = 1.0 - smoothstep(0.025, 0.025 + edge, abs(y-top));
	ALBEDO = mix(col, lid_color * (0.86 - 0.72 * lash), lid);
	ROUGHNESS = mix(0.08, 0.5, lid);
	SPECULAR = mix(0.7, 0.32, lid);
}
