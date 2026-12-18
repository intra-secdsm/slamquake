shader_type spatial;
// Eyeballs. Vertex color R = angle from the eye's forward axis / 90 degrees.

uniform vec3 iris_color : source_color = vec3(0.25, 0.4, 0.6);
uniform float blink = 0.0;
uniform vec3 lid_color : source_color;
uniform float iris_size = 0.34;
uniform float pupil_size = 0.14;

void fragment() {
	float a = COLOR.r;
	float aa = max(fwidth(a), 0.001);
	float iris = 1.0 - smoothstep(iris_size - aa, iris_size + aa, a);
	float pupil = 1.0 - smoothstep(pupil_size - aa, pupil_size + aa, a);
	// Dark outer iris ring and a soft shadow cast by the upper lid.
	float border = smoothstep(0.72 * iris_size - aa, iris_size + aa, a);
	vec3 col = mix(vec3(0.72, 0.69, 0.64), iris_color * mix(1.0, 0.16, border), iris);
	col = mix(col, vec3(0.02), pupil);
	// The socket clips the eye sphere. Sweep the top lid down to meet
	// the lower lid, darkening the lash line as the gap closes.
	float y = COLOR.g;
	float edge = max(fwidth(y), 0.022);
	float top = mix(0.72, 0.41, blink);
	float bottom = mix(0.0, 0.45, blink);
	float gap = min(top-y, y-bottom);
	float lid = 1.0 - smoothstep(-edge, edge, gap);
	float lash = 1.0 - smoothstep(0.025, 0.025 + edge, abs(y-top));
	col *= mix(0.95, 0.38, smoothstep(top - 0.42, top, y));
	ALBEDO = mix(col, lid_color * (0.86 - 0.72 * lash), lid);
	ROUGHNESS = mix(0.18, 0.56, lid);
	SPECULAR = mix(0.48, 0.25, lid);
}
