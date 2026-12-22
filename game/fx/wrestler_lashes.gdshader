shader_type spatial;
render_mode cull_disabled;
// Eyelashes, modelled hair by hair (build_lashes in blender/wrestle_gen/body.py). UV.y runs from tip to
// root, UV2.x = 1 above the eye.

uniform vec3 lash_color : source_color = vec3(0.02);
uniform float feminine = 0.0;

void fragment() {
	// paler below the eye and towards the tips, unless they are made up
	float soft = mix(0.60, 0.35, UV2.x) * (1.0 - feminine);
	ALBEDO = lash_color + vec3(0.10, 0.05, 0.03) * soft;
	ROUGHNESS = 0.55;
	SPECULAR = 0.2;
}
