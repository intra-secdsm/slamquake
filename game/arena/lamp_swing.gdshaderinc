// Where a lamp points as it swings about: its +Z axis, moved by up to 9 degrees times `swing`. The flare and the
// beam of a lamp must agree.
vec3 swung(mat4 model, float swing, float now) {
	float beat = now * 0.9 + model[3].x * 1.7 + model[3].z * 0.9;
	vec3 way = model[2].xyz + (model[0].xyz * sin(beat) + model[1].xyz * cos(beat * 0.73)) * 0.16 * swing;
	return normalize(way);
}
