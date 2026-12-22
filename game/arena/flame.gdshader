shader_type spatial;
render_mode unshaded;
// Tongues of fire on torches and burning drums, licking upwards.

uniform vec3 emission : source_color = vec3(1.0, 0.36, 0.05);
uniform float glow = 6.0;
uniform float clock = 0.0;

varying float edge;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// each piece carries its own shade in COLOR.b; UV.y runs up it
	float beat = clock * 9.0 + COLOR.b * 40.0;
	float loose = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	VERTEX.x += sin(beat + at.y * 7.0) * 0.022 * loose;
	VERTEX.z += cos(beat * 0.83 + at.y * 6.0) * 0.022 * loose;
	VERTEX.y += sin(beat * 1.31 + at.x * 3.0) * 0.035 * loose;
}

void fragment() {
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = mix(emission, vec3(1.0, 0.72, 0.28), core) * glow * mix(0.35, 1.0, core);
}
