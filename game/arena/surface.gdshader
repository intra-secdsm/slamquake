shader_type spatial;
// What the ring, the arenas and the props are made of: steel, paint, vinyl, cloth, concrete, wood...
// The meshes (blender/wrestle_gen/solids.py) carry texture coordinates in metres, so one tiling picture
// of each material fits everything. Surfaces (surfaces.gd) sets the uniforms.
//   COLOR: r = how open the place is, g = 1 on rounded edges, b = a shade of its own for each piece

uniform vec3 albedo : source_color = vec3(0.5);
uniform float roughness = 0.5;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform vec3 emission : source_color = vec3(0.0);
uniform float glow = 0.0;

uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 repeats = vec2(0.0);   // repeats of the detail per metre; 0 = none
uniform float relief = 1.0;         // how strongly its bumps show
uniform float tone = 0.0;           // how far it lightens and darkens the colour
uniform float polish = 0.0;         // how far smudges and scratches change the roughness
uniform float variety = 0.0;        // how much one piece differs from the next
uniform float sheen = 0.0;          // light caught by fibres at a glancing angle
uniform float wear = 0.0;           // paint lost along edges
uniform vec3 bare : source_color = vec3(0.55, 0.56, 0.58);

uniform bool printed = false;       // UV2 is a place on this picture, which replaces the colour
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec3 colour = albedo;
	if (printed) {
		colour *= texture(picture, UV2).rgb;
	}
	colour *= 1.0 + variety * (COLOR.b - 0.5);
	float rough = roughness;
	float metal = metallic;
	if (repeats.x > 0.0) {
		vec4 d = texture(detail, UV * repeats);
		float smudge = texture(detail, UV * repeats * 0.23 + 0.31).a;
		colour *= 1.0 + tone * (d.b - 0.5) + 0.5 * tone * (smudge - 0.5);
		rough += polish * (smudge - 0.5) + 0.5 * polish * (0.5 - d.b);
		vec2 n = (d.rg * 2.0 - 1.0) * relief;
		NORMAL = normalize(NORMAL + TANGENT * n.x + BINORMAL * n.y);
		if (wear > 0.0) {
			float lost = smoothstep(0.42, 0.58, COLOR.g * 0.55 + (smudge - 0.5) * 0.9 + (d.b - 0.5) * 0.5) * wear;
			colour = mix(colour, bare * (0.8 + 0.4 * d.b), lost);
			metal = mix(metal, 1.0, lost);
			rough = mix(rough, 0.36, lost);
		}
	}
	colour += colour * sheen * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = colour * mix(1.0, COLOR.r, 0.6);
	AO = COLOR.r;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = specular;
	EMISSION = emission * glow;
}
